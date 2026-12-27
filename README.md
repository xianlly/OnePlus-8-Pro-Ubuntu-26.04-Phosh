# OnePlus 8 Pro · Debian / Ubuntu Phosh

从 **Nura（原 postmarketOS）OnePlus 8 Pro 移植**的源码与补丁出发，构建一个
**基于 Debian 或 Ubuntu 的 Phosh** 手机系统。目标不是做一个演示 rootfs，而是把
内核、硬件适配、移动通信、相机、传感器、指纹、休眠等做到与 Nura 参考项目相同的
可用状态。

> **2026-12-27 21:49 内置相机调色再次丢失：已恢复并由 dpkg-divert 保护**：
> 用户报告“设备自己的相机调色出现丢失”。根因是 19:55–20:01 的用户侧
> `apt dist-upgrade` 在 19:57:22 重装了 Ubuntu 133,472 B 的
> `libspa-libcamera.so`，`ldd` 链回 libcamera 0.7；journal 为 `libcamera v0.7.0`，
> 五个内置相机全回退 `uncalibrated.yaml`。已从 v6 镜像取出并重装之前验证过的
> 231,808 B 插件（SHA-256 `950c5c8e…`, 链接 libcamera 0.8），备份到
> `/var/backups/p105/`，并登记 `dpkg-divert` 使以后 apt 升级只写 `.so.distrib`。
> 重启 pipewire/wireplumber 后两个进程均为 `libcamera v0.8.0`，五个 tuning YAML
> 全部加载；重新打开 Snapshot 后 `imx689:capture_1` active，预览颜色恢复正常。
> `build/build-userland.sh` 的 camera-spa 步骤已同步加入 diversion 防护。
> 内核、boot、tuning YAML 未改。详见
> [P2-CAMERA-TUNING.md](docs/P2-CAMERA-TUNING.md)。
>
> **2026-12-27 21:20 外接 USB：UVC 相机已可用，AR9271 监听模式已真机抓包**：
> 原 7.2.0 内核同时关闭了 `MEDIA_USB_SUPPORT`/`USB_VIDEO_CLASS`/`ATH9K_HTC`，且缺
> AR9271 固件。已用同一源码/配置只编译安装 6 个匹配模块并安装
> `firmware-ath9k-htc`（boot 未改，产物仍 `720a9e6d…`）。**480 Mbit/s 直连相机**
> 时 `uvcvideo` 自动绑定，GNOME Snapshot 以 `HDH Webcam USB (V4L2)` 建流
> （`wpctl` 见 active），`ffmpeg` 取到 1280×720，格式最高 1920×1080。
> **AR9271 高速直连**时 wiphy 列出 `monitor`；切为 monitor、2437 MHz 后 8 秒
> 抓到 6,494 个 radiotap 帧 / 467,535 B（231 beacon、17 BSSID），再恢复 managed。
> 但**最初那个“USB 2.0 hub”只跑 12 Mbit/s 全速**：相机只剩 160×120，AR9271 probe
> 被拒；旧 Type-C 转接头直连也曾反复 error -71 断链/typec `vbus vsafe5v fail`。
> **21:40 换新的 Type-C USB 转接头后直连已稳定**：NetworkManager 识别
> `wlx24ec99a71e4d`，GNOME 设置顶部出现 **Qualcomm QCA6390 / Qualcomm Atheros
> AR9271** 两个网卡切换项并选中 AR9271，扫描多个 SSID 成功，wiphy 仍含 `monitor`；
> 旧转接头/线缆链路问题已解决。另：重启时发现 19:55–20:01 的 `apt dist-upgrade`
> 已把 live `display-manager.service` 重指到已 mask 的 gdm3（USB 工作前即发生），
> 已恢复 greetd 并经第二次冷启动确认 Phosh 自动起来；相机与模块冷启动自动加载
> 也已验证。新内核配置与固件包已写入 from-zero 构建，**现有 v6 rootfs/boot
> 产物未重打**。详见 [P2-USB-UVC-AR9271.md](docs/P2-USB-UVC-AR9271.md)。
>
> **2026-12-27 项目收尾（用户确认目标完成）**：最终交付为 **v6（from-zero + 待机修复）**，
> 当前手机运行同一个 v6 live rootfs（另有仅 live 安装的 Waydroid 1.6.3）。项目进入
> 等待设备反馈的维护状态：不主动继续功能开发，用户报告问题后再修复、验证并更新仓库。
> **Waydroid 相机直通不做**：本轮仅只读调研，未改内核、provider、overlay 或镜像；
> Android 相机仍是 0 devices。收尾状态、最终文件、重刷注意与已知边界见
> [`docs/PROJECT-CLOSURE.md`](docs/PROJECT-CLOSURE.md)。
>
> **2026-12-27 追加功能：AMS678 分辨率切换工具（Phosh，已真机验证）**：用户随后请求
> 做旧 trixie 项目同类的切换工具。已新增独立设置应用“屏幕分辨率”、仅限固定命令的
> root helper、initramfs 启动时读取 `/etc/ams678-mode` 的 Hook，以及备份/恢复。
> **boot.img 已重建并刷入**：initrd 内保留 AMS678 驱动但延后到根文件系统挂载后，
> 以所选参数加载；内核/DTB/cmdline 未变。真机依次验证 `1080×2376@120` + Phosh 缩放
> 2.0、仅改刷新率到 `1080×2376@60`（缩放保持2.0）、`1440×3168@60` + 缩放3.0、
> 恢复原始 mode3（1440×3168@120、缩放3.0），全部 0 failed units。新 boot.img
> `720a9e6d…`；Switch to Phosh 更新到 **2.2**（新前缀 `e7dadde3…`）并已实机装包、
> `PREFLIGHT_OK`、点按钮回到 Phosh a。**应用/helper/initrd hook 仅在 live rootfs 和
> 仓库构建 overlay；未重打的 v6 sparse/zst 仍不含应用。**详见
> [P2-RESOLUTION-SWITCHER.md](docs/P2-RESOLUTION-SWITCHER.md)。
>
> **2026-12-27 收尾后修复：主摄对焦/镜头异常抖动（用户确认已修复）**：根因是
> AMS678 重建后的 initrd 额外带入 `qcom_q6v5_pas` 等 remoteproc 模块，在 initrd
> 阶段、DSP 固件尚不可见时就 probe 失败，导致 SLPI offline、无
> `/dev/fastrpc-sdsp`，`ssccli` 读取陀螺仪失败，主摄 OIS 没有陀螺流，对焦在预览中
> 剧烈来回。修复只改 rootfs：`dsp-firmware.service` 完成后调用
> `oneplus-remoteproc-retry` 重新加载驱动并等 SLPI/fastrpc 就绪；已安装 live
> rootfs 并纳入 `build/apply-nura-device-overlay.sh`。冷启动后 SLPI/CDSP/ADSP 均
> running，加速度计/陀螺仪可读，用户打开相机确认问题消失。**boot.img / initrd /
> Switch APK 未再改**（boot hash 仍 `720a9e6d…`，Switch 仍 2.2）；旧的 v6 zst/sparse
> rootfs 不含此修复。详见
> [P2-CAMERA-FOCUS-JITTER.md](docs/P2-CAMERA-FOCUS-JITTER.md)。
>
> **2026-12-27 19:20 补充：glmark2 只跑第一个场景**：原 `/usr/bin/glmark2` 是
> `glmark2-x11`（XWayland/GLX），2023.01 会把任何 X `ClientMessage` 当成关闭窗口，
> 首个 `[build]` 场景后即退出（[上游 #207](https://github.com/glmark2/glmark2/issues/207)，
> 修复 PR #224 未合并）。已安装原生 `glmark2-wayland`，并在
> `/usr/local/bin/glmark2` 加 wrapper 指向它；完整默认 **33 场景/Score 1126** 已跑完。
> 这是 live 工具配置，不改内核/GPU 驱动/boot/镜像；旧终端需 `hash -r` 或新开终端。
> 详见 [P2-GLMARK2.md](docs/P2-GLMARK2.md)。
>
> **2026-12-27 11:20 当前状态（v6，待机耗电修复）**：用户反馈 v4 午夜 67% →
> 08:00 6%（约 7.6%/小时）。定位为 **SDX55 PCIe/MHI 每 2–4 秒把 SoC 从 s2idle
> 唤醒**（旧 trixie `SLEEP.md` 已有同一问题），同时 GNOME 的 AC 自动挂起=900s 在
> 充电时还会 EBUSY 失败。v6 在 v5 from-zero rootfs 上加入
> `build/device-files/modem-wakeup-off`（禁 mhi0/mhi1/modem PCI wakeup；
> After=oneplus-mhi-retry.service/bootstrap/ModemManager，Before=sleep.target）
> 和 `configure-mobian-power-policy.sh`（电池 900s→suspend，AC=0）。v5 live 实测：
> 拔 USB 后 120s 测试超时自动 s2idle **239 秒**（02:15:25→02:19:24Z，被电源键唤醒），
> `suspend_stats.success 0→1`，电量 62%→62%，醒来 ModemManager 自动重建、mobile 重连。
> **最终 v6 镜像** raw `5997222b…`、sparse
> `8dbd24552ca791d69165b423ea2ad451112de48ac3264e6f4df8ecf56be70add`、
> zstd `321d109c…`；v6 原 boot.img 是 `547fc213…`（**已被上面的 AMS678 boot 重建
> 取代，现为 `720a9e6d…`，由 Switch to Phosh 2.2 匹配**）。
> 最终 v6 已刷（128M 块 33/33，78.6s）并冷启动到 running：wakeup 三者保持 disabled，
> 策略读回 900/0。**未再做整夜电量测量**；详细证据/取舍/中间 ordering 踩坑见
> [P2-STANDBY-POWER.md](docs/P2-STANDBY-POWER.md)。取舍：睡眠期间 modem 不能唤醒
> 来电/短信；resume 会重启 ModemManager；AC 不自动挂起。最终 v6 尚无 WiFi profile，
> 本地热点 Xiaomi Pad 5 当前不在范围（USB NCM 正常）。
> **2026-12-27 存储清理**：最新 v6 只保留 D 盘 `out/from-zero`（zst/sparse/boot/dtbo）；
> WSL raw 原件（可由 zstd 还原，raw hash 5997222b…）、旧 v4/v5 镜像/构建树和 `.work`
> 旧日志已删；C 盘重复副本删除。C 可用 46.17→51.68GB，D 可用 6.74→50.40GB。保留
> `.work/src`、本地 sensor/ODM 数据、Nura firmware/flatpak seed 与手机备份；详见
> [P2-STORAGE-CLEANUP.md](docs/P2-STORAGE-CLEANUP.md)。
>
> **2026-12-27 12:05 Waydroid 已安装（当前手机 live v6，不含在已交付的 v6 镜像里）**：
> 按用户指定本地目录安装官方 `waydroid 1.6.3`，使用 Nura 本地
> `lineage-20.0-20260927-VANILLA-waydroid_arm64-system.zip` 与
> `...MAINLINE...vendor.zip`（SHA-256 已验证）。镜像解压到
> `/etc/waydroid-extra/images`，`waydroid init -f` 识别预装镜像、`system_ota=None`
> `vendor_ota=None`（无下载）。安装验收时 Session/Container **RUNNING**，Android 13，
> `sys.boot_completed=1`，IP `192.168.240.112`，Android 内能 ping 8.8.8.8 与 curl。
> 截图验证锁屏/应用抽屉。注意：VANILLA 无 GAPPS；Waydroid 没有相机直通；
> **重刷 v6 rootfs 会丢 Waydroid**，且安装前需再次 `resize2fs` 到79G。
> 详见 [P2-WAYDROID.md](docs/P2-WAYDROID.md)。
>
> **上一版 v5（2026-12-27 09:35，from-zero 首次；已被上面的 v6 取代）**：本地真正从
> **新 mmdebstrap Ubuntu Phosh P1 + 新编译内核 + 全量重建 userland** 产出并刷入；
> 两次冷启动 + Switch to Phosh 2.1 往返通过。rootfs raw `f143bb90…`、sparse
> `82d6140f4cbce11f1c1a8d3cf8f6e5008757119a36e0d092364bce610c411af3`；rootfs 已
> `resize2fs` 到 80GiB（79G /4.3G/75G）。boot.img `547fc213…`（41,115,648 B）已刷
> boot_a，`boot_a` 前缀 `acb245…`；文档详见 [P2-FROM-ZERO.md](docs/P2-FROM-ZERO.md)。
> **from-zero 构建链**：`build/p2-from-zero-build.sh` → `p2-rootfs-build.sh` →
> `build-boot-img.sh` / `build-dtbo.sh` / `assemble-p2-rootfs-image.sh`。本轮新 P1 tar
> `b4bdae8c…`（3.116GB，2514.9s）；新内核 614 .ko.zst/401 DTB；全部 12 个 userland
> 组件重编（camera-spa `950c5c8e…`、usb-signaller `2b30d95f…`）。修了 pipefail
> SIGPIPE、qsee /usr/sbin、NM multiarch wwan 路径、fastrpc 账户缺失、TMPDIR 和 D 盘
> img2simg 卡住等问题，详见 P2-FROM-ZERO。
> **相机**：v5 两次 boot 均 `libcamera v0.8.0` + 五个 tuning YAML；颜色用户确认来自
> v4 的同 sha 插件（v5 未另行重拍）。**传感器**：v5 第二 boot 六类读数正常（accel
> 0.739/-1.532/9.691、light 91.8 lux、FAR、gyro -0.933/0.421/0.773、mag
> 262.94/64.65/28.42 μT、compass 285.04°）。**Flathub**：search 51.1 可用；v5 第一 boot
> 在 WiFi 恢复前 timer no-ref、恢复后手动成功 7s，第二 boot 自动 timer 成功。
> **Switch to Phosh 2.1**：new boot hash `acb245…`，`PREFLIGHT_OK` 后按钮切回 v5 a 槽
> 真机成功；旧 2.0 会正确拒绝。Linux→Android 仍外部 fastboot `set_active b`；无
> qbootctl -s。见 [docs/P2-SWITCH-TOOL.md](docs/P2-SWITCH-TOOL.md)。
> **仍未验证**：新增的 GitHub Actions
> [`.github/workflows/build-full-candidate.yml`](.github/workflows/build-full-candidate.yml)
> 未在 GitHub 上运行（无 remote）；本地 from-zero 用了不入库的 Nura firmware 483
> 文件/273MB、本地 voice/sensor 备份、Flatpak 状态 seed、WiFi profile（`ENABLE_OTA_FETCH=0`）。
> public OTA=1 路径与 GitHub runner 未复测；from-zero rootfs 仍含 build deps（1635 包），
> 实际 Flathub app 安装/UI、旧 live 的音频/通话/休眠/GNSS/蓝牙/指纹登记等未在 v5 全复测。
> 下面的大段是此前 live 记录（不代表当前镜像的全部复测范围）。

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
| [`docs/P2-FROM-ZERO.md`](docs/P2-FROM-ZERO.md) | v5 from-zero 本地构建/刷机/两次冷启动实测与剩余限制 |
| [`docs/P2-STANDBY-POWER.md`](docs/P2-STANDBY-POWER.md) | v6 待机耗电修复：SDX55 wakeup 中止 s2idle 的根因、239 秒自动休眠实测、取舍与最终 hashes |
| [`docs/P2-STORAGE-CLEANUP.md`](docs/P2-STORAGE-CLEANUP.md) | 2026-12-27 清理：保留最新 v6 与重建输入，删除旧候选/中间树/重复副本；D/C 空间释放记录 |
| [`docs/P2-WAYDROID.md`](docs/P2-WAYDROID.md)、[本地截图](docs/P2-WAYDROID-APPS.png) | 用 C 盘本地 Nura system/vendor 镜像在 v6 live 安装 Waydroid 1.6.3：步骤、hash、运行验证与限制 |
| [`docs/PROJECT-CLOSURE.md`](docs/PROJECT-CLOSURE.md) | 项目收尾与维护交接：最终 v6 交付文件、live 状态、Waydroid 相机停止项、已知边界与后续反馈方式 |
| [`docs/P2-RESOLUTION-SWITCHER.md`](docs/P2-RESOLUTION-SWITCHER.md)、[截图](docs/P2-RESOLUTION-SELECTOR.png) | 后收尾追加的 Phosh AMS678 分辨率切换：四模式实测、缩放、备份恢复、initrd/boot 重建与 Switch 2.2 适配 |
| [`build/p2-from-zero-build.sh`](build/p2-from-zero-build.sh)、[`build/p2-rootfs-build.sh`](build/p2-rootfs-build.sh) | 从新 P1 tar + 锁定 kernel 到 rootfs/boot/镜像的 from-zero 驱动；[`build-full-candidate.yml`](.github/workflows/build-full-candidate.yml) 已加未远程跑 |
| [`tools/switch-to-linux-android/`](tools/switch-to-linux-android/)、[`docs/P2-SWITCH-TOOL.md`](docs/P2-SWITCH-TOOL.md) | Android b → Ubuntu Phosh a 的 Switch to Phosh 2.2 APK（AMS678 新 boot hash e7dad…）、预检与真机验证（反向仍用 fastboot） |
| `scripts/`、`packaging/` | 探针脚本；用户态 fork 的正式 Debian 打包仍待实现 |

## 本地自检

在 Linux/WSL 的仓库根目录：

```sh
python3 tests/check_repo.py
# 若本机还有大来源归档（D 盘），同时验证它们的哈希：
python3 tests/check_repo.py --local-inputs
```

## 项目收尾与后续维护

用户于 **2026-12-27** 确认目标完成，项目收尾在 **v6**；后续是等待反馈的维护模式，
不主动继续功能开发，也不做 Waydroid 相机直通。最终交付、重刷与 Waydroid 注意事项、
已知验收边界见 [`docs/PROJECT-CLOSURE.md`](docs/PROJECT-CLOSURE.md)。

设备出现问题时的反馈：说明现象、大致发生时间和最近操作/刷机历史。收到后从 v6 与
当前 live 状态复现、修复并重新验证，再更新文档、lock 与仓库提交；未复测的项目不写成通过。

## 参考项目与署名

本项目是独立的非官方移植，与 Nura/postmarketOS 无隶属关系。内核与设备支持工作来自
[`darknagel/oneplus-instantnoodlep-nura-unofficial`](https://github.com/darknagel/oneplus-instantnoodlep-nura-unofficial)
及其上游（postmarketOS、Mobian、hexagonrpc、libcamera、iio-sensor-proxy、libfprint 等）。
各补丁保留其原项目的许可证。更多说明见 [`docs/PROVENANCE.md`](docs/PROVENANCE.md)。
