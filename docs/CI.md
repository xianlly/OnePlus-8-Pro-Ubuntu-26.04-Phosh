# GitHub Actions 构建与发布

**状态（2027-01-02）**：仓库已配置公开的 GitHub remote；`repo-check` 会在 push/PR 上
运行。全量 `build-release` 工作流（文件仍名 `build-full-candidate.yml`）已十一次在
GitHub 实际运行。**第十一次 [run 53251298739](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/53251298739)
（提交 `13c0dd7`，`publish=true`、`draft=false`、`prerelease=true`）构建与 publish 两个
job 全部成功**，创建公开预发布 **[v0.1.0-rc.1](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/releases/tag/v0.1.0-rc.1)**
（Release ID 507272820，`github-actions[bot]`，4 个附件）。第十次 artifact-only run
[53244101313](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/53244101313)
也已全步骤成功，产出 artifact `oneplus-phosh-release-10`（1,537,488,652 B，已完整独立
校验）。**Release 附件哈希已核对，但该新镜像尚未真机刷写验收。**

## 工作流

### 1. `.github/workflows/ci.yml` — repo-check（push/PR/manual）

- 运行 `python3 tests/check_repo.py`，校验 Nura 参考文件清单、补丁计数、`config/` 元数据、
  Ubuntu keyring、base 决策等。
- 检查 Python 语法、`scripts/` 与 `build/` 下 shell 脚本的 `bash -n` 语法、JSON 可解析性。
- 不构建镜像；使用 `ubuntu-24.04`。每次 push 触发；最近运行结果以 Actions 页面为准。

### 2. `.github/workflows/build-rootfs.yml` — Phosh rootfs（manual）

- `runs-on: ${{ vars.ARM64_RUNNER || 'ubuntu-24.04-arm' }}`，超时 600 分钟。
- 输入 `candidate`：`ubuntu-resolute`（默认，主基线）或 `debian-trixie`。
- `mmdebstrap` 生成 rootfs，上传 tar、SHA-256 与日志 artifact
  `phosh-rootfs-<candidate>-<run_number>`。
- 这是前置组件构建，不生成可 fastboot 发布的 Release。镜像源可由 repository variables
  `UBUNTU_MIRROR` / `DEBIAN_MIRROR` 覆盖。

### 3. `.github/workflows/build-kernel.yml` — Nura 内核（manual 或 `kernel-*` tag）

- 安装 clang/lld/llvm/make/flex/bison/bc/pahole 等；下载锁定的 kernel、pmaports tar。
- 校验锁文件里的哈希 → 应用 100 个 pmaports 补丁和内核补丁 → `olddefconfig` → 构建
  modules/DTB staging → 上传 artifact。
- 超时 240 分钟。也是组件构建；不能替代下面的 from-zero 发布流程。

### 4. `.github/workflows/build-full-candidate.yml` — `build-release`（manual）

这是目标发布链路：**runner 从源码重新构建并打包，发布 job 只使用本轮刚生成的 artifact，
不从维护者电脑上传任何镜像。**

手动触发：**Actions → build-release → Run workflow**。输入：

| 输入 | 默认 | 作用 |
|---|---|---|
| `release_tag` | 必填 | 必须先 `v` 再数字；可用 `[0-9A-Za-z._+-]`，最长 65 字符。也被用作新 tag。 |
| `publish` | `false` | false 只上传 Actions artifact；true 才运行 `publish` job 创建 Release。 |
| `draft` | `true` | `publish=true` 时创建 draft Release。 |
| `prerelease` | `true` | `publish=true` 时标为 prerelease。 |

**`build` job**（`permissions: contents: read`）：

1. `actions/checkout@v4`（`persist-credentials: false`）；校验 tag 输入（`publish=true`
   只允许 `refs/heads/main`）；打印 runner
   磁盘/CPU/内存；Ubuntu runner 默认标签 `vars.ARM64_RUNNER || 'ubuntu-24.04-arm'`。
2. 安装 from-zero 工具（clang、lld、mmdebstrap、e2fsprogs/debugfs、Android sparse
   utils、mkbootimg、zstd、unzip 等），从 postmarketOS GitLab 下载锁文件指定的
   `linux-sm8250-7.2.0_git20261010.tar.gz` 与
   `pmaports-435205da9604633a7691d3cb9489f3aa89262c82.tar.gz`。
3. `build/fetch-nura-firmware.sh` 从 Nura 非官方仓库的 **v2026.11.29** Release 下载
   `oneplus-instantnoodlep-install.zip`（606,819,497 B）。先核对 zip 的 SHA-256
   `430ba359…3dfad1ce20` 和内部 rootfs 的 SHA-256 `4d1c718d…9ac4828`，然后仅从较大的
   ext4 GPT 分区用 `debugfs -R rdump` 提取 `/usr/lib/firmware` 到
   `$NURA_FIRMWARE_DIR`。固定为 **483 个文件 / 约 273 MB**，并校验五个启动关键文件。
   这不是提交入库的固件，也不进 Release；下载/解包临时树会被清理。
4. 以 root 调用 `build/p2-from-zero-build.sh`；job 环境明确设置
   `ENABLE_OTA_FETCH=1` 与 **`MOBIAN_PASSWORD=1234`**，并通过 `sudo --preserve-env=…`
   传给构建。`MOBIAN_PASSWORD` 是用户要求、与 Nura release 相同约定的公开初始密码；
   没有使用任何凭据 Secret，也不是实际安全密钥。构建日志 tee 到 `$OUT_DIR/build.log`。
5. 打包前删除 `$WORK_DIR`、8 GiB raw 和 raw 的 zst，只留 sparse/boot/元数据；随后执行
   `build/prepare-release-assets.sh`：验证 sparse 魔数 `3aff26ed`、`boot.img` 魔数
   `ANDROID!`，zstd 压缩 sparse 并 `zstd -t`，生成新的 `SHA256SUMS` 与
   `RELEASE-NOTES.md`，检查所有文件严格小于 2 GiB。最后删掉 `out/from-zero`，保留
   `out/release`。
6. `actions/upload-artifact@v4` 上传 artifact **`oneplus-phosh-release-<run_number>`**
   （保留 7 天、`compression-level: 0`，因为内容已是 zstd）。上传路径仅 `out/release/`。

**`publish` job**（`needs: build`、`if: inputs.publish && github.ref == 'refs/heads/main'`、
`permissions: contents: write`）：

- 下载上面这个 run 的 artifact 到 `out/release`；`sha256sum -c SHA256SUMS` 重新校验；
  断言没有 `dtbo.img`。
- 用 `gh api` 查询同名 tag，**若已存在就失败退出**，不移动 tag、不覆盖 Release。
- `gh release create "$RELEASE_TAG" --target "$GITHUB_SHA" …`，`--draft`/`--prerelease`
  由输入决定；附件只有压缩 sparse 系统镜像、`boot.img`、`SHA256SUMS`、`BUILD-INFO.txt`。
  Release 正文来自本轮 `RELEASE-NOTES.md`；不附 `RELEASE-NOTES.md` 本身。
  `GH_TOKEN` 是本 run 的 `GITHUB_TOKEN`，不需要 PAT、SSH 密钥或手动添加 secret。

**Release 附件与首次登录**：

- `ubuntu-resolute-phosh.sparse.img.zst`：zstd 压缩的 Android sparse rootfs（不是 raw
  `img.zst`），用 `zstd -d` 解压后刷 `debian`；**不发布** 8 GiB raw、`dtbo.img`、
  Switch APK 或旧本地 v6。
- `boot.img`：刷 `boot_a`。
- `SHA256SUMS`：覆盖 `boot.img`、压缩 sparse、`BUILD-INFO.txt`。
- `BUILD-INFO.txt`：来源提交、kernel/pmaports 输入哈希、公开初始账号密码提示等。
- 发布镜像预期初始账号 **`mobian` / `1234`**（Actions env 的公开默认值）。用户必须
  首次登录后立刻 `passwd`；主 README 与 Release 正文都写明这一点。

**资源/时长（首次远程实测）**：

- 2026-12-28 首次 run 的 `ubuntu-24.04-arm` 日志：`nproc=4`；`free -h` 显示内存
  **15 GiB**、Swap 3 GiB；`df -h` 显示 `/dev/root` **145G 总量，启动时 39G 已用 /
  106G 可用**。GitHub 规格页当时列的是 14 GB SSD
  （<https://docs.github.com/en/actions/reference/runners/github-hosted-runners#supported-runners-and-hardware-resources>），
  与实际 run 报告不一致，**以 run 自身日志为准**。首次失败不是磁盘不足；重跑仍需继续
  观察完整构建/打包/上传时的空间。
- `timeout-minutes: 600` 是工作流上限；首次 run 从 13:15:17Z 开始、13:50:40Z 在第 7 步
  失败（累计约 35 分钟），完整耗时仍待重跑。也可用 repository variable
  `ARM64_RUNNER` 指向其它 ARM64 larger/self-hosted runner。
- Actions artifact 7 天过期不等同于 Release；`publish=false` 的候选要重新跑并勾选
  `publish=true` 才会发布。

## 运行前检查清单（首次远程）

1. 可选：在仓库 Settings → Variables 配置其它 ARM64 runner 标签 `ARM64_RUNNER`；不设
   时用 `ubuntu-24.04-arm`（本次实测有 106 GB 启动可用空间）。确认 Actions 启用、权限
   允许上传 artifact。Public repo 下无需添加密码/账号 secret。
2. 先手动跑 **build-release**：`release_tag=v0.1.0-test`、`publish=false`。检查 build
   log 中固件提取、各个 from-zero 阶段、`PREPARE_RELEASE_ASSETS_DONE` 和 artifact 大小。
3. 下载 artifact，重跑 `sha256sum -c SHA256SUMS`；离线解压 zstd 并检查 sparse/boot 魔数。
4. 在专用的已验证布局手机上按主 README 验收：先备份，已有 `debian` 分区，不全盘盲刷；
   检查首启、登录 `mobian/1234` 后改密码、`resize2fs`、USB/SSH、关键硬件和重启。
5. 通过后再选**新的** tag 手动跑：`publish=true`、`draft=true`、`prerelease=true`；
   检查 draft Release 附件与正文，确认后再决定是否发布正式版。tag 已存在时 workflow 会
   拒绝，不能重跑覆盖。
6. 在相应记录文档写实际 run URL、日志摘要、artifact/Release 哈希、真机验证结果；未做
   的项继续标未验证。

## 远程运行记录（2026-12-28）

- 手动通过 GitHub Actions API 触发 `build-release`：run
  [52302682952](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/52302682952)，
  `release_tag=v0.1.0-test1`、`publish=false`、`draft=true`、`prerelease=true`，
  锁定 `main` 的提交 `d37f780`。作业使用 GitHub 托管 `ubuntu-24.04-arm`。
- 步骤 1–6 成功：validate；安装构建工具；下载锁定 kernel/pmaports；下载并校验 Nura
  v2026.11.29 install zip，实际从 rootfs 提取 **483 文件 / 273MB** 固件（日志
  `NURA_FIRMWARE_FETCH_DONE`）。
- 步骤 7 成功边界：全新 P1 rootfs **172.119 秒**，输出 3,116,725,760 B P1 tar；再完成
  100 pmaports 补丁、232 内核补丁和内核编译（620 个 `.ko.zst`、401 DTB）。随后
  `fetch-userland-sources.sh` 已成功获取 libssc、libqmi、iio-sensor-proxy、libcamera、
  pipewire。
- 失败点：`ModemManager-2c0ecd73…tar.gz` 的 SHA-512 不符：实际
  `6f85675f…d67dae621`，锁期望 `46cda335…42bee8`。同一 URL 从本机用 curl 重下得到
  完全相同的错误哈希，内容是 **ZIP（`PK` 头，2,984,119 B）却被命名为 `.tar.gz`**，顶层
  `ModemManager-main/`，ZIP comment 是目标 commit。与本机已验证旧 tar 比对：
  904 个文件路径一致，14 个差异是 ZIP 中相同内容的符号链接。即 GitLab 归档封装变化，
  不是上游源码内容变化或仓库篡改。随后失败退出；**本轮没有 artifact，没有 Release/tag**。
- 修复：ModemManager 移出 archive 列表，改成 `git fetch --depth 1 <commit>` + HEAD
  校验（与 libqmi 相同），再应用 7 个 Nura 补丁；`config/userland-sources.lock.json`
  同步。本地 checkout 得到目标 commit，7 个补丁均干净应用；完整 userland fetch
  重跑待第二次 Actions run 验证（本地 WSL 在 pipewire 下载时遇到本机 GitHub 连接失败，
  不能当 CI 网络结论）。
- **第二次 run** [52311851608](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/52311851608)：
  `release_tag=v0.1.0-test2`，锁定修复提交 `a266343`（含 ModemManager git 源与新
  canonical repo URL），仍使用 GitHub 托管 `ubuntu-24.04-arm`。步骤 1–6 成功；步骤 7
  的 P1 rootfs 用时 **130.491 秒**，P1 tar 3,116,725,760 B SHA-256 `d9870e9c…`；内核
  再次成功（620 `.ko.zst`、401 DTB）并进入 `fetch-userland-sources.sh`。
- 第二次失败点：`iio-sensor-proxy-3.9.tar.gz` 下载后 SHA-512 实际
  `397f8a6c…f69695`，锁期望 `a89c842f…edfda6`；内容以 `BZh9` 开头（bzip2）却被命名
  `.tar.gz`。**同一 URL 在第一次 run（13:50Z 左右）还是旧 tar.gz 并哈希通过**，这次
  已是 67,842 B 的新封装，说明 GitLab 正在切换归档封装，不能靠逐次改哈希追。这个 run
  尚未实际走到 ModemManager 的 git fetch 修复，因此那次修复的 CI 验证仍待进行。
  **本轮没有 artifact，没有 Release/tag。**
- 采取的稳定化：除 ModemManager 外，再把 iio-sensor-proxy（tag `3.9` 的 peeled commit
  `0085ddf8…`）、libcamera（`v0.8.0` → `df8e348d…`）、81voltd（`v1.2.0` →
  `7c0cd944…`）都改成按精确 commit 的 git fetch + HEAD 校验；`git_sources` 共 6 项、
  `archive_sources` 剩 6 项（pipewire、hexagonrpc、libfprint、qsee-supplicant、
  usb-signaller、NetworkManager），补丁计数 46 与各项求和一致。
- **第三次 run** [52549122770](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/52549122770)：
  `release_tag=v0.1.0-test3`，提交 `4556823`，GitHub 托管 `ubuntu-24.04-arm`。P1 rootfs
  **126.247 秒**；内核编译和 Nura 固件提取成功。六个 git 源都打印 `git commit OK` 且与
  lock 的 commit 一致：libssc、libqmi、iio-sensor-proxy、libcamera、ModemManager、81voltd；
  pipewire、hexagonrpc、libfprint、qsee-supplicant、usb-signaller、NetworkManager 的
  archive SHA-512 也通过；日志出现 **`FETCH_USERLAND_SOURCES_DONE`**。说明把 GitLab
  归档改成 commit 拉取已实际在 CI 验证成功。
- 第三次失败点：下一步 `fetch-runtime-tools.sh` 下载 `pil-squasher.tar.gz` 后哈希不符：
  实际 2,819 B、SHA-512 `8b41e5e9…4ce7c0`、gzip 合法，锁期望旧 codeload 归档
  `bfa517d2…86cb53`。与本地 2,817 B 旧缓存解压对比：6 个源码文件逐个 SHA-256 完全一致，
  仅顶层目录名 master → 锁定 commit hash 及 gzip 元数据变化。已改为从
  `https://github.com/linux-msm/pil-squasher.git` 按 `3c9f8b87…` 做 `git fetch --depth 1`
  + `rev-parse HEAD` 校验，`config/runtime-tools.lock.json` 同步；**本轮没有 artifact、
  Release/tag**。
- **第四次 run** [52555651974](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/52555651974)：
  `release_tag=v0.1.0-test4`，提交 `d294f93`（含 pil-squasher git 源）。P1 rootfs
  **217.8882 秒**，内核构建成功；六个 git userland 源继续 `git commit OK`，archive 源
  SHA-512 全部通过。随后 `pil-squasher git commit OK 3c9f8b87…`、
  `unudhcpd git commit OK 456d6cf0…`、`FETCH_RUNTIME_TOOLS_DONE` 和
  `RUNTIME_TOOLS_BUILD_DONE` 都出现，进入 `04-runtime-packages`，初始 Phosh runtime
  包安装成功（0 upgraded, 0 newly installed，resolute 均已装好）。
- 第四次失败点：脚本启用 Stevia/UIM 的临时 Ubuntu 26.10 `stonking` 源时，把镜像写死在
  `http://mirrors.ustc.edu.cn/ubuntu-ports`；GitHub runner 连接失败（`Unable to connect
  to mirrors.ustc.edu.cn:http`），apt 未取得 stonking 索引，继而
  `E: The value 'stonking' is invalid for APT::Default-Release` 退出 100。已把
  `build/install-phosh-runtime-packages.sh` 改为用 `UBUNTU_MIRROR`（默认
  `http://ports.ubuntu.com/ubuntu-ports/`，去尾斜杠）。已查询官方 ports 的
  `dists/stonking/universe/binary-arm64/Packages.gz`：`phosh-osk-stevia 0.58.0-1`、
  `phosh-osk-stevia-uim 0.58.0-1`、`uim`/`uim-pinyin 1:1.9.6-1build7` 均存在，
  `stonking-updates` InRelease 也 200。**本轮没有 artifact，没有 Release/tag**。
- **第五次 run** [52767157655](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/52767157655)：
  `release_tag=v0.1.0-test5`，提交 `a1eb142`（stonking 源改用 `UBUNTU_MIRROR`）。P1
  rootfs **159.978 秒**，P1 tar SHA-256 `72a876d7…`；内核再次构建成功，随后第一次
  `git_fetch_commit libssc` 在 14:43:08Z 失败：Codeberg 返回
  `fatal: unable to access 'https://codeberg.org/DylanVanAssche/libssc.git/': The requested URL returned error: 504`，
  脚本以 128 退出。属临时上游网关错误，**尚未跑到 stonking 修复**。本轮没有 artifact、
  Release/tag。
- 稳定性修复：`fetch-userland-sources.sh` 的 `git_fetch_commit` 和
  `fetch-runtime-tools.sh` 的统一 git fetch helper 现在每源最多 **4 次**尝试，每次
  `timeout 180`，失败后按 10/20/30 秒退避，全部失败才退出；最终仍以 `git rev-parse HEAD`
  精确校验锁定 commit。归档下载原本已有 curl 重试。
- **第六次 run** [52773003671](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/52773003671)：
  `release_tag=v0.1.0-test6`，提交 `eec43d4`。P1 rootfs **214.3712 秒**，内核编译成功；
  随后 libssc 的 4 次尝试分别在 15:16:59Z、15:17:39Z、15:18:30Z、15:19:30Z 失败
  （前三次/末次均 HTTP 504；每次记 `git fetch attempt n/4 failed for libssc-0.4.4`），
  最后 `ERROR: git fetch failed after 4 attempts: libssc-0.4.4 0cf77b93…` 退出。
  重试逻辑确实执行了，但 Codeberg 在该 runner/时段不可用；仍未走到 stonking/UIM。
  **本轮没有 artifact、Release/tag**。
- libssc 稳定化：`git_fetch_commit` 接受备用 URL；libssc 先试官方
  `https://codeberg.org/DylanVanAssche/libssc.git`（仍 4 次退避），然后
  `https://github.com/yzddmr6/libssc.git` 的同 commit（GitHub API 核实 commit
  `0cf77b93…` 和 tree `2c94245c…`），最后回退到 Codeberg archive
  `.../archive/0cf77b93….tar.gz`，固定 SHA-512
  `9240970f…a5c170`。该 archive 的 70 个文件/符号链接逐个对比本地固定 commit 的 git
  树完全一致。`config/userland-sources.lock.json` 记录回退。
- **第七次 run** [53232598851](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/53232598851)：
  `release_tag=v0.1.0-test7`，提交 `d64fa80`。P1 rootfs **132.6703 秒**，内核成功；
  **Codeberg 官方 libssc git 恢复直接成功**（1.35 秒，`git commit OK libssc-0.4.4
  0cf77b93…`），三级 archive/mirror 回退这次没有被触发。随后 runtime tools fetch/build、
  stonking 官方 ports（`http://ports.ubuntu.com/ubuntu-ports`）、
  `INSTALL_PHOSH_RUNTIME_PACKAGES_DONE` 都成功；userland 成功编译安装 libssc、iio、libqmi、
  modemmanager、libcamera、camera-spa、hexagonrpc、libfprint。然后在 `build_libfprint`
  的 `strings … > "$b/strings.txt"` 处报 `line 142: b: unbound variable`（`set -u`）
  退出；libfprint 的 meson 编译和安装本身已完成。本轮没有 artifact、Release/tag。
- 该 bug 修复：`build_libfprint` 顶部声明 `local b="$BUILD_ROOT/libfprint"`，与其它
  userland 函数使用的局部构建目录一致。全文件检查其它 `$b` 引用均在各自局部作用域内。
  第八次 run 已确认该修复有效，余下 4 个 userland 组件（81voltd、qsee、usb-signaller、
  NetworkManager）也已通过。
- **第八次 run** [53237009897](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/53237009897)：
  `release_tag=v0.1.0-test8`，提交 `45d405f`。P1 rootfs **125.155 秒**，内核成功；
  runtime tools 与 stonking/Stevia 安装通过；`libssc` 直接从 Codeberg 成功。随后全部
  12 个 userland 组件成功（libssc、iio、libqmi、modemmanager、libcamera、camera-spa、
  hexagonrpc、libfprint、81voltd、qsee、usb-signaller、NetworkManager，
  `USERLAND_BUILD_DONE`）；initramfs 重新生成并安装内核
  （`INSTALL_KERNEL_INTO_ROOTFS_DONE`、`P2_ROOTFS_BUILD_DONE`，initrd
  SHA-256 `967c58f7…`、vmlinuz `888d93f3…`）。
- 第八次失败点：`build/build-boot-img.sh` 调用 `/usr/bin/mkbootimg` 时 Python 报
  `ModuleNotFoundError: No module named 'gki'`。检查 Ubuntu noble 索引：mkbootimg
  `1:34.0.4-1build3` 只 Depends python3:any，脚本却无条件
  `from gki.generate_gki_certificate import ...`；noble 索引没有 python3-gki 包，
  是 Ubuntu 打包缺口。workflow 现改为下载
  `https://deb.debian.org/debian/pool/main/a/android-platform-tools/mkbootimg_34.0.5-12_all.deb`，
  校验 SHA-256 `46ab8577…5572`，`dpkg-deb -x` 解包后把 `usr/bin` 写入 `GITHUB_PATH`
  前置（含可用的 mkbootimg 与 unpack_bootimg）。本地已解包并验证两脚本 `--help`
  可启动。**本轮没有 artifact，没有 Release/tag**。
- **第九次 run** [53239743395](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/53239743395)：
  `release_tag=v0.1.0-test9`，提交 `09a5822`。P1 rootfs **129.0505 秒**；全部 12 个
  userland 组件、overlay/initramfs、内核安装再次成功（`USERLAND_BUILD_DONE`、
  `P2_ROOTFS_BUILD_DONE`）。工具安装步骤的日志证明 Debian 包 SHA-256 校验 OK、
  `command -v mkbootimg` 当时是
  `/home/runner/work/_temp/mkbootimg-debian/usr/bin/mkbootimg`；但 p2 构建经
  `sudo --preserve-env=…` 运行，sudo 的 secure_path 重置 PATH，`build-boot-img.sh`
  仍执行 `/usr/bin/mkbootimg`，在 03:45:25Z 报同样的 `No module named 'gki'`。
  **本轮没有 artifact，没有 Release/tag**。
- 修复：`build-boot-img.sh` 接受 `MKBOOTIMG` / `UNPACK_BOOTIMG`（默认命令名不变）；
  workflow 的 build 步骤 env 将两者设为 `${{ runner.temp }}/mkbootimg-debian/usr/bin/…`
  并加入 `sudo --preserve-env=…` 列表，不再依赖 PATH 继承。安装步骤保留校验与
  `--help` 自检，但不再把 `GITHUB_PATH` 当作 sudo 内的可用保证。
- **第十次 run** [53244101313](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/53244101313)：
  `release_tag=v0.1.0-test10`，提交 `95ddea3`。**全部步骤成功**：P1 rootfs
  **137.4634 秒**；04:16:39Z 内核完成；04:17:36Z `INSTALL_PHOSH_RUNTIME_PACKAGES_DONE`；
  04:22:52Z `USERLAND_BUILD_DONE`（全部 12 组件）；04:23:03Z `BOOT_IMG_PAYLOADS_VERIFIED`
  与 `BUILD_BOOT_IMG_DONE`；04:24:15Z `ASSEMBLE_P2_ROOTFS_IMAGE_DONE`（raw/zstd/sparse）；
  04:24:23Z `P2_FROM_ZERO_BUILD_DONE`；04:24:51Z `PREPARE_RELEASE_ASSETS_DONE`；04:25:03Z
  **artifact `oneplus-phosh-release-10` 上传成功**（ID 18444709834，1,537,488,652 B，
  runner 上传 zip SHA-256 `8c51db8b…974bf`）。`publish` job 因 `publish=false` 跳过，
  **没有创建 Release 或 tag**。
- **第十次 artifact 独立校验（不是真机验收）**：将 artifact 下载到本机 `.work` 后核验：
  zip 完整长度与 SHA-256 再次等于 runner 日志值；zip 含 5 个文件
  `ubuntu-resolute-phosh.sparse.img.zst` 1,495,831,668 B、`boot.img` 41,652,224 B、
  `BUILD-INFO.txt`、`SHA256SUMS`、`RELEASE-NOTES.md`，没有 `dtbo.img` 或 Switch APK。
  内部 `SHA256SUMS` 三项全部匹配：
  - `boot.img` `0958f607bca31ca63231b0ce41c600f60fe8f2a94393e341f46e316e91bd011b`
  - `ubuntu-resolute-phosh.sparse.img.zst` `3f40ac6abf11107f37b2c2f4b1dbf909d38b915ce90897ef126a7c30822b075d`
  - `BUILD-INFO.txt` `594858612b5b380483d7661c34fce30f0e3022f8fc98f659de3033fe5f23210b`
  `zstd -t` 通过，解压后大小 **4,224,078,712 B**、前 4 字节 `3a ff 26 ed`（Android
  sparse 魔数）；`unpack_bootimg` 读出 `ANDROID!` boot header v2、kernel 15,313,410 B、
  ramdisk 26,181,162 B、DTB 148,942 B，cmdline 保持目标 a 槽/固定 ext4 UUID。
  `BUILD-INFO.txt` 的 `git_commit=95ddea3f65bc404b67c261fc92f59a8d367f8746`，初始
  `mobian/1234`。**这些验证不等于刷机；run10 的 artifact 当时未发布为 Release**；
  随后第十一次 run 发布的是另一次源码构建，见下。
- **第十一次 run / 首个公开 Release** [53251298739](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/53251298739)：
  `release_tag=v0.1.0-rc.1`，提交 `13c0dd7fdae93c858e46ccdce29d65fec720310c`，
  `publish=true`、`draft=false`、`prerelease=true`。build job 全部成功：P1 rootfs
  **107.3095 秒**；05:16:32Z 内核完成；05:17:25Z Stevia/runtime 包安装成功；05:22:09Z
  `P2_FROM_ZERO_BUILD_DONE`；05:22:53Z `PREPARE_RELEASE_ASSETS_DONE`；
  05:23:07Z **artifact `oneplus-phosh-release-11`**（ID 18448030636，1,537,344,286 B）
  上传成功。
- 独立 `publish` job（05:23:12Z–05:24:57Z）下载本轮 artifact，`sha256sum -c SHA256SUMS`
  对 `boot.img`、`ubuntu-resolute-phosh.sparse.img.zst`、`BUILD-INFO.txt` 全部 OK；
  验证 tag 不存在后执行 `gh release create ... --target 13c0dd7 --prerelease`（无 `--draft`）。
  **Release 创建成功**：ID 507272820、tag `v0.1.0-rc.1`、公开
  <https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/releases/tag/v0.1.0-rc.1>、
  draft=false、prerelease=true、author github-actions[bot]、发布时间
  2027-01-02T05:24:56Z、tag 指向 `13c0dd7`。4 个附件：`ubuntu-resolute-phosh.sparse.img.zst`
  1,495,744,648 B sha256 `00e00369c2cb411e4d7737687c1cefb12b0a6744000ad80826105487874532ec`；
  `boot.img` 41,594,880 B sha256 `a403bd6a5c49ba553aeb2eccc5a652828a18c730eca7b4c8a8551eeac6ef0df1`；
  `BUILD-INFO.txt` 1,378 B sha256 `647cc691d9723fa03d25300e47b392e5d543340eb036fade35f4c68bf32f7426`；
  `SHA256SUMS` 259 B sha256 `fcf830b1ec6a4a024e9d5c8f856302ebe711b21d026b9ddc4f78cdc240a766d7`。
- 公开发布后的独立核对：2027-01-02 从公开 URL 下载 `SHA256SUMS` 与 `BUILD-INFO.txt`
  的 SHA-256 均与 GitHub API asset digest 一致；`SHA256SUMS` 三项与 API digest 一致。
  又从公开 URL 下载 `boot.img`（41,594,880 B），其 SHA-256 等于 API digest/
  `SHA256SUMS`，magic `ANDROID!`。`BUILD-INFO.txt` 记录 `git_commit=13c0dd7…` 与初始
  `mobian/1234`。压缩 rootfs 的 1.50 GB 公开附件没有在本轮再次整文件下载，但 API
  digest 与公开 `SHA256SUMS` 相符合；**均非真机验收**。

## 本地预检（2026-12-28）

- `python3 tests/check_repo.py` 通过；全部 `build/*.sh` 的 `bash -n` 通过；workflow 通过
  `actionlint 1.7.12`（workflow 表达式/结构检查，并可用内置 shell 语法检查）。YAML 可解析。
- `build/fetch-nura-firmware.sh` 用**本机已有的官方有效** install zip 副本（其 SHA-256
  与固定值相同）实跑：校验 zip 和内部 rootfs 哈希 → `simg2img` → 识别 4K-sector GPT 的
  较大 ext4 分区 → `debugfs rdump` `/usr/lib/firmware`；得到 **483 文件 / 273 MB**，五个
  关键文件存在。下载 URL 的网络下载本身未在这次本地运行中重走（`NURA_ZIP` 复用了有效包）。
- `build/prepare-release-assets.sh` 用小样本测过压缩、魔数、checksum 与正文生成；再用旧
  本地 v6 的 4,354,352,000 B sparse 做只写 `/var/tmp` 的实测：压缩包
  **1,554,038,757 B**，`zstd -t` 与 SHA-256 校验通过（脚本的 2 GiB 上限检查也通过）。
  这个测试不在仓库内、从未上传，不是 Release 产物。
- 本地对 ModemManager 做了 `git fetch --depth 1` 的实测（checkout 得到
  `2c0ecd73…`，7 个补丁干净应用）；iio、81voltd 已实际 fetch/checkout 成功，libcamera 的
  peeled tag commit 用 `git ls-remote` 确认存在（本机慢链路超时）。完整 fetch-userland
  本地重跑受本机 GitHub 连接失败中断，不代表 CI 网络结果；第三次远程日志已验证六个 git
  源全部 `git commit OK`。
- 本地下载并比对了 libssc 回退 archive（155,242 B，SHA-512 已固定，70 个条目与固定
  commit 的本地 git 树完全一致）；通过 GitHub API 确认三个候选镜像都含同一 commit/tree。
  2027-01-02 本机 `git ls-remote`/git fetch 到 GitHub 曾连接重置（CI 里 GitHub 网络一直
  正常）。第七次远程 run 中官方 Codeberg 恢复并直接成功，未实际触发镜像/archive 回退。
- 本地下载官方 Debian mkbootimg .deb（25,220 B，SHA-256 与固定值一致），解包到
  `/var/tmp/mkbootimg-debian` 后 mkbootimg/unpack_bootimg `--help` 均正常，无 gki
  报错。已用 ShellCheck 0.10.0 `-S warning` 扫描 `build/*.sh`，仅剩两个 unused warning，
  无 SC2154 未定义变量；第十次远程 run 已证明显式 `MKBOOTIMG` 路径生效。
- 上面是本地静态/单脚本检查加十一次远程运行/发布记录；已有成功的公开 prerelease
  与 artifact，仍不能替代真机验收。

## 仍未完成 / 后续工作

- Actions 构建 → artifact → 公开 prerelease 的发布链路已跑通（`v0.1.0-rc.1`）；
  **该新镜像的真实硬件启动/刷写验收未做**，此前列出的其它局限仍适用。
- 分区创建/备份/回滚教程仍是占位：[PARTITIONING.md](PARTITIONING.md)，没有可照抄的
  原厂 ColorOS 分区步骤；此流程只适用于已有 `debian` 分区的设备。
- 发布尚无自动生成/适配新 boot 的 Switch to Phosh APK。现有 2.2 预检 hash 绑定旧
  maintainer boot，与新 Actions boot 不匹配；不在 Release。
- `dtbo` 生成物（272B，未刷）不发布、不应随意刷；不同原厂 dtbo 兼容性未验证。
- 公开 `ENABLE_OTA_FETCH=1` 首启取数路径没有在全新 Actions 镜像上端到端验证；旧本地
  from-zero 用了不入库的传感器/语音备份和 Flatpak seed。
- rootfs 仍含约 1635 个构建/运行包，未拆 `.deb`、未 slim；Waydroid 仅曾是 live 安装，
  不在新镜像；完整硬件复测范围见 [FEATURE-MATRIX.md](FEATURE-MATRIX.md)。
