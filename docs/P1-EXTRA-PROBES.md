# P1 附加编译探针（Ubuntu 主基线）：相机、传感器 DSP、指纹、IMS

日期：2026-12-26。运行环境：Ubuntu resolute 26.04.1 LTS arm64 chroot（WSL +
QEMU binfmt），沿用 P1 已构建 rootfs 和此前装好的 libssc / libqmi / ModemManager 等。
**全部只证明从源码编译、链接与安装成功；没有运行服务、没有相机/传感器/指纹真机测试。**

| 组件 | 版本 / 来源 commit | Nura 补丁 | 结果 | 关键产物 |
|---|---|---:|---|---|
| libcamera | 0.8.0，freedesktop GitLab tag v0.8.0，archive SHA-512 `21ada092…88e060`（与 Nura APKBUILD 一致） | 19/19 干净应用 | **178/178** targets；configure 39 targets | libcamera.so 0.8.0、libcamera-base 0.8.0、ipa_softisp.so(.sign)、softisp IPA proxy、v4l2-compat.so |
| hexagonrpcd | 0.5.0，github.com/linux-msm/hexagonrpc tag v0.5.0，tar SHA-512 `919146c9…c78b1b`（与 Nura APKBUILD 一致） | 5/5（serve-sns 先，再 0001–0004） | **32/32** compile/link steps；7 targets | /usr/bin/hexagonrpcd、chrecd、libhexagonrpc、sscregistrygen、3 个 hexagonrpcd systemd unit |
| libfprint | 1.94.100_git20261116，github.com/wrobelda/libfprint commit `430e24e5…66fa6a`，tar SHA-512 `173ac668…4079b1e2`（与 Nura APKBUILD 一致） | 3/3 clean | **110/110** targets；30 build targets；Drivers=goodixoplus | libfprint-2.so.2.0.0、FPrint-2.0.gir/typelib、libfprint-2.pc |
| 81voltd | 1.2.0，gitlab.nura.eco tag v1.2.0，tar SHA-512 `23927aae…41377fe`（与 Nura APKBUILD 一致） | 3/3 clean | **8/8** targets；2 build targets | /usr/bin/81voltd、81voltd.service、init.d |
| qsee-supplicant | 0.1.1_git20261116，github.com/wrobelda/qsee-supplicant commit `36e06680…061d8`，tar SHA-512 `c2cc6602…3b45`（与 Nura APKBUILD 一致） | 2/2 clean | **make 成功**（`-Werror`；qsee-supplicant + qsee-app-loader） | /usr/sbin/qsee-supplicant、/usr/sbin/qsee-app-loader、2 个 systemd unit |
| usb-signaller | 0.4.3，Codeberg tag v0.4.3，tar SHA-512 `10be75cc…39dd`（与 Nura APKBUILD 一致） | 1/1 clean | **cargo auditable build --release --frozen 成功**（15m55s，Rust 1.93.1，USTC crates 镜像） | /usr/bin/usb-signaller 4,303,800 B + units/scripts/DBus policy |
| NetworkManager | 1.58.0，GitHub tag 1.58.0，tar SHA-512 `0fef52aa…d397a40e`（与 Nura APKBUILD 一致） | 3/3（2469 → 0002 → 0003） | **910/910 编译/链接**；339 build targets；systemd 后端、NSS crypto、WWAN/ModemManager、PPP、Polkit、libbpf/clang | /usr/sbin/NetworkManager（4,631,192 B）、/usr/bin/nmcli、libnm、NetworkManager.service 等 |

## libcamera 0.8.0（最大的一项）

- 源码：`https://gitlab.freedesktop.org/camera/libcamera/-/archive/v0.8.0/libcamera-v0.8.0.tar.gz`。
  19 个补丁来自已应用 pmaports 的 `temp/libcamera`，顺序 0001–0019 全部 `patch -p1` 成功。
  也复制了 15 个 Nura tuning YAML；meson install 后把 15 个文件安装到
  `/usr/share/libcamera/ipa/softisp`（含 uncalibrated.yaml 共 16 个）。
- 为控制 P1 探针范围，只启用与 OnePlus 相机相关的路径：
  `-Dpipelines=simple,uvcvideo -Dipas=softisp -Dv4l2=true -Dwerror=false -Dudev=enabled
   -Dgstreamer=disabled -Dqcam=disabled -Dcam=disabled -Dlc-compliance=disabled
   -Dpycamera=disabled -Dtest=false -Ddocumentation=disabled -Dtracing=disabled
   -Dlibdw=disabled -Dlibunwind=disabled -Dandroid=disabled -Dapps-output-dng=disabled`
- configure 输出：`Enabled pipelines: simple`、`Enabled IPA modules: softisp`、
  `Build targets: 39`；`libyuv`、`egl`、`glesv2` 未安装开发包，在 auto 下关闭了；
  `qcam`/`cam`/`gstreamer`/`pycamera` 明确 disabled。**这不是 Nura 的完整
  libcamera 配置**（Nura 的 APKBUILD 只显式关 documentation、默认构建其它可用部分）。
  P1 的最小选项已覆盖 Nura 补丁涉及的 simple pipeline + software ISP 核心。
- 所需 apt 包（在已装编译依赖之上）：`libyaml-dev`、`libgnutls28-dev`、
  `python3-jinja2`、`python3-ply`、`python3-yaml`。缺 jinja2 时 configure 失败；
  libyaml/gnutls 是 configure 必需依赖。没有安装 `libyuv-dev` / EGL dev。
- 编译/安装：`[178/178] ... v4l2-compat.so`；`pkg-config --modversion libcamera` →
  **0.8.0**；`ipa_softisp.so` 由 gnutls 签名。Ubuntu rootfs 中原有 0.7 的旧文件
  在探针 chroot 中仍残留在旁，这是直接装 /usr 的结果，不代表最终干净包。
- 未验证：拍摄、AF、PDAF、tuning 的实际行为，只是编译/链接成功。

## hexagonrpcd 0.5.0

- 源码通过 WSL→Watt 网关从 codeload.github.com 拉取；tar SHA-512 与 Nura APKBUILD 一致。
- 第一次按文件名 glob 排序意外把 `serve-sns-reg-version.patch` 放到最后，出现 1 个
  hunk 冲突；按 Nura APKBUILD **原始 source 顺序**（serve-sns 先，再 0001–0004）
  重新解包应用，5/5 干净。这是脚本顺序问题，不是补丁不兼容。
- 依赖：`libjson-c-dev` 0.18（Ubuntu 软件包），meson 默认选项
  `--prefix=/usr --buildtype=release`。`Build targets: 7`；32 个编译/链接步骤。
  已安装 /usr/bin/hexagonrpcd、chrecd、libhexagonrpc.so 0.5、tools。

## libfprint goodixoplus fork

- 来源：github.com/wrobelda/libfprint commit `430e24e5…`；tar SHA-512 与 Nura
  APKBUILD 一致。3 个 Nura 补丁干净应用。
- 所需 Ubuntu 构建包（此前未装）：`libgusb-dev 0.4.9`、`libssl-dev`、
  `libpixman-1-dev`；glib/gobject-introspection/gudev 等已在前序探针装好。
- 构建参数严格沿用 Nura：`-Ddrivers=goodixoplus -Dgtk-examples=false -Ddoc=false
  -Dudev_hwdb=disabled -Dudev_rules=disabled -Dinstalled-tests=false`。
  configure 显示 Drivers=goodixoplus；cairo 未装，但 gtk-examples=false 故不阻塞。
  **110/110** 目标完成；libfprint-2.so.2.0.0 与 GIR/typelib 安装成功。
- 系统里原来有 Ubuntu libfprint 1.95.1；探针直接覆盖安装到 /usr，最终打包必须
  确保 libfprint 与 fprintd 的 ABI/API 匹配（尤其 `fprintd` 1.94.5 的约定）。

## 81voltd 1.2.0

- gitlab.nura.eco 可达；tar SHA-512 与 Nura 一致，3 个补丁成功。
- 依赖：`mm-glib 1.25.95`、`qmi-glib 1.39.1`（均为本仓库自建版本）；
  `libqrtr-dev 1.1`（Ubuntu）、qrtr-tools。**qmic 在 Ubuntu 没找到**，
  Meson 走预生成 `qmi_imsd.c/h` fallback，编译成功；最终包可考虑从 libqmi 源
  安装 qmic 来与 Nura 的 makedepends 对齐（非阻塞）。
- `meson setup --prefix=/usr` 默认 options；结果 2 build targets、8 个编译/链接
  步骤；安装 81voltd、81voltd.service、init.d。

## 目前 P1 已解 / 仍待

**已编译过 Nura 补丁的组件（Ubuntu 主基线）**：iio-sensor-proxy 3.9、libssc 0.4.4、
libqmi 1.39.1、ModemManager 1.25.95、libcamera 0.8.0、hexagonrpcd 0.5.0、
libfprint goodixoplus fork、81voltd 1.2.0、qsee-supplicant 0.1.1_git20261116、
usb-signaller 0.4.3、NetworkManager 1.58.0。

**仍待**：设备/UCM/固件集成脚本、内核 7.2.0 + 232 个补丁、
boot.img/dtbo 与 rootfs 最终组装、GitHub Actions arm64 真实运行、真机验收。

## NetworkManager 1.58.0（最后一项用户态 fork）

- 源码：`https://github.com/NetworkManager/NetworkManager/archive/refs/tags/1.58.0.tar.gz`，
  tar SHA-512 与 Nura APKBUILD 一致。3 个补丁按APKBUILD source 顺序
  `2469.patch`（IPv4 forwarding fix）→ `0002-manager-keep-modem-connections-over-system-sleep.patch`
  → `0003-manager-keep-Wi-Fi-with-Wake-on-WLAN-connected-over-.patch` 干净应用。
- Nura 构建选项（Ubuntu 映射）：
  `-Db_lto=true -Dconfig_dhcp_default=internal -Dconfig_plugins_default=ifupdown
   -Dcrypto=nss -Ddbus_conf_dir=/usr/share/dbus-1/system.d
   -Ddnsmasq=/usr/sbin/dnsmasq -Ddocs=false -Difupdown=true
   -Diptables=/usr/sbin/iptables -Dlibaudit=no -Dnft=/usr/sbin/nft
   -Dpolkit=true -Dpppd=/usr/sbin/pppd -Dpppd_plugin_dir=/usr/lib/pppd/2.5.2
   -Dqt=false -Dselinux=true -Dsystemdsystemunitdir=/usr/lib/systemd/system
   -Dsystemdsystemgeneratordir=/usr/lib/systemd/system-generators
   -Dudev_dir=/usr/lib/udev -Dvapi=true -Dsession_tracking=systemd
   -Dsuspend_resume=systemd -Dsystemd_journal=true -Dtests=no -Diwd=true -Dofono=true`
  与 Nura 的差异：Ubuntu pppd 为 2.5.2（Alpine 2.5.1），dhcpcd 未装（默认仍
  internal DHCP，Meson 只是假设其路径）、iwd/ofono 二进制未装（编译选项保留）。
- 构建依赖：补装 libjansson-dev/libndp-dev/libnewt-dev/libpsl-dev/
  libcurl4-openssl-dev/libnss3-dev/libreadline-dev/libnvme-dev/ppp-dev/
  libbpf-dev/bpftool/clang（以及 ppp、iptables、nftables、dnsmasq-base 等运行包）。
  Meson configure：`Build targets: 339`，找到 mm-glib 1.25.95、libsystemd 259、
  NSS 3.120、libbpf 1.6.3、pppd 2.5.2、libpsl、libcurl、libnewt、libnvme。
- 第一次编译到 894/910 因 man page 的 DocBook XSL 尝试联网被 `--nonet` 阻止
  （`Could not load ...docbook.xsl`）；这不是 C 代码错误。安装 Ubuntu
  `docbook-xsl docbook-xml` 后 XML catalog 本地解析，续编译完成最后 16 个目标；
  总计 **910/910**，`meson install` 成功。少量 man cross-reference warning 保留。
- `NetworkManager.conf` 与 polkit rules 按 Nura 安装到探针 chroot；未启动服务、
  未验证 Wi-Fi/WWAN 行为或休眠连接保持。

## 附带说明：qsee-supplicant 与 usb-signaller

- **qsee-supplicant**：Makefile 默认 `-Wall -Wextra -Werror` 全部通过；
  `make install-bin install-systemd install-doc` 安装到 `/usr/sbin` 与
  `/usr/lib/systemd/system`（探针 rootfs 内）；没有运行 TEE 服务。
- **usb-signaller**：安装 `cargo rustc cargo-auditable`（Ubuntu 1.93.1）；
  在 chroot 的 `/root/.cargo/config.toml` 指向
  `sparse+https://mirrors.ustc.edu.cn/crates.io-index/`，`cargo fetch --locked`
  成功，`cargo auditable build --release --frozen` 完成。Rust 在 QEMU 下较慢，
  发布构建 15 分 55 秒。编译产物已手动按 Nura package() 的路径装入探针 /usr；
  Nura 的 `cargo auditable` 元数据在二进制内（未额外检查）。
  这是编译/安装验证，**不是 USB role 运行时验证**。

**重要状态：NetworkManager 1.58.0 + 3 个 Nura 补丁尚未编译。** 这是剩余用户态
fork 中唯一未做源码验证的；之后还要进入内核构建/镜像组装。
