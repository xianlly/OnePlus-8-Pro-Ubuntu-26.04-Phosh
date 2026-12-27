# 工作日志

只记录已经执行/验证的事，不写预期为事实。

## 2026-12-25 — P0 启动

### 输入盘点

- 列出 `D:\Oneplus-debian-phosh` 根目录 5 个归档并计算 SHA-256：
  - 内核源码 `linux-sm8250-7.2.0_git20261010.tar.gz`（265,984,302 B）：
    `993203d3…4234a4`
  - 三份 pmaports 快照（~19.6 MB each）
  - Nura install zip（606,819,497 B）：`f774b256…34e194` → **损坏**
- 对 `oneplus-instantnoodlep-install.zip` 用 `unzip -t` 验证：
  - D 盘副本：rootfs 项 `invalid compressed data to inflate`；外层哈希不符合 Nura
    `SHA256SUMS`；**已弃用**。
  - Nura 仓库同名副本：外层 hash `430ba359…ad1ce20`，`unzip -t` 全 OK；仅供行为对照。
- 把 Nura 可参考的 452 个文本/补丁/配置源复制到 `reference/nura/`，生成
  `reference/nura-in-scope.sha256`（SHA-256 `3f79b891…c2d0270`）。

### Nura 是否最新

- 本地 Nura 无 `.git`；通过 GitHub API 取 `main` 最新 commit `246dbe0…`。
- 将上游 git tree（450 blob）与本地逐个 `git hash-object`：0 缺失、0 差异；
  本地多 7 个发布附件（不属于上游 Git 树）。
- 因此本地 Nura 源和上游最新主分支一致。

### pmaports 候选核对

- 三份本地 pmaports 归档分别在隔离副本中 `git am` 100 个 Nura 补丁：
  - `435205da…`（2026-10-25）：**100 成功，0 失败**；post-patch HEAD `5dd73921…`
  - `78bc829…`（2026-10-14）：0001 失败
  - `2116628…`（2026-10-10）：0001 失败
- 成功树最终关键版本：kernel `7.2.0_git20261010` r113、device r8、
  ModemManager `9999_1.25.95_git20261117`、libcamera `9999_0.8.0` 等。
- 生成 post-apply 文件哈希 `config/pmaports-after-apply.sha256`（332 项，
  manifest SHA-256 `7ca65687…11338d`）。
- 上游 pmaports 最新（2026-12-25）是 `c5b32a1…`，比成功项新。下载极慢
  （~10 KB/s；curl 两次 300s 超时，仅 ~2.6/19 MB），**未完成验证**。不替换。

### 网络 / 用户协助记录

- WSL 原先把 `github.com` 等解析到 127.0.0.1（Windows hosts 中大量 GitHub 域名
  指向 127.0.0.1）。向用户提问后，用户重新打开 Watt Toolkit 加速。
- Windows 上 `Steam++.Accelerator` 监听 443；WSL 网关为 `172.24.32.1`。在 WSL
  用 `curl --resolve host:443:172.24.32.1 -k` 可以读取 GitHub API（Watt 本机
  MITM 证书；未加入系统信任，仅作 read-only 核对，不写入构建依赖）。
- GitLab postmarketos 正常但下载慢；Debian/Ubuntu 包查询、Codeberg、freedesktop
  GitLab 可达。GitHub Actions 的标准 runner 网络不受本机 hosts 影响。

### 候选基线包版本（arm64 的 madison 快照）

- Debian trixie 13.8：Phosh 0.46、phoc 0.46、MM 1.24.0、libqmi 1.36、
  libcamera 0.4、iio 3.7、hexagonrpcd 0.3.2、libfprint 1.94.9、fprintd 1.94.5、
  nm 1.52.1、pipewire 1.4.2、wireplumber 0.5.8。
- Ubuntu resolute 26.04.1 LTS：Phosh 0.54、phoc 0.54、MM 1.25.95、libqmi 1.38、
  libcamera 0.7、iio 3.8、hexagonrpcd 0.4、libfprint 1.95.1、nm 1.54.3、
  pipewire 1.6.2、wireplumber 0.5.13。
- 两边都缺 `usb-signaller` 的现成包；两边都必须重建 Nura 的 fork 包。
- 观察快照保存为 `config/base-candidates.observed.json`，查询脚本为
  `scripts/probe_distro_versions.py`。**尚未选定基线**。

### 静态检查

- 运行 `python3 tests/check_repo.py --local-inputs`：452 个参考文件校验通过，
  100 个 pmaports 补丁文件符合锁定，两个大归档哈希符合；损坏 zip 匹配记录；
  **OK**。
- 后续：把检查放进 GitHub Actions；准备组件源可达性验证/P1 构建。

### 当前明确的未完成项

- 根据用户要求，“每一步构建过程文字反馈”继续在每轮汇报；
- 上游最新 pmaports 候选验证未完成（网络）；
- 还未写任何构建 rootfs/内核/软件包的实际脚本；
- 还未确定 Debian vs Ubuntu；
- 真机验收无记录。

## 2026-12-25/26 — P1 最小 rootfs 实验

### 用户协助

- 用户提供了 WSL sudo 权限（不写入仓库/脚本），并要求尽量用国内源。
- 测速：USTC、清华、阿里云、南大、华为云镜像的 Debian trixie 和 Ubuntu
  resolute Release 均可达；**默认选 USTC**。
- 下载/提取 Ubuntu 官方 `ubuntu-keyring_2026.08.18_all.deb`，把
  `ubuntu-archive-keyring.gpg` 放入 `keys/`（2,334 B，SHA-256
  `655e378e…a2f835`；deb SHA-256 `fec10bd8…be8f40`），并让 Ubuntu rootfs
  安装 `ubuntu-keyring`。

### 构建环境与尝试

- WSL Debian 13 x86_64、12 核、约 6.2 GiB 可用、71 GB 空闲、mmdebstrap 1.5.7、
  qemu-aarch64-static 10.0.13、arm64 binfmt 已启用。
- 失败尝试（记录在 `docs/P1-RESULTS.md`）：缺 newuidmap；unshare + root 时 gid
  映射不足；chrootless 非 fakeroot 时 postinst chown 失败。
- `fakeroot mmdebstrap --mode=chrootless` 成功生成 trixie minbase 139 MB
  （100.6 s），但不是最终模式。
- 用户提供 sudo 后，改为 root + `mmdebstrap --mode=root`（真实 chroot），
  加 USTC 镜像，写 `build/p1-rootfs.sh`。

### 已成功产物（`.work/p1/`，不入 Git）

| 候选/profile | 大小 | SHA-256 | 时间 |
|---|---:|---|---:|
| debian-trixie minbase | 145,661,440 | `fa5c2c14…476c83b` | 138.6 s |
| debian-trixie phosh | 1,895,923,200 | `dc8e35cf…d1f5178` | 1768.1 s |
| ubuntu-resolute minbase | 130,147,840 | `1fb29210…06ce01a` | 153.0 s |
| ubuntu-resolute phosh | 1,770,329,600 | `755a85cb…fb9a7bbd` | 1672.6 s |

- Debian Phosh tar：44,281 entries、**856 installed packages**，日志无
  warning/error/failed；关键版本：Phosh 0.46、phoc 0.46、greetd 0.10.3、
  NM 1.52.1、MM 1.24.0、libcamera 0.4.0、iio 3.7、pipewire 1.4.2、wireplumber
  0.5.8、calls 48.2、chatty 0.8.7、gnome-snapshot 48.0.1。
- Ubuntu Phosh tar：45,102 entries、**881 installed packages**，日志无
  warning/error/failed；Phosh 0.54、phoc 0.54、NetworkManager 1.54.3、
  ModemManager 1.25.95、libcamera 0.7.0、iio-sensor-proxy 3.8、PipeWire 1.6.2、
  WirePlumber 0.5.13、systemd 259.5、ubuntu-keyring 在 rootfs 内。
- 这证明两个候选的 upstream Phosh 包集安装路径可行，**不证明** Nura 的定制 fork
  可在此基线编译，也不证明能启动/硬件可用。
- 详细记录见 `docs/P1-RESULTS.md`。

### 意外删除事件后的完整性复核

- 用户误点把目录移回收站后取消。检查：目录存在，471 个已跟踪文件 0 缺失；
  `git fsck --full` 无损坏；`check_repo.py --local-inputs` 再次 OK；之前写的
  `build/`、`config/packages/`、`keys/` 和 `.work/p1/` 输出均在；Phosh 构建
  job 未被中断并继续跑完。
- 唯一被删的没有发现，未做恢复写入。

### 下一步

- 用两候选的 rootfs 对 Nura 关键组件做编译可行性（Build-Depends/补丁适用性），
  再决定基线；当前只有“Ubuntu 起始包版本更接近 Nura”的线索。
- 在 GitHub Actions arm64 上重放 P1 rootfs 构建；本地是 QEMU user 模拟。

## 2026-12-26 — P1 第一组编译探针（libssc + iio-sensor-proxy）

- 发现 Nura sensor 链还依赖 `libssc-dev`（不在 Nura pmaports 补丁里，也不在
  Debian/Ubuntu 候选的 madison 查询结果里）。从 Codeberg 拉 libssc v0.4.4
  （commit `0cf77b93…`）源码，和 iio-sensor-proxy 3.9 一起作为首个编译探针。
  iio tar SHA-512 与 Nura APKBUILD 一致，Nura 自动旋转补丁干净应用。
- 两个 Phosh tar 解到 WSL ext4（D 盘 drvfs 不能 mknod，第一次失败），用临时
  chroot + QEMU binfmt 构建。Debian 装 105 个依赖，Ubuntu 107 个；都走 USTC。
- **Debian trixie**：libssc 119/119 target 成功并安装（pkg-config 0.4.4）；
  iio-sensor-proxy 3.9 + Nura 补丁 39/39 target 成功，ssc-support=enabled，
  7 build targets。为构建安装 `python3-dev`；把 udev.pc 链接到 libudev.pc；
  显式 `-Dudevrulesdir=/usr/lib/udev/rules.d` 后规则安装到正确位置。
- **Ubuntu resolute**：同样 119/119 libssc、39/39 iio 成功；udev.pc 同样补别名；
  gcc 15.2 / glib 2.88 / libqmi 1.38 / meson 1.10 的环境无阻塞。
- 仅证明编译/链接/安装，**未运行服务、未启动、未真机验证**。因此不能据此选定
  基线。详细命令、版本和证据在 `docs/P1-COMPILE-PROBE.md`。
- 下一步：ModemManager 1.25.95_git20261117 + 7 个 Nura 补丁（对 libqmi 版本更敏感），
  然后 libcamera 0.8.0 / libfprint fork / hexagonrpcd / 81voltd 等。
- 当前 rootfs（工作拷贝，不在 Git/D 盘）在
  `/home/xiany/oneplus-debian-phosh-work/p1/{debian-trixie-root,ubuntu-resolute-root}`；
  本地脚本是 `.work/src/*`（非发布 packaging）。

## 2026-12-26 — P1 第二组编译探针（libqmi + ModemManager）与基线决定

- 下载 Nura 指定的 ModemManager commit `2c0ecd73…`，archive SHA-512 与 Nura
  APKBUILD 一致；从已应用 pmaports 树取出 7 个补丁，全部干净应用。
- 第一次 Debian configure 先因 `udevdir` pkg-config 变量缺失失败；加
  `-Dudevdir=/usr/lib/udev` 后，真正的门槛是
  `qmi-glib 1.36.0 需 >= 1.37.95`。
- Ubuntu stock libqmi 1.38.0 过了 configure，但编译到 `mm-modem-helpers-qmi.c`
  时缺 `QMI_WDS_PDP_TYPE_NON_IP`；需 `xsltproc`（已装）。
- 查 libqmi 上游 main：commit `1cad4859…`（2026-11-14，project version 1.39.1），
  枚举注释明确 `Since 1.40`。两边在 chroot 里编译安装同一份 libqmi main（145/145
  targets；关掉不需要的 udev/firmware_update/man/introspection），得到 qmi-glib 1.39.1。
- 用自建 libqmi 后，两候选 ModemManager 都 542/542 compile/link + install 成功。
  **两边 stock libqmi 都不够；两边都需要自建 libqmi 和 libssc。**
- P1 基线决定：主基线 **Ubuntu 26.04.1 LTS (resolute)**，Debian 13.8 为已验证备选；
  依据和复核条件在 `docs/BASE-DECISION.md` / `config/base.lock.json`。没有声称
  Debian 不可用；两边实测都可行。
- 还没有运行 ModemManager、测试 modem，也未测 libcamera 0.8 / libfprint /
  hexagonrpcd / 81voltd / 内核。下一步是这些组件和内核构建。

## 2026-12-26 上午 — P1 附加探针（Ubuntu 主基线）

- **libcamera 0.8.0**：源码 archive SHA-512 与 Nura APKBUILD 一致；19/19 补丁
  干净应用；enable `simple` pipeline + `softisp` IPA（最小组合），关闭 GStreamer/
  Qt/qcam/cam/python/test/docs；补装 `libyaml-dev libgnutls28-dev python3-jinja2
  python3-ply python3-yaml`。configure 39 targets，**178/178 compile/link**；
  libcamera 0.8.0 + ipa_softisp.so（gnutls 签名）+ v4l2-compat 安装成功；
  15 个 Nura tuning YAML 安装到 `/usr/share/libcamera/ipa/softisp`。
  这是最小构建，不是 Nura 完整默认选项；libyuv/EGL 未使用。
- **hexagonrpcd 0.5.0**：GitHub v0.5.0 tar SHA-512 与 Nura 一致；第一次补丁顺序
  错（serve-sns 放最后）出现一个 hunk 冲突；按 APKBUILD 原顺序重试 5/5 成功；
  7 targets、32/32 步骤；安装 hexagonrpcd、sscregistrygen、libhexagonrpc、units。
- **libfprint fork**：commit 430e24e5 tar SHA-512 与 Nura 一致；3/3 补丁；
  `-Ddrivers=goodixoplus -Dgtk-examples=false -Ddoc=false -Dudev_hwdb=disabled
  -Dudev_rules=disabled -Dinstalled-tests=false`；补装 libgusb-dev/libssl-dev/
  libpixman-1-dev；**110/110** 目标成功，装出 libfprint-2.so、GIR/typelib。
- **81voltd 1.2.0**：gitlab.nura.eco 可达，tar SHA-512 与 Nura 一致；3/3 补丁；
  依赖自建 mm-glib 1.25.95、qmi-glib 1.39.1、Ubuntu libqrtr-dev 1.1；
  qmic 不在 Ubuntu PATH，自动走预生成 qmi_imsd.c/h 的 fallback；**8/8** 步骤，
  安装 81voltd 与 systemd unit。
- 全部仅是编译/链接/安装；未运行服务/未真机测试。证据在
  `docs/P1-EXTRA-PROBES.md`。Ubuntu 主基线已编过 8 个 Nura 关键用户态组件。
- 仍待 NetworkManager、usb-signaller、qsee-supplicant、内核、boot/rootfs 最终
  组装、GitHub Actions 实际执行和真机验收。

### 同日稍后：qsee-supplicant 与 usb-signaller

- **qsee-supplicant**（commit 36e06680，tar SHA-512 与 Nura 一致）：2/2 补丁；
  Makefile `-Werror` 编译 `qsee-supplicant` 和 `qsee-app-loader` 成功，并按 Nura
  `install-bin install-systemd install-doc` 安装到探针 chroot 的 /usr。
- **usb-signaller**（0.4.3，tar SHA-512 与 Nura 一致）：1/1 补丁；
  Ubuntu 安装 cargo/rustc/cargo-auditable 1.93.1，在 chroot 的 cargo 配置使用
  USTC sparse 镜像；`cargo fetch --locked` 成功；`cargo auditable build --release
  --frozen` 用 15m55s 成功，安装 /usr/bin/usb-signaller 与相关 unit/脚本/DBus policy。
- 目前 Ubuntu 主基线已编译过 10 个 Nura 用户态关键组件；唯一未编译的用户态 fork
  是 **NetworkManager 1.58.0 + 3 补丁**。尚未运行服务/真机验收。

### 同日下午：NetworkManager 1.58.0（最后一个用户态 fork）

- 从 GitHub tag 1.58.0 拉源码，tar SHA-512 与 Nura APKBUILD 一致。按 Nura source
  顺序应用 2469.patch → 0002（modem sleep）→ 0003（Wi-Fi WoW sleep）全部 clean。
- 安装 libjansson/libndp/libnewt/libpsl/libcurl/libnss/libreadline/libnvme/ppp-dev/
  libbpf/bpftool/clang 等，按 Nura 选项配置（systemd、nss、ppp 2.5.2 plugin dir、
  vapi、polkit、udev、nft/iptables、libpsl、mbb provider info）。configure 成功，
  339 build targets。
- 首次编译 894/910 在 man page xsltproc 访问远程 DocBook XSL 时被 --nonet 拒绝；
  安装 `docbook-xsl docbook-xml` 后本地 catalog 解析，续编完最后 16 个目标，
  **910/910**；meson install 成功。NetworkManager 4.63 MB、nmcli/libnm 已安装。
- 未启动服务/未测真实网络与休眠行为。**Ubuntu 主基线所有 Nura 用户态 fork 已有
  一次成功的源码编译记录**；下一步是内核 7.2.0 + 232 补丁、boot 镜像和最终组装。

## 2026-12-26 — P1 内核构建：7.2.0_git20261010 + 232 补丁

- 验证 `linux-sm8250-7.2.0_git20261010.tar.gz` 和 Nura config 的 SHA-512 都与
  APKBUILD 一致。按 APKBUILD source 顺序把 232 个内核补丁应用到 WSL ext4 源码树：
  **232/232 clean**；patch 顺序清单 SHA-256 `73219cce…d8fb6`。
- 主机：WSL Debian 13 x86_64、clang 19.1.7、ld.lld、llvm-*、aarch64-linux-gnu-gcc、
  pahole 1.30 等；apt 用清华源。源码/config 在
  `/home/xiany/oneplus-debian-phosh-work/kernel/`（不入 Git）。
- Nura 用 Alpine clang 23.1.3；本机 clang 19 不同，所以跑了
  `make ARCH=arm64 LLVM=1 olddefconfig`。按解析后的 config 比较：13 个 OnePlus
  关键驱动符号（regulator、IMX471/586/689、GC5035、LC898128/217XC、AMS678UW01
  panel、QSEECOM、Q6VOICE、MHI_BUS_SATELLITE、GOODIX_FP_SPI）全部保留；只真正
  丢失编译器能力/Rust 可用性符号及 ARM64_LSUI（clang 19 不支持）。最终 config
  SHA-256 `e96d210c…ebe86`，kernelrelease 7.2.0。
- **交叉编译成功**：`make ARCH=arm64 LLVM=1 -j8 KBUILD_BUILD_VERSION=114-postmarketos-qcom-sm8250
  KBUILD_BUILD_USER=pmos KBUILD_BUILD_HOST=postmarketos`，00:09:08Z→00:38:02Z，
  **28m54s**。`BUILD_OK` 标记在日志；`Image` 45 MB、`vmlinuz.efi` 15 MB、
  `vmlinuz` 15 MB、目标 DTB 146 KB、**614 个 `.ko`**。
- 脚本尾声一次 exit 1 是 `find | head` 的 SIGPIPE，不是编译失败。boot.img/dtbo、
  modules_install、内核 deb、rootfs 组装和真机测试都还没做。证据：
  `docs/P1-KERNEL-BUILD.md`。

## 2026-12-26 — P1 内核模块安装与 boot 冒烟

- 运行 `make modules_install`（`.ko` ZSTD 压缩）+ `dtbs_install`，得到 staging：
  135 MB，614 个 `.ko.zst`，modules 目录共 628 文件，depmod 生成 modules.dep/
  alias/order 等；**401 个 DTB**。按 Nura 包做法删除 build/source 链接。
- 提取 Nura 有效安装 zip 的 boot.img/dtbo 参考（`.work/nura-valid-ref`），用
  abootimg/unpack_bootimg 解析：Android boot v2、page 4096、kernel 15208655 B
  (gzip)、ramdisk 14287234 B (zstd)、tags 0x100、kernel load 0x8000、ramdisk
  load 0x1000000、dtb size 148942、dtb addr 0x1f00000、header 1660。
- 用**我们的 vmlinuz + 我们的 DTB + 参考 ramdisk** 做 mkbootimg 冒烟，输出
  `.work/p1/boot-smoke-reframdisk.img` 29,704,192 B，sha256 fd2c5863…f89f81；
  unpack 后 header 字段全部正确、解出的 kernel/dtb 哈希等于输入。
  **我们的 DTB 与参考 boot 的 DTB SHA-256 完全一致**（e8c10994…4785a）。
- 仍是 pmOS ramdisk+cmdline，不能启动 Debian rootfs，**不刷机、不算可启动镜像**；
  还需要 Debian initramfs、dtbo、rootfs 合并与真机测试。证据：
  `docs/P1-KERNEL-PACKAGING.md`。

## 2026-12-26 — P1 Ubuntu initramfs 与首个带 Ubuntu ramdisk 的 boot.img

- 在 probe Ubuntu rootfs 安装 initramfs-tools 0.151ubuntu1，复制 stage 模块到
  `/usr/lib/modules/7.2.0`、vmlinuz 到 `/boot/vmlinuz-7.2.0`，运行
  `update-initramfs -c -k 7.2.0`。生成 `/boot/initrd.img-7.2.0`，大小
  17,446,047 B，SHA-256 `04dd6118…b1ecb`。
- initrd 多段 CPIO；lsinitramfs/unmkinitramfs 完整展开 603 条目（/init、busybox、
  run-init、switch_root、initramfs-tools scripts）。dracut 日志缺 3 个无关模块，
  不阻塞。config 显示 EXT4/UFS/QCOM_SCM 全部 built-in。
- 用我们的 vmlinuz + 我们的 DTB + 这个 Ubuntu initrd 生成
  `.work/p1/boot-ubuntu-probe-initrd.img`（32,862,208 B，sha256 a660c676…3533e）；
  cmdline 改成 `quiet clk_ignore_unused pd_ignore_unused cma=256M
  root=UUID=89d1f32b-514d-465e-94a5-39ca88cde79e rootfstype=ext4 rootwait rw`。
  解包校验 kernel/dtb/ramdisk 哈希分别等于输入，header v2 参数同参考。
- 锁定 `config/boot-layout.json`。**还需用该 UUID 创建最终 ext4 rootfs 镜像并
  完成最终 rootfs 配置**；probe rootfs 不是最终镜像，未刷机/未启动。
  详细：`docs/P1-INITRAMFS-BOOT.md`。

## 2026-12-26 — 构建流程入仓与 GitHub Actions

- 新增 `build/build-kernel.sh`：从 kernel tar + pmaports tar 开始，校验 SHA-512/
  SHA-256，应用 100 个 pmaports 补丁与 232 个内核补丁，olddefconfig、编译、
  modules_install/dtbs_install、staging 与 hash manifest。
- `PREPARE_ONLY=1` 在全新 `kernel-ci-test` 工作目录实际跑通：
  `PREPARE_OK kernel_patches=232 pmaports_patches=100`（不再花 30 分钟重编译）。
- 新增 `config/kernel-build.lock.json`：输入 URL、哈希、patch order hash、
  kbuild version、已验证本地结果等。
- 新增 `.github/workflows/build-rootfs.yml`（workflow_dispatch，选
  ubuntu-resolute/debian-trixie，用 build/p1-rootfs.sh 生成并上传 Phosh rootfs）
  与 `.github/workflows/build-kernel.yml`（workflow_dispatch 或 kernel-* tag，
  下载锁定 kernel/pmaports，用 build-kernel.sh 构建并上传 staging）。
- workflow YAML、JSON 文件解析通过；`bash -n` 通过；`tests/check_repo.py` 通过。
  仍**没有 GitHub 远程**，Actions 未实际运行；runner 的 mmdebstrap/clang 版本与
  本地不同，首次运行需看日志。说明在 `docs/CI.md`。

## 2026-12-26 — P2 候选镜像：rootfs ext4 + dtbo

- 在 Ubuntu probe rootfs 中创建 `mobian` 用户（UID 1000、常规硬件/桌面组），
  临时密码只在本地（未写仓库）；创建 `/etc/greetd/config.toml` 自动登录
  `phosh-session`；`default.target`→graphical、greetd 为 display-manager；
  hostname oneplus8pro、fstab（UUID 89d1…）、启用 ssh；清空 machine-id。
- 清理 /tmp 构建目录、apt cache/lists、cargo registry、usr/src 等（206+295+82+195
  MB），rootfs 清理后 2.87 GB；`/etc/machine-id` 清空；`/etc/resolv.conf` 设为
  systemd-resolved stub 链接。
- 用 `mke2fs -t ext4 -U 89d1… -L oneplus-phosh -d rootfs` 创建 8 GiB 镜像；
  `e2fsck -fn` clean，UUID=89d1…，62989 inodes，740994/2097152 blocks used；
  raw sha256 `1f63c40f…186b`；zstd 压缩 792 MB 到
  `.work/p1/ubuntu-resolute-phosh.img.zst`（sha cdf1f671…a65f）。
- 按 Nura device 包由 `sm8250-oneplus-instantnoodlep-empty.dts` 用 dtc 生成
  dtbo.img（272 B），**与 Nura 参考 dtbo 字节完全相同**（78af8503…）。
- 完整候选集合：`ubuntu-resolute-phosh.img(.zst)` + `boot-ubuntu-probe-initrd.img`
  (32,862,208 B, a660c676…) + `dtbo.img`。均未刷机、未启动。
- 候选仍基于 probe rootfs（含 build tools），未安装 Nura firmware/DSP/sensor/
  audio/modem/fingerprint 集成。详情 `docs/P2-CANDIDATE.md`，锁定
  `config/p2-candidate.lock.json`。下一关需用户明确同意后做首次真机启动测试；
  公开资料 super ~14 GiB，刷前要 fastboot getvar 验证。

## 2026-12-26 — Nura 固件/传感器/语音 runtime 与 device overlay

- 在 probe rootfs 安装 erofs-utils 1.9.1（dump.erofs）；由 linux-msm/pil-squasher
  master 源（tar SHA-256 57a9f7e0…86a4）构建 arm64 pil-squasher/pil-splitter；
  重编 hexagonrpc 得 /usr/bin/sscregistrygen；创建 fastrpc user；复制
  hexagonrpcd 三个 unit 到标准 /usr/lib/systemd/system。
- 安装 Nura dsp-firmware、oneplus-ota-fetch(+json)、setup-sensors、slpi-guard、
  oneplus-voicecal 与 SDX55 helpers、modprobe/udev 配置；安装 device 的
  writable-registry drop-in、hexagonrpcd tmpfiles、libssc udev rule、
  iio-sensor-proxy restart drop-in。
- enable：dsp-firmware(sysinit)、oneplus-ota-fetch、slpi-guard、hexagonrpcd-sdsp、
  iio-sensor-proxy（手工 wants 软链）、qsee-supplicant、条件性
  hexagonrpcd-adsp-rootpd/sensorspd。
- 重建候选 ext4（清理后 2,872,612 KiB）：e2fsck clean，63043 inodes，
  741185/2097152 blocks used；raw sha256 c1089351…69f5；压缩 830,498,789 B
  sha256 c2e18e99…a6ce2。debugfs 确认 helper/unit/软链均在镜像内。
- 仍无真机验证；audio/UCM、相机、完整 modem/81voltd 服务集成未做。
  更新了 docs/P2-CANDIDATE.md 与 config/p2-candidate.lock.json。

## 2026-12-26 — Audio UCM、WirePlumber 相机/扬声器规则、OIS

- 从已应用 pmaports 435205da 的 alsa-ucm-conf-oneplus-instantnoodlep 安装
  OnePlus 8 Pro.conf（/usr/share/alsa/ucm2/conf.d/sm8250/ 带空格）、
  OnePlus8Pro/{HiFi,DisplayPort}.conf；三文件 sha512 与 APKBUILD 锁定一致。
- 安装 Nura system/ 的 60-...cameras.conf、61-...speaker-s16.conf 到
  /etc/wireplumber/wireplumber.conf.d/；确认用户级 pipewire/service → wireplumber
  默认链与 pipewire-pulse 在 default.target。
- /usr/bin/ssccli 已存在，chroot smoke test `ssccli --help` 正常；enable
  ois-gyro.service。81voltd 已在 rootfs 但未 enable（待完整 modem 组）。
- 再次重建 ext4（63052 inodes，741193/2097152 blocks，clean）：
  raw sha256 4f2c24b3…0d5c；压缩 830,432,665 B sha256 ddaaf21b…7864；
  debugfs 确认 UCM（带空格名）、WirePlumber 规则、ois-gyro 软链在镜像中。
  仍无真机验证；完整 modem/81voltd 服务集成仍待。

## 2026-12-26 — SDX55 modem 服务组、81voltd、首启固件导入

- 修正 helper 命名 bug：sdx55-gnss/sdx55-sim/sdx55-modemstate 现在为无扩展名，
  py_compile 全部通过。安装 Nura modem unit：rfsd、gnss、sim、callaudio、
  gnss-sleep；ModemManager drop-in、79-sdx55-efssave udev、CallAudio DBus service、
  /var/lib/sdx55-rfs/efs 0700；保留完整 /usr/local/share/nura/modem/。
- 新增 oneplus-modem-bootstrap.service（modem_a 条件，multi-user，Before MM/sdx55），
  首次启动运行 Nura 原版 install.sh 从手机分区取 sdx55m 固件/EFS/DDR。
- enable：sdx55-rfsd/gnss/sim/callaudio、gnss-sleep、81voltd、oneplus-modem-bootstrap。
  Ubuntu 上 81voltd 的 OpenRC /etc/init.d/81voltd 干扰 systemctl enable；移除后成功。
- 重建 ext4（63091 inodes，741232/2097152 blocks，clean）：raw sha256 3f329113…d9a1；
  压缩 830,448,892 B sha256 8fb1fd30…210e。debugfs 确认全部 unit/软链/helper 在镜像中。
  仍未真机验证；完整 modem 服务运行/网络验证等后续。

## 2026-12-26 — USB developer_mode、unudhcpd 与 fingerprint 栈

- usb-signaller：写 /usr/lib/usb-signaller/usb-signaller.toml default_mode=
  developer_mode（对应 Nura README 首启 172.16.42.1 USB 网络），enable
  usb-signaller.service 于 usb-gadget.target（udc udev 规则硬件触发）。
- 依赖补齐：从上游 unudhcpd 0.5.0（commit 456d6cf0，源 tar sha256 fb54fd48…）meson
  编译 /usr/bin/unudhcpd + unudhcpd@.service；apt 安装 net-tools（ifconfig）；
  nmcli 已有。
- 指纹：apt 安装 fprintd 1.94.5、libpam-fprintd。apt 安装确实覆盖了 goodixoplus
  libfprint，已备份并恢复，sha256 722f14cf…97d7，含 goodixoplus 字符串。
  fprintd 为 D-Bus 激活无需 enable。安装 Nura fingerprint-ta-install、fprintd
  goodixoplus drop-in、qsee-app-loader@.service TA-present drop-in、
  /etc/pam.d/{fingerprint-auth,postlogin}。
- 重建 ext4（63199 inodes，741675/2097152 blocks，clean）：raw sha256
  92f52bba…de33；压缩 830,759,876 B sha256 e4a38cce…1f4。debugfs 确认 usb、unudhcpd、
  fprintd、PAM 等在镜像内。仍无真机验证。

## 2026-12-26 — 设备 overlay 与 finalize 脚本入仓

- 新增 `build/apply-nura-device-overlay.sh`：合并 rounds 7–10 的静态设备集成
  （firmware/sensor/voice helpers、device drop-in、UCM、WirePlumber、OIS、
  SDX55 units/bootstrap、fingerprint drop-in/PAM、USB developer_mode 配置与所有
  enable 软链），输入 rootfs + 已应用补丁的 pmaports 树；末尾检查编译 runtime 是否
  存在。在当前 probe rootfs 上重放通过（NURA_DEVICE_OVERLAY_DONE）。
- 新增 tracked `build/finalize-ubuntu-rootfs.sh`：mobian 用户/greetd 自动登录/
  fstab UUID/hostname/ssh 等收尾；密码通过环境变量临时传。
- 新增 `docs/P2-REPRODUCIBILITY.md` 说明已脚本化与仍未脚本化（apt 依赖、编译
  组件打包、干净 rootfs 全流程、CI full-image）的边界。
- 本轮未重建/重算候选 ext4，仍用第十轮镜像；未真机验证。

## 2026-12-26 — 用户态构建脚本 build-userland.sh

- 新增 `build/build-userland.sh`：从已下载并打补丁的源码树（SRC_DIR）按顺序
  meson/make/cargo 构建 11 个用户态组件；包含探针实际用过的 apt 依赖列表、
  libcamera tuning 安装、sscregistrygen 与 hexagonrpcd unit 路径修正等。
- 在 Ubuntu chroot 中 `SKIP_DEPS=1` 实测重建 libssc 0.4.4 成功：
  `USERLAND_BUILD_DONE components=libssc`；其余组件命令来自先前成功探针日志，
  未整套重编。该测试重写了 probe rootfs 的 libssc；候选 ext4 仍是第十轮镜像哈希。
- 更新 `docs/P2-REPRODUCIBILITY.md`：明确来源 fetch/patch 与 clean-rootfs
  全流程仍未脚本化；build-userland 的依赖/职责边界。

## 2026-12-26 — 用户态 fetch/patch 脚本与 source lock

- 新增 `build/fetch-userland-sources.sh`：9 个绑定 SHA-512 的 tar 源 + libssc/libqmi
  精确 commit；重新解包后从已应用 pmaports 树应用补丁并断言计数（共 44 个：
  iio 1、libcamera 19、ModemManager 7、hexagonrpc 5、libfprint 3、81voltd 3、
  qsee 2、usb 1、NetworkManager 3）。
- 在 WSL 上完整实测通过：`FETCH_USERLAND_SOURCES_DONE`，所有哈希/commit 校验
  成功，11 个源码树已按验证过的顺序重新生成。
- 新增 `config/userland-sources.lock.json`；修正 3 处 libqmi commit 笔误为
  `…b110a112a`（base.lock、transitive lock、P1-COMPILE-PROBE）。
- 更新 `docs/P2-REPRODUCIBILITY.md`：来源获取/补丁已脚本化；仍未脚本化的是
  .deb 打包、pil-squasher/unudhcpd 取源、clean-rootfs 全流程与 CI full-image。

## 2026-12-26 — runtime tools: pil-squasher / unudhcpd 脚本

- 新增 `build/fetch-runtime-tools.sh`、`build/build-runtime-tools.sh`、
  `config/runtime-tools.lock.json`：pil-squasher commit 3c9f8b87…（SHA-512
  bfa517d2…），unudhcpd 0.5.0 commit 456d6cf0…（tar SHA-512 f7ee846f…）。
- 首次 fetch 因 gitlab.postmarketos.org 重定向连接超时被中断；用本地 git-archive
  tar 恢复 unudhcpd 源码，并把 fetch 改为“校验本地 tar 优先，缺失时直连
  gitlab.nura.eco 并 timeout 180/校验 commit”。
- 修改后 fetch 成功（FETCH_RUNTIME_TOOLS_DONE）；chroot SKIP_DEPS=1 构建成功
  （RUNTIME_TOOLS_BUILD_DONE），pil-squasher/pil-splitter 与 unudhcpd/unit 安装。
- 候选 ext4 未重算；未真机验证。

## 2026-12-26 — 真机首次启动调试：到达 Phosh

- 用户连接 OnePlus 8 Pro IN2020（serial c392981e，Android 13.1，Magisk root，
  bootloader unlocked）并授权真机调试、明确不需要备份。
- 按用户纠正**不写 super**：rootfs 写入专用 `/dev/block/by-name/debian`
  （sda23，80 GiB）；rootfs sparse 用 `fastboot -S 256M flash debian` 成功
  （8GiB raw 直刷导致 Windows fastboot std::bad_alloc，先转 sparse）。boot_a/dtbo_a
  刷入，set_active a。super/boot_b/dtbo_b 未动；中间 set_active b 启动 Android 成功。
- 第一次 boot：到文字终端但 `greetd.service` 失败（`greeter exited without
  creating a session`, start-limit-hit）；USB NCM gadget 1d6b:0103 出现，Windows
  usbccgp Code 10，usbipd attach 失败。
- 切回 Android b，用 Magisk root `mount -t ext4 -o ro,noload debian ...`；SELinux
  Enforcing 下读被拒，临时 setenforce 0 后可列目录（cp -a 仍 Perm denied，改
  普通 cp+chmod 644），adb pull journal 到 `.work/debug-boot1-journal`。
- journal 证据：msm_dpu 缺 qcom/a650_sqe.fw；缺 postmarketos/{adsp,slpi,cdsp,venus}.mbn；
  dsp-firmware `cannot determine the Android firmware slot`；greetd 1-2s 后子进程退出。
- 对比发现我们 rootfs 的 `/usr/lib/firmware` 只有 3 文件/84 KB，Nura 参考 rootfs 有
  483 文件/272 MB。Nura 参考 rootfs 是 4Kn GPT（p1 EFI 480M, p2 ext4 1.2G）；
  `fdisk -b 4096` 解析，dd 出 p2，sudo debugfs rdump `/usr/lib/firmware`，copy 到
  rootfs（现 484 文件/273 MB）。
- 重打 boot cmdline 加 `androidboot.slot_suffix=_a`（新 boot sha 60d58973…7c81f）。
  重建 ext4（raw 572fb907…1f87；zst 1,098,058,375B 7b4c994d…4834；sparse
  3,096,920,840B 77fea55e…df46；63994 inodes/810813 blocks），重刷 boot_a + debian、set_active a。
- **第二次 boot：用户确认屏幕出现 Phosh 欢迎/登录/图形界面。** 首次真机到达 Phosh。
- 尚未验证硬件功能；Windows NCM 驱动仍失败，无 USB SSH；新 boot journal 尚未拉取。
  详见 docs/P2-FIRST-BOOT-DEBUG.md；锁文件已更新。

## 2026-12-26 后续 — Wi‑Fi SSH 与硬件验收（部分通过）

- Windows 扫描 192.168.7.0/24 无 22 开放；mDNS `oneplus8pro.local` 解析到 IPv4 后
  SSH `mobian@<IP>` 成功。手机每次重启 DHCP 会换地址（见 .240/.132/.52/.226/.218），
  不要写死；`systemctl is-system-running`=running、0 failed units。
- 用户告知 Google OTA 国内不可达，并指定本地备份
  `C:\Users\xiany\Desktop\oneplus8pro-debian\backup-phone-20261210\op8p-backup`
  （`phone-firmware.tar`、modem/persist 等）。实机 disable/stop oneplus-ota-fetch。
- 用备份 tar 的 `odm/vendor/firmware/gfp9608.*` → fingerprint-ta-install →
  /lib/firmware/gfp9608.mbn（7,033,563 B，sha 5467fdbe…838b；CN 本机备份，与 Nura
  国际 OTA hash 不同）；qsee-app-loader@gfp9608 active 并 enable，重启后仍 active；
  fprintd-list 找得到 Goodix Oplus QSEE TA，但无已登记手指。
- 从备份 tar 解出 Android persist sensor registry（737 文件 2.9MB，含
  stk2232_0_platform.ps.fac_cal）→ `$F/sensors/persist` + tmpfiles；发现缺
  `10-fastrpc.rules`，安装后 /dev/fastrpc-* owner fastrpc；hexagonrpcd-sdsp 启动。
- 切 Android b（adb 只在启动稳定后在线）以 root tar 并 pull `/vendor/etc/sensors`,
  `/odm/etc/sensor`, `/vendor/etc/acdbdata`, `/odm/etc/acdbdata`；切回 a 后把
  `sensors/`→`vendor/`、`sensor/`→`odm/` 布局运行 setup-sensors，生成 config
  (100 JSON)、sns_reg.conf、socinfo、registry (801 files)。setup-sensors 最后因
  实际 persist 缺 proximity calibration 退出 1；从备份 tar 取出 cal 406B 补入
  `$F/sensors/persist/registry/`，执行 tmpfiles 重建 /var/lib/hexagonrpcd/sensors-registry，
  重启 hex/iio。oneplus-voicecal 用 odm acdbdata 写出 13 文件到
  /lib/firmware/oneplus-instantnoodlep/voice/。重启后 hexagonrpcd-sdsp、iio-sensor-proxy active。
- ssccli 实测 accelerometer（~0.94/0.39/9.81 m/s²）、light 57.8 lux、proximity FAR、
  gyroscope、magnetometer、compass 均有值。monitor-sensor 在 SSH 无 seat D-Bus
  被 polkit 拒，不是驱动问题。
- SDX55：bootstrap 从 modem_a 复制固件到 /lib/firmware/postmarketos/qcom/sdx55m，但
  initramfs 早加载 mhi-pci-generic 时请求 qcom/sdx55m（且真实 rootfs 未可见）→ -2。
  加 `/lib/firmware/qcom/sdx55m -> /lib/firmware/postmarketos/qcom/sdx55m`；加
  `oneplus-mhi-retry.service`（After oneplus-modem-bootstrap，unbind/bind mhi-pci-generic）。
  重启后自动 Sahara 成功 → Mission Mode → sdx55-sim load mhi_net:0 →
  /run/sdx55-net-ready → ModemManager active；mmcli state connected、signal 42–46、
  operator 46011 (China Telecom)/home。**bearer0 目前 APN IMS、ipv6-only，
  qmapmux0.0 DOWN/unmanaged，普通移动数据/通话/SMS 未验证。**
- 蓝牙：hci0 原为 DOWN RAW、BD 仅 00:00:00:00:5A:AD、ACL MTU 0:0、BlueZ 无 controller。
  安装 vendor/bootmac-0.7.1（上游 v0.7.1，归档 SHA-256 679779ef…f27；SOURCE.md）
  的 bootmac、bootmac@.service、90-bootmac-bluetooth.rules 后：hci0 UP RUNNING、
  BD 02:00:F9:D2:68:95、ACL MTU 1024:7、btmgmt 1 controller、bluetoothctl default；
  重启后 bootmac@bluetooth active、hci0 自动 UP。配对/扫描未验证。
- **仓库改动（本轮）**：apply-nura-device-overlay.sh 增 10-fastrpc.rules、bootmac
  (vendor/bootmac-0.7.1)、sdx55m symlink、oneplus-mhi-retry (build/device-files)
  及 qsee-app-loader@gfp9608 enable；新增 docs/P2-HARDWARE-VALIDATION.md；README/
  P2-CANDIDATE/lock/WORKLOG 更新为部分硬件验收通过。
- **注意**：上述实机 runtime 修复/专有数据（TA, vendor sensor config, ACDB, registry）
  尚未镜像回 `.work/p1` 的 raw/zst/sparse；lock 顶部 hash 仍是首启 Phosh 的镜像。
  下次需在 chroot 应用新 overlay 并重新打包/算 hash；设备专属数据需从本机备份导入。

## 2026-12-26 — 安装 Phosh 常用应用（实机 rootfs）

- 用户要求“装上 Phosh 常用应用，同步仓库，然后继续验收”。Wi-Fi mDNS 偶尔不回答；
  用旧 IP 192.168.7.218 SSH 成功（22 开放）。apt 源是
  mirrors.ustc.edu.cn/ubuntu-ports resolute，apt-get update 18.2MB 成功。
- 安装：`phosh-full phosh-phone` + gnome-terminal gnome-console nautilus gnome-text-editor
  gnome-calculator gnome-weather gnome-maps gnome-software loupe papers showtime gnome-music
  gnome-system-monitor gnome-disk-utility gnome-logs gnome-characters file-roller wl-clipboard。
  结果 rc=0，465 新包，0 升级/0 删除，321MB 下载，970MB 磁盘；desktop 项 20→103；
  phosh/phoc 仍 0.54.0-1，元包 52。记录见 docs/P2-PHOSH-APPS.md，
  config/phosh-apps.lock.json（包版本+注意事项）。
- 副作用修复：apt 装 gdm3/gnome-shell/ubuntu-session 并将 display-manager 指到 gdm3；
  `systemctl disable gdm3`，`systemctl enable greetd`（Alias=display-manager.service），
  再 `ln -sfn /usr/lib/systemd/system/greetd.service /etc/systemd/system/display-manager.service`，
  mask gdm3；验证 readlink 回 greetd、greetd enabled，当前 greetd active。
- apt trigger 运行 update-initramfs -u -k 7.2.0：`/boot/initrd.img-7.2.0` 被 gzip 重写
  24,421,053B（日志 No zstd, using gzip）。当前 boot.img 内嵌旧 initrd 未变；新 initrd
  未启动验证，后续重打 boot 时注意。
- 如旧 warning 所示，旧 raw/sparse image hashes 仍不含本次 465 包、app suite、后加
  runtime fixes；需要重打包。

## 2026-12-26 — apps 首次重启后的 display-manager/phrog 修复

- 第一次 reboot 后用 mDNS 得 DHCP 192.168.7.210，SSH 正常；greetd active、gdm3
  inactive/masked、0 failed，desktop 103。但 `pgrep` 发现
  `phoc ... /usr/share/phrog/phoc.ini -E gnome-session --session=phrog`，是 **phrog
  登录 greeter**，不是 Phosh session。原因：install phosh-core 推荐包 phrog 写入
  `/usr/lib/systemd/system/greetd.service.d/phrog.conf`，最后执行
  `greetd --config /etc/greetd/phrog.toml`（_greetd user）。
- 写入 `/etc/systemd/system/greetd.service.d/90-oneplus-autologin.conf` 后
  daemon-reload，但 `systemctl cat` 顺序是 `/etc/90...` 后 `/usr/phrog.conf`，最后仍是
  phrog ExecStart 生效。restart greetd 后出现 `greeter exited without creating a
  session` / restart loop，SSH 一度 reset；随后手机自己重启（新 IP 192.168.7.128），
  启动仍是 phrog。此路教训：drop-in 是按文件名排序，不是按 /etc 优先。
- 最终修复：删 90 文件，写**同名** `/etc/systemd/system/greetd.service.d/phrog.conf`：
  `[Service]\nExecStart=\nExecStart=/usr/sbin/greetd --config /etc/greetd/config.toml`。
  daemon-reload 后 `systemctl show ExecStart` 确认 config.toml；reboot 后 mDNS 新 IP
  192.168.7.142。
- 重启后验证：greetd active，gdm3 inactive/masked，ExecStart config.toml；session
  为 mobian；`phoc ... /usr/share/phosh/phoc.ini -E gnome-session --session=phosh`、
  `/usr/libexec/phosh`、phosh-tour --run-once running；0 failed；desktop 103。
- 已把同名 override 文件入仓库 `build/device-files/greetd-phrog.conf`，overlay 安装到
  `/etc/systemd/system/greetd.service.d/phrog.conf`。app 逐个启动/拍照/音频/指纹登记/
  移动数据待继续验收。

## 2026-12-26 — 移动数据 ctnet 验证（IPv6 via NetworkManager）

- 重启后 ModemManager 约 1 分钟从 enabling→registered→connected。输出
  `mmcli -m0 --create-bearer="apn=ctnet,ip-type=ipv4v6"` + `--bearer=1 --connect`
  成功；Bearer/1 有 IPv4 10.24.33.241/30 gw .242 DNS 202.96.128.86/134.133 和 IPv6。
  qmapmux0.1 初始 DOWN 无地址；sudo ip link up + ip addr replace 地址后：
  ping IPv4 223.5.5.5 成功 50.8ms，ping IPv6 2400:3200::1 成功，curl --interface
  qmapmux0.1 https://www.baidu.com 200 (0.25s)。只加了临时主机路由，默认 WiFi 未改。
- 依 Nura README 改为 NetworkManager：nmcli con add type gsm ifname '*' con-name
  mobile apn ctnet gsm.pin-flags 4；nmcli con up mobile → activated，qrtr3:gsm:connected:mobile。
  NM 日志 modem IP method unsupported（IPv4 未配），IPv6 成功：
  qmapmux0.1 240e:47e:34d3:5081:fc7a:85a1:ef03:63d6/64 + IPv6 default，curl -6
  https://www.baidu.com 200，ipv6.baidu.com 200。Nura README 也写 mobile data IPv6 only。
  /etc/NetworkManager/system-connections/mobile.nmconnection 已持久；
  仓库 build/device-files/mobile.nmconnection + overlay 安装（chmod 600）。
- 为测 ping/curl 安装 iputils-ping 3:20250605-1ubuntu1、curl 8.18.0-1ubuntu2（实机）。
  手工 bearer 已清理；NM 会自动重建 ctnet bearer。重启后自动重连待下一轮确认。
  已更新 docs/P2-HARDWARE-VALIDATION.md、README、p2-candidate.lock。

## 2026-12-26 — mobile 重启自动重连竞态（当时待修；后续已修，见本日志末尾）

- 重启后 mDNS 得 192.168.7.246；MHI retry→modem 约 1min connected。NM mobile 自动
  activating→activated，qmapmux0.1 IPv6，curl -6 baidu 200；但约 20 秒后 NM 报
  ifindex 6 No such device（qmapmux0.0 被重建），modem-no-carrier → 失败 → 连续自动
  重试被 pdn-ipv4-call-throttled / pdn-ipv6-call-throttled 限流，最终 disconnected。
- 等系统稳定后手工 `nmcli con up mobile` 成功：qrtr3:connected:mobile，qmapmux0.1
  双栈 IPv4 10.2.160.200/28 gw 10.2.160.201 + IPv6 240e:47e:34d3:c9ef:c06d:478d:352:8609/64；
  routes: wlan default metric 600 仍优先，mobile default metric 700；curl -4 和 -6 200。
- 结论：数据通路正常，**fresh-boot 自动重连有启动竞态**；下一轮可做功延迟/重试 service
  或 81voltd/ModemManager/NM 时序调整。文档/lock/README 已如实记录，不能宣称
  “重启后自动持久”。继续验收（camera/audio/calls/SMS/fingerprint/suspend）仍待做。
- 后续（2026-12-26）修复完成，见文末 “移动数据开机自动重连竞态修复” 记录。

## 2026-12-26 — 设置图标缺失（XDG_CURRENT_DESKTOP）与 a 槽回退（qbootctl）

- 用户报告应用列表没有 Settings，但 GNOME Software 显示已安装。检查：
  `org.gnome.Settings.desktop` OnlyShowIn=GNOME; `mobi.phosh.MobileSettings.desktop`
  OnlyShowIn=Phosh; GAppInfo。Phosh 进程环境缺 XDG_CURRENT_DESKTOP；unset 时两个
  should_show=False；XDG_CURRENT_DESKTOP=Phosh 时 MobileSettings True；Phosh:GNOME
  时两者 True（符合 phosh.desktop DesktopNames=Phosh;GNOME;）。
- 修复：/etc/greetd/config.toml command 改为 /usr/bin/env XDG_CURRENT_DESKTOP=Phosh:GNOME
  XDG_SESSION_DESKTOP=phosh DESKTOP_SESSION=phosh /usr/bin/phosh-session；
  build/finalize-ubuntu-rootfs.sh 同步。重启后 Phosh environ 有值，Gio should_show
  MobileSettings 与 GNOME Settings 均 True。
- 这次重启却进 Android b。用户给 C:\Users\xiany\Downloads\Mobile Devices\售后故障说明.md
  （上次 GPT sde 损坏事故，严禁乱动 GPT/persist/EDL）。fastboot getvar:
  current-slot b, slot-unbootable:a yes, slot-successful:a no, slot-retry-count:a 0,
  slot-successful:b yes → 不是 GPT：Linux a 从未被标记 boot successful，retry 用完被
  bootloader 回退。只执行 fastboot set_active a（变 unbootable no, retry 7, current a）
  + reboot，回 Linux 192.168.7.98；没有写 GPT/super/persist 等任何分区。
- apt 有 qbootctl 0.2.2-1build1；已安装 + enable+start qbootctl.service；
  /usr/bin/qbootctl -m → `SLOT _a: Marked boot successful`, active(exited)。把 qbootctl、
  phosh-full/phosh-phone 及全部 app 包加入 config/packages/phosh.list。
  XDG env 修复验证（Phosh env Phosh:GNOME，Gio both true）。下一轮重启验证槽位保持 a。

## 2026-12-26 — Phosh 中文屏幕键盘（Stevia 0.58 + uim Pinyin）

- 用户反馈默认 OSK 没中文。检查：IBus/libpinyin 已装，sources 原本
  `[('xkb','us'),('ibus','libpinyin')]`，但 `phosh-osk-stevia` 0.53 log:
  `ibus layout 'libpinyin' has no language - ignoring`。Stevia 不走 IBus 总线：
  sources 的 `('ibus','<engine>:<lang>')` 是找内置 completer，0.53 只有
  hunspell/presage/varnam，无 uim、无 libpinyin completer。
- 查得 uim 支持 0.54+（如 `('ibus','uim:cn')`，显示名 Pinyin，中/英切换）。
  Ubuntu 26.04 只有 0.53.0-1；临时加 stonking(26.10) ubuntu-ports 源（USTC），
  用户同意整套升级后执行 apt-get -t stonking --no-install-recommends install
  phosh-osk-stevia phosh-osk-stevia-uim uim uim-pinyin：22 upgraded / 23 new / 1 removed
  (libgnome-desktop-3-20t64)，33.6MB/+54.9MB；phosh/phoc/phosh-mobile-settings etc 0.58.0-1，
  stevia 0.58.0-1、uim-pinyin 1.9.6-1build7。
- sources 改 [('xkb','us'),('ibus','uim:cn')]，mru 同步，current=1；reboot 到
  192.168.7.96。用户点键盘底行最左 layout-menu → Pinyin → 中英切换输入中文并选候选，
  确认成功。详见 docs/P2-CHINESE-INPUT.md，app lock post_uim_upgrade 块。
- 升级后把 /etc/apt/sources.list.d/stonking.list 改名 .disabled，apt-get update
  只留 resolute（避免无意升级到 26.10）。已装 0.58 保留。升级后 desktop 108、
  rootfs 5.7G used/2.1G avail；greetd/qbootctl/iio/hexagonrpcd/MHI retry/bluetooth/
  qsee loader 仍 active、0 failed。
- 后续重建 rootfs/CI 需把 Phosh 0.58 升级与 uim 包带入（目前 phosh.list 用 resolute
  源只装 0.53）；候选镜像 hashes 仍不含本次升级。

## 2026-12-26 — 相机拍照通过 + Nura 0.8 tuning 加载修复

- 用户先确认 Snapshot Front/Main Camera 预览与拍照正常，但指出颜色像没校准。
- 检查：Nura stock tuning YAML 在 `/usr/share/libcamera/ipa/softisp/{imx689,imx586,imx471,s5k3m5,gc5035}.yaml`，
  libcamera.so.0.8 也在，但 `ldd .../spa-0.2/libcamera/libspa-libcamera.so` 链的是
  Ubuntu `libcamera.so.0.7`；journal 出现 imx689.yaml not found、fallback simple/
  uncalibrated.yaml。原因：apt phosh-full 装的 libspa-0.2-libcamera 1.6.2 为 0.7 编译，
  未使用 Nura(0.8) 调校。Nura APK DB 显示其用 pipewire 1.6.12-r1。
- 试编 Ubuntu pipewire 1.6.2 源码的 libspa-libcamera → libcamera 0.8 API 变动
  (CameraLocationFront/Span) 编译失败。
- 下载 PipeWire 1.6.12 源码（GitHub archive sha512 4dc757e8…9533）；手机 meson setup
  -Dauto_features=disabled -Dlibcamera=enabled -Dsession-managers= -Dexamples/tests=disabled
  + ninja spa/plugins/libcamera/libspa-libcamera.so 成功。产物 231,808B sha256
  08ac5d68…023c，ldd 链 libcamera.so.0.8。
- 把旧插件存 /tmp/libspa-libcamera.so.ubunt-0.7，安装新 so 到
  /usr/lib/aarch64-linux-gnu/spa-0.2/libcamera/libspa-libcamera.so，重启 user
  pipewire/wireplumber。日志：libcamera v0.8.0；五个相机分别 Using tuning file
  .../softisp/imx689.yaml 等；5 camera source 正常；用户重拍确认颜色通过。
  Awb colourGains/Ccm offsets warnings 属 Nura 调校 known missing manual CCT/offsets。
- 入仓库：fetch-userland-sources 新增 pipewire-1.6.12.tar.gz (sha512 lock)；
  userland-sources.lock.json 新增 archive source；build-userland ALL_COMPONENTS
  增 `camera-spa`（在 libcamera 后），新 build_camera_spa 只 configure/ninja/install
  单个插件并断言 ldd→libcamera.so.0.8。docs/P2-CAMERA-TUNING.md、验收文档、
  README、p2-candidate.lock camera 字段更新。仍待 clean rootfs 重打包。

## 2026-12-26 — 音频：扬声器通过 + 麦克风削波增益修复（74）

- PipeWire/WirePlumber/pipewire-pulse active；sink Speaker playback vol .61，source
  Stereo Microphones vol 1.0，ALSA card OnePlus 8 Pro，UCM HiFi/DisplayPort present。
  `pw-play` 440Hz 2s 通过默认 sink → 用户确认听到。
- `pw-record --rate=48000` 录静默：RMS 15544/16900（双声道），峰值 32768，60.5%
  能量 100–500Hz、16/42Hz。用户听回放：“全是高频噪音，只能分辨说话顿挫” → 削波。
  wpctl source 0.5 令 RMS→1490 但峰值仍 4096（ADC 已削波），不足以修复。
- 用 amixer numid 5/6 逐级调 VA_DEC0/1 Volume：108(24dB)→96(12dB) 仍破音
  →84(0dB) 清楚很多仍破音→78(-6dB) 好很多仍 13 个满幅样本→74(-10dB)
  用户回放确认清楚无明显破音可接受（录音 RMS ~4130@78→1366@74，静音~300）。
  最终 74。
- 手机 `/usr/share/alsa/ucm2/OnePlus8Pro/HiFi.conf` 108→74（两行）；仓库
  build/apply-nura-device-overlay.sh 安装 UCM 后加同 sed 持久化。
  随后 reboot：DHCP 新 IP 192.168.7.140（mDNS 解析到）；up 3 min 后重新打开 capture
  触发 UCM，amixer cget numid 5/6 精确 values=74、source volume 1.0、sink .61，
  UCM 文件仍 74；/proc/cmdline androidboot.slot_suffix=_a，greetd/qbootctl active。
- 研究 Nura 通话校准：sdx55-callaudio 在通话时开 CS-Voice hostless PCM、注册
  q6cvp 0x1000bff1/2 topologies、发 voice/{hs,spk}-{gsm,wcdma,lte}-{wb,nb}.bin
  校准（13 files from ACDB）；普通录音 hw:0,2 走 VA_CODEC_DMA_TX_0/MultiMedia3，
  不经过 q6cvp，不能直接套用。通话音频 (VoLTE/EC) 还未测试。
- 新增 docs/P2-AUDIO-MIC-GAIN.md；README、p2-candidate.lock voice_audio/warning、
  验收文档已更新。旧 candidate 镜像尚未重打包。

## 2026-12-26 — 电话/SMS 验收通过（sdx55-callaudio + hs-lte-wb.bin）

- 用户确认 Chatty SMS、GNOME Calls 通话通过。journal 证据：13:24:28 sdx55-callaudio
  started / echo cancellation on；13:29:38 call dialing outgoing；13:29:40 ringing-out；
  13:29:41 voice path on；13:29:44 calibration oneplus-instantnoodlep/voice/hs-lte-wb.bin；
  13:29:45 active；13:29:49 terminated/voice path off。mmcli: connected、access tech
  5gnr、signal 49%。
- 说明通话时 CS-Voice PCM/两麦 topologies 与 OnePlus ACDB vocproc 校准实际生效；
  之前只在文件层的 13 个 voice 文件也通过了运行时验证。mmcli messaging-list-sms
  此时没有短信条目（用户用 Chatty 验证）。
- 新增 docs/P2-CALL-SMS.md；p2-candidate.lock 新增 calls_sms、更新 voice_audio/modem
  与 warning；README、P2-HARDWARE-VALIDATION、P2-AUDIO-MIC-GAIN、FEATURE-MATRIX
  C01–C03 更新。未逐项测呼入/紧急/2G 回落/免提/长通话/MMS/双 SIM。

## 2026-12-26 — 指纹登记/verify-match 通过；Phosh 锁屏无指纹解锁入口

- 预检：fprintd 1.94.5-4、libfprint-2-2 goodixoplus、libpam-fprintd、phosh 0.58；
  qsee-app-loader@gfp9608 active，/dev/goodix_fp 存在。初始 fprintd-list 无 finger；
  非 root SSH 列表被 polkit 拒（Not Authorized），sudo fprintd-list 正常。
- 用户自行在 Settings → Users → Fingerprint Login 录入 **left-thumb**；
  fprintd-list 列出 #0 left-thumb（GNOME cc 日志有 progress 0.71 警告但已存模板）。
  `sudo fprintd-verify -f left-thumb mobian` 第一次 no-match，第二次稳按后
  `Verify result: verify-match (done)` exit0。指纹登记与识别通过。
- 解锁：`loginctl lock-session 1` 失败 “Session does not support lock screen”；
  改用 D-Bus org.gnome.ScreenSaver.Lock 成功锁屏，用户看到锁屏但**没有任何指纹
  入口/提示，不能指纹解锁**。Nura README 说 Phosh 无 goodix-fp-overlay，蓝环/背光
  仅文本控制台；Phosh 锁屏上游不支持指纹。不要把解锁记为通过；可选未来第三方
  daemon/logind Session.Unlock 路线未做。ScreenSaver.SetActive(false) 曾调用尝试解除。
- 新增 docs/P2-FINGERPRINT.md；更新 lock fingerprint/warning、README、验收文档、
  FEATURE-MATRIX S06、P2-AUDIO-MIC-GAIN。重启后模板保留尚未复测。

## 2026-12-26 — 休眠唤醒、GNSS NMEA/权限、蓝牙扫描配对 + MM resume workaround

- 预检：电池 84% Discharging，/sys/power/state s2idle，有 delay 类 inhibitor 无
  sleep block；sdx55-gnss(-sleep).service enabled；WiFi WoWLAN 从 default 改 magic。
  `rtcwake -m mem -s15` 直接写 /sys/power/state，绕过 systemd sleep hooks：GNSS 没停，
  ~3s 就 wake。改 `rtcwake -m no -s15` + `systemctl suspend`：13:39:58 sdx55-gnss-sleep
  finished（停 GNSS）→systemd-suspend→PM suspend entry s2idle→13:40:05 exit→GNSS
  restarted；用户确认屏幕亮起回到锁屏。RTC 仍是 1970，实际时长不精确（约 7s），
  没有长时/手动电源键/真实 WoW magic packet 测试；iw 在 resume 后显示 WoWLAN enabled
  magic。
- 第二次 suspend 后：mmcli -L No modems，MM 日志 resume 13:40:09 只创建 generic
  插件 modem（3 ports 17cb:17cb:0306）失败 Failed to find primary AT port，qmapmux 全部
  DOWN。QRTR 仍在（qrtr-lookup node3）。手工 `systemctl restart ModemManager` 恢复：
  qcom-soc 插件重建 Modem/0 connected/5gnr，mobile 自动 active，qmapmux0.0 IPv4+IPv6，
  ping 223.5.5.5 / 2400:3200::1 通。
- Workaround：新 build/device-files/oneplus-modem-resume-recover(.service)；
  Before=sleep.target, WantedBy=sleep.target, ExecStop 在 resume 后跑：sleep5 -> mmcli -L
  无 /Modem/ -> restart ModemManager -> 轮询15s。overlay 安装 helper+unit 并 link
  sleep.target.wants。第三次 suspend 13:47:29→13:47:30：13:47:36 hook 日志
  “no modem after resume; restarting ModemManager”→13:47:41 recreated →mobile active、
  qmapmux0.0 10.2.239.155/29 + IPv6 ping OK。root cause 未解决，地址会变。
- GNSS：sdx55-gnss.service active，/dev/gnss-sdx55 -> /dev/pts/0；sudo 20s 读 162 行
  6288B NMEA（GPGGA/GNGNS/GPVTG/GPRMC/GPGSA/GNGSA/GPGSV），12 卫星，室内无 fix。
  普通用户读被拒：PTY root:tty 0600（Nura os.openpty 未 chmod/chown）。新增 helper
  sdx55-gnss-fix-permissions + unit drop-in sdx55-gnss-permissions.conf
  （ExecStartPost，等 symlink 后 chgrp dialout chmod 640），overlay 安装。restart
  sdx55-gnss 后 PTY root:dialout 640，mobian 直接读到 300B NMEA。gpsd/室外 fix 未测。
- 蓝牙：BlueZ 5.85 hci0 powered。`bluetoothctl scan on` 非交互因 EOF 立刻退（只有
  SetDiscoveryFilter）；`bluetoothctl --timeout 15 scan on` 正确发现 20 台。用户配对
  一加 13 (74:E1:47:AB:57:6C) 成功：info Paired/Trusted yes；之后
  bluetoothctl --timeout 15 connect ... → Connection successful, Connected yes。
  蓝牙音频等未测。
- 新增 docs/P2-SLEEP-GNSS-BT.md；更新 lock suspend_resume/gnss/bluetooth/warning、
  README、P2-HARDWARE-VALIDATION、FEATURE-MATRIX N02/N03/C04/P01、WORKLOG。

## 2026-12-26 — 移动数据开机自动重连竞态修复（autoconnect=false + timer/helper）

- 复查 13:24 开机日志：NM 在 13:25:49（modem enabling）自动开始 mobile；13:26:00
  成功；13:26:26 `mmgdsi-card-event` 掉线；随后快速重试被 pdn-throttled；
  13:31:28 NM 才自动成功 → 开机约有 6 分钟无数据，不是永久坏。
- 修复：`mobile.nmconnection` 加 `autoconnect=false`（手机 nmcli modify 并读回 no）；
  新增 `oneplus-mobile-connect{,.service,.timer}`：OnBootSec=30s，service
  TimeoutStartSec=600；helper 等 mmcli state registered|connected 最多 240s、等 5s、
  若 mobile inactive 则 `nmcli connection up mobile`；之后观察 20s 仍 active 才算
  stable，掉线则重新等 registered 再试，最多 12 次（每轮 sleep5）。overlay 安装并
  link 到 timers.target。
- resume：`oneplus-modem-resume-recover` 改成重启 MM 后等最多 60s 确认 modem
  （超时也继续），再调 `oneplus-mobile-connect`；service 加 TimeoutStopSec=600。
- 开机测试：14:03:26 timer 起 service → 14:04:39 attempt1 激活 → 14:05:00 helper
  判 connection not stable (attempt1) → 14:05:10 attempt2 → 14:05:11 active →
  14:05:31 mobile up and stable。qmapmux0.1 10.24.52.64/25 + IPv6，IPv4/IPv6 ping OK。
  从 timer 起到稳定约2.5min（之前约6min）。
- 第一次 resume 测试（14:06）：旧 hook 重启 MM 后只等 15s，14:06:36 报 missing 退出，
  但 14:06:42 mmcli 已是 registered → 没拉起 mobile。修 wait60+always call helper。
- 第二次 resume：14:07:35 suspend →14:07:42 no modem→restart MM→14:07:48 recreated→
  14:07:53 mobile-connect attempt1→14:07:54 active→14:08:14 mobile up and stable；
  qmapmux0.1 10.7.186.111/27 + IPv6，ping OK。
- 新增 docs/P2-MOBILE-AUTOCONNECT.md；更新 lock `modem`、新增
  `mobile_autoconnect`、warnings/runtime_fixes；README、FEATURE-MATRIX C01、
  P2-HARDWARE-VALIDATION、P2-SLEEP-GNSS-BT、P2-CALL-SMS 引用、WORKLOG 更新。
  限制：workaround 非根因修复；首次连接可能掉线靠 retry；12 次失败会无数据；
  未做多次冷启动统计。

## 2026-12-26 — 根分区 ext4 扩展到 80GiB + Flathub（SJTU 镜像）

- 用户提醒 Linux 分了 80GB 但 df 只有 7.8G。`lsblk`/`parted`：sda23 debian =
  81920MiB = 80.00GiB（/sys sectors 167772160）；ext4 superblock Block count
  2,097,152×4096=8GiB → 只是刷入 8GiB rootfs 镜像未 grow。在线 `resize2fs /dev/sda23`
  → 20,971,520 blocks（new_desc_blocks 10）→ df 79G total / 5.8G used / 73G avail
  (8%)。未改 GPT，仅 ext4 元数据。新增 docs/P2-ROOTFS-GROW.md。
- Flathub 预检：flatpak 1.16.6-1、gnome-software 50.0-1、plugin-flatpak 50.0-1 已装
  但不在 package list（补 flatpak/gnome-software/gnome-software-plugin-flatpak）。
  网络探：official 200@1.57s、SJTU flatpakrepo 200@0.65s；USTC/TUNA/SUSTech 的
  flatpakrepo 404。USTC help 说明是缓存，需先用官方 flatpakrepo 再 remote-modify
  --url=https://mirrors.ustc.edu.cn/flathub。
- 初试 USTC：remote 配置成功，remote-ls 正常；但 `flatpak update --appstream -y` 180s
  超时。OSTREE_DEBUG_HTTP=1：appstream2/aarch64 delta USTC 未命中 302 到
  dl.flathub.org（测 ~90KB/s，31MB+11MB）；同 delta SJTU 1.77MB/s（经 ftp/s3）。
  用户说 SJTU 更好就换 → remote-modify URL=SJTU，appstream update rc0，search/remote-info
  正常。最终 remote 保持 SJTU。
- 仓库：写 build/device-files/flathub-sjtu.flatpakrepo（官方 4040B 仅改 Url，保留
  GPGKey，sha256 490198…），oneplus-flathub-sjtu + .service（--from 加本地 repo 后再
  显式 remote-modify 到 SJTU；实测 add 会先到 SJTU 后被 flatpak 改回 dl.flathub.org，
  必须再 modify），oneplus-flathub-appstream.service/timer（OnBootSec=60s），
  overlay 安装+enable，phosh.list 加包。早期 USTC ensure 文件/helper 已全删并从 repo
  改名。
- from-scratch 测：删 flathub remote → systemctl start oneplus-flathub-sjtu.service
  3s 成功 → URL SJTU；appstream 被清空 → 立即 search 无结果 → sudo flatpak update
  --appstream -y 从 SJTU 几秒成功，search 恢复。随后装 appstream timer 并 enable；
  14:29:18-23 拉 appstream2/aarch64 成功（GPG summary+commit），重启 gnome-software.service
  为 active。新增 docs/P2-FLATHUB.md；更新 lock flathub/rootfs_grow/warnings/runtime、
  README、HW validation。
  未实际 flatpak install 应用 / GNOME Software 界面点装，需用户 UI 确认 Flathub 列表。

## 2026-12-26 — 读取 Nura 的 Phosh 安装清单并与我们的 app 集对齐

- Nura README Desktop 的 apk add: xdg-user-dirs, base-ui audio pipewire, xwayland,
  postmarketos-ui-phosh, stevia-schemas, doas. Nura 发布 rootfs 是 console UI，
  无 phosh 已装 DB；读 pmaports 435205da 的 postmarketos-ui-phosh (33) +
  postmarketos-base-ui-gnome (14) + gnome-mobile (2) + base-ui (62) 的
  depends/_pmb_recommends。
- ui-phosh 直接 deps 包含 phosh/phosh-wallpapers/.../udiskie/xdg portals/base-ui etc；
  base-ui-gnome _pmb_recommends = cups, decibels, firefox-esr, flatpak, fprintd, g4music,
  gnome-* apps, gst-*, gvfs-full, loupe, nautilus, papers, rygel, showtime, snapshot,
  tuned-ppd；gnome-mobile recommends = calls, chatty, lpa-gtk, mobile-config-firefox,
  pmos tweaks definitions, ttyescape, vvmplayer；ui-phosh recommends phosh-mobile-settings,
  phosh-tour，default OSK phosh-osk-stub.
- 对照实机 dpkg: 大多已具备。apt-get install 补 6 个：cups 2.4.16-1ubuntu1,
  gnome-user-share 48.2-1, udiskie 2.6.2-1, gst-audio-thumbnailer 1.0.0-0ubuntu1,
  gst-video-thumbnailer 1.0.0-0ubuntu1, vvmplayer 2.6-1build1。rc0，dpkg rows
  1645->1688 (+43 deps), systemctl --failed 空，df 73G avail。phosh.list 加入这6个+
  gapless/gnome-bluetooth-sendto/glycin-loaders/glycin-thumbnailers (equiv already installed)。
- 等价：g4music=gapless, gnome-bluetooth=gnome-bluetooth-sendto, gvfs-full=gvfs-backends,
  glycin-loaders-all=glycin-loaders, gst-thumbnailers=gst-audio/video-thumbnailer,
  plugin-apk→plugin-flatpak, power-profiles-provider=PPD, greeter etc.
  不可用：phosh-osk-stub (Ubuntu no pkg; 用 stevia 0.58 中文), tuned-ppd (冲突 PPD),
  firefox-esr (Ubuntu firefox 是 snap 过渡；epiphany-browser 已装),
  decibels (apt 无，Flathub org.gnome.Decibels 未装), lpa-gtk, ttyescape,
  mobile-config-firefox, pmos tweaks definitions, postmarketos-usb-moded,
  gst-plugins-rs-dav1d, qt tweaks (仅 env 脚本) 已记录。
- 保留此前 extras (gnome-terminal/music/system-monitor/disk-utility/logs/characters/
  file-roller/wl-clipboard/phosh-games/plugins/usage/livi; 其中数个 Ubuntu phosh-full
  recommends) — 本次是补齐 Nura 推荐，不改动既有 superset。
- 新增 config/nura-phosh-alignment.json, docs/P2-NURA-PHOSH-ALIGNMENT.md；
  更新 config/packages/phosh.list, config/phosh-apps.lock.json nura_alignment,
  p2-candidate warnings, README, WORKLOG。

## 2026-12-26 — USB 网络无法识别 / Nura 的 USB 模式选择器

- 用户反馈插电脑提示无法识别，且 Nura 连接 USB 有小弹窗选模式。查 Nura 依赖：
  `postmarketos-ui-phosh → postmarketos-usb-moded`，其 depends =
  `umtprd usb-signaller usb-moded-notify`；**弹窗 app = usb-moded-notify**
  （上游 gitlab.postmarketos.org/postmarketOS/usb-moded-notify，commit
  f97ccef1ec2b8ead05d10907b7fd2b216e4cc2bd，Python dbus/gi/Notify，user service
  After/WantedBy graphical-session.target）。我们以前只有 usb-signaller。
- 手机现状：usb-signaller active、gadget usb-signaller-developer NCM、default
  developer_mode；但 usb0 unmanaged（GENERAL.REASON 77）。两层原因：
  (1) Ubuntu NM /usr/lib/NetworkManager/conf.d/10-globally-managed-devices.conf
  只放行 wifi/gsm/cdma；(2) Ubuntu /usr/lib/udev/rules.d/85-nm-unmanaged.rules
  `ENV{DEVTYPE}=="gadget", ENV{NM_UNMANAGED}="1"` 把所有 gadget 网口设 unmanaged。
  NM 的 Developer mode 连接（manual 172.16.42.1/16）添加成功但激活失败。
  试了后面 99 规则写 NM_UNMANAGED=0 无效；改用同名 /etc 覆盖：NM 配置加
  except:type:ethernet；85 udev gadget 规则加 `ENV{INTERFACE}!="usb0"`。
  udevadm test 无 NM_UNMANAGED；手试 nmcli device set usb0 managed yes +
  usb-signaller-developer-mode up 成功。unudhcpd@usb0 本来 active。
- 安装 usb-moded-notify（上游脚本保留 GPL header → build/device-files/
  usb-moded-notify → /usr/bin；user service 加 Environment=PYTHONUNBUFFERED=1
  → /usr/lib/systemd/user/；mobian enable symlink 在
  ~/.config/systemd/user/graphical-session.target.wants）。手机日志：
  Monitoring USB events... / Available modes: 5 种 / Current mode: developer_mode，
  Phosh Notify Daemon 0.58.0 可用，无异常；graphical-session.target active。
  phosh.list 加 unudhcpd, net-tools, python3-dbus, python3-gi, gir1.2-notify-0.7。
- Windows：PnP USB\VID_1D6B&PID_0103\6&19A726CE&0&6 = USB Composite Device,
  usbccgp Problem 10, ProblemStatus 0xC000000E，手机 UDC addressed；
  C:\Windows\INF\usbncm.inf models = USB\MS_COMP_WINNCM 或
  USB\Class_02&SubClass_0d&Prot_00。原 gadget os_desc use=0、compatible_id 空。
  早期实验 usbipd bind --force --busid 1-6 残留 **Shared**；非管理员，usbipd
  unbind / pnputil restart / scan 都 Access denied。OS descriptor 手动设置后
  慢速 unbind UDC→rebind 仍 Error，最近 30min Kernel-PnP 无新 VID_1D6B 事件，
  推测需先由管理员清 usbipd 再真正重新枚举。Windows 其余：2026-09 KB5124008
  的 NCM divisor 校验无碍（f_ncm wNdpIn/OutDivisor=4）。
- usb-signaller 本地 patch2（build/patches/usb-signaller/
  0002-ncm-microsoft-os-descriptor.patch）：gadget.rs create 在 ncm.* 时写
  os_desc use=1,b_vendor_code=0xcd,qw_sign=MSFT100、NCM compatible_id=WINNCM、
  os_desc/c.1 symlink；delete 初版还 rmdir os_desc → 实测 EPERM，导致第一次
  重编 73d0b88d… 安装重启后 gadget 残留/usb0 断开。改为 delete 只 unlink
  os_desc/c.1（父 gadget 删除时自动清），增量重编 10.61s 得
  2dc3d1e5112030c5f251345542b87b492db5f58e592f768bd56479548d605f79
  (4,303,848 B) 安装。旧二进制备份 /home/mobian/usb-signaller.0.4.3-orig-nura1.bin。
- patch 接入：fetch-userland-sources.sh 把本地 patch 拷进 usb-signaller-patches，
  apply count 1→2；components.lock patches 1→2 + local_patches；
  userland-sources.lock patches 1→2 + local_patches。patch -p1 --dry-run OK。
- 手机编译：aarch64 原生不是 QEMU；独立 CARGO_HOME + USTC sparse cargo 镜像，
  cargo fetch --locked + cargo auditable build --release --frozen。
- **reboot 验证（15:09 新 boot，重启时 usbipd 未清）**：usb-signaller active、
  os_desc 自动（use=1/0xcd/MSFT100/WINNCM/c.1，文件 15:09）；usb0 自动
  Developer mode 172.16.42.1/16、unudhcpd active、无需手动 nmcli；
  usb-moded-notify journal 15:09:43 启动→15:09:44 `Event: USB connected`→再次
  列 5 modes；mobile 15:11:15 自动重连。Windows 仍 Error，需管理员
  `usbipd unbind --busid 1-6` + 物理重插（如仍不行按 Nura README 手选 Microsoft
  UsbNcm Host Device）。重启后 Wi-Fi DHCP IP 从 .20 变 .84（随机 MAC 00-03-7F-12-60-60）；
  mDNS oneplus8pro.local 当时不解析；SSH 用 .84。
- 新文档 docs/P2-USB-NETWORK.md；更新 P2-HARDWARE-VALIDATION、README、
  p2-candidate.lock（usb_network 字段、3 条 runtime_fixes、USB warning）、WORKLOG。
  未做：屏幕截图目视、Windows 端最终验证。
- **模式切换实测补充**：15:13:44 gdbus set_mode(charging_only) 成功：UDC not
  attached、gadget 目录消失、usb0 消失、无错误 → 证明 patched delete 只删
  os_desc symlink 可清理成功。15:13:47 set_mode(developer_mode) 约 5s 后
  Gadget enabled、UDC Developer 回来。随后 15:13:56 usb-moded-notify 日志出现
  **Action clicked: host_mode → Setting mode: host_mode**（本会话没有 gdbus
  host_mode，应是用户点击通知按钮）→ usb-signaller 切 Host role，证明通知
  显示且动作按钮链路工作（无截图）。15:14:12 从 Host 调 set_mode(developer_mode)
  返回 D-Bus `UDC failed`，role 回 Device 但 gadget 未建、mode_request 变
  charging_only；15:16 再次 reboot 恢复默认 developer_mode（os_desc/usb0 自动）。
  所以 Host→Device 即时切换失败（该 usb-signaller 版本/现场限制），但
  charging_only ↔ developer_mode 切换可用。第二次 reboot 后 DHCP IP .84→.72
  （随机 MAC）；mobile attempt1 稳定性失败、attempt2 15:18:37 `mobile up and stable`。

## 2026-12-26 — USB 根因锁定：usb-signaller serialnumber 逗号，Nura initramfs g1 对比

- 用户要求临时启动 Nura 做 USB 握手对比。先刷 Nura boot.img + 仅 pmOS_root 切片到 sda23，
  Nura initramfs 的 USB gadget 18d1:d001 出现但 SSH 不通，因缺 pmOS_boot
  子分区。之后读 Nura raw：带 4096 字节扇区 GPT（pmOS_boot offset 0x800000 UUID
  1ee3121d… 480MiB；pmOS_root offset 0x1e800000 UUID 89d1f32b… 1.33GiB），按官方
  install 把完整 `nura-rootfs.sparse.img`（SHA256 4d1c718d…）刷 sda23，Nura boot.img
  刷 boot_a（current-slot a）。未动 super/GPT。→ Nura edge 完整启动，kernel
  7.2.0 #114；SSH root@172.16.42.1（root）成功。
- Nura USB 实际是 **boot.img/initramfs 的 g1 gadget**：systemctl usb-signaller
  **inactive**。initramfs `setup_usb_network_configfs`：idVendor=18d1, idProduct=d001,
  serial=postmarketOS, manufacturer=OnePlus, product=OnePlus 8 Pro, config c.1
  "USB network", ncm.usb0, bcdUSB=0x0210, bcdDevice=0x0702, max_speed=super-speed-plus,
  DeviceClass 0/0/0, os_desc use=0, 初始 high-speed/configured, usb0 UP 172.16.42.1/16。
  Windows: parent `USB\VID_18D1&PID_D001\POSTMARKETOS` USB Composite Device OK;
  child `USB\VID_18D1&PID_D001&MI_00\...` UsbNcm Host Device OK; 网卡 以太网3 Up,
  IP 172.16.42.2/24; port22 True.
- 因 SSH over USB，直接前台 unbind 会切掉自己（犯过一次，靠用户/ fastboot reboot 恢复），
  之后 A/B 都改 setsid 后台脚本并 30s 自动回滚，结果在 /tmp/usb_ab_*.log：
  * bcdUSB 0x0210→0x0320：仍 UsbNcm Host Device OK, 随后 super-speed, port22 True.
  * idVendor/idProduct 18d1:d001→1d6b:0103（serial postmarketOS）：仍 USB Composite
    Device OK + UsbNcm Host Device #34 OK + port22 True.
  * serial postmarketOS→oneplus,instantnoodlep（其它全不变）：立刻变 `USB Composite
    Device` / 网卡消失 / port22 失败；日志 wrote serial=oneplus,instantnoodlep →
    reverted 后 UsbNcm Host Device 恢复/port22 True。
  ⇒ **唯一能复现 Code10 的变量是 USB serial string 含逗号**。bcdUSB、VID/PID、
  OS descriptor、USB2/3 全排除。
- usb-signaller `src/udc.rs` 把 `/sys/firmware/devicetree/base/compatible` 第一串
  (`oneplus,instantnoodlep`) 直接当所有 gadget 的 serialnumber。Windows 因此没用
  serial 实例（位置实例 USB\VID_1D6B&PID_0103\6&19A726CE&0&6）且 usbccgp 启动失败
  Problem10/0xC000000E。Nura 的合法 serial postmarketOS → 正常。
- 修复：新增 `build/patches/usb-signaller/0003-sanitize-usb-serial.patch`：只允许
  [A-Za-z0-9_-]，否则回退 `postmarketOS`（A/B 实测有效）；`&serialnumber` 传给
  ConfigFsGadget::create。fetch-userland-sources.sh 拷贝本地 *.patch 并 apply 3；
  components/userland-sources lock patch 数 2→3 + local_patches 0002+0003。
  0002 OS descriptor 不是修复，仅保留先前尝试。
- 测试后已按约定恢复：刷 `.work/p1/ubuntu-resolute-phosh.sparse.img`（SHA256 77fea55e…）
  → sda23；`boot-ubuntu-probe-initrd.img`（60d58973…）→ boot_a；reboot。Windows 又显示
  原来的 `1d6b:0103 USB Composite Device` Code10（未带 USB fix 的原始 Phosh 候选）。
  原 live Phosh 上后续 fixes 未在初始候选镜像内（clean candidate 重打包仍待做）。
- 文档更新 P2-USB-NETWORK 顶部+末尾最终根因/证据；README；lock usb_network；
  WORKLOG。修复 patch 已入仓但未重新打包/装机验证。

## 2026-12-26 17:09–18:08 — clean candidate 重建、刷机、两次冷启动验证

- 从 WSL native 的 P1 prepared Ubuntu resolute rootfs 复制出
  `/home/xiany/oneplus-debian-phosh-work/p2-clean/rootfs`（1092 包）。新增
  `build/install-phosh-runtime-packages.sh`：按 `phosh.list` 装 resolute 511 新包
  （0 升级/0 删除，331MB/+1023MB）；临时 USTC stonking 源升级到 Phosh/Stevia
  0.58.0-1 + `phosh-osk-stevia-uim` + uim-pinyin 1:1.9.6-1build7（22 升级/23 新装/
  1 删除），移除 stonking 源；最终 1625 installed。gdm3 disable+mask、display-manager
  → greetd、enable qbootctl。安装脚本同时调用 `configure-mobian-input-sources.sh`
  写入 dconf `('xkb','us'),('ibus','uim:cn')`，两次冷启动后 gsettings 仍保持。
- 重放 tracked overlay（applied pmaports 5dd73921…）→ `NURA_DEVICE_OVERLAY_DONE`；
  重放 `finalize-ubuntu-rootfs.sh` 恢复 greetd env
  `XDG_CURRENT_DESKTOP=Phosh:GNOME XDG_SESSION_DESKTOP=phosh DESKTOP_SESSION=phosh`。
  overlay 改为**不 enable oneplus-ota-fetch**（安装但禁用；原来初始候选的 wants 会删），
  并 chmod Nura modem 树去掉 drvfs 的 0777。
- 修 `build/build-userland.sh usb-signaller`：全新 rootfs 无 cargo cache，`--frozen`
  会缺 futures-lite；改为先 `cargo fetch --locked` 再 `cargo auditable build
  --release --frozen -j4`。chroot 中 release 编译 23m52s；新 `/usr/bin/usb-signaller`
  SHA-256 `2b30d95f36da76cdd1f91cb03d9414bcde7bd532ecf038dd0bfa670fbc579871`，
  4,307,736 B；从 ext4 提取 hash 相同、strings 有 postmarketOS。patch 0003 真正编入。
- 用 `build/inject-local-proprietary-data.sh` 从用户自己的 odm ACDB 生成 13 个
  voicecal 文件 + 从 phone-firmware.tar 拼出 gfp9608.mbn（7,033,563 B，sha256
  5467fdbe…4bc838b），**不提交 Git**。Sensor vendor/odm config + DSP sdsp/registry
  未注入；iio-sensor-proxy inactive、/dev/iio* 不存在，是当前候选已知回归。
- 新 `build/assemble-p2-rootfs-image.sh`：清理 apt/cargo/tmp/usr/src，mke2fs 8GiB
  fixed UUID，e2fsck clean（99363/524288 files, 1081985/2097152 blocks）；输出
  raw sha256 `706066b8…54b80ce`、zstd `52e44050…2e9da4`（1,490,408,223 B）、
  sparse `774b76d5…f60117a`（4,216,615,812 B）。raw 留 WSL native；zstd/sparse
  复制到 `.work/p2-clean/`。另修 `build/p1-rootfs.sh` 跳过自定义非 apt unudhcpd。
- 用户手动进 fastboot；`fastboot getvar`：serial c392981e, product kona, current-slot a,
  partition-size:debian 0x1400000000。`fastboot -S 256M flash debian
  .work/p2-clean/ubuntu-resolute-phosh.sparse.img`：17/17 段 OKAY，73.322s。
  boot_a/dtbo 未动；不碰 super/GPT/persist/Android b。
- 第一次启动（用户确认进 Phosh）：Windows PnP `USB\VID_1D6B&PID_0103\POSTMARKETOS`
  Composite Device OK/CM_PROB_NONE；UsbNcm Host Device #34 OK；网卡“以太网 35” Up，
  172.16.42.2/24；`ssh mobian@172.16.42.1` 成功；usb0 172.16.42.1/16 NM Developer；
  unudhcpd@usb0 active；phoc/phosh/Stevia/usb-moded-notify 运行；systemd 最终 running,
  0 failed；qbootctl `SLOT _a: Marked boot successful`；mobile attempt1 不稳定、
  attempt2 `mobile up and stable`。USB SSH 下 `resize2fs /dev/sda23` 在线 2097152→
  20971520 blocks，df 79G/4.1G used/75G avail/6%。
- USB SSH `systemctl reboot` 第二次冷启动（09:56:34Z）：约 12s Windows 自动枚举同一
  POSTMARKETOS/USB NCM OK（无 fastboot/Android b）；09:57:16 uptime 0；qbootctl
  `already marked successful` + `Marked boot successful`；systemd 后来 running/0 failed。
  usb-moded-notify user unit active；日志 `Event: USB connected` → 5 种 modes →
  `Current mode: developer_mode`；**用户目视确认看到 USB mode: Developer 通知**。
  mobile 09:59:04 attempt2 `mobile up and stable`；qmapmux0.1 ping 223.5.5.5 2/2
  (avg 51.7ms)，HTTPS baidu HTTP 200，MM connected/5gNR/44%；gsettings 仍正确。
- Flathub 未完全过：oneplus-flathub-sjtu.service 成功设 remote 为 SJTU；appstream timer
  09:57:39 在 mobile stable 前报 No such ref `appstream2/aarch64`；之后手动
  `flatpak update --appstream -y` 120s 超时；Windows curl 见 SJTU summary 现 302→
  ftp.sjtu.edu.cn→dl.flathub.org/repo（200, 13,060,665B）。flatpak search 无匹配，
  未实际安装 app。需后续改重试/镜像并复验。
- 文档新增 `docs/P2-CLEAN-CANDIDATE.md`，重写 `P2-STATUS-SUMMARY.md`；更新
  `P2-CANDIDATE.md`、`P2-REPRODUCIBILITY.md`、`P2-USB-NETWORK.md`、`P2-FLATHUB.md`、
  `P2-CHINESE-INPUT.md`、`FEATURE-MATRIX.md`、README 与 p2-candidate.lock。锁的
  rootfs/current_device_state 换新候选，旧候选/旧 warnings 留作 previous/historical。

## 2026-12-26 18:20–19:08 — v2：本地备份恢复传感器；WiFi 重试 Flathub；OTA 默认拆开

- 用户要求：传感器在**公开/GitHub 构建**保留默认 OTA（不靠本地备份）；本机用
  `C:\Users\xiany\Desktop\oneplus8pro-debian\backup-phone-20261210\op8p-backup` 等
  本地备份；Flathub 在连上 WiFi 后重试；之后再做完整 from-zero 复测。
- OTA 路径参数化：`build/apply-nura-device-overlay.sh` 的 `ENABLE_OTA_FETCH` 默认改回
  **1**（enable oneplus-ota-fetch.service）；本地 `ENABLE_OTA_FETCH=0` 才禁用。
  `assemble` 去掉了“OTA fetcher 必须 disabled”的断言并打印当前状态；不再删除
  `/var/lib/hexagonrpcd/sensors-registry`。本地 v2 构建明确用 0。
- 本地 sensor 数据（不提交 Git）：
  - `.work/android-vendor-config/{vendor-sensors.tar,odm-sensor.tar}` 复制到
    `.work/p92-local-sensors/`；sha256 `eaf50024…` / `55a3cdb0…`；
  - 从手机 `/dev/disk/by-partlabel/dsp_a` 只读挂载 tar `sdsp/` → `p92-dsp-sdsp.tar`
    （9 文件 1.7MB，sha `2fdc9abe…`；之后 umount）；
  - 用户 `op8p-backup\phone-firmware.tar` 只取 `stk2232_0_platform.ps.fac_cal` 406B；
  - 新增 `build/inject-local-sensor-data.sh`：合并 100 config JSON + `mainline_amd_sw_enabled`
    + sns_reg/socinfo，chroot 跑 `sscregistrygen -p MTP -s 356`（604 源 registry），
    复制 sdsp + `.from-dsp_a`、fac_cal，`systemd-tmpfiles --create` 预置 604（含目录 608）
    /var/lib registry。注意 `/dev/iio*` 不是 libssc 路径的判据，iio active + ssccli 有值为准。
- 生成 **v2 images-v2**：raw sha `11a01f68…133440e`、zstd `8683b06d…c864984`（1,491,095,250 B）、
  sparse `e7e3001a…8f72e5`（4,224,349,048 B）；e2fsck clean，100704 files /
  1083791 blocks used（共 2097152）。复制覆盖 D `.work/p2-clean/`。v1 hashes 留 lock 的
  previous_clean_candidate_v1。
- 通过 USB SSH `systemctl --reboot-argument=bootloader reboot` 进 fastboot，刷 v2
  sparse 到 debian：17/17 段 OKAY，72.223s。重启后进 Phosh/USB NCM 正常；
  `resize2fs /dev/sda23` 再次在线 8→80GiB（79G/4.1G used/75G avail）。
- 第一次 boot 传感器：hexagonrpcd-sdsp + iio-sensor-proxy active；ssccli
  加速度计 ~0.81/0.50/9.80、light 51.8 lux、proximity FAR、gyro/mag/compass 有值。
  移动数据 attempt2 10:58:40Z stable；USB NCM、SSH、通知用户 unit/Event 正常。
- WiFi：v2 镜像不含 profile；刷后通过 USB SSH 从本地保存的 NM profile
  (`/home/xiany/.../p92-local-wifi/...`，600，不入库) 恢复到手机，连 Xiaomi Pad 5
  `192.168.7.146/24`。第二次 cold boot 自动连接成功 `192.168.7.236/24`。
- 第二次 `systemctl reboot`（11:05:10Z）：11:08:36 uptime 3min，is-system-running
  running、--failed 空；qbootctl 11:05:16Z already+Marked successful；USB PnP
  `USB\VID_1D6B&PID_0103\postmarketOS` + UsbNcm Host #34；mobile 11:07:47Z stable；
  传感器自动 active：accel 0.837/0.536/9.797、light 159.1 lux、FAR、gyro
  -0.933/0.321/0.773、mag 193.57/71.62/-36.53 μT、compass 290.99°。
- Flathub 重试（WiFi）：remote-ls `--app` 成功列出应用（lm-studio, opencode,
  BlueBubbles, Cantara, chunker, comaps, calculator...）；ensure service 设 URL 成功。
  但 appstream service 300s timeout；手动 verbose 多轮：SJTU 900s、强 IPv4 +
  --no-static-deltas 900s、http2=false（下载/execute 50MB delta 写 commit 后卡）、
  临时官方 URL http2=false（卡 fetch delta part 1）、清 staging/cache 后 --no-static-deltas
  仍拉 delta 卡住；没有 appstream cache、search 无结果、未装 app。试后恢复
  URL=SJTU、移除 http2=false、清 partial staging。疑 Flathub/OSTree indexed delta
  上游问题，未定根因。
- 文档：重写 P2-CLEAN-CANDIDATE、P2-STATUS-SUMMARY；更新 README、P2-CANDIDATE、
  P2-REPRODUCIBILITY、P2-USB-NETWORK、P2-FLATHUB、P2-HARDWARE-VALIDATION、
  P2-MOBILE-AUTOCONNECT、P2-ROOTFS-GROW、FEATURE-MATRIX 与 lock（v2 + previous v1）。
  完整 GitHub Actions from-zero 留待下一步复测。

## 2026-12-26 19:22–19:54 — 想起 Nura 旧法并用 Range 代理完成 Flathub（v3）

- 用户提醒：2026-12-25 在 Nura 上部署 Flathub 成功过。旧仓库记录
  `D:/oneplus8pro-snapshots/repo/oneplus8pro-trixie/docs/NURA-FLATPAK-2026-12-25.md`
  + `.box-agent/nura/flathub_local_proxy.py`。旧时 Nura（Flatpak 1.18.6）装
  flatpak/flatpak-systemd/gnome-software-plugin-flatpak/flatpak-xdg-utils，remote 指
  USTC；remote-ls 2s/3175 apps，但普通 appstream update 卡在 USTC 302 回源的大对象。
  临时在手机 127.0.0.1:8899 跑 Python 代理：USTC 命中透传，302 到官方的大对象
  16 线程×512KB Range 并行下载拼接；临时 remote=http://127.0.0.1:8899/flathub；
  约 3 分钟成功；然后恢复 USTC、停代理（未装 app）。已将代理代码复制为本仓库
  `build/flathub_local_proxy.py`。
- 手机曾从 USB/WiFi 都不可达；用户唤醒/重连后 WiFi 新 IP 192.168.7.248。用旧代理
  在新 v2 上复刻：传 `/tmp/p93_flathub_local_proxy.py`，清 partial staging/commitpartial，
  nohup 启动 proxy 127.0.0.1:8899（pid 9195），`flatpak remote-modify --system
  flathub --url=http://127.0.0.1:8899/flathub`。代理日志 `summary.idx 10001 B 0.3s`、
  `delta-index FASTDONE 500 B 9.9s`、commitmeta FAST；`flatpak update --appstream -y
  --ostree-verbose` rc=0 约 14s，生成 appstream.xml 50,267,111B / gzip 11,094,417B
  （commit 05bdb49b…）；`flatpak search org.gnome.Calculator` → Flathub 51.1。
  恢复 remote URL=SJTU，代理已 kill（pgrep 无），缓存更新 rc=0。
- 将 live `/var/lib/flatpak` 110MB 存 tar sha c4b9a56a…，取回 WSL 后解到 rootfs，
  chroot 中离线 `flatpak search` 能返回 Calculator；`assemble-p2-rootfs-image.sh`
  做 v3 raw/zst/sparse。首次 assemble 因 D 盘/WSL vhdx 写满（free 0）img2simg 失败；
  删除冗余旧 raw (D .work/p1/ubuntu-resolute-phosh.img 8GB)、旧 Nura 临时提取镜像、
  旧 D 上 v2 zst/sparse 后重启 WSL 恢复；重做 assemble 成功（e2fsck clean，107020
  files / 1111865 blocks used of 2097152）。
- **v3 artifacts**：raw sha `d3fe37f0…`（8GiB），zstd
  `7d335cee6a9cf078728892345e28b116e7ebc44f23bfcd0b4e1be57a8fc7c8b5`（1,547,846,014 B），
  sparse `510b72daaf7e49056d2aa7fe36e99faeb487c18d6c34886932f1917e2fc16d04`
  （4,340,953,984 B）；复制到 D .work/p2-clean。v2 raw/sparse 只在 WSL images-v2 保留。
- 通过 WiFi SSH 重启 bootloader 约 94s 后出现 `c392981e fastboot`；`fastboot -S 256M
  flash debian` v3 sparse：17/17 段 OKAY，72.639s；current-slot a；未动其他分区。
  fastboot reboot 后 70s USB ping 回；USB SSH 进 v3，恢复本地 WiFi profile 到
  192.168.7.16，`resize2fs` 再扩到 20971520 blocks（df 79G/4.2G/75G）。
- v3 首次启动复验：USB POSTMARKETOS/UsbNcm #34 OK；appstream cache 已嵌入，
  `flatpak search` 立即成功；first-boot timer 在 WiFi 恢复前报一次 No such ref；
  恢复 WiFi 后 `sudo flatpak update --appstream -y` rc=0，cache 更新到 commit
  c27de8a9…（xml 50,275,480B / gz 11,095,939B）；sensor services active、light 149.5
  lux/accel 0.88/0.38/9.78；qbootctl OK。
- v3 第二次冷启动（`systemctl reboot` 11:50:35Z）：USB 22s 回，约 11:53:16Z
  state running + mobile stable count 1；`--failed` 空。WiFi 自动连到 192.168.7.142。
  `oneplus-flathub-appstream.timer` active；service 自动成功：
  `libostree pull from 'flathub' for appstream2/aarch64 complete`，`security: GPG:
  summary+commit`，`system: Pulled appstream2/aarch64 from flathub` 11s；扁平搜索
  org.gnome.Calculator 仍返回 51.1，无代理进程。sensor 六类 ssccli：
  accel 0.867/0.373/9.782 m/s²、light 149.5 lux、proximity FAR、gyro
  -0.933/0.321/0.773、mag 86.79/91.32/-228.28 μT、compass 318.32°。
- 更新文档 P2-CLEAN-CANDIDATE/P2-STATUS-SUMMARY（v3 + 完整 Nura 旧法复盘）、P2-FLATHUB
  最终成功节、README、P2-CANDIDATE、P2-REPRODUCIBILITY、P2-HARDWARE-VALIDATION、
  P2-USB-NETWORK、FEATURE-MATRIX、CI.md、WORKLOG 与 lock（v3 + previous v2）。
  Flathub 实际 app install/UI 仍未测；from-zero GitHub Actions 仍待下一步。

## 2026-12-26 21:11–21:45 — 用户发现相机无色彩矫正，camera-spa 修复 → v4

- 用户先说想做 Android/系统切换工具；查旧仓库发现已有 `SwitchToLinux` APK
  （ColorOS 厂商 `update_engine_client --oplus_switch_slot`，用户以前真机验证过 b→a）
  和审计后禁用的通用 dualboot-switch（qbootctl -s 会改 GPT/XBL，0.2.2 有 GUID bug）。
  现只能先做适配/安全方案，中途用户报告“手机相机没有做色彩矫正”，先暂停该工具。
- 相机诊断：v3 rootfs 与 live 的
  `/usr/lib/aarch64-linux-gnu/spa-0.2/libcamera/libspa-libcamera.so` 是 Ubuntu 1.6.2
  133,472 B sha a8254a2d…，ldd 指 libcamera.so.0.7。`/usr/share/libcamera/ipa/softisp/`
  有 Nura imx689/imx586/imx471/s5k3m5/gc5035 YAML，libcamera0.8 也在，但 boot journal
  为 `libcamera v0.7.0`，五个相机全报 yaml not found → uncalibrated。v3 漏了
  `camera-spa` 修复（P2-CAMERA-TUNING 文档明确说 clean rootfs 仍需纳入）。
- 修复：在 rootfs `/root/probe-src` 放回 .work/pipewire-1.6.12，chroot 中
  `SKIP_DEPS=1 SRC_DIR=/root/probe-src BUILD_ROOT=/tmp/oneplus-userland-build-camera
  build-build-userland.sh camera-spa`，meson libcamera found 0.8.0；仅编/装
  libspa-libcamera.so 231,808 B sha 950c5c8e28beddcfa9d198db531cbe65b87383d260ce2e909941f85cfb37e46d，
  ldd libcamera.so.0.8/libcamera-base.so.0.8。旧 P2-CAMERA-TUNING live build sha 08ac5d68…
  （同为 231,808 B）；本次为 in-rootfs fresh build 950c…，不称字节相同。
- 先 live v3 热替换该 .so（备份旧 /tmp/p96-libspa-libcamera.so.old），
  `systemctl --user restart pipewire wireplumber`；日志立刻 libcamera v0.8.0 +
  五个 Using tuning file imx586/imx471/s5k3m5/imx689/gc5035.yaml。用户确认相机颜色正常。
- 另发现 v3 后来一次 boot 的 `oneplus-flathub-appstream.service` 卡满 300s→timeout→
  degraded；改 `build/device-files/oneplus-flathub-appstream.service` 为
  `ExecStart=-/usr/bin/timeout --kill-after=5s 60s /usr/bin/flatpak update --appstream -y`
  + TimeoutStartSec=90；live 1.9s 返回（No such ref 时也 success）、systemd running、
  search 仍可按内嵌 cache 用。一起纳入 v4。
- 组装 v4：先删 WSL images-v3 腾空间（D 的 v3 副本仍在），assemble 得
  raw sha 93235dd75081788f9121edd6d3a7b158130e63c9336253030abb438b451cc8e1
  / zst 3308e619…（1,547,935,246 B）/ sparse a97bfb3691af866b1970f88136f34255560d911de57543985979a09bddf8d32f
  （4,341,011,328 B）；e2fsck clean 107021 files / 1111879 blocks；删旧 D v3 zst/sparse
  后 copy v4 到 .work/p2-clean。
- 21:30 经由 WiFi SSH `systemctl --reboot-argument=bootloader reboot`，94s 后 fastboot；
  `fastboot -S 256M flash debian` v4 sparse 17/17 OK，73.281s，current-slot a，其他分区未动。
  fastboot reboot 后 USB 回；USB SSH 恢复本地 WiFi profile（不 baked）、resize2fs
  到 20971520 blocks（79G/4.2G/75G）。首次 boot：running/0 failed；camera plugin 950c…
  + v0.8 + 五个 tuning；sensor active light 85.8 lux/accel 0.981/0.306/9.787；
  Flathub search 正常，bounded timer 成功 17s/11.6MB；qbootctl OK。
- 第二次 cold boot（13:40:43Z 起，USB 50s 回，13:44:49Z running+mobile stable）：
  WiFi 自动 192.168.7.100/24；plugin 仍 950c… ldd 0.8；wireplumber+pipewire 日志
  libcamera v0.8.0 + 5 tuning；传感器六类 ssccli：accel 0.980/0.292/9.792、light
  82.6 lux、proximity FAR、gyro -0.944/0.336/0.777、mag 179.53/30.85/-33.30 μT、
  compass 280.04°；Flathub timer 成功 11s GPG summary+commit；search 仍 51.1；
  systemd running/0 failed；qbootctl success。v4 两次 boot 均通过。
- lock 更新 v4（previous_clean_candidate_v3 保留旧 hashes）；新增
  clean_candidate_rebuild.camera_spa（根因/编译/用户确认/两次 boot），flathub_bootstrap
  追加 timer timeout 修复；docs/README 全切到 v4。仍未 from-zero，仍未实际装 Flathub app。

## 2026-12-26 21:45–21:58 — Switch to Phosh 2.0（Android b → v4 a）适配并真机验证

- 用户之前问“可不可以做个 android 的系统切换工具”。旧仓库
  `dualboot-switch/switch-to-linux-android` 已有用户以前真机验证过的单向 APK：
  ColorOS b 用厂商 `update_engine_client --oplus_switch_slot` → Linux a。复制源码到
  `tools/switch-to-linux-android/` 并适配 v4：package 保持
  `org.oneplus8pro.switchtolinux`，label **Switch to Phosh**，versionCode 2 /
  versionName 2.0，输出 `out/switch-to-linux-android/SwitchToPhosh-2.0-debug.apk`
  （20,978B，sha256 3a3eb8b144b2b9a878689ca8f26519767202290c5f6c2180f86ebd5ab5081566）。
- 旧 APK 的 preflight 绑定 trixie `boot_a` 前缀 hash e7f03b8d…，不能用于 v4。从当前
  Phosh 读得 boot_a 前 22,831,104 B hash `6669623c0ec5bf77525899084206175ac4f143bd63a3a09048c9c4e410aca3d8`，
  dtbo_a 仍 e227e0c8…；更新 `switch-to-linux.sh` 常量、Ubuntu Phosh 文案与 UI。
  仍是同一已验证 vendor hook；没有 qbootctl/bootctl、没有直写 /dev、没有 INTERNET。
- helper fake tests `SWITCH HELPER TESTS PASS`；手动 aapt2/javac/d8/zipalign/apksigner
  构建通过（v2 签名，同一 debug keystore）。旧通用 dualboot-switch qbootctl -s 路径
  仍不启用（旧审计：会改 GPT/XBL，0.2.2 GUID bug）。
- 用已验证的外部 fastboot 路径进 Android：v4 Phosh → `systemctl --reboot-argument=
  bootloader reboot` → fastboot `set_active b`（slot-successful b 变 no，正常）→ adb
  出现；`ro.boot.slot_suffix=_b`、IN2020、ColorOS .190、virtual_ab=true、Magisk root
  uid=0、`update_engine_client --oplus_switch_slot` 存在。Android 启动完成后 ADB 一度
  消失（USB 仅 MIDI/MTP）；用户解锁并开 USB 调试后 ADB 恢复。`adb install -r` Success。
- App 首次 su 被拒（UI Root 不可用）；请用户到 Magisk 同意 Switch to Phosh 后，预检
  全 [OK] 并显示 PREFLIGHT_OK（截图 docs/P2-SWITCH-TOOL-ANDROID.png，uiautomator xml
  在 .work）。点击“切换并重启进入 Linux →”确认框，再点“切换并重启”。ADB 数秒断开，
  ~8s USB NCM 172.16.42.1 回。确认回 v4：state running/mobile stable、slot _a、
  qbootctl `SLOT _a: Marked boot successful`；plugin 950c… / libcamera0.8 五个 tuning、
  sensor active、Flathub search 51.1、bounded timer 36s 成功。**Android b → v4 a
  按钮方案真机通过**。
- 新增 `docs/P2-SWITCH-TOOL.md` 与 tracked 截图；README/status-summary/lock 记录。
  Linux→Android 仍 external fastboot set_active b；没有启用机内 qbootctl -s，无完整
  双向手机端工具。首次 APK 需 Magisk 授权；以后 boot_a/dtbo_a 变化必须更新 preflight hash。

## 2026-12-26 22:02–2026-12-27 09:35 — 真正 from-zero：新 P1 + 新内核 + 全 userland → v5

- 用户要求“更新表单，更新仓库，我们继续下一步”。先把 FEATURE-MATRIX 补到 v4
  相机/切换并提交 d5e6eeb；随后开始 from-zero。
- 新跟踪脚本：`build/p2-from-zero-build.sh`（总驱动：缺 P1 时跑 p1-rootfs，缺
  kernel 时跑 build-kernel，解包 P1→p2-rootfs-build→build-boot-img→build-dtbo→
  assemble）、`build/p2-rootfs-build.sh`（finalize→runtime-tools→runtime-packages→
  build-userland→overlay→local data→kernel/initramfs，带 step markers）、
  `build/install-kernel-into-rootfs.sh`、`build/build-boot-img.sh`、`build/build-dtbo.sh`；
  新增 `.github/workflows/build-full-candidate.yml`（未远程跑）。
- 新 P1：`wsl ... OUTDIR=/home/.../from-zero/p1 MODE=root TMPDIR=... p1-rootfs.sh
  ubuntu-resolute phosh`。第一次 22:05 失败：默认 /tmp 是 3.4G tmpfs，80 包新清单
  安装时 No space left；设 TMPDIR=ext4（from-zero/tmp）后重跑，2514.9107s 成功，
  tar 3,116,572,160 B sha b4bdae8c3fb62fa4a56b169725da2cbff8e4eb6888ed4dfa545d6f38c236db1c。
  from-zero 驱动现在默认 export TMPDIR=WORK_DIR/tmp。
- 新内核：build-kernel.sh 从 raw tar 重做 100 pmaports + 232 kernel patches，
  olddefconfig，-j4 编译，614 .ko.zst/401 dtb；kernelrelease 7.2.0，新 vmlinuz
  15,254,549 B sha 83e74e95…（旧 v4 7a0f…），config e96d210c…。uname 新：7.2.0 #114
  Sat Dec 26 22:47:22 CS 2026。
- userland 全量重编（从 .work/src 已验证 source cache）：libssc→iio→libqmi→
  ModemManager→libcamera→camera-spa→hexagonrpc→libfprint→81voltd→qsee→
  usb-signaller→NetworkManager。发现并修：
  1) pipefail 下 `strings|grep -q` 等导致 SIGPIPE exit141（编译已成功）→重定向文件后 grep，grep|head→sed；
  2) qsee 实际安装 /usr/sbin，检查原写 /usr/bin → 修；
  3) NetworkManager wwan 插件在 /usr/lib/aarch64-linux-gnu/NetworkManager/1.58.0/ → 修；
  4) Nura hexagonrpcd.pre-install 才创建 fastrpc 用户/组；source build 没有 → finalize-ubuntu-rootfs.sh 加强制创建，sensor tmpfiles 成功（604 seeded）；
  5) 本地 source cache 缺 pipewire-1.6.12（已补）、一次 git fetch 因 drvfs safe.directory 失败清空 libssc，从锁定 commit 0cf77b93 恢复 172 files；
  6) D:/from-zero 输出 `img2simg` 在 drvfs 卡 5min 0 字节 → 输出改 WSL 原生 ext4，再复制；D 旧 v4 copies 删除释放空间。
  `usb-signaller` 4,307,736 B sha 2b30…，camera-spa 231,808 B sha 950c…，与 v4 验证一致。
- 本地 from-zero 专有输入（不入 Git）：从 validated Nura rootfs raw debugfs 提取
  /usr/lib/firmware 483 files/273MB（a650_zap/gmu/sqe/adsp/slpi）；本地 voicecal/TA/
  sensor 注入（13 voice, gfp9608 7,033,563 B sha5467…，604 registry/100 JSON/9 sdsp/
  fac_cal）；从 v4 本地 rootfs seed 110MB /var/lib/flatpak。/tmp 的 Nura p2 ext4 已
  提取；本地 Nura fw dir=/home/.../from-zero/nura-firmware/firmware。ENABLE_OTA_FETCH=0。
- 新产物（WSL native from-zero/images；zst/sparse/boot/dtbo 拷到 D out/from-zero）：
  raw 8GiB sha f143bb90…；zst 1,554,438,068 B sha b623ba4a…；sparse 4,354,343,808 B
  sha 82d6140f…；boot.img 41,115,648 B sha 547fc213…（header v2，kernel 15,254,549，
  ramdisk 25,701,536 sha d8247195…，dtb 148,942，cmdline slot _a/root UUID；前缀
  acb245aabd…）；dtbo 272 B 78af…（生成，未刷）；e2fsck clean 110276 files /
  1114930 blocks。
- 刷机 2026-12-27 01:14Z：fastboot flash debian 17/17 OK 73.150s；flash boot_a
  boot.img OK（总 194s）；不碰 boot_b/dtbo/super/GPT/persist。重启 -> USB NCM
  ping 8s 回；systemd 到 running/mobile stable；WiFi 恢复（192.168.7.190），
  resize 到 20971520 blocks。第一次 boot：uname 7.2.0 #114 2026-12-26 22:47:22；
  boot_a 前缀 acb245…；camera v0.8 五 tuning；six sensor active；Flathub search
  可用；timer 在 WiFi 恢复前 no such ref（不 failed），恢复后手动 timer GPG 成功
  7s/11.7MB；qbootctl _a。
- 第二次 cold boot（01:24:13Z）：USB 19s 回；running/0 failed；WiFi 自动；timer
  自动成功；camera 五 tuning；六 sensors accel 0.739/-1.532/9.691、light91.8、
  FAR、gyro -0.933/0.421/0.773、mag262.94/64.65/28.42、compass285.04；Flathub
  search51.1；qbootctl _a。
- Switch to Phosh 更新：新 boot 前缀 acb245…（旧 6669623c… 失效），重建 2.1
  （versionCode3，APK 20978 B sha 7f68a590…，同 debug key/package），helper tests
  pass。fastboot set_active b -> Android b，用户再次允许 USB debugging 后安装 2.1，
  PREFLIGHT_OK（新 boot hash 全 OK）；点确认→ADB 消失/USB ping10s回→v5 slot a
  running/mobile stable；uname #114，boot prefix acb245…，dtbo e227…；camera/
  sensor/Flathub 仍正常；timer over WiFi 拉取成功。v5 留在 slot a。
- lock 更新 v5-from-zero（previous v4 hashes）：rootfs,boot,dtbo note,clean_candidate_
  rebuild.from_zero, validation from-zero first/second/roundtrip, android_switch_tool
  2.1, warnings；新增 docs/P2-FROM-ZERO.md；更新 README/STATUS/CLEAN banner/REPRO/
  CI/FEATURE-MATRIX/CAMERA-TUNING/SWITCH-TOOL/tool README/WORKLOG。
- **仍限**：GitHub Actions full-candidate 未远程跑；本地 from-zero 依赖 local-only
  firmware/voice/sensor/flatpak/WiFi；public ENABLE_OTA_FETCH=1 路径未验证；
  workflow 没接 NURA_FIRMWARE_DIR 获取；rootfs 仍含 build deps（1635 packages）；
  旧 live 音频/相机模式/通话/SMS/休眠/GNSS/蓝牙/指纹登记等未在 v5 全复测；
  Flathub app install/UI 与 sensor 动态行为未测。

## 2026-12-27 09:47–11:20 — 待机耗电根因与 v6 修复

- 用户报告：昨晚 v4 午夜 67%，今早 08:00 仅 6%（8h 掉 61%，~7.6%/h）。这是异常。
  先查 live：v5（刚刷）充电中 60/64%，`/sys/power/mem_sleep=[s2idle]`、gsettings
  battery timeout=900/suspend、**AC timeout 也 900/suspend**；`suspend_stats`
  success=0 fail=2 last_errno=-16；MHI0/MHI1/modem PCI wakeup 全 enabled。
- 查旧仓库 `oneplus8pro-trixie/docs/SLEEP.md`：SDX55 在 0002:01:00.0 的
  MHI/PCIe wake 每 2–4s 唤醒 SoC，s2idle 立即退出；旧 fix 是 `modem-wakeup-off`
  （禁 mhi0/mhi1/0002:01:00.0 wakeup），并记录 AC auto-suspend 会在充电时 EBUSY。
  旧 trixie R10 电源策略也明确 AC=关、battery=15min。v4 日志已被 v5 覆盖，所以
  对 v4 的归因是强匹配推断，不冒称有 v4 journal。
- 新 tracked：
  `build/device-files/modem-wakeup-off`（写 disabled）、
  `build/device-files/modem-wakeup-off.service`、
  `build/configure-mobian-power-policy.sh`（battery900 suspend、AC0，dconf 读回）;
  `apply-nura-device-overlay.sh` 安装 script/unit 并 link multi-user+sleep target；
  `p2-rootfs-build.sh` 新 step `07b-mobian-power-policy`。
- live v5 先安装服务并 `systemctl enable --now` → 三个 wakeup disabled；调 battery
  timeout=120、用户拔 USB（Discharging 62%）。**02:15:25Z systemd-logind 自己发起
  s2idle**（没有手动 suspend）；02:19:24 用户按电源键唤；持续 239 秒，success 0→1、
  fail 仍2（之前充电 EBUSY），电量62→62。醒来 oneplus-modem-resume-recover:
  02:19:29 no modem→restart MM，02:19:34 recreated，02:19:41 mobile connected。
  rtc alarm /sys wakealarm 回读空、RTC epoch 1970，不可靠；电源键唤成功。测后 restore
  live timeout=900。结论：真正睡住，不再数秒醒。
- 固化时发现 ordering 竞态：中间 v6（832b…/bba…，已废弃）冷启动后 mhi0/PCI
  wakeup 又 enabled。日志：modem-wakeup-off 早于 `oneplus-mhi-retry.service`
  （bootstrap 后00:32:59..02:43:31 unbind/rebind PCI完成 modem firmware load）会
  被驱动重新 enable。先加 After=bootstrap+ModemManager 仍被 mhi-retry 覆盖；最终
  unit 加 **After=oneplus-mhi-retry.service oneplus-modem-bootstrap.service
  ModemManager.service; Before=sleep.target; WantedBy=multi-user.target sleep.target**。
  重启 live 后冷启动到 running：三个 wakeup 全 disabled；service journal disabled 行在
  mhi-retry 之后。最终 unit sha148a4712…、script d71d0f83…、dconf ceae208d…。
- v6 重建同 from-zero rootfs（P1/内核/initrd 完全不变）只改电源文件；重新 assemble
  得到最终 raw 5997222b…、zstd 321d109c…(1,554,417,500B)、sparse 8dbd2455…
  (4,354,352,000B)，e2fsck 110280files/1114932blocks clean；boot.img 仍
  547fc213…、prefix acb245…、dtbo 未刷。拷贝 D out/from-zero 与 C 备份。
- 过程中 D 盘被 WSL VHDX 挤满至2.97GB（vhdx D:\WSL\Debian\ext4.vhdx），一次
  img2simg 返回 read-only；删除旧 WSL images-v5/中间 images、fstrim 后 shutdown，
  D 从2.97→19.78GB（回收空块），重新成功。旧 v5 hashes 保留于 lock
  previous_clean_candidate_v5。最终构建 output /home/.../from-zero/images 并复制 D。
- 最终刷：首次 -S256M flash 在 chunk10/17 `AdbWriteEndpointSync failed (22)`，
  fastboot 命令端点挂起，重插/重启USB皆无效；用户实体键重进 bootloader 后恢复。
  **-S128M** 完整重刷 debian 33/33 OK 78.596s，无 FAILED；未动 boot_a/dtbo。
  最终 v6 冷启到 running/mobile stable：failed空；wakeup 三者 disabled；battery900/
  suspend、AC0；服务 enabled。仍**未做整夜电量测量**，239s 实验在 live v5 同修复上。
- 取舍：禁 modem wake 后睡眠中来电/短信不能唤醒；resume 重启MM mobile IP 变化；
  AC 不自动挂起。v6 刷后无 WiFi 凭据，p92 restore 装回 profile 但热点 Xiaomi Pad 5
  不在范围 (`The Wi-Fi network could not be found`)，所以当前无 WiFi IP；USB NCM 正常。
  新增 docs/P2-STANDBY-POWER.md、lock v6/power_fix、README/STATUS/FEATURE/HARDWARE
  顶部；更新工作日志。待提交。

## 2026-12-27 11:24–11:40 — 存储清理（保留最终 v6，删历史调试）

- 用户要求“更新表单，更新仓库，保留最新数据，删除历史无用的调试数据，释放D盘C盘空间”。
- 清理前：C 可用46.17GB、D 可用6.74GB。D 的关键目标是 WSL `ext4.vhdx`（逻辑147.68GB，
  旧构建使其宿主占用大）；`from-zero`26GB、旧 p2-clean14GB、旧 p1 8.5GB、旧 kernel6.7GB、
  kernel-ci-test1.9GB、nura raw/sparse2.85GB、from-zero 的 P1 tar/rootfs/kernel-work 等；
  D `.work`1.274GB包含约650个旧脚本/日志/参考缓存。C 有 v6 重复副本5.54GB。
- 先验证再删：D `out/from-zero` 的 zst/sparse/boot/dtbo 哈希与 lock 一致；D/C 两份
  v6 全部同名文件逐一 SHA 相等；`zstd -dc D/out/...img.zst | sha256sum` = raw
  `5997222b…`（删除 WSL raw 前确认可无损还原）。
- WSL 清理：先把 `p2-clean/rootfs/var/lib/flatpak` 复制为 `from-zero/flatpak-state`
  （110MB，最新 AppStream seed，旧 FLATPAK_STATE_DIR 不再存在）；保留
  from-zero/nura-firmware273MB、kernel-out142MB、rootfs-state markers、p92-local-wifi8KB。
  删除 from-zero/images9.7G、rootfs4.3G、kernel-work6.7G、p1 tar3.0G、libssc-restore2.6M、
  nura-p2-root.ext4 1.33G；删除旧 p2-clean14G/p1 8.5G/kernel6.7G/kernel-ci-test1.9G/
  kernel-out-test/nura-rootfs raw1.84G+sparse1.01G。WSL workspace 59G→524MB。
  然后 fstrim -av（896.9GiB trimmed）+ wsl --shutdown 让 sparse VHDX 回收宿主块。
- D `.work`：保留 `src`450.8MB（源码准备树）、`android-vendor-config`7.8MB、
  `p92-local-sensors`2MB 与手机备份路径；删除其余650项0.885GB（p98/p99日志、旧
  nura-install-ref/pmaports/p1/pipewire/stevia等）。
- C：删除重复目录 `C:\Users\xiany\OnePlus8Pro-Phosh-v6-artifacts`（7文件5.54GB，已逐
  文件确认与D相等）；手机备份 `Desktop\...\phone-firmware.tar` 未动。
- 结果：C 51.68GB available（+5.51GB）；D 50.40GB available（+43.66GB，已含 shutdown）。
  WSL VHDX logical还147.68GB但宿主占用块已回收。D `D:\oneplus8pro-snapshots`27.6GB是旧
  外部参考快照，未动（不是本轮 repo scratch）。旧 v4/v5 artifacts已删，只保留 hashes/docs。
- 更新 `out/from-zero/SHA256SUMS` 为相对路径且只列实际保留的 zst/sparse/boot/dtbo；
  raw hash 以注释/doc/lock 保留（`zstd -d`还原）。BUILD-INFO/paths 加清理注记。
  新增 docs/P2-STORAGE-CLEANUP.md；README/STATUS/FROM-ZERO/STANDBY顶部；lock
  rootfs.raw_file=null + raw_recovery + storage_cleanup + warnings，prev v4/v5标记
  artifacts removed。待提交。

## 2026-12-27 11:40–12:05 — 用本地 Nura 文件安装 Waydroid（live v6）

- 用户要求按本地目录 `C:\Users\xiany\Downloads\oneplus-instantnoodlep-nura-unofficial-main`
  安装 Waydroid。目录含 `lineage-20.0-20260927-VANILLA-waydroid_arm64-system.zip`(912,267,974B)
  与 `...MAINLINE...vendor.zip`(147,678,746B)，SHA-256 分别 5fb8179e…/20a49c11…；
  原 SHA256SUMS 不含这两个，本地实算记录在 PROVENANCE §6。zip 内分别 system.img/vendor.img。
- 连接：WiFi DHCP IP 变动，先 mDNS 找；后来用 USB。USB NCM 重新枚举/使用前需
  usb-signaller Developer mode；本次 USB 连上后 Ping172.16.42.1、SSH 可用。首次 WiFi
  scp 624MB system zip 太慢后取消；改用 USB scp 传完两包并手机端 sha256sum/unzip -t 通过。
- **先发现 rootfs 只有7.8G/2.6G可用**（v6 最终刷后未运行 resize）：`resize2fs /dev/sda23`
  →79G(20971520块)，72G可用后才安装。
- 添加官方 repo.waydro.id key `/usr/share/keyrings/waydroid.gpg` + source
  `/etc/apt/sources.list.d/waydroid.list` 的 `resolute main`；apt update 后
  `apt-get install -y --no-install-recommends waydroid` = waydroid1.6.3官方repo、
  python3-gbinder1.3.1、libgbinder1.1.45、libglibutil1.0.80、lxc1:6.0.6-1（7包）。
  首次写 source 用 echo|sudo tee 被封装 sudo 吃掉 stdin，文件不正确；改用临时文件
  printf+sudo install 修正。Ubuntu自带apt无waydroid包。
- 解压两 img 到 `/etc/waydroid-extra/images`（2.3G；system sha ba4da288…、vendor
  sha c5371756…），`sudo waydroid init -f` rc=0，因预装路径被识别，配置
  images_path=/etc/waydroid-extra/images、vendor_type=MAINLINE、system_ota=None、
  vendor_ota=None、binder_protocol=aidl3；无 OTA 下载。内核7.2 binder IPC y + binder
  devices、PSI/MEMCG/NS均有；无 binderfs/ashmem，但启动时会 chmod666 binder节点并
  memfd 路径工作。System/Container先重启 container service再启动session。
- 测试的 `timeout12 waydroid session start` 确实启动LXC RUNNING但12s后超时被查杀，
  status回STOPPED；改用 setsid 后台常驻后：Session RUNNING / Container RUNNING /
  Vendor MAINLINE / IP192.168.240.112 / session user mobian / Wayland wayland-0；
  session log “Android with user 0 is ready”；sys.boot_completed=1、Android13、
  model OnePlus 8 Pro、lxc-start pid12371。Phoc 曾提示 Could not find application for
  app-id 'waydroid.android'（desktop app-id匹配警告，不妨碍显示）。
- `waydroid show-full-ui` 在 mobian环境执行后 grim(apt装1.4.0，15KB)截图：先 Android13
  锁屏(P2-WAYDROID.png)，swipe解锁后应用抽屉(P2-WAYDROID-APPS.png，含误点相机产生
  “未发现设备上的相机” toast—Waydroid无相机直通，正常限制)。pkg配置 VANILLA无GAPPS。
  截图存docs并复制到主机；手机暂存zip与截图清理，rootfs79G用7.6G/剩72G。
- 网络：Android eth0 192.168.240.112/24；ping 192.168.240.1 OK、ping8.8.8.8 OK
  (113ms)；curl -I http://example.com 返回 Cloudflare 响应头（1.1.1.1 ICMP过滤，不是
  网络故障）。waydroid-container.service enabled/active，lxc进程。
- 限：**安装只在live v6 rootfs，不在D盘v6镜像**；重刷会丢，需重跑 docs/P2-WAYDROID.md。
  未做安装后reboot复验；session是用SSH setsid启动，正常可从Phosh Waydroid.desktop打开。
  没改boot/kernel。新增docs/P2-WAYDROID.md、两张截图、README/STATUS/FEATURE-MATRIX
  F3/WORKLOG/PROVENANCE/lock waydroid_local_install+current_device_state+warning。

## 2026-12-27 12:05 起 — Waydroid 相机调研停止、项目收尾与维护交接

- 用户问 Waydroid 能否访问相机、有无实现方案。只读排查确认当前不能：
  `cameraserver` 与 `android.hardware.camera.provider@2.7-external-service` 在运行，
  `ro.hardware.camera=v4l2`，但 `dumpsys media.camera` 为 **0 camera devices**；
  Aperture CameraX 日志 `No available camera can be found`。容器可见的
  `/dev/video0..15` 是 Qualcomm CAMSS 节点，不是 external provider 可枚举的 UVC；
  宿主没有 `v4l2loopback` 模块，内核配置也无 `CONFIG_MEDIA_TEST_SUPPORT`。
- 调研过的候选（未实施、未验证交付）：宿主 libcamera → MJPEG HTTP/RTSP 给 Android
  浏览器/支持 IP 摄像头的 App 预览（不是系统 Camera2）；或编译加载 v4l2loopback
  并用 ARM 定制 external provider/gralloc overlay 发布虚拟前/后摄（开源参考实现构建
  脚本原写死 x86，本机 `/dev/video10` 还被 CAMSS 节点占用，需要移植与适配）。
  没有改内核/模块、宿主采集链路、Waydroid provider/overlay/XML 或镜像，没有新增 APK。
- 用户明确**不做 Waydroid 相机，项目目标完成、收尾**；以后设备有问题再反馈修复、
  更新仓库。临时探针/日志已清理；在只读相机调查结束后、设备空闲时最后读到 Waydroid
  `Session RUNNING / Container FROZEN`（配置 `suspend_action=freeze`），未再验收 UI 恢复；
  安装验收时的双 RUNNING 记录保留为当时实测。
- 收尾整理：新增 [PROJECT-CLOSURE.md](PROJECT-CLOSURE.md)（最终交付/文件位置/live 状态/
  停止项/验收边界/维护方式）；在 README、STATUS、FEATURE-MATRIX、P2-WAYDROID、
  WORKLOG 与 `config/p2-candidate.lock.json` 记录收尾。清除生成的 Python `__pycache__`；
  `.work` 顶层只留 `src`、`android-vendor-config`、`p92-local-sensors` 三个本地输入。
  未再改手机、boot 或 `out/from-zero`；最终 v6 四文件与 manifests 保留在 D 盘唯一副本；
  收尾时复算四个产物 SHA-256，全部与 `SHA256SUMS` 相等。

## 2026-12-27 12:41–13:30 — 收尾后追加：Phosh AMS678 分辨率切换工具

- 用户问新项目能否也做旧 trixie 的 R10 分辨率选择器；确认旧实现是 KDE KCM
  （`kscreen-doctor` + `/etc/modprobe.d`），改成 Phosh GTK4/Adwaita 独立应用。
  当前内核源码 `reference/nura/kernel-patches/0002-...` 已有 `module_param(mode,uint,0444)`，
  四模式 0/1=1080x2376@60/120，2/3=1440x3168@60/120；相机/其他功能无关。
- 关键发现：当前 Ubuntu initrd 在 3.53s 已加载/ probe 面板模块，EXT4 root mount 3.53s
  之后；所以只有 modprobe.d 不会在下次启动生效（与本机 Android boot.img 嵌入 initrd
  有关）。用户确认选择“全功能 + 一次性更新 boot”。Phosh 当前缩放的持久方法是
  `/etc/phosh/phoc.ini` `[output:DSI-1] scale`（`phosh-session` 存在 /etc 文件时优先），
  runtime 可读 `org.gnome.Mutter.DisplayConfig.GetCurrentState`；不需要 gsettings
  scaling-factor。当前 /etc 文件不存在、DSI-1 1440x3168@120 scale3.0。
- 新增 `tools/ams678-resolution-switcher/`：`ams678-resolution-switcher`（GTK4/Adw），
  `ams678-mode-helper`（stdlib、固定路径校验、原子写、备份 JSON、history、reboot），
  desktop entry，sudoers，`initramfs/ams678-mode-hook`、`ams678-mode-local-bottom`、
  `ams678-defer.conf`；`build/apply-nura-device-overlay.sh` 安装。应用自动读状态，
  1080/1440 跨档设推荐缩放2/3，仅改刷新率保留现有缩放；首次应用保存原始 mode/scale/
  phoc.ini 并支持恢复；sudo -n 只允许 helper。新增 13 项 helper 单测全部通过。
- initrd 方案：hook 把模块、blacklist 和 local-bottom 脚本加入 initrd；脚本必须放
  `/etc/initramfs-tools/scripts/local-bottom/` 并带 prereqs 函数，否则 get_source 会跳过，
  ORDER 不含它（实际踩到并修正）。第一版 boot 用 blacklist 后显式 `modprobe mode=1`
  仍被 modprobe 忽略，udev 于 root 阶段用 mode3 补载；日志 requested1 / driver3。
  修正版在 local-bottom 删除 **initrd 内** `/etc/modprobe.d/ams678-defer.conf` 后显式加载。
- 当前内核/DTB/cmdline 不变，仅新 initrd（`81507372…`,25,950,924B）重组 boot：
  `720a9e6d…`（41,365,504B，boot_a 前缀 `e7dadde3…`）；原 boot `547fc213…`/前缀
  `acb245…` 备份在 `.work/ams678-boot/`（含刷前整 boot_a 96MB 备份）。通过 root 写
  `/dev/disk/by-partlabel/boot_a` 后读回 hash=720a…；多次重启成功。
- 实测（每次真正重启，systemd 0 failed）：初始无配置→mode3 1440@120 scale3；
  helper apply mode1 --scale2 --current-scale3 → `using mode 1080x2376@120` 且
  DisplayConfig 1080x2376@120/scale2.0；apply mode0 不带 scale → `using mode
  1080x2376@60`、scale仍2.0；apply mode2 --scale3 → `using mode1440x3168@60`、
  scale3.0；helper restore → 两文件删除、重启后 `using mode1440x3168@120`、scale3.0。
  每 boot 日志顺序 EXT4 mount→`ams678-mode: ... from rootfs mode=N`→driver `using mode`。
  恢复后 `running=3 configured=3 mode_file_present=false phoc_scale=null backup_present=true`。
- 首次尝试与后续走 DHCP/WiFi 不稳时用户帮助：发现新 IP .36/.66/.40 随机变化且 USB 断开；
  用户连 USB 后固定 172.16.42.1 调试。最终测试结束手机在 Phosh slot a、默认 mode3，
  USB NCM 正常；WiFi `192.168.7.82`（动态）。Waydroid 本次未复测。
- Switch to Phosh 更新 2.2：asset EXPECT_BOOT 改 `e7dad…`；versionCode 4/name 2.2，
  APK `out/switch-to-linux-android/SwitchToPhosh-2.2-debug.apk` 20,978B sha
  `d24635b6…`。从 Phosh systemctl --reboot-argument=bootloader → fastboot set_active b →
  Android b；adb install -r Success；UI dump 有 PREFLIGHT_OK 及 boot_a hash OK；通过
  adb input 点按钮/确认（13:29:03），13:29:38 USB ping 回，slot a Phosh 正常启动，
  新 boot local-bottom from rootfs mode=3 → using1440x3168@120，0 failed。旧 2.0/2.1
  APK 移到 `.work/ams678-boot/superseded-switch-apks/`，out 只留2.2。
- 产物：D `out/from-zero/boot.img` 已替换为新 boot，SHA256SUMS/BUILD-INFO 更新；
  zst/sparse rootfs 未重打（仍 v6 原 rootfs，不含 app/helper/hook；新 boot 默认 fallback
  mode3 兼容旧 rootfs）。live rootfs 已安装 app/helper/hook；最终 redeploy 修正后的 UI
  逻辑并启动确认进程无报错。文档截图存 docs/P2-RESOLUTION-SELECTOR.png（300603B，
  sha e1c2e0ce…，首次启动1440 UI）。新增 docs/P2-RESOLUTION-SWITCHER.md，更新 README/
  STATUS/FEATURE-MATRIX/CLOSURE/SWITCH-TOOL/switch README/WORKLOG/lock。

## 2026-12-27 13:50–14:55 — 收尾后修复：主摄对焦/镜头疯狂抖动（DSP/OIS gyro）

- 用户两次复现切主摄后对焦模组疯狂抖动；AF debug 显示主摄 `4000x3000-BGGR-10-CSI2P`
  约每 1–3 s `Sharpness changed ... rescanning`、镜头在 0–2000+ 间来回；AK7375 I2C
  无错误。先开启 user pipewire/wireplumber `LIBCAMERA_LOG_LEVELS=IPASoftAf:DEBUG`。
- 深查发现主摄开着时 OIS I2C `20-0024` active，但 ois-gyro 无 `ssccli` 子进程；
  手动 gyro 报 `SSC QMI Service not found`。三个 remoteproc slpi/cdsp/adsp 均 offline，
  `/dev/fastrpc-*` 不存在，hexagonrpcd-sdsp/iio-sensor-proxy 等因 Condition 被跳过；
  `systemctl --failed` 为空因此起初容易被忽略。
- 对比 `.work/ams678-boot/{old,new}/ramdisk`：新 AMS678 initrd 比原 v6 多出
  `qcom_q6v5_pas`、`qcom_q6v5`、`qcom_common`、`qcom_pil_info` 四模块。新 initrd
  3.757s probe 时固件不可见，slpi/cdsp/adsp 的 `request_firmware` 全 -2；root 的
  dsp-firmware 只是复制 firmware，无重试。原 v6 initrd 无这些模块，root udev 在
  dsp-firmware 后加载所以正常。故障链：新 initrd 预加载驱动→probe -2→SLPI offline/
  无 fastrpc/QMI→无 OIS gyro→主摄镜头/对焦抖动；不是 AF tuning 或 AK7375。
- 14:33 在 live 手动 `modprobe -r qcom_q6v5_pas && modprobe qcom_q6v5_pas`（此时
  dsp-firmware 已复制固件）：slpi/adsp running，start hexagonrpcd-sdsp 后
  `ssccli --sensor accelerometer/gyroscope` rc=0；用户开主摄后 20-0024 active，
  ois-gyro 出现 `ssccli --sensor gyroscope --timeout 86400` 常驻子进程，用户确认
  “已修复，计入仓库”。临时 modprobe 重启失效，故必须固化。
- 新增 `build/device-files/oneplus-remoteproc-retry`（0755）和
  `build/device-files/dsp-firmware-remoteproc-retry.conf`，overlay 安装到
  `/usr/local/sbin/oneplus-remoteproc-retry` 与
  `/etc/systemd/system/dsp-firmware.service.d/10-remoteproc-retry.conf`（ExecStartPost）。
  脚本仅在 slpi 存在/offline 且 updates slpi.mbn 存在时卸载并重载 qcom_q6v5_pas，
  最多等 20s 到 running 且 `/dev/fastrpc-sdsp`；无 qcom 模块或 slpi 已 running 时
  不碰驱动。此顺序复用既有 dsp-firmware 的 Before=systemd-udev-trigger。
- 踩坑：第一版还检查 `updates/postmarketos/adsp.mbn`，但本机 ADSP 固件实际在
  `postmarketos/adsp.mbn`，导致 14:39 冷启动脚本提前退出仍 offline；改为只以
  slpi.mbn 为门槛，重装后 14:43 再重启。
- 最终冷启动 boot id `50302a26-f0a9-495b-9e6f-2e575017d9c3`：14:44:53 dsp-firmware
  journal 自动记录 retry“SLPI is offline after the initramfs probe; reloading
  qcom_q6v5_pas” → 1s 后“SLPI is running and /dev/fastrpc-sdsp is ready”；
  slpi/cdsp/adsp 全部 running，/dev/fastrpc-{sdsp,adsp,cdsp,cdsp-secure} 在；
  hexagonrpcd-sdsp active running（enabled）、iio-sensor-proxy active、ois-gyro active。
  ssccli accel `1.0285/0.3783/9.8110 m/s²`、gyro `-0.9517/0.4459/0.7453 m/s`，rc=0。
- 用户冷启动后于 14:50 自行开相机复测，答复“我已自己验证，没问题”。AF debug 下
  12s 内仍有 5 次按阈值 `Sharpness changed ... rescanning`（lens 930→960→909→895→1114），
  但物理剧烈抖动已消失；本轮不改 AF tuning，文档诚实保留该残余。
- 14:46/14:55 最终 `systemctl is-system-running=running`、failed units 0；当前
  `/etc/ams678-mode=1`、phoc scale=2 是用户 13:47 history `apply 1 scale=2` 所设，
  本轮未改。已删除两个 99-af-debug.conf drop-in 并 daemon-reload/restart
  pipewire+wireplumber；active，新进程环境无 LIBCAMERA_LOG_LEVELS。
- **未改 boot.img/initrd/内核/DTB/cmdline/Switch APK**：hash 仍
  `720a9e6da06225fa0f1212c5c41723975585c4c8bb26296fbd8c1c065d268241`（41,365,504 B），
  Switch to Phosh 2.2 仍匹配。新增修复只在 live rootfs 和 build overlay，未重打 D 的
  zst/sparse rootfs，因此旧产物不含修复，重刷后需重跑 overlay/from-zero。
  新增 docs/P2-CAMERA-FOCUS-JITTER.md；更新 README/STATUS/FEATURE-MATRIX/
  CAMERA-TUNING/RESOLUTION-SWITCHER/WORKLOG/lock。

## 2026-12-27 19:08–19:28 — 诊断：glmark2 只跑第一个场景后退出（glmark2-x11/XWayland）

- 用户给出 192.168.7.196（mDNS `oneplus8pro.local`），报告终端运行 `glmark2` 有问题；
  经确认现象是只跑第一个场景就退出。`.bash_history` 显示 `sudo apt install glmark2`
  后执行 `glmark2`；实际 `dpkg -l` 只有 `glmark2-x11 2023.01+dfsg-3` +
  `glmark2-data`，未装 Wayland flavor；apt 没有 `glmark2` 总包候选。
- 在用户 Wayland session 复现：`GL_VENDOR freedreno / FD650 / Mesa 26.0.3`，原
  `/usr/bin/glmark2` 只打印 `[build] use-vbo=false: FPS:475` 后 `Score:474`，
  约1秒 rc=0；多次同样只一项。`--validate` 也只输出第一项 Failure。内核无 GPU
  hangcheck/lockup/adreno fault/SMMU fault，温度内存正常；不是 GPU/性能问题。
- 根因：X11 flavor 的 `NativeStateX11::should_quit()` 把任何 X ClientMessage 都当
  `WM_DELETE_WINDOW`，Phoc XWayland 发送其它 ClientMessage 后它在首场景结束循环。
  glmark2 上游 issue #207 同症状；PR #224 检查 `WM_DELETE_WINDOW` atom 但未合并。
- 验证：从 apt 下载解包 `glmark2-wayland` 到 /tmp 对照，显式三项可连续完成；16s
  原生 Wayland 运行到第二项。随后 live 安装 `glmark2-wayland 2023.01+dfsg-3`
  （原 x11 保留），创建 `/usr/local/bin/glmark2` 0755 283B wrapper
  `exec /usr/bin/glmark2-wayland "$@"`（sha `63b41554…`；PATH /usr/local/bin 优先）。
  原 terminal 的 bash 路径 cache 要 `hash -r` 或新开 terminal；也可直接
  `glmark2-wayland`；直接调 `/usr/bin/glmark2` 仍是 X11 问题。
- 新 SSH shell `command -v glmark2=/usr/local/bin/glmark2`；16s 测到
  use-vbo=false FPS1380 与 use-vbo=true FPS1350。**完整默认运行 19:22:02→19:27:35
  rc=0，33 个 benchmark_lines，Score1126**；无 GPU fault，最终 systemd running、
  0 failed。全 log 在手机 /tmp/p101-glmark-full.out。
- 附带：`glmark2-wayland --validate` 能枚举33项但很多 `Validation: Failure`
  （少量 Unknown），与首场景退出不是同一问题，本轮不改 Mesa/不声称 validate 通过。
- 不改 boot/内核/驱动/镜像；glmark2 是 live 基准工具，apt包和 wrapper 不在 from-zero
  rootfs/overlay。新增 docs/P2-GLMARK2.md；更新 README/STATUS/WORKLOG/lock。
  仓库根目录用户另放的未跟踪 `Magisk-v31.1.apk` 未纳入本次提交。

## 2026-12-27 20:35–21:22 — 外接 USB 相机 UVC 与 AR9271 monitor 支持

- 用户插入 Trust HDH Webcam USB（145f:02ec，UVC 1.00）和 USB hub 下的
  Qualcomm AR9271（0cf3:9271，UB91）。当前 7.2.0 原内核
  `# CONFIG_MEDIA_USB_SUPPORT is not set`、`# CONFIG_ATH9K_HTC is not set`，
  无 uvcvideo/ath9k_htc 模块，也无 htc_9271 固件；不是 App/iw 用法问题。
- 用户侧 hub 05e3:0606 实际全速 12M（相机和网卡下游均 full-speed）。该链路下
  UVC 可绑定但 `ffmpeg` 只报 160x120（UVC non-compliance 将 payload 降到
  956）；AR9271 probe 报 `Device endpoint numbers are not the expected ones`
  （全速 EP4 为 bulk，不是高速配置的 interrupt）。直连 480M 后两者都正常枚举。
- 采用模块-only 不改 boot：用仓库锁定 tar/232 补丁 PREPARE_ONLY=1 展开，保留原
  `.config.before-p103`；启用 `MEDIA_USB_SUPPORT=y`、`USB_VIDEO_CLASS=m`、
  `ATH9K_HTC=m`，olddefconfig 解析出 `UVC_COMMON=m`、
  `VIDEOBUF2_VMALLOC=m`、`ATH9K_HW=m`、`ATH9K_COMMON=m`。只加载了这些缺失 .ko
  到 `/lib/modules/7.2.0/extra/p103/`（未覆盖其它 videobuf2），`depmod -a 7.2.0`，
  `modprobe -R` 可解析。六个 sha256：uvcvideo 76eef673…；uvc 34d46b1b…；
  videobuf2-vmalloc f760b28b…；ath9k_hw 1f18e964…；ath9k_common 3f8b757d…；
  ath9k_htc 28220a73…（完整值见 docs/P2-USB-UVC-AR9271.md）。未签名但
  SIG_FORCE 未开，taint=12288；以后更新内核需重新编译匹配模块。
- 已 apt 安装 firmware-ath9k-htc 1.4.0-108-gd856466+dfsg1-1.4，含
  htc_9271-1.4.0.fw 51008B。高速直连时 FW Version1.4、HTC 33 credits、
  `ieee80211 phy…: Atheros AR9271 Rev:1`。源码未改：ath9k_htc 的
  interface_modes 自身没写 monitor，但 mac80211 `net/mac80211/main.c`
  注册时无条件加 BIT(NL80211_IFTYPE_MONITOR)，wiphy info 实际列出 monitor。
- UVC：12M 下 Snapshot 已选 `HDH Webcam USB (V4L2)`，wpctl 见
  `org.gnome.Snapshot` 的 `HDH Webcam USB:capture_1 [active]`；ffmpeg 160x120
  JPEG。480M 直连时 `/dev/video16` 枚举 MJPEG/YUYV 最高 1920x1080，取到
  1280x720 MJPEG（rc0，12184B；重测 11127B），画面极暗但文件有效。
- Monitor 真机验证：`nmcli managed no` → down → `iw dev wlx24ec99a71e4d set
  type monitor` rc0 → up → set freq 2437 rc0；iw 显示 monitor/channel6，
  `/sys/class/net/.../type=803`。独立 AF_PACKET raw socket 21:07:58–21:08:06
  8 秒抓到 **6494 帧 / 467535B，bad_radiotap=0，231 beacon、17 BSSID**（并有
  data/CTS/RTS/BlockAck 等），然后恢复 managed rc0。此前 `iw phy phy2 info`
  的 Supported interface modes 明列 monitor。抓包脚本见 ignored .work。
- 链路不稳：直接插 AR9271 除成功窗口外多次 error -71/`Cannot enable. Maybe
  the USB cable is bad?`/`Failed to initialize the device`，并见 qcom pmic-typec
  `vbus vsafe5v fail`；两次重启期间网卡掉线。不是缺 monitor 补丁；建议带供电
  的 480M 高速 hub（当前 12M hub 不够）。
- 冷启动 1（21:08:29 发出，boot id 42741a42…，IP .131）：六模块哈希保留；
  udev 启动时自动加载 ath9k_htc 并传固件（网卡反复掉）。随后插相机，
  uvcvideo 热插拔自动加载、绑定 /dev/video16、480M 取 720p 成功。
- **重启暴露独立桌面问题并已恢复**：boot1 无 Phosh，查
  `/etc/systemd/system/display-manager.service -> /lib/systemd/system/gdm3.service`
  （mtime20:01:12），而 gdm3 自 12-26 23:24 已 mask。apt history 显示
  19:55:56–20:01:37 用户侧 `apt dist-upgrade`（不是本轮 20:51:25 的固件安装）
  重指了别名，原 greetd 一直运行至该次重启。已 `ln -sfn
  /usr/lib/systemd/system/greetd.service …` + daemon-reload + start，phoc/phosh
  恢复；第二次冷启动（21:16:29 发出，boot id 6c316bc6…，IP .234）确认
  greetd/phoc/phosh/wayland-0 自动起来，system-level running/0 failed。
  systemd --user 仍 degraded 唯一 calls-daemon 因 gnome-calls 不认 --daemon
  （既有版本不匹配，D-Bus 已正常激活 org.gnome.Calls，本轮未改）。
- 第二次冷启动相机仍在 480M 口：启动 dmesg 见 uvcvideo Found UVC 1.00/
  usbcore registered；`lsmod` 与六模块 sha 不变；21:20 再取 1280x720 rc0。
  GSettings last-camera-id 已再次设为 `HDH Webcam USB (V4L2)` 并通过
  `grim` 确认可截屏（锁屏待用户输入密码）；未解锁，未留 Snapshot 进程。
- 仓库持久化只改 build/build-kernel.sh（olddefconfig 前启用三符号 + 解析断言）
  和 config/packages/phosh.list（firmware-ath9k-htc）。没有重跑全量内核或
  from-zero rootfs；live 是同源模块-only 验证。原有 v6 zst/sparse/boot 未重打；
  `out/from-zero/boot.img` 仍 sha 720a9e6d…。新增 docs/P2-USB-UVC-AR9271.md；
  更新 README/STATUS/WORKLOG/lock；未动用户未跟踪 Magisk-v31.1.apk。

## 2026-12-27 21:40 — 换新 Type-C USB 转接头：AR9271 直连稳定，GNOME 设置可选

- 用户反馈已换新的 Type-C USB 转接头直连，要求复查。21:40:16 首查：
  `lsusb -t` 为 `Driver=ath9k_htc, 480M`（Bus003 Dev006），dmesg 成功
  `HTC initialized with 33 credits`、`FW Version: 1.4`、
  `ieee80211 phy27: Atheros AR9271 Rev:1`，接口 `wlx24ec99a71e4d` type managed。
- NetworkManager 显示 `wlx24ec99a71e4d:wifi:disconnected`；`nmcli ...
  dev wifi list ifname wlx... --rescan yes` 实际扫到 Xiaomi Pad 5、703、404、
  ChinaNet-Rkjp、CMCC 等 SSID，扫描后接口仍在。21:41:30与21:41:39复查仍在线，
  dmesg 无新的 error -71 / HTC timeout / disconnect；`iw phy phy27 info` 的
  Supported interface modes 再确认含 monitor。
- **系统设置实测：** 用带 `XDG_CURRENT_DESKTOP=GNOME` 的 mobian 用户会话打开
  `gnome-control-center wifi`（首次没带环境变量只报仅支持 GNOME/Unity，是启动
  环境问题），截图 `.work/p104-settings-wifi.png`。页面顶部有 **Qualcomm
  QCA6390** 与 **Qualcomm Atheros AR9271** 两个网卡切换按钮，当前为 AR9271，
  下方列出可见网络。即从系统设置里可直接选 USB 无线网卡，和 Pad 上 wifi2 同类；
  本轮未在 UI 输入 Wi-Fi 密码连接（无凭据），扫描/被 NM 登记已验证。
- 结论修正：此前反复 error -71/Service connection timeout/vbus 失败来自旧
  Type-C 转接头/线缆链路，不是网卡、ath9k_htc 或 monitor 缺陷；新转接头直连
  到检查结束约 1.5 分钟持续正常（未做长时间 soak）。最初那个 12M hub 的端点
  问题仍然成立。更新 README/STATUS/WORKLOG/lock；无新代码/boot 改动，未动
  Magisk-v31.1.apk。

## 2026-12-27 21:45–21:50 — 内置相机调色再次丢失：apt 覆盖 camera-spa，恢复并加 dpkg-divert

- 用户报告“设备自己的相机调色出现丢失”。截屏见 Snapshot 预览全黑，且
  `org.gnome.Snapshot last-camera-id` 一度是 Color Filter Camera、随后
  Telephoto/Main Camera（用户切换）。查实不是硬件、tuning YAML 或 USB 导致。
- 根因：19:55:56–20:01:37 用户侧 `apt dist-upgrade` 在 **19:57:22** 重装
  `/usr/lib/aarch64-linux-gnu/spa-0.2/libcamera/libspa-libcamera.so`：当前
  133,472 B，sha256 `2ab1ccc5…`，`ldd` 链接 libcamera.so.0.7/base 0.7；
  `dpkg -V` 认为与 `libspa-0.2-libcamera 1.6.2-1ubuntu1.3` 一致。21:18 的
  journal 两个服务均 `libcamera v0.7.0`，imx689/imx471/s5k3m5/imx586/gc5035
  全部 `falling back to .../ipa/simple/uncalibrated.yaml`；五个 tuning YAML 仍在。
- 从仓库 v6 `out/from-zero/ubuntu-resolute-phosh.sparse.img` 用 `simg2img` 转
  `/root/p105-rootfs-v6.raw`（8GiB，WSL），`debugfs dump` inode14107 的插件：
  231,808 B、sha256 **950c5c8e28beddcfa9d198db531cbe65b87383d260ce2e909941f85cfb37e46d**，
  `readelf -d` NEEDED `libcamera.so.0.8` / `libcamera-base.so.0.8`。scp 到手机
  `/tmp/p105-libspa-libcamera.so` 后复核 sha。
- 备份到 `/var/backups/p105/`：apt 0.7 原插件 `libspa-libcamera.so.apt-0.7`
  （2ab1ccc5…）与 0.8 插件 `libspa-libcamera.so.camera-spa-0.8`（950c5c8e…）。
  对插件路径执行 `dpkg-divert --local --rename --add`，apt 文件移至同目录
  `.so.distrib`（2ab1ccc5…）；install -m755 恢复 0.8 插件到原路径，sha/ldd
  确认。以后 apt 重装会写 `.distrib`，不再覆盖调色插件。
- 关闭 Snapshot，`systemctl --user restart pipewire wireplumber`（mobian），两者
  active。21:48:40–42 journal：两服务 **libcamera v0.8.0**，五个相机均
  `Using tuning file /usr/share/libcamera/ipa/softisp/{imx689,imx471,s5k3m5,
  imx586,gc5035}.yaml`；旧的 colourGains/offsets warning 是前文已知 tuning 状态，
  不再有 uncalibrated fallback。
- 重开 Snapshot（last-camera-id Main Camera）：`wpctl` stream `input_1 <
  imx689:capture_1 [active]>`；截图 `.work/p105-camera-after-fix.png` 可见红箱、
  紫书、黄书封面等颜色恢复（不再全黑/未校准）。尚未收到用户主观确认。
- 仓库改动：`build/build-userland.sh` 的 build_camera_spa 在 install 前确保
  `dpkg-divert --local --rename --add "$so"`，以后 from-zero 构建带防覆盖；
  更新 docs/P2-CAMERA-TUNING.md、README、STATUS、WORKLOG、lock。未改 tuning YAML、
  内核、boot 或 USB 模块；WSL 8GiB 临时 raw 为 ignored/待清理。
