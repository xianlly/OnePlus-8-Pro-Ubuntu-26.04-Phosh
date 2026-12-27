# Nura 功能基线与验收矩阵

> **2026-12-27 项目收尾**：用户确认目标完成，最终交付 **v6**；本表保留为验收证据，
> 未测/部分通过/未做的项目不因收尾变为通过。Waydroid 相机直通列为**停止项**：仅只读
> 调研，未实现，Android 仍 0 camera devices。见 [PROJECT-CLOSURE.md](PROJECT-CLOSURE.md)。
> **收尾后用户追加**：Phosh AMS678 分辨率切换工具已实现并真机验证（四模式、缩放、恢复、
> 新 boot、Switch 2.2），见 F4 与 [P2-RESOLUTION-SWITCHER.md](P2-RESOLUTION-SWITCHER.md)。

> **v6 待机修复（2026-12-27 11:20，当前）**：用户报告 v4 夜间掉电约 7.6%/h；
> 根因是 SDX55 MHI/PCIe wakeup 每 2–4s 中止 s2idle，且 AC 自动挂起在充电时
> EBUSY。v6 已加入 modem-wakeup-off 与 battery900/AC0 策略；live 实测自动 s2idle
> 239 秒 success 0→1、电量 62→62%，最终 v6 冷启动确认 wakeup 保持 disabled。
> 详见 [P2-STANDBY-POWER.md](P2-STANDBY-POWER.md)。下面各行中的 v5 复测保留为历史，
> 当前产物 hashes 以 lock 与 P2-STANDBY-POWER 为准。

**依据**：仅 Nura 参考仓库的
[README](../reference/nura/README.md)、
[docs/patches.md](../reference/nura/docs/patches.md) 和对应源文件。
**历史状态段（2026-12-27 09:35，v5 from-zero；最新 v6+分辨率工具见文首与 F4/X01）**：本表是目标与验收判据。“当前”列记录的是
实机验证结果，并已把 clean from-zero candidate 的复测结果写在相关行。
**v5**（sparse `82d6140f…`，boot.img `547fc213…`）由全新 mmdebstrap P1 + 新编译
内核 7.2.0 #114 + 全量重编 userland 构建并刷机。两次冷启动：`libcamera v0.8.0` +
五个 tuning YAML、六类 ssccli、Flathub search+timer、USB Code10/SSH、mobile stable、
qbootctl、80GiB grow、WiFi 第二次 boot 自动连接均通过；systemd running/0 failed。
实际 Flathub 安装/启动与 GNOME Software UI 未测。
**Android 系统切换工具**：重建了 Switch to Phosh **2.1** APK（`org.oneplus8pro.switchtolinux`，
ColorOS b → v5 Phosh a）；Magisk root 授权后 PREFLIGHT_OK，真机点按钮切换成功回到 slot a，
相机/sensor/Flathub 均仍正常。该工具只做 Android→Phosh 单向；Linux→Android 仍走外部
fastboot `set_active b`，未启用有 GPT/XBL 风险的 `qbootctl -s`。详见
[P2-SWITCH-TOOL.md](P2-SWITCH-TOOL.md)。
未在 v5 复测的旧 live 项目（完整音频/相机/通话/SMS/休眠/GNSS/蓝牙/指纹登记等）
不要当作当前镜像已复测。总览见 [P2-FROM-ZERO.md](P2-FROM-ZERO.md)、
[P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md)（v4 历史）、
[P2-STATUS-SUMMARY.md](P2-STATUS-SUMMARY.md)。

Nura README 的总体状态是：除明确列出的限制外，显示、触摸、GPU、声音、Wi-Fi、
蓝牙、USB 网络、通话（VoLTE/2G）、SMS、移动数据、GPS、NFC 读取、五摄、传感器、
指纹、硬件视频编解码、充电、震动、手电筒、USB-C 外接显示均工作。

## A. 启动、桌面

| ID | 能力 | Nura 参考状态 | 我们要做的验收 | 当前 |
|---|---|---|---|---|
| B01 | 启动、1440×3168 显示、触摸、GPU 加速 | README 状态表：工作；GPU 由 msm/dpu + freedreno | 真机启动到图形界面；触摸可操作；`glxinfo`/渲染无软件回退证据 | 通过（基础）：A 槽启动到 Phosh、触摸/显示可用、a650 GPU firmware 加载；GPU 渲染/视频硬解性能未测 |
| B02 | Phosh 桌面会话 | README：`postmarketos-ui-phosh` 经测试 | greetd 启动 Phosh；锁屏、解锁、旋转、键盘可用 | **clean candidate 通过（基础）**：两次冷启动用户确认进 Phosh，greetd/phoc/phosh 自动登录；旧 live 锁屏/解锁、中文键盘可用；自动旋转未测 |
| B03 | USB 网络 | README：工作；`172.16.42.1` 为参考文档中的手机地址 | USB 插入后宿主机出现 NCM，SSH 可登录 | **通过（clean candidate，两次冷启动）**：Windows `USB\VID_1D6B&PID_0103\POSTMARKETOS` Composite OK + UsbNcm Host #34 OK；172.16.42.2/24；ssh 172.16.42.1；通知服务 Event+用户目视确认；serial patch 0003 生效 |
| B04 | 音量键及其他按键 | Nura 使用 postmarketOS 的 key/udev 配置 | 音量键、电源键行为与 Nura 一致 | 未测 |

## B. 连接、音频

| ID | 能力 | Nura 参考状态 | 验收 | 当前 |
|---|---|---|---|---|
| N01 | Wi-Fi (QCA6390/ath11k) | README：工作；Nura 文档用 `wlan0` | 扫描、连接 WPA2/WPA3、重连、休眠后保持 | 旧 live 部分通过；**v2/v3/v4 已连接 Xiaomi Pad 5、第二次 cold boot 自动连接**（v4 为 192.168.7.100；profile 本地恢复，不入镜像）；WPA3/休眠保持等未单测 |
| N02 | 蓝牙 | README：工作；`bootmac` 设置稳定 MAC | `bluetoothctl` 扫描/配对/连接 | 通过：发现 20 台；配对并连接一加 13 成功（Paired/Connected yes） |
| N03 | Wake-on-WLAN | README：magic packet 可唤醒；需 `wake-on-wlan magic` | 休眠后发 magic packet 能唤醒且连接保持 | 部分通过：magic 已启用、systemctl suspend/RTC 唤醒通过；未实际发 magic packet |
| A01 | 扬声器、麦克风、耳机 | README：工作；UCM 来自设备支持配置 | `aplay`/`wpctl`/录音；切换音频路由；音量键 | 旧 live 部分通过：扬声器 440Hz 用户确认；麦克风 VA_DEC 74 用户确认清晰；clean candidate 已装 overlay 但未复测；耳机/路由切换未单测 |
| A02 | 通话音、回声消除、3 麦克风 | README/docs：工作；OnePlus vocproc 拓扑 | 真机 VoLTE/2G 通话听感正常；无回声 | 旧 live 部分通过：出站通话经 sdx55-callaudio/hs-lte-wb；clean candidate 已注入 13 voicecal 文件，未复测；回声/3 麦/来电未验证 |
| A03 | USB-C/DisplayPort 音频 | README：DisplayPort 音频可用，但睡眠后存在已知问题 | 插外接显示时音频与扬声器切换符合 Nura | 未测 |

## C. 传感器、指纹

| ID | 能力 | Nura 参考状态 | 验收 | 当前 |
|---|---|---|---|---|
| S01 | 加速度计/倾角/方向 | README：`monitor-sensor` 有读数 | `monitor-sensor` 持续输出方向/倾角 | **v2/v3/v4 有值**：hexagonrpcd-sdsp/iio active，v4 第二次 boot ssccli 0.980/0.292/9.792 m/s²（v4 六类齐全）；自动旋转/方向变化未验 |
| S02 | 环境光 | README：工作 | 遮挡/照亮时 lux 值变化 | **v2/v3/v4 有值**：v4 第二次 boot 82.6 lux（v2 曾 51.8→159.1）；主动遮挡变化未测 |
| S03 | 距离 | README：工作 | 遮挡时 near 变化（需要传感器校准） | **v2/v3/v4 有值**：v4 proximity FAR，fac_cal 注入；遮挡动态 near 变化未测 |
| S04 | 指南针 | README：`monitor-sensor --compass` 有 heading | 移动后 heading 更新并稳定 | **v2/v3/v4 有值**：v4 第二次 boot mag 179.53/30.85/-33.30 μT、compass 280.04°；heading 随移动变化未测 |
| S05 | 自动旋转 | docs：iio-sensor-proxy 补丁修复 | 旋转手机，Phosh 方向自动切换 | 未测 |
| S06 | 指纹 `fprintd` | README：fprintd 可注册/验证；**Phosh 不支持指纹登录/解锁** | `fprintd-enroll`、`fprintd-verify` 成功；不要求 Phosh 锁屏指纹 | 旧 live 通过：left-thumb verify-match；v2 已注入 TA，`qsee-app-loader@gfp9608` active，但 enrolled print 不在镜像，未重新登记/verify |

## D. 移动通信、定位

| ID | 能力 | Nura 参考状态 | 验收 | 当前 |
|---|---|---|---|---|
| C01 | 移动数据（LTE/5G、QMAP 复用） | README：工作；Nura 模块 `qmapmux*`；需 SIM/APN | `mmcli` 注册；NetworkManager 建立数据；可访问网络 | **clean candidate 通过**：v2 两次冷启动 attempt1 不稳→attempt2 stable；v4 第二 boot wait 脚本 mobile stable=1；旧 v1 qmapmux0.1 ping 2/2、HTTPS 200；旧 live 的 IPv4+IPv6/resume 证据仍在 |
| C02 | SMS | README：工作，含 IMS SMS | 发送 SMS 成功并收到 | 通过（2026-12-26，Chatty 用户确认） |
| C03 | 通话：VoLTE/2G | README：工作；需要 `81voltd`（IMS Data） | 呼出/呼入，通话状态 active，双方可听 | 旧 live 出站通话通过（sdx55-callaudio 加载 hs-lte-wb.bin）；clean candidate 已注入 voicecal，未复测；呼入/免提未单独验证 |
| C04 | GPS/GNSS | README：`/dev/gnss-sdx55` NMEA；gpsd 可按需安装 | `gpsd`/gnss 设备获得 NMEA；室外定位 | 部分通过：20s NMEA 162 行、12 卫星；无 fix（室内），gpsd 未测；已修普通用户读取权限 |

## E. 相机、视频

| ID | 能力 | Nura 参考状态 | 验收 | 当前 |
|---|---|---|---|---|
| M01 | 五个摄像头：主摄、超广角、长焦、色彩滤镜、前置 | README：全部工作；包含多摄驱动、C-PHY、libcamera 0.8.0 补丁 | 每个摄像头可枚举、取流、拍照；名称正确 | 部分：Front + Main Snapshot 实拍；v4 5 个 camera 都枚举、libcamera v0.8.0 + 五个 tuning YAML 在两次 boot 日志中加载（v3 uncalibrated 回归已修）；其余 3 摄实拍未验 |
| M02 | 自动对焦、OIS、tuning | README：工作；主摄/超广角/长焦 AF；有已知白平衡限制 | 对焦在可接受时间内完成；画面有颜色与曝光；放大镜才可判定 | 部分：v4 颜色正常；2026-12-27 修复新 initrd 预加载 qcom_q6v5_pas 导致 SLPI offline/无 OIS 陀螺流的异常抖动，冷启动后 slpi/cdsp/adsp running、加速计/陀螺仪可读，用户在冷启动后开主摄确认物理抖动消失（[细节](P2-CAMERA-FOCUS-JITTER.md)）；AF 日志仍会按阈值小幅 rescan，夜景动态范围未测 |
| M03 | 硬件视频编解码 | README：H.264/HEVC/VP8/VP9 等；V4L2 接口 | `v4l2-ctl --list-devices` 看到 venus/iris；ffmpeg/GStreamer 实际编解码 | 未测 |

## F. 电源、指示灯、外接显示

| ID | 能力 | Nura 参考状态 | 验收 | 当前 |
|---|---|---|---|---|
| P01 | 休眠/唤醒 | README：`s2idle`、电源键、RTC、WoW；modem 唤醒等链路 | `systemctl suspend` 后能按 Nura 支持的方式唤醒 | 通过（RTC 唤醒；gnss-sleep 生效）。resume 后 ModemManager 丢 modem，已用 oneplus-modem-resume-recover hook 自动重启恢复；地址会变，长时/来电/真实 WoW 未测 |
| P02 | 充电/电量 | README：5 V 最高约 2 A；快充/无线充电未完成 | 接入充电器显示充电；电量读数/截止正确；不要求快充/无线充 | 未测（充电功率/电量截止未验收） |
| O01 | 震动、手电筒 | README：工作 | 开关手电筒；触发震动；`white:flash` 能被 Phosh 发现（若 Phosh 暴露） | 未测 |
| O02 | NFC 读取 | README：读取标签工作；写入/卡模拟未测 | `neard` 可初始化 NFC，读标签；写入/卡模拟不要求 | 未测 |
| O03 | USB-C 外接显示 | README：视频、音频、USB hub、充电可同时工作；睡眠后音频已知问题 | 外接屏显示；DP 音频；USB 外设 | 未测 |

## F2. 双系统切换（本仓库新增）

| ID | 能力 | 参考/实现 | 验收 | 当前 |
|---|---|---|---|---|
| X01 | Android ColorOS b 槽 → Ubuntu Phosh a 槽 | `tools/switch-to-linux-android/` 的 Switch to Phosh **2.2** APK；只调用 ColorOS 厂商 `update_engine_client --oplus_switch_slot`，随后重启 | preflight 全 [OK]；点确认后回到当前 Phosh；保留 fastboot 恢复 | **2.2 真机通过（v6 + AMS678 新 boot）**：`adb install -r` 2.2 Success，UI `PREFLIGHT_OK` + `boot_a` hash e7dad… 匹配，点按钮/确认后回到 Phosh slot a，systemd 0 failed。历史：v4 的 2.0、v5 的 2.1 也曾通过；boot 重建后旧 APK 已失效并移到 `.work`。详见 [P2-SWITCH-TOOL.md](P2-SWITCH-TOOL.md) |
| X02 | Linux → Android 与机内双向切换 | 外部 fastboot `set_active b` 已验证；`qbootctl -s` 因旧审计的 GPT/XBL/Type GUID 风险禁用 | 能安全回到 Android b 并恢复 | **外部 fastboot 路径通过**（本轮用它进 Android）；**未做**机内一键 Linux→Android，未启用 qbootctl -s，不声称双向 app。详见 [P2-SWITCH-TOOL.md](P2-SWITCH-TOOL.md) |

## F3. Waydroid Android 容器（2026-12-27 本地镜像安装）

| ID | 能力 | 参考/实现 | 验收 | 当前 |
|---|---|---|---|---|
| W01 | Android 13 Waydroid 容器 | 用户指定本地 Nura 目录中的 `lineage-20.0-20260927-VANILLA-waydroid_arm64-system.zip` + `MAINLINE...vendor.zip`；官方 `waydroid 1.6.3` | 用本地镜像初始化（无 OTA 下载）；Session/Container RUNNING；Android boot completed；UI 可见；Android 内网络可用 | **通过（live v6，安装验收时）**：镜像 SHA-256/zip 校验 → `/etc/waydroid-extra/images`，`waydroid init -f` rc0 且 `system_ota=None vendor_ota=None`；Session/Container RUNNING、Android13、`sys.boot_completed=1`、`eth0 192.168.240.112`、ping 8.8.8.8 + curl 成功；Phosh 截图见 [P2-WAYDROID-APPS.png](P2-WAYDROID-APPS.png)。未做安装后 reboot 复验；无 GAPPS；Waydroid 相机无直通（截图 toast），且该安装在 live rootfs，D 盘 v6 镜像本身不含。收尾前空闲后曾读到 Session RUNNING / Container FROZEN，未再验收恢复。 |

**W01 相机直通（停止项）**：用户决定不做。现状为 `dumpsys media.camera` 0 设备，
external provider 无法枚举宿主 Qualcomm CAMSS `/dev/video0..15`，内核也无
`v4l2loopback`/`CONFIG_MEDIA_TEST_SUPPORT`。只做过只读调研；IP 预览与虚拟摄像头
移植路线均未实现，未改内核/provider/overlay/镜像。详见
[P2-WAYDROID.md](P2-WAYDROID.md) 与 [PROJECT-CLOSURE.md](PROJECT-CLOSURE.md)。

## F4. AMS678 分辨率切换（2026-12-27 收尾后追加，Phosh）

| ID | 能力 | 实现 | 验收 | 当前 |
|---|---|---|---|---|
| R01 | 1080×2376 / 1440×3168 × 60/120 Hz、Phosh 缩放与备份恢复 | 独立 GTK4/Adwaita 应用 `ams678-resolution-switcher`、受限 helper、initramfs local-bottom 读 `/etc/ams678-mode`、`/etc/phosh/phoc.ini` scale | 真实重启进入每种模式；只改刷新率保持缩放；跨档改推荐缩放；恢复原配置 | **通过（live v6 + 新 boot `720a9e6d…`）**：实测 mode1 1080@120 + scale2.0；mode0 1080@60 保持2.0；mode2 1440@60 + scale3.0；恢复 mode3 1440@120、两运行文件删除、scale3.0，全部 0 failed units。截图 [P2-RESOLUTION-SELECTOR.png](P2-RESOLUTION-SELECTOR.png) |

**R01 交付边界**：应用/helper/hook 在 live rootfs 和仓库 overlay；D 盘 zst/sparse rootfs
未重打、不含工具（新 boot 对无 `/etc/ams678-mode` 的旧 rootfs 回退默认 mode3）。
每次切换需要重启（不是运行时热切换）；boot 再次改变后需重算 Switch hash。

## G. Nura 明确的限制（不要求超过）

- **指纹**：Phosh 里 `fprintd` 注册/验证可用；没有屏幕指纹解锁/设置界面（那是
  Nura 给 Plasma Mobile 的 `goodix-fp-overlay`，不在 Phosh 目标内）。
- **快充（Warp）/无线充电**：未完成。Nura 说明普通充电为 5 V、最高约 2 A。
- **NFC**：只读取；写入与卡模拟未测试。
- **外接显示**：睡眠后显示器上的声音会坏（音频路径问题）；Nura 自己仍列为限制。
- **相机**：自动白平衡只做自动模式，未使用原厂色温曲线；主摄/超广角的全分辨率
  模式与 30 fps 是 PDAF 取舍。验收以“照片可用且对焦正常”为目标，不要求超越 Nura。
- **面板**：Nura README 的实测是 IN2023（EU）且为 Samsung AMS678UW01；别的面板
  可能黑屏。这是硬件依赖/风险，不是 CI 能证明的项目。
- 充电时手机不会进入和 Android 一样的行为（README 说明）。
- Nura 的镜像不包含个人 Wi-Fi、APN 或密钥；我们也不得在仓库或镜像里放入这些。

## H. 每个“通过”必须有证据

构建阶段允许写“已完成源码构建 / 已通过静态检查”，但不能写“硬件可用”。
硬件项目必须在探针版镜像上实测，并附：

1. 镜像版本、时间、`uname -a`；
2. 执行的命令与输出（脱敏凭据）；
3. 观察到的结果（照片/截图可选但不要含隐私）；
4. 未通过时的复现步骤。

未来在 `docs/ACCEPTANCE-<date>.md` 记录；没有记录的项保持“未开始”。
