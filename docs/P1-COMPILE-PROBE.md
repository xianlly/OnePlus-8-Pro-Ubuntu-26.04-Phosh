# P1 第一组真实编译探针：libssc + iio-sensor-proxy

日期：2026-12-26。**两候选均通过源码编译验证**（不是运行验证）。是 sensor
Nura 依赖链的入口测试，也是第一个“自建组件”的成功。

## 为什么选它

Nura 的 `iio-sensor-proxy` 3.9 源码（`temp/iio-sensor-proxy`）有 1 个自动旋转补丁，
构建要求 `-Dssc-support=enabled` 并依赖 `libssc-dev`。libssc 是 Alpine aports
的基础库，不在我们锁定的 Nura pmaports 补丁里，也不在 Debian 13/Ubuntu 26.04
的软件源里（按候选 suite 查询），所以本次从源码构建。

| 组件 | 版本 / 来源 | 校验 |
|---|---|---|
| libssc | v0.4.4，<https://codeberg.org/DylanVanAssche/libssc>，commit `0cf77b93b55752da34dca2dcecc06fca8665184b` | git tag v0.4.4 |
| iio-sensor-proxy | 3.9，freedesktop GitLab 归档 | tar SHA-256 `af5edd30…1649ae4`；SHA-512 与 Nura APKBUILD 一致 |
| Nura 自动旋转补丁 | `reference/nura/iio-sensor-proxy-patches/0001-main-Start-sensors-claimed-while-they-were-being-ope.patch` | SHA-256 `44a34abe…02fc3e`；4 行插入干净应用 |

## 环境

- 两个 rootfs 从 `docs/P1-RESULTS.md` 的成功 Phosh tar 解到 **WSL ext4**
  （不是 `/mnt/d`；drvfs 不能建 `/dev` 字符设备节点）。D 盘保留 tar/日志。
- `chroot` 里 arm64 通过 binfmt/QEMU 执行（`uname -m = aarch64`）。
- 构建依赖（apt USTC，`--no-install-recommends`）：
  `build-essential meson ninja-build pkg-config python3 python3-dev libglib2.0-dev
  libqmi-glib-dev libprotobuf-c-dev protobuf-c-compiler protobuf-compiler
  gobject-introspection libgirepository1.0-dev libgudev-1.0-dev
  libpolkit-gobject-1-dev libsystemd-dev gettext` + Ubuntu 额外 `libudev-dev`
  等。Debian 装了 105 个包，Ubuntu 107 个。

| 工具链 | Debian trixie | Ubuntu resolute |
|---|---:|---:|
| gcc | 14.2.0-19 | 15.2.0-16ubuntu1 |
| glib | 2.84.4-3~deb13u5 | 2.88.0-1 |
| libqmi-glib | 1.36.0-1 | 1.38.0-1 |
| protobuf-c | 1.5.1-1 | 1.5.1-1ubuntu2 |
| meson | 1.7.0-1 | 1.10.1-1ubuntu2 |

两边都远高于 libssc 要求的 glib >= 2.56、libqmi >= 1.33.4。

## 过程与结果

1. **libssc Meson setup**（两边）：全部关键依赖通过，第一次因 Meson 寻找
   `python` dep 失败；安装 `python3-dev` 后成功。该依赖来自它自带的
   `mocking/ssc_server`（即使只做库构建也会配置）。
2. **libssc compile/install**（两边）：**119/119 targets 成功**；
   `pkg-config --modversion libssc` → `0.4.4`。
3. **iio-sensor-proxy**：先 `patch -p1 < nura-iio.patch`，成功（9 行新增）。
4. **Debian 的 udev 命名差异**：Meson 的 `dependency('udev')` 找不到；Debian
   安装的是 `libudev.pc`，不是 `udev.pc`。在 chroot 的 pkgconfig 目录创建
   `udev.pc -> libudev.pc` 别名后 `udev = 257` 找到。这是打包层要显式处理的
   适配，不是源码 bug。Ubuntu 同样创建该别名后通过（`udev = 259`）。
5. **两边 meson configure**：`ssc-support : enabled`，`libssc found: YES 0.4.4`，
   `Build targets in project: 7`。
6. **两边 meson compile**：**39/39 targets 成功**，产出
   `/usr/libexec/iio-sensor-proxy`、`/usr/bin/monitor-sensor`。
7. 安装时显式传 `-Dudevrulesdir=/usr/lib/udev/rules.d` 后，udev 规则安装到正确
   位置；首次 Debian 默认装到 `/rules.d`，只保留作失败/适配教训，不代表最终。
8. `meson install` 装到 `/usr/lib/systemd/system/iio-sensor-proxy.service`、
   `/usr/share/dbus-1/system.d/net.hadess.SensorProxy.conf` 等；`ldconfig` 成功。

**未运行测试、未启动服务、未在真机验证传感器读数。** 这里只证明编译/链接/安装
通过且依赖闭合。

## 结论（对选基线的意义）

- **两边都有能力构建 Nura sensor 用户态链的第一环**。Debian 的 glib 2.84 和
  libqmi 1.36 对这个组件足够；没有出现“必须升级基础库”的阻塞。
- Debian 多出的只是 `python3-dev`、`udev.pc` 别名、`udevrulesdir` 显式参数。
- 因此不能仅凭这个组件选定基线。下一组要试**对版本/行为更敏感的**：
  ModemManager 1.25.95_git20261117（7 个 Nura 补丁，可能要求 libqmi >= 1.37.95），
  然后 libcamera 0.8.0（19 补丁）、libfprint fork、hexagonrpcd。
- 重要经验：Nura 依赖链里存在 **Nura 仓库未打补丁、但上游 aports 提供的依赖**
  （如 libssc）。仓库的组件清单必须包含这类“传递依赖”，不能只看
  `pmaports-patches` 改了哪些包。

## 复现入口（本地工作区，不进 Git）

- 解包 rootfs：`.work/extract_debian_root.sh`、`.work/extract_ubuntu_root.sh`
  （目标必须在 ext4）。
- chroot：`.work/chroot_debian_run.sh`、`.work/chroot_ubuntu_run.sh`
  （proc/sys/devpts，bind 源码，清理）。
- 构建脚本：`.work/src/debian_step2_libssc.sh`、
  `.work/src/debian_step3_iio.sh`、`.work/src/ubuntu_step3_iio.sh`。
- 这些是探针，还不是可发布 packaging；日后将把可用配方整理成 `packaging/` 下的
  正式 Debian 源码包/补丁。
- 本地编译环境细节（例如 chroot 内的 `/usr/local` 状态）已修改在临时 rootfs 中，
  不在 Git、也不在最终产物里。

---

## 第二组编译探针：ModemManager 1.25.95 + 7 个 Nura 补丁（连带 libqmi）

日期：2026-12-26。结论：**两边最终都能编译/安装 ModemManager，但两边的 stock
libqmi 都不足以兼容 Nura 该提交；两边都需要自建 libqmi 1.39.1。**

### 输入

- ModemManager 上游 commit `2c0ecd73fc024f3f906a38b4490f31bee65b437e`
  （Nura 命名为 1.25.95_git20261117）。源码 archive SHA-512 与 Nura APKBUILD 的
  `46cda335…42bee8` 完全一致。
  **2026-12-28 备注**：GitLab 网页归档端点后来改为返回 ZIP（仍命名 `.tar.gz`），
  archive 字节哈希变化；当前 `fetch-userland-sources.sh` 改为按同一 commit 做
  `git fetch` 并校验 HEAD，本段旧 archive 哈希只保留为当时探针证据。
- Nura 的 7 个补丁（从成功应用的 pmaports 树取出）：从
  `0001-intel-XMM7360-fix-big-endian-handling-of-ASN-integer.patch` 到
  `0007-broadband-modem-qmi-reset-only-real-net-ports.patch`。全部 `patch -p1` 干净应用。
- 构建选项沿用 Nura APKBUILD 的关键项并适配 Debian 路径：
  `-Dsystemdsystemunitdir=/usr/lib/systemd/system -Ddbus_policy_dir=/usr/share/dbus-1/system.d
  -Dgtk_doc=false -Dpolkit=permissive -Dsystemd_journal=false
  -Dsystemd_suspend_resume=true -Dvapi=true -Dplugin_mtk=disabled
  -Dplugin_mtk_legacy=disabled -Dplugin_rolling=disabled -Dman=false -Dtests=false
  -Dudevdir=/usr/lib/udev`。额外安装 `valac`、`bash-completion`、`libdbus-1-dev`。

### 结果

1. **Debian trixie，stock libqmi 1.36.0**：Meson configure 先因 udevdir 变量
   缺失需要 `-Dudevdir=/usr/lib/udev`（这是 Debian 的 libudev.pc 与 Alpine eudev
   包装差异）；设置后报：
   `Dependency qmi-glib found: NO. Found 1.36.0 but need: '>= 1.37.95'`。
   此时 glib 2.84、libmbim 1.32.0、libsystemd 257、gudev、polkit 都通过。
2. **Ubuntu resolute，stock libqmi 1.38.0**：configure、qrtr 等全部通过，进入编译；
   但在 `src/mm-modem-helpers-qmi.c:2376` 因
   `QMI_WDS_PDP_TYPE_NON_IP` 未声明失败。Ubuntu 的 libqmi 1.38.0 头文件只到
   `QMI_WDS_PDP_TYPE_IPV4_OR_IPV6 = 3`。另外 Ubuntu 缺 `xsltproc`（安装即可）。
3. 查上游 libqmi main（commit `1cad48593c8335b9b18992f97bf5320b110a112a`，
   2026-11-14，项目版本 **1.39.1**）：`qmi-enums-wds.h` 的注释明确写
   `QMI_WDS_PDP_TYPE_NON_IP: Non IP. Since 1.40.`，枚举值 = 4。两边 stock 都不够。
4. 两候选各自在 chroot 中构建 **libqmi main 1.39.1**（commit 同上），配置：
   `--prefix=/usr --buildtype=release -Dman=false -Dbash_completion=false
   -Dintrospection=false -Dgtk_doc=false -Dfirmware_update=false -Dudev=false`。
   （libqmi 的 Meson 要求 udev 与 firmware_update 不能单独开启；这里不需要刷写
   工具，只要核心 qmi-glib 与 qrtr。）各 **145/145 targets** 成功；
   `pkg-config --modversion qmi-glib` → **1.39.1**，头文件包含 NON_IP。
5. 用自建 libqmi 1.39.1 重跑 ModemManager：两候选都 configure 通过
   (`Run-time dependency qmi-glib found: YES 1.39.1`, `Build targets: 157`），
   **542/542 compile/link 成功并 meson install 成功**。Debian 在 8 线程下完成，
   Ubuntu 4 线程也完成。

### 对基线判断的意义

- **两候选均具备构建 Nura 通信用户态关键组件的能力**，前提是补建：
  `libssc 0.4.4`、`libqmi 1.39.1`（两者都比候选 stock 新）。
- Debian 的额外成本并非不可解：仅是把 libqmi 从 1.36 改为自建 1.39.1、加
  `xsltproc`、Vala/bash-completion、`-Dudevdir` 和 `udev.pc` 适配。
- Ubuntu 的 stock 版本更接近但仍不够；它的优势是 Phosh 0.54、NM 1.54.3、
  libcamera 0.7、libfprint 1.95.1、hexagonrpcd 0.4 等起点更新、离 Nura
  2026-11 源码年代更近。Ubuntu 也已被本探针实际证明能编译 Nura 的 ModemManager、
  iio-sensor-proxy 与 libssc。
- **主基线选定：Ubuntu 26.04.1 LTS (`resolute`)。** 理由不是“Debian 不能构建”，
  而是两边都要做同等关键的 libqmi/libssc 自建，Ubuntu 的桌面与硬件依赖年代
  更接近 Nura、已验证的 Phosh/包集合更新，后续 libcamera/fprint 等移植工作预计
  更少。Debian trixie 13.8 保留为**已验证过 P1 最小构建与关键组件的备选基线**。
  此决定记录在 `config/base.lock.json`，不删除 Debian 的构建脚本/证据。

**仍未运行** ModemManager 服务、DBus 查询、没有 modem 硬件，也没有测试
SDX55/MHI/QMAP/VoLTE。上面的成功仅是源码构建与安装。
