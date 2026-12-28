# GitHub Actions 构建与发布

**状态（2026-12-28）**：仓库已配置公开的 GitHub remote；`repo-check` 会在 push/PR 上
运行。全量 `build-release` 工作流（文件仍名 `build-full-candidate.yml`）**还没有在
GitHub 上实际执行过，尚无 Release 创建记录**。下面的构建规格来自本地 from-zero 验证和
源码，不是一次远程成功的声明。首次远程运行可能暴露 runner 的工具版本、时长、网络或磁盘
差异。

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

**磁盘/时长风险（不能忽略）**：

- 公开 standard GitHub-hosted ARM64 runner 的官方表格是 **4 vCPU / 16 GB RAM / 14 GB
  SSD**（<https://docs.github.com/en/actions/reference/runners/github-hosted-runners#supported-runners-and-hardware-resources>）。
  仅 8 GiB raw + 4 GiB 以上的 sparse 就会超出这个容量，更不用说内核源码、mmdebstrap
  rootfs、工具链和源码树。当前 workflow 打印 `df -h` 但不以猜测作硬门槛；**尚未在
  14 GB 标准 runner 上成功，需通过 repository variable `ARM64_RUNNER` 选用容量更大的
  ARM64 larger runner 或 self-hosted runner**（大 runner 的运行费用/可用性由仓库所有者
  负责）。不要将“已添加 workflow”误当成“已在免费 hosted runner 跑通”。
- `timeout-minutes: 600` 是工作流上限；GitHub-hosted job 还受平台最大执行时间限制，
  实际远程耗时尚未测得。
- Actions artifact 7 天过期不等同于 Release；`publish=false` 的候选要重新跑并勾选
  `publish=true` 才会发布。

## 运行前检查清单（首次远程）

1. 在仓库 Settings → Variables 配置容量足够的 ARM64 runner 标签 `ARM64_RUNNER`；确认
   Actions 启用、权限允许上传 artifact。Public repo 下无需添加密码/账号 secret。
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

## 本地预检（2026-12-28，不是 Actions 远程运行）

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
- **没有执行** GitHub Actions 的 build-release，也没有创建 Release；上面不能替代首次
  远程构建与真机验收。

## 仍未完成 / 后续工作

- 尚未远程跑通 build-release；没有 Release；标准 14GB runner 不足，需 larger runner。
- 分区创建/备份/回滚教程仍是占位：[PARTITIONING.md](PARTITIONING.md)，没有可照抄的
  原厂 ColorOS 分区步骤；此流程只适用于已有 `debian` 分区的设备。
- 发布尚无自动生成/适配新 boot 的 Switch to Phosh APK。现有 2.2 预检 hash 绑定旧
  maintainer boot，与新 Actions boot 不匹配；不在 Release。
- `dtbo` 生成物（272B，未刷）不发布、不应随意刷；不同原厂 dtbo 兼容性未验证。
- 公开 `ENABLE_OTA_FETCH=1` 首启取数路径没有在全新 Actions 镜像上端到端验证；旧本地
  from-zero 用了不入库的传感器/语音备份和 Flatpak seed。
- rootfs 仍含约 1635 个构建/运行包，未拆 `.deb`、未 slim；Waydroid 仅曾是 live 安装，
  不在新镜像；完整硬件复测范围见 [FEATURE-MATRIX.md](FEATURE-MATRIX.md)。
