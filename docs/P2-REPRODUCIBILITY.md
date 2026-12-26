# P2 构建可重复性：已入库的 rootfs overlay、finalize 与用户态构建脚本

日期：2026-12-26。本轮把之前只在 `.work` 中运行过的设备集成步骤合并成仓库内脚本。
**这不是完整干净 rootfs 的自动构建**，但消除了设备 overlay 只能靠手工复制的缺口。

> **2026-12-26 21:45 更新（v4）**：v3 在 v2 本地 sensor 基础上用 2026-12-25 Nura
> 成功的 localhost Range 代理引导 Flathub AppStream 缓存（`build/flathub_local_proxy.py`
> 跟踪；只绑手机 127.0.0.1:8899；USTC 命中透传、302 官方大对象 16x512KB Range）；
> **v4** 再补上相机修复：在 rootfs 中重编 PipeWire 1.6.12 `camera-spa`（只替换
> `libspa-libcamera.so`），使其链接 libcamera 0.8，五个 tuning YAML 被实际加载
> （231,808 B，sha `950c5c8e…`；用户确认颜色正常，两次冷启动日志一致）；同时给
> `oneplus-flathub-appstream.service` 加 60s timeout 上限。v4 raw `93235dd7…`、
> sparse `a97bfb36…`；已刷机并两次冷启动验证。`build/inject-local-sensor-data.sh`
> 在 v2 引入并保留；v1 已新增
> `build/install-phosh-runtime-packages.sh`、`build/configure-mobian-input-sources.sh`、
> `build/inject-local-proprietary-data.sh`、`build/assemble-p2-rootfs-image.sh`，并修了
> `build/p1-rootfs.sh`（跳过自定义非 apt 包 unudhcpd）和 `build/build-userland.sh`
> （usb-signaller 先 `cargo fetch --locked` 再 `--frozen` 编译）。
> `apply-nura-device-overlay.sh` 的 `ENABLE_OTA_FETCH` 默认=1（公开/GitHub 保留 Nura
> 默认 OTA 服务 enable）；本地构建传 `ENABLE_OTA_FETCH=0` 后注入用户自己的备份。
> 最新结果/限制见 [P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md)。**仍然不是从空
> base tarball 到 image 的单命令 CI job**：起点是 P1 已编好的 prepared probe rootfs；
> GitHub Actions from-zero 尚未实际执行。Flathub AppStream 已通过本地代理引导，
> v4 两次 boot timer GPG 成功（17s/11s）且加了超时上限；实际 app install/UI 未测。

## 已入库

### `build/apply-nura-device-overlay.sh`

用法（Linux/arm64 root，对已解包的 Ubuntu rootfs 目录）：

```sh
bash build/apply-nura-device-overlay.sh ROOTFS_DIR PMAPORTS_APPLIED_DIR
```

`PMAPORTS_APPLIED_DIR` 是 pmaports `435205da…` 应用 Nura 100 个 pmaports 补丁后的
树（`build/build-kernel.sh` 的工作目录里就有，例如 `$WORK_DIR/pmaports`）。

脚本安装并启用：

- Nura firmware/sensor/voice helpers：`dsp-firmware`、`oneplus-ota-fetch`(+JSON)、
  `setup-sensors`、`slpi-guard`、`oneplus-voicecal`、全部 SDX55 python helpers
  （无扩展名正确命名）以及完整 `/usr/local/share/nura/modem/`；
- device drop-ins：libssc udev 规则、hexagonrpcd writable-registry drop-in 与
  tmpfiles、iio-sensor-proxy restart drop-in、OIS helper/unit、modprobe 配置；
- ALSA UCM（来自已应用 pmaports 的 alsa-ucm-conf-oneplus-instantnoodlep）与两条
  WirePlumber monitor 规则（相机名称、16-bit 扬声器）；
- SDX55 units、ModemManager drop-in、79-sdx55-efssave udev、CallAudio DBus
  服务、`/var/lib/sdx55-rfs/efs`、`oneplus-modem-bootstrap.service`；
- fingerprint：`fingerprint-ta-install`、fprintd goodixoplus drop-in、qsee-app-loader
  TA-present drop-in、PAM include 文件；
- USB developer_mode 的 `usb-signaller.toml`；
- 所有 enabled 软链（sysinit/multi-user/sleep/usb-gadget targets）：dsp-firmware、
  oneplus-ota-fetch、slpi-guard、hexagonrpcd-*、iio-sensor-proxy、qsee-supplicant、
  ois-gyro、sdx55-*、81voltd、oneplus-modem-bootstrap、usb-signaller。

脚本末尾检查编译出的 runtime（pil-squasher、sscregistrygen、dump.erofs、ssccli、
unudhcpd、fprintd 等）是否已在 rootfs 中；不存在则失败，提示先完成组件构建。
它**不安装**这些二进制/库，也不改用户、greetd 或 fstab。

已在当前 probe rootfs 上重放验证，输出 `NURA_DEVICE_OVERLAY_DONE`。该重放幂等，
**本轮没有重新生成/重新计算候选 ext4 的哈希**（仍沿用第十轮镜像）。

### `build/finalize-ubuntu-rootfs.sh`

在 rootfs chroot 内以 root 运行：创建 `mobian` 用户、桌面硬件组、配置
greetd 自动登录 `phosh-session`、fstab 的 root UUID、hostname、hosts、ssh /
systemd-timesyncd 等。测试凭据只能通过环境变量 `MOBIAN_PASSWORD` / `ROOT_PASSWORD`
传入，不写进仓库。默认值冻结为 `ROOT_UUID=89d1f32b-…`、`USER_NAME=mobian`。

### `build/build-userland.sh`

在 rootfs chroot 内以 root 运行，按顺序构建 11 个用户态组件（可传组件子集）：

```sh
build/build-userland.sh --list
build/build-userland.sh                 # 全部，按下面顺序
build/build-userland.sh libssc modemmanager
```

顺序：libssc → iio-sensor-proxy（1 个 Nura 补丁）→ libqmi main → ModemManager →
libcamera 0.8.0（19 补丁 + 15 个 tuning YAML）→ hexagonrpc（含
sscregistrygen）→ libfprint goodixoplus → 81voltd → qsee-supplicant →
usb-signaller（cargo auditable）→ NetworkManager 1.58.0。`install_deps` 汇总了
探针里实际用过的 apt 构建依赖与 runtime 包（fprintd、libpam-fprintd、
erofs-utils、net-tools）。

它期望 `SRC_DIR`（默认 `/root/probe-src`）中已有 P1/P2 用过的**已下载并打补丁**的
源码树（`libssc-0.4.4`、`iio-3.9-src`、`libqmi-master`、`modemmanager-src`、
`libcamera-0.8.0`、`hexagonrpc-0.5.0-src`、`libfprint-src`、`81voltd-src`、
`qsee-supplicant-src`、`usb-signaller-src`、`networkmanager-src` 及
`libcamera-patches/`、`networkmanager-patches/`）。这些树由下一节的 fetch 脚本
生成。脚本在 `SKIP_DEPS=1` 下已用 libssc 实测重建成功（输出
`USERLAND_BUILD_DONE components=libssc`；其余组件命令来自此前成功的探针日志，
未重新整套编译）。该测试重新写入了 probe rootfs 的 libssc；候选 ext4 仍是
第十轮锁定的镜像，没有重算。

### `build/fetch-userland-sources.sh` + `config/userland-sources.lock.json`

在宿主机（非 chroot）运行，生成 `build-userland.sh` 所需的源码树：

```sh
build/fetch-userland-sources.sh PMAPORTS_APPLIED_DIR
```

- 9 个 tar 源（iio、libcamera、ModemManager、hexagonrpc、libfprint、81voltd、
  qsee-supplicant、usb-signaller、NetworkManager）：下载缺失的归档并逐个校验
  SHA-512，重新解包后按已验证顺序打 Nura 补丁并断言数量（共 **44** 个补丁）；
- libssc / libqmi：按 lock 的精确 git commit `0cf77b93…` / `1cad4859…` 获取
  并校验 `rev-parse HEAD`；libqmi 使用订正后的 commit
  `1cad48593c8335b9b18992f97bf5320b110a112a`；
- 准备 `libcamera-patches/`（含 tuning YAML）与 `networkmanager-patches/`
  （含配置文件）等供构建脚本使用；
- 支持 `GITHUB_GATEWAY`（本地 WSL codeload.github.com 需 `curl --resolve` 时）；
  CI 可直接下载。

**已在本机完整实测**：`FETCH_USERLAND_SOURCES_DONE`，11 个源全部通过校验/补丁。
锁定值同步在 `config/userland-sources.lock.json`。本轮也修正了 3 个文件里
libqmi commit 的旧笔误（`…b101a112a` → `…b110a112a`）。

### `build/fetch-runtime-tools.sh` + `build/build-runtime-tools.sh`

补齐 overlay 需要的两个小工具（锁在 `config/runtime-tools.lock.json`）：

- `pil-squasher`：commit `3c9f8b8756ba6e4dbf9958570fd4c9aea7a70cf4`，codeload
  归档 SHA-512 `bfa517d2…cb53`；`make CC=gcc && make prefix=/usr install` 安装
  `/usr/bin/pil-squasher` 与 `pil-splitter`。
- `unudhcpd` tag 0.5.0：commit `456d6cf02e7b1b5946c3be137251c48e21e6f26e`；
  meson 构建安装 `/usr/bin/unudhcpd` 与 `unudhcpd@.service`。优先校验并使用
  SHA-512 `f7ee846f…6467` 的本地 git-archive tar；无缓存时用
  `timeout 180 git fetch` 直连 `https://gitlab.nura.eco/postmarketOS/unudhcpd.git`
  并校验 commit。

**已实测**：fetch 通过（`FETCH_RUNTIME_TOOLS_DONE`），chroot 中
`SKIP_DEPS=1 build-runtime-tools.sh` 编译安装通过（`RUNTIME_TOOLS_BUILD_DONE`）。
（本轮 fetch 一度被 `gitlab.postmarketos.org` 重定向连接超时打断，随后从本地
已验证 tar 恢复并改用直连 nura 镜像。）

## 仍未脚本化的部分（诚实边界）

以下条目写于更早一轮；clean candidate 更新后仍有部分成立，最新状态以
[P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md) 与 lock 的 `clean_candidate_rebuild`
为准。已经完成的：runtime packages/UIM 升级、gsettings、本地 TA/voicecal 注入、
rootfs cleanup → 8GiB ext4 raw/zstd/sparse 的脚本化。

- 组件没有生成 .deb，只是 meson install 到 rootfs。
- 还没有一个 clean-rootfs job 把 base rootfs → kernel/modules/initramfs →
  finalize → overlay → 8 GiB ext4 全流程自动串起来。
- 内核/模块/initramfs 入 rootfs、ext4 打包、dtbo、rootfs image 压缩的流水线尚未
  成为单个可复跑 CI job；目前本地 `.work` 脚本只是验证记录。
- GitHub Actions 仍只会构建 base rootfs 和 kernel：没有调用新 overlay 的
  full-image workflow，也没有远程仓库运行。
- 所有服务/硬件均未真机验证。当前候选从 probe rootfs 产生（含编译工具）。

## 下一步

把这些脚本接到一个干净 Ubuntu 基线的 `p2-rootfs-build.sh`：apt 依赖 → 组件构建
→ kernel/module 入 rootfs → `finalize-ubuntu-rootfs.sh` → `apply-nura-device-overlay.sh`
→ initramfs → 8 GiB ext4（UUID 89d1…）→ boot.img；再由 GitHub Actions 在
ubuntu-24.04-arm 上跑。
