# P2 构建可重复性：已入库的 rootfs overlay、finalize 与用户态构建脚本

日期：2026-12-26。本轮把之前只在 `.work` 中运行过的设备集成步骤合并成仓库内脚本。
后续已补上 from-zero 驱动（2026-12-27）。

> **2026-12-27 09:35 更新（v5 from-zero 已完成）**：新增
> `build/p2-from-zero-build.sh`（总驱动）、`build/p2-rootfs-build.sh`（rootfs 阶段）、
> `build/install-kernel-into-rootfs.sh`（modules + initramfs-tools）、
> `build/build-boot-img.sh`、`build/build-dtbo.sh`。本机从**新的 mmdebstrap P1 tar**
> （sha `b4bdae8c…`，2514.9s）+ 新编译内核（614 `.ko.zst`、401 DTB）+ 全量 userland
> 构建出 v5；修复了 pipefail grep-q SIGPIPE、qsee installed path、NM multiarch wwan
> path、fastrpc 账户等 clean-rootfs 缺口。v5 sparse `82d6140f…`、boot.img
> `547fc213…` 已刷，两次冷启动及 Switch to Phosh 2.1 往返通过；详见
> [P2-FROM-ZERO.md](P2-FROM-ZERO.md)。新增
> `.github/workflows/build-full-candidate.yml`；收尾时无 remote，之后已配置 GitHub
> remote。**2026-12-28/29/30 及 2027-01-02 共九次远程 run 都成功完成 P1 rootfs、内核
> 编译与 Nura 固件提取**：前三次解决归档变化，第四次通过 userland 源/runtime tools 后
> 遇硬编码 USTC stonking 镜像问题（已改用 `UBUNTU_MIRROR`），第五、六次遇 Codeberg
> libssc 504；第七次官方 Codeberg 恢复并首次安装 Stevia，编译八个 userland 组件后因
> `$b` 未定义退出并修复；第八、九次完成全部 12 个 userland 组件、overlay、initramfs
> 和内核安装，最后在 mkbootimg 缺 `gki` 处失败（第九次 Debian 工具包已解包，但 sudo
> 重置 PATH 仍执行 `/usr/bin/mkbootimg`；现改为显式 `MKBOOTIMG`/`UNPACK_BOOTIMG`，下次
> run 尚未完成）。本地旧验证使用了不入 Git 的 Nura firmware overlay/voice/sensor 备份/
> Flatpak state seed；public `ENABLE_OTA_FETCH=1` 路径尚未验证。from-zero rootfs 仍含
> build deps。
>
> **2026-12-28 发布链更新**：该 workflow 现由 `build-release` 显示名运行，新增固定
> Nura release 的固件提取脚本、压缩 sparse 发布包与独立 Release job；首次远程 run
> 见 [CI.md](CI.md)，尚无成功 artifact 或 Release。

> **v4 历史记录（2026-12-26，已被 v5 取代）**：v3 用本地 sensor + Nura localhost
> Range 代理引导 Flathub cache；v4 重编 `camera-spa` 链接 libcamera 0.8（231,808
> B，sha `950c5c8e…`），五个 tuning 实际加载，v4 raw `93235dd7…` / sparse
> `a97bfb36…`、两次冷启动通过。v1/v2 导入的脚本
> （`inject-local-sensor-data.sh`、`install-phosh-runtime-packages.sh`、
> `configure-mobian-input-sources.sh`、`inject-local-proprietary-data.sh`、
> `assemble-p2-rootfs-image.sh` 等）继续保留在 v5 流水线中。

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

- 6 个 tar 源（pipewire、hexagonrpc、libfprint、qsee-supplicant、usb-signaller、
  NetworkManager）：下载缺失的归档并逐个校验 SHA-512，重新解包后按已验证顺序打 Nura
  补丁并断言数量；
- 6 个 git 源（libssc、libqmi、ModemManager、iio-sensor-proxy、libcamera、81voltd）：
  按 lock 的精确 commit 获取并校验 `rev-parse HEAD`；libqmi 使用订正后的 commit
  `1cad48593c8335b9b18992f97bf5320b110a112a`。2026-12-28 GitLab 网页归档封装多次变化
  （ZIP/bzip2 命名 .tar.gz），四个原 GitLab archive 源改为 pinned commit 拉取，见
  [CI.md](CI.md) 的远程 run 记录；
- `git_fetch_commit` 2026-12-30 起对每个源最多 4 次尝试、每次 180 秒超时、10/20/30 秒
  退避；失败仍校验 HEAD。libssc 第六次 run 的 4 次 Codeberg 504 后还增加三级回退：
  Codeberg git → `https://github.com/yzddmr6/libssc.git`（API 核实同 commit
  `0cf77b93…`、tree `2c94245c…`）→ Codeberg archive（SHA-512 `9240970f…a5c170`，
  70 个条目与本地固定 commit git 树一致）。选择以 `config/userland-sources.lock.json`
  为准；
- 准备 `libcamera-patches/`（含 tuning YAML）与 `networkmanager-patches/`
  （含配置文件）等供构建脚本使用；
- 支持 `GITHUB_GATEWAY`（本地 WSL codeload.github.com 需 `curl --resolve` 时）；
  CI 可直接下载。

此前已在本机完整实测旧版脚本：`FETCH_USERLAND_SOURCES_DONE`，12 个源全部通过校验/补丁。
锁定值同步在 `config/userland-sources.lock.json`。2026-12-28 归档改 git 源后，本地已
验证 ModemManager commit fetch + 7 补丁，并确认另三个 tag commit 存在；完整 12 源重跑
待 Actions。此前还修正了 3 个文件里 libqmi commit 的旧笔误
（`…b101a112a` → `…b110a112a`）。

### `build/fetch-runtime-tools.sh` + `build/build-runtime-tools.sh`

补齐 overlay 需要的两个小工具（锁在 `config/runtime-tools.lock.json`）：

- `pil-squasher`：commit `3c9f8b8756ba6e4dbf9958570fd4c9aea7a70cf4`。2026-12-29
  codeload 归档从 2,817 B 变为 2,819 B（6 个源码文件逐个 SHA-256 相同，只有顶层目录
  名 master→commit hash 及 gzip 元数据变化），现已改为从
  `https://github.com/linux-msm/pil-squasher.git` 按锁定 commit `git fetch --depth 1`
  并校验 HEAD；`make CC=gcc && make prefix=/usr install` 安装 `/usr/bin/pil-squasher`
  与 `/usr/bin/pil-splitter`。
- `unudhcpd` tag 0.5.0：commit `456d6cf02e7b1b5946c3be137251c48e21e6f26e`；
  meson 构建安装 `/usr/bin/unudhcpd` 与 `unudhcpd@.service`。优先校验并使用
  SHA-512 `f7ee846f…6467` 的本地 git-archive tar；无缓存时用
  `timeout 180 git fetch` 直连 `https://gitlab.nura.eco/postmarketOS/unudhcpd.git`
  并校验 commit。

2026-12-29 第三次远程全量 run 到 fetch-runtime-tools 时 pil-squasher 旧归档哈希失败；
改为 git 后第四次 run 已出现 `pil-squasher git commit OK 3c9f8b87…`、
`unudhcpd git commit OK 456d6cf0…`、`FETCH_RUNTIME_TOOLS_DONE` 和
`RUNTIME_TOOLS_BUILD_DONE`。unudhcpd 的 `git fetch` 与校验逻辑未改。

## 仍未完成（诚实边界）

- 组件仍只 meson install 到 rootfs，没有生成 .deb。
- v5 from-zero 本地已跑通上述流水线；GitHub Actions workflow 已在 2026-12-28/29/30 及
  2027-01-02 远程运行九次，第八、九次已通过全部 12 个 userland 组件、overlay、initramfs
  与内核安装，随后因 mkbootimg 缺 `gki` 退出（第九次 sudo 的 PATH 重置让 Debian 工具
  未生效；现改为显式 `MKBOOTIMG`/`UNPACK_BOOTIMG`）。stonking 源已改用 `UBUNTU_MIRROR`，
  git fetch 有有限重试及 libssc 三级回退，下一轮尚未完成。公开 OTA 路径
  `ENABLE_OTA_FETCH=1` 仍未做端到端验证；本地旧 from-zero 验证用了 owner voice/sensor
  备份、Flatpak state seed 和 WiFi，这些不入库。
- rootfs 仍含编译工具链（1635 packages）；发布前应拆包/slim 清理，而不是直接发
  含 build deps 的 8GiB 镜像。
- v5 两次 boot + Android switch 已测，但旧 live 音频/通话/休眠/GNSS/蓝牙/指纹登记
  没有全部在 v5 重测；实际 Flathub app install/GNOME Software UI 未测。
- v5 boot.img 前缀 `acb245…` 与 v4 不同；Switch to Phosh 2.1 已更新，dtbo 未刷。
