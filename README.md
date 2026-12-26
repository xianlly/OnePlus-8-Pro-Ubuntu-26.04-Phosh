# OnePlus 8 Pro · Debian / Ubuntu Phosh

从 **Nura（原 postmarketOS）OnePlus 8 Pro 移植**的源码与补丁出发，构建一个
**基于 Debian 或 Ubuntu 的 Phosh** 手机系统。目标不是做一个演示 rootfs，而是把
内核、硬件适配、移动通信、相机、传感器、指纹、休眠等做到与 Nura 参考项目相同的
可用状态。

> **2026-12-26 21:45 当前状态（v4，相机色彩修复 + 传感器 + Flathub AppStream）**：
> v4 clean candidate 已刷机并两次冷启动验证。rootfs raw `93235dd7…`、sparse
> `a97bfb3691af866b1970f88136f34255560d911de57543985979a09bddf8d32f`；手机已在线
> `resize2fs` 到 80GiB（79G 总 / 4.2G 用 / 75G 可用）。
> **相机色彩已修复**：v3 实际用的是链接 libcamera0.7 的 Ubuntu `libspa-libcamera.so`，
> 五个 Nura tuning YAML 被忽略并回退 uncalibrated。v4 在 rootfs 重编 PipeWire 1.6.12
> camera-spa 链接 libcamera0.8（231,808 B，sha `950c5c8e…`）；v3 live 热替换后你确认
> **颜色正常**，v4 两次冷启动均加载 libcamera v0.8.0 与 imx586/imx471/s5k3m5/imx689/gc5035
> 五个 tuning file。
> **传感器**：本地备份注入 vendor/odm config、9 个 dsp_a sdsp、604 registry、persist
> fac_cal；两次 boot 后 `hexagonrpcd-sdsp`、`iio-sensor-proxy` active，六类 ssccli 有值。
> **Flathub**：复用 2026-12-25 Nura 成功的 localhost Range 代理引导 AppStream cache；
> v4 两次 boot 的 timer 都成功（17s / 11s，GPG summary+commit），`flatpak search`
> 返回 Flathub 51.1，remote SJTU、无代理；v4 另将 timer 刷新限 60s 防止 300s 超时
> degraded。实际安装 app / GNOME Software 界面未测。
> USB POSTMARKETOS NCM + SSH、通知事件、移动数据自动重连、qbootctl、systemd running/
> 0 failed、WiFi 自动连接（第二次 boot）均通过；详见
> [`docs/P2-CLEAN-CANDIDATE.md`](docs/P2-CLEAN-CANDIDATE.md) 与
> [`config/p2-candidate.lock.json`](config/p2-candidate.lock.json)。
> `apply-nura-device-overlay.sh` 的 `ENABLE_OTA_FETCH` 默认=**1**（GitHub/公开用 Nura
> 默认 Google OTA）；本地 v4 显式 0，用用户备份。**GitHub Actions from-zero 全链路
> 尚未实际复测**；WiFi profile 不入镜像，本地测试是刷机后手动恢复。
> **Android → Phosh 切换工具已可用并真机验证**：适配旧 `SwitchToLinux` 的
> **Switch to Phosh 2.0** APK（`org.oneplus8pro.switchtolinux`）改为校验当前 v4
> `boot_a` 哈希，实际从 Android b 一键切回 v4 Phosh 成功；它只用 ColorOS 厂商
> `update_engine_client --oplus_switch_slot`，不用有 GPT/XBL 写入风险的 `qbootctl -s`。Linux →
> Android 仍走 fastboot `set_active b`。见 [docs/P2-SWITCH-TOOL.md](docs/P2-SWITCH-TOOL.md)。
> 下面的大段是此前 live 验证的历史记录（不代表当前镜像的全部复测范围）。

> **历史状态（clean candidate 之前）：P2 候选已于 2026-12-26 在真机 OnePlus 8 Pro（IN2020）首次启动到
> Phosh 图形界面。** rootfs 写在专用 `debian` 分区（80 GiB），A 槽启动；
> **没有写 `super`、没有动 Android b 槽**（中间切回 b 能正常启动 Android）。P1 的主基线为
> Ubuntu 26.04.1 LTS (`resolute`)，Debian 13.8 为已验证备选；全部 Nura 用户态
> fork 与内核 7.2.0 + 232 补丁已编译成功。已生成 **ext4 rootfs（UUID 89d1…）、
> Ubuntu initramfs 的 boot.img 和 dtbo.img** 候选集合，并配置了 `mobian` 用户和
> greetd 自动登录 Phosh。它基于 probe rootfs，仍含开发工具；已叠加 Nura
> firmware/DSP/传感器/OTA fetch runtime 与 helper、qsee-supplicant、device
> drop-in、audio UCM 与 WirePlumber 相机/扬声器规则、ois-gyro、SDX55 modem
> 服务组/81voltd 与首启 modem 固件导入、USB developer_mode+unudhcpd 和
> fprintd/指纹栈。首次真机启动中发现并修复了**缺失 firmware**（补入 Nura 参考
> rootfs 的 483 文件/272 MB firmware）与 boot cmdline 缺 `androidboot.slot_suffix=_a`
> 的问题，详见 [`docs/P2-FIRST-BOOT-DEBUG.md`](docs/P2-FIRST-BOOT-DEBUG.md)。
> 之后通过 Wi‑Fi SSH 做了**部分硬件验收**：Wi‑Fi 连通/SSH、加速度/光线/接近等传感器
> 实测有值、bootmac 启用后蓝牙控制器 UP、ModemManager 注册并 connected、移动数据
> NetworkManager `mobile`(ctnet) 已验证 IPv4+IPv6 curl 200；**开机自动重连竞态已修复**
> （`autoconnect=false` + timer/helper，等 modem 注册并用 20s 稳定性验证重试；见
> [`docs/P2-MOBILE-AUTOCONNECT.md`](docs/P2-MOBILE-AUTOCONNECT.md)）、指纹 TA
> 加载且 fprintd 能识别、语音校准 13 文件已生成；详见
> [`docs/P2-HARDWARE-VALIDATION.md`](docs/P2-HARDWARE-VALIDATION.md)。
> 这些是在实机 rootfs 上后加的修复与设备专属数据；fastrpc udev、bootmac、sdx55m
> symlink、MHI retry 已补进 build overlay，但**候选 raw/sparse 尚未重打包**，lock
> 顶部 hashes 仍是第一次成功到 Phosh 的镜像。**相机已实拍通过，并修复了
> Ubuntu PipeWire 插件链接旧 libcamera 0.7 导致 Nura 0.8 tuning 不生效的问题**
> （见 [`docs/P2-CAMERA-TUNING.md`](docs/P2-CAMERA-TUNING.md)）。**扬声器输出已通过
> 440Hz 音测试；普通录音出现削波，UCM 的 VA_DEC0/1 增益由 Nura 默认 108 改为 74
> 后用户听回放确认清晰无破音**（见 [`docs/P2-AUDIO-MIC-GAIN.md`](docs/P2-AUDIO-MIC-GAIN.md)）。
> **电话与 SMS 已实测通过**（`sdx55-callaudio` 日志显示 voice path on、加载
> `hs-lte-wb.bin` 校准并成功通话；详见 [`docs/P2-CALL-SMS.md`](docs/P2-CALL-SMS.md)）。
> **指纹登记与 fprintd 验证已通过**（Settings 中录入 left-thumb，`fprintd-verify`
> 返回 verify-match；见 [`docs/P2-FINGERPRINT.md`](docs/P2-FINGERPRINT.md)）；但
> **Phosh 0.58 锁屏无指纹入口，指纹解锁不支持**。**休眠唤醒已通过**
> （`systemctl suspend` + RTC 自动唤醒，`sdx55-gnss-sleep` 生效；见
> [`docs/P2-SLEEP-GNSS-BT.md`](docs/P2-SLEEP-GNSS-BT.md)）；但 resume 后
> ModemManager 未能重新探测 modem，已加 `oneplus-modem-resume-recover.service`
> 自动重启恢复（移动数据地址会变）。**GNSS NMEA 与蓝牙扫描/配对/连接也已通过**；
> 实际 GNSS fix、WoWLAN magic-packet 唤醒、长时休眠仍未验证。
> 之后又在实机安装了 `phosh-full`/`phosh-phone` 与常用 GNOME 应用（终端、文件、
> 编辑器、计算器、地图/天气、软件商店、图片/PDF/视频/音乐等）：**103 个 desktop
> 项**、465 个新包、磁盘仍余 3.1G；详见
> [`docs/P2-PHOSH-APPS.md`](docs/P2-PHOSH-APPS.md) 与 `config/phosh-apps.lock.json`。
> apt 曾把 display-manager 改成 gdm3、phosh-core 的 phrog drop-in 又一度接管 greetd；
> 已恢复 greetd 自动 Phosh（同名 `/etc/.../greetd.service.d/phrog.conf` 覆盖），并重启验证。
> 中文屏幕键盘已可用：临时用 stonking 源把 Phosh/Stevia 升级到 0.58 并装
> `phosh-osk-stevia-uim` + `uim-pinyin`，输入源 `('ibus','uim:cn')`（Pinyin 布局），
> 用户实测候选词上屏成功；详见 [`docs/P2-CHINESE-INPUT.md`](docs/P2-CHINESE-INPUT.md)。
> stonking 源升级后已 disabled；该升级尚未并入自动构建与重打包。
> **Flathub 已加入**：system remote `flathub → https://mirror.sjtu.edu.cn/flathub`（SJTU 实测
> 1.77MB/s，USTC 未缓存 AppStream delta 会慢转官方），随附官方 GPGKey、ensure 服务与
> AppStream 开机更新 timer；详见 [`docs/P2-FLATHUB.md`](docs/P2-FLATHUB.md)。
> **根分区已恢复为 80GiB**：sda23 一直是 80GiB，但刷入的 ext4 只有 8GiB；2026-12-26
> `resize2fs /dev/sda23` 在线扩到 80GiB（df 79G / 73G avail，未改 GPT），见
> [`docs/P2-ROOTFS-GROW.md`](docs/P2-ROOTFS-GROW.md)。
> **Phosh 应用集已与 Nura 对齐**：读取 Nura 的 `postmarketos-ui-phosh` +
> `postmarketos-base-ui-gnome{,-mobile}` 的 depends/`_pmb_recommends`，补装 Ubuntu 对应
> 的缺项（cups、gnome-user-share、udiskie、gst-{audio,video}-thumbnailer、vvmplayer），
> 并记录代替/不可用项（g4music→gapless、tuned-ppd 冲突 PPD、phosh-osk-stub→stevia 等）；
> 详见 [`docs/P2-NURA-PHOSH-ALIGNMENT.md`](docs/P2-NURA-PHOSH-ALIGNMENT.md)。
> **USB 网络与模式选择器**：Nura 的弹窗 app `usb-moded-notify` 已安装为 mobian
> user service；Ubuntu 把 usb0 标 unmanaged 的 NM/udev 两层配置也已修（reboot 验证
> usb0 自动 Developer mode 172.16.42.1/16）。**Windows Code10 的最终根因**：
> usb-signaller 用设备树 compatible `oneplus,instantnoodlep`（含逗号）当 USB
> serialnumber → Windows usbccgp 启动失败；Nura initramfs 的 g1 用合法 serial
> `postmarketOS` 就正常。本地 patch3 把非法 serial 清洗/回退为 postmarketOS
> （Nura 上 A/B 已排除 bcdUSB、VID/PID、OS descriptor）。手机当前已刷回 Phosh
> 初始候选（8GiB），该修复尚未重新打包进候选验证；见
> [`docs/P2-USB-NETWORK.md`](docs/P2-USB-NETWORK.md)。

## 事实源与边界

本仓库只以两个本地来源为事实依据：

1. `C:\Users\xiany\Downloads\oneplus-instantnoodlep-nura-unofficial-main`
   —— Nura 上游快照；其必要源文件已按原相对路径复制到
   [`reference/nura/`](reference/nura/)，并由
   [`reference/nura-in-scope.sha256`](reference/nura-in-scope.sha256) 逐字节锁定。
2. `D:\Oneplus-debian-phosh` 中的归档（作为候选源码/对照输入）。

不再参考任何设备上的旧 rootfs、旧构建树或历史验收记录。Nura 的**发布镜像**
只可作行为观察；最终镜像必须由 Debian/Ubuntu 软件包和从源码构建的组件产生。

Nura 上游 `main` 已核对到
`246dbe0967e26b9255f3faaa9505f49b4cf98d69`（2026-11-29）。本地 Nura 的 450
个上游源文件与它 0 差异、0 缺失；本地多出的 7 个文件是发布附件，不属于 Git 树。
详见 [`docs/PROVENANCE.md`](docs/PROVENANCE.md)。

## 已确认的关键事实

- Nura 是 **Alpine/postmarketOS/musl** 系统，用 `apk` + `pmbootstrap` 构建，Phosh
  包是 `postmarketos-ui-phosh`。**Debian/Ubuntu 版本必须重建 Nura 的用户态补丁包**，
  不能只替换 rootfs。
- 本地 Nura 的 100 个 `pmaports-patches/*.patch` 已全部应用到
  `pmaports-435205da9604633a7691d3cb9489f3aa89262c82`（2026-10-25），
  0 个失败，结果 HEAD 为 `5dd739213ba34bcaa06b0de9cfa67869e4855177`。
  最后一份补丁是 0112，ModemManager 更新到 `git20261117`。
- 另外两份本地 pmaports 快照在补丁 0001 就失败；它们不是这套补丁的基线。
- 上游最新 pmaports（`c5b32a1…`，2026-12-25）**尚未验证**：网络下载过慢。当前
  锁定仍用已验证的 435205da，不把“本地最新候选”说成“上游最新”。
- `D:\Oneplus-debian-phosh\oneplus-instantnoodlep-install.zip` 的 SHA-256 与 Nura
  `SHA256SUMS` 不符，`unzip -t` 在 rootfs 项报 `invalid compressed data`，**已判为
  损坏且禁止作为输入**。Nura 仓库里的同名校验通过副本只作行为对照。
- Debian 13.8 (`trixie`) 与 Ubuntu 26.04.1 LTS (`resolute`) 的 arm64 upstream
  Phosh rootfs 都已在本地构建成功。经 P1 编译探针后选定 Ubuntu 为主基线，
  决定与复核条件见 [`docs/BASE-DECISION.md`](docs/BASE-DECISION.md)。

**P1 进展**：两个候选的 arm64 minbase 与 upstream Phosh rootfs 已在本地
（WSL + qemu-user）构建成功；Debian Phosh rootfs 含 856 包、Ubuntu 881 包。
详细产物哈希与包版本见 [`docs/P1-RESULTS.md`](docs/P1-RESULTS.md)。源码探针：
**libssc 0.4.4**、带 Nura 补丁的 **iio-sensor-proxy 3.9**、上游 main 的
**libqmi 1.39.1**、带 7 个 Nura 补丁的 **ModemManager 1.25.95** 已在两个 arm64
chroot 编译/安装成功，见 [`docs/P1-COMPILE-PROBE.md`](docs/P1-COMPILE-PROBE.md)。
**两边 stock libqmi 都不够**，必须自建 libqmi 1.39.1；libssc 也必须自建。
在选定的 Ubuntu 主基线上，又编过带 Nura 补丁的 **libcamera 0.8.0**（19 补丁，
178/178 targets，simple+softisp）、**hexagonrpcd 0.5.0**（5 补丁）、
**libfprint goodixoplus fork**（3 补丁）和 **81voltd 1.2.0**（3 补丁），
以及 **qsee-supplicant** 与 **usb-signaller 0.4.3**（Rust release 构建），
以及 **NetworkManager 1.58.0 + 3 补丁**（910/910 targets，WWAN/Wi-Fi 休眠
连接保持），见 [`docs/P1-EXTRA-PROBES.md`](docs/P1-EXTRA-PROBES.md)。
至此 Nura 的全部用户态 fork 都已在 Ubuntu 主基线上编译通过。这些仍只是源码
构建，不是硬件验证。**内核 7.2.0 + 232 Nura 补丁也已在 WSL x86_64 上以
clang 19/lld 交叉编译成功**（`Image` 45 MB、`vmlinuz.efi` 15 MB、目标 DTB、
614 个 `.ko`；见 [`docs/P1-KERNEL-BUILD.md`](docs/P1-KERNEL-BUILD.md)）。
`modules_install`/`dtbs_install` 已完成（135 MB staging、614 个 `.ko.zst`、401 个
DTB），并完成 Android boot v2 打包冒烟（参考 pmOS ramdisk），见
[`docs/P1-KERNEL-PACKAGING.md`](docs/P1-KERNEL-PACKAGING.md)。随后在 Ubuntu
probe rootfs 中生成 **initramfs-tools 自己的 `/boot/initrd.img-7.2.0`**
（17.4 MB、603 条目，/init + busybox + run-init），并用它生成
`boot-ubuntu-probe-initrd.img`（cmdline `root=UUID=89d1f32b… rootfstype=ext4
rootwait rw`），见 [`docs/P1-INITRAMFS-BOOT.md`](docs/P1-INITRAMFS-BOOT.md)。
已用该 UUID 创建 **8 GiB ext4 rootfs 候选镜像**（`e2fsck -fn` clean），
由 Nura device 包源码生成 `dtbo.img`（与 Nura 参考 dtbo 字节相同），并配置了
`mobian` 用户、greetd 自动登录、fstab 和 SSH。候选镜像集合见
[`docs/P2-CANDIDATE.md`](docs/P2-CANDIDATE.md)。**2026-12-26 已真机首启到 Phosh**；
rootfs 只写 `debian` 分区，使用 A 槽；`super` 与 Android b 槽未改。仍待：
最终干净 rootfs 的自动化打包；已装入 firmware/sensor/voice runtime 与 device
overlay（erofs/pil-squasher/sscregistrygen、helper 与 unit enable）、UCM、
WirePlumber 相机/扬声器规则、ois-gyro、SDX55/81voltd 服务与
oneplus-modem-bootstrap、USB developer_mode+unudhcpd、fprintd/指纹栈
（见 [`docs/P2-CANDIDATE.md`](docs/P2-CANDIDATE.md)），以及 firmware overlay。
硬件功能验收、正式发布与 GitHub Actions 实际运行仍待完成。

## 构建架构

```text
Nura 源文件 / 补丁 / 脚本（reference/nura，字节锁定）
             │
      功能矩阵 + 组件清单（docs/FEATURE-MATRIX.md）
             │
   ┌─────────┴──────────┐
   │ Debian 候选        │ Ubuntu 候选
   └─────────┬──────────┘
      可行性对比（base gate）
             │ 选定
   内核 + Nura 用户态补丁包 + Phosh rootfs + 设备集成层
             │
     rootfs / boot.img / dtbo.img / manifest / SHA256SUMS
             │
    GitHub Actions（arm64）→ 静态检查 → 真机验收
```

详细设计见 [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) 与
[`docs/PLAN.md`](docs/PLAN.md)。

## 仓库内容

| 路径 | 用途 |
|---|---|
| [`reference/nura/`](reference/nura/) | Nura 的只读参考源：补丁、文档、固件/传感器/调制解调器 helper、测试 |
| [`config/inputs.lock.json`](config/inputs.lock.json) | 上游 commit、输入哈希、pmaports 选择、候选基线、拒绝记录 |
| [`docs/`](docs/) | 架构、计划、功能矩阵、来源说明、验收边界 |
| [`tests/check_repo.py`](tests/check_repo.py) | 静态校验参考树、锁定文件、候选与补丁数量 |
| [`.github/workflows/ci.yml`](.github/workflows/ci.yml) | 每个 push/PR 的静态校验 |
| [`build/p1-rootfs.sh`](build/p1-rootfs.sh) | 两候选 arm64 minbase / Phosh rootfs 构建 |
| [`build/build-kernel.sh`](build/build-kernel.sh) | 锁定源 → 100 pmaports 补丁 → 232 内核补丁 → 编译 → staging |
| [`build/apply-nura-device-overlay.sh`](build/apply-nura-device-overlay.sh)、[`build/finalize-ubuntu-rootfs.sh`](build/finalize-ubuntu-rootfs.sh) | 已入库的设备集成 overlay 与 rootfs 收尾（在现有 probe rootfs 上重放验证） |
| [`build/build-userland.sh`](build/build-userland.sh) | 在 Ubuntu rootfs 中从已打补丁源码树构建并安装 11 个用户态组件（libssc 已实测重建，其余未整套重编） |
| [`build/fetch-userland-sources.sh`](build/fetch-userland-sources.sh)、[`config/userland-sources.lock.json`](config/userland-sources.lock.json) | 9 个 SHA-512 tar + 2 个精确 git commit，应用 44 个组件补丁（已实测通过） |
| [`build/fetch-runtime-tools.sh`](build/fetch-runtime-tools.sh)、[`build/build-runtime-tools.sh`](build/build-runtime-tools.sh)、[`config/runtime-tools.lock.json`](config/runtime-tools.lock.json) | pil-squasher / unudhcpd 的锁定取源与构建（已在 chroot 实测） |
| [`.github/workflows/build-rootfs.yml`](.github/workflows/build-rootfs.yml)、[`build-kernel.yml`](.github/workflows/build-kernel.yml) | workflow_dispatch 的 arm64 构建（尚未远程运行） |
| [`docs/CI.md`](docs/CI.md) | GitHub Actions 使用方式、runner 要求与未完成项 |
| [`config/kernel-build.lock.json`](config/kernel-build.lock.json)、[`config/boot-layout.json`](config/boot-layout.json) | 内核输入/构建锁定、Android boot v2 参数与 rootfs UUID |
| [`docs/P2-REPRODUCIBILITY.md`](docs/P2-REPRODUCIBILITY.md) | 已脚本化的设备 overlay 与仍未脚本化的构建边界 |
| [`tools/switch-to-linux-android/`](tools/switch-to-linux-android/)、[`docs/P2-SWITCH-TOOL.md`](docs/P2-SWITCH-TOOL.md) | Android b → Ubuntu Phosh a 的 Switch to Phosh 2.0 APK、预检与真机验证（反向仍用 fastboot） |
| `scripts/`、`packaging/` | 探针脚本；用户态 fork 的正式 Debian 打包仍待实现 |

## 本地自检

在 Linux/WSL 的仓库根目录：

```sh
python3 tests/check_repo.py
# 若本机还有大来源归档（D 盘），同时验证它们的哈希：
python3 tests/check_repo.py --local-inputs
```

## 下一步（按门槛推进）

1. **P0 完成**：参考树、输入锁、功能/组件清单、静态 CI 自检。
2. **P1 基线验证**：分别对 Debian/Ubuntu 做最小 arm64 Phosh rootfs，验证 Nura
   关键组件能否在该基线编译。依据真实阻塞点选基线。
3. **P2 最小可启动**：内核 + boot 镜像 + rootfs，能启动到 Phosh。
4. **P3 核心硬件**：音频、蓝牙、传感器、休眠/唤醒、充电等。
5. **P4 通信**：移动数据、SMS、VoLTE、GNSS。
6. **P5 完整功能**：五摄、视频编解码、指纹、NFC、外接显示等。
7. **P6 发布**：可重复构建；CI 全绿；真机验收有记录；发布镜像和校验和。

## 参考项目与署名

本项目是独立的非官方移植，与 Nura/postmarketOS 无隶属关系。内核与设备支持工作来自
[`darknagel/oneplus-instantnoodlep-nura-unofficial`](https://github.com/darknagel/oneplus-instantnoodlep-nura-unofficial)
及其上游（postmarketOS、Mobian、hexagonrpc、libcamera、iio-sensor-proxy、libfprint 等）。
各补丁保留其原项目的许可证。更多说明见 [`docs/PROVENANCE.md`](docs/PROVENANCE.md)。
