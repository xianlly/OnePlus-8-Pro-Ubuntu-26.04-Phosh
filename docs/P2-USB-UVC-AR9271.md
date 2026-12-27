# P2 外接 USB：UVC 相机与 AR9271 监听模式（2026-12-27）

## 结论

用户先插入 `145f:02ec Trust HDH Webcam USB`，随后又用 USB 2.0 hub 接入
`0cf3:9271 Qualcomm Atheros AR9271`（UB91）无线网卡。当前 7.2.0 内核原本
**同时缺少 UVC（USB Video Class）和 ath9k_htc 支持**，且没有 AR9271 固件；
不是相机 App 或 `iw` 的用法问题。

已从锁定源码和原配置只编译、安装缺失的 6 个匹配模块，并安装
`firmware-ath9k-htc`。**没有重建/刷写 boot.img、内核、DTB、cmdline 或 initrd。**
boot 产物仍为 `720a9e6da06225fa0f1212c5c41723975585c4c8bb26296fbd8c1c065d268241`。

- **USB 相机：可用。** 480 Mbit/s 直连时 `uvcvideo` 自动绑定，GNOME Snapshot
  已以 `HDH Webcam USB (V4L2)` 建流，`wpctl` 显示 `org.gnome.Snapshot` 持有
  `HDH Webcam USB:capture_1 [active]`。`ffmpeg` 可直接取到 1280×720 MJPEG 帧，
  枚举最高 1920×1080（MJPEG 与 YUYV）。
- **AR9271 监听模式：支持，且已真机抓包。** 480 Mbit/s 下固件 1.4 初始化成功，
  wiphy 的 Supported interface modes 含 `monitor`；把接口切为 monitor、
  2437 MHz 后可收到 radiotap 帧。8 秒抓到 **6,494 帧 / 467,535 字节**，
  包含 **231 个 beacon、17 个不同 BSSID** 及数据/控制帧，随后恢复 managed。
- **最初那个廉价的“USB 2.0 hub”实际只以全速 12 Mbit/s 工作**，不是高速 hub。
  该链路下相机仍可用但被 UVC 降到 160×120，AR9271 则 probe 失败。要同时稳定
  使用相机与监听网卡，应换 **480 Mbit/s、带外接供电的 USB 2.0 hub** 或使用
  可靠的直连线缆。旧转接头直连 AR9271 也曾反复断链；**用户换成新的 Type-C USB
  转接头后已稳定，GNOME 设置出现第二张 Wi-Fi 网卡并可直接扫描/选用（见下）**。

## 原内核缺口与证据

修改前运行内核为 `7.2.0`（postmarketOS 构建 `114-postmarketos-qcom-sm8250`），
`/boot/config-7.2.0` 与 `/proc/config.gz` 显示：

| 配置/资源 | 修改前 |
|---|---|
| `CONFIG_MEDIA_USB_SUPPORT` | `# is not set` |
| `CONFIG_USB_VIDEO_CLASS` / `CONFIG_UVC_COMMON` | 不存在；无 `uvcvideo.ko`、无 `/dev/video` UVC 节点 |
| `CONFIG_ATH9K_HTC`（及 `ATH9K_HW`/`ATH9K_COMMON`） | `# is not set`；无 `ath9k_htc.ko` 等 |
| `/lib/firmware/ath9k_htc/` | 不存在 |
| 已有依赖 | `CONFIG_MODULES=y`、`CONFIG_MAC80211=m`、`CONFIG_CFG80211=m`、`CONFIG_ATH_COMMON=m` |
| 签名与符号版本 | `CONFIG_MODULE_SIG=y`、`SIG_ALL=y`，但 **`CONFIG_MODULE_SIG_FORCE` 未开**；**`CONFIG_MODVERSIONS` 未开** |

外设：相机 UVC 1.00、Video×2 + Audio×2；网卡 `0cf3:9271`、FW RMW 支持。
当时的 hub（`05e3:0606` Genesys Logic / D-Link DUB-H4）自身与两个下游设备
全部枚举为 **full-speed 12 Mbit/s**，日志有 `not running at top speed;
connect to a high speed hub`。高速直连时两者都能到 480 Mbit/s。

## 模块补齐方案（live）

为不改动已验证的 boot/内核镜像，没有全量重编内核。用仓库锁定的
`linux-sm8250-7.2.0_git20261010.tar.gz`、`pmaports-435205da…` 与 232 个
Nura 内核补丁，执行 `build-kernel.sh` 的 `PREPARE_ONLY=1` 得到同源源码与
原 `.config`；然后仅启用：

```text
CONFIG_MEDIA_USB_SUPPORT=y
CONFIG_USB_VIDEO_CLASS=m
CONFIG_UVC_COMMON=m
CONFIG_VIDEOBUF2_VMALLOC=m
CONFIG_ATH9K_HTC=m
CONFIG_ATH9K_HW=m
CONFIG_ATH9K_COMMON=m
```

`olddefconfig` 后另生成 `CONFIG_USB_VIDEO_CLASS_INPUT_EVDEV=y`。`ath9k_htc`
的驱动源码没有改；`wiphy->interface_modes` 自身没写 `MONITOR`，但
`net/mac80211/main.c` 在注册时无条件补上 `BIT(NL80211_IFTYPE_MONITOR)`
并归为 software iftype，因此现有源码已支持切换，无需额外 monitor 补丁。

仅构建并安装以下 6 个模块到手机
`/lib/modules/7.2.0/extra/p103/`（未覆盖 rootfs 自带的 videobuf2 其他模块），
`depmod -a 7.2.0` 后 `modprobe -R uvcvideo/ath9k_htc` 均能解析：

| 文件（`extra/p103/` 下） | 大小 | SHA-256 |
|---|---:|---|
| `uvc/uvcvideo.ko` | 2,986,112 B | `76eef6735d919c10a29a55deacadd7e69274c6fa5f06f7e9f02e79fd88e89de9` |
| `uvc/uvc.ko` | 140,904 B | `34d46b1b1f894b08c59ea6b6020998d12fb2686fcbd3102b04a208108558f5d5` |
| `videobuf2/videobuf2-vmalloc.ko` | 325,784 B | `f760b28b7a95809fe9abd1564737c1efe01b68b85877507d860b764661386241` |
| `ath9k/ath9k_hw.ko` | 8,953,824 B | `1f18e96482ca1f70d7d79b6dbacd972b3cc8dd0851f37672854c65a38d976452` |
| `ath9k/ath9k_common.ko` | 1,312,944 B | `3f8b757de4893b00a5671d0be807311c9fea7dda902fb3ac7d06085391113bf0` |
| `ath9k/ath9k_htc.ko` | 3,742,736 B | `28220a735e9446e17bb9b7c9be3d476fc01ede2fde812f1ecfc7f39ec7f80104` |

模块 vermagic 为 `7.2.0 SMP preempt mod_unload aarch64`。未签名，加载时内核
taint，`/proc/sys/kernel/tainted=12288`（`0x3000`：out-of-tree + unsigned）；
因 `SIG_FORCE` 未开可以正常加载。**以后如更新内核，必须用匹配的新内核重新
构建这些模块；不能把当前 `.ko` 跨内核版本复用。** 这是 live 修复的边界。

固件用
`apt-get install -y --no-install-recommends firmware-ath9k-htc` 安装：
`firmware-ath9k-htc 1.4.0-108-gd856466+dfsg1-1.4`，包含
`/lib/firmware/ath9k_htc/htc_9271-1.4.0.fw`（51,008 B）与 7010 固件。

## 真机验证

### USB UVC 相机

- 12 Mbit/s hub 下（20:53）：`uvcvideo 3-1.2:1.0: Found UVC 1.00 device
  HDH Webcam USB (145f:02ec)`，出现 `/dev/video16` capture 与
  `/dev/video17` metadata；`ffmpeg` 在 160×120 取到一帧 JPEG。日志多次
  `UVC non compliance: Reducing max payload transfer size ... to fit endpoint limit`，
  格式表只有 160×120 YUYV/MJPEG —— 这是 12 Mbit/s 全速链路带宽限制。
- 同一次 live（20:54）：PipeWire/ WirePlumber 枚举 `HDH Webcam USB (V4L2)`；
  启动 GNOME Snapshot 50.0 后 `wpctl` 在 `org.gnome.Snapshot` 下显示
  `input_1 < HDH Webcam USB:capture_1 [active]>`，证明相机 App 调用了该 UVC
  相机。预览当时很暗（镜头遮挡/环境暗），但帧是有效的。
- 480 Mbit/s 直连（21:13，以及第二次冷启动后的 21:20）：`lsusb -t` 为
  `Driver=uvcvideo, 480M`；`ffmpeg -list_formats all -i /dev/video16` 枚举
  MJPEG/YUYV 最高 **1920×1080**（含 1280×720、640×480 等）。命令
  `ffmpeg -f v4l2 -input_format mjpeg -video_size 1280x720 -i /dev/video16
  -frames:v 1 -q:v 2 /tmp/p103-uvc-hs.jpg` rc=0，`file` 确认为
  **JPEG 1280×720**（首测 12,184 B；第二次冷启动后 11,127 B）。
- 该相机是 UVC 1.00，音频接口 3:1 出现 `cannot get freq at ep 0x84`，与视频
  绑定无关；视频仍正常取帧、流式输入。

### AR9271 monitor 模式（21:04–21:08）

- 480 Mbit/s 直接枚举后，`ath9k_htc` 加载 `htc_9271-1.4.0.fw`：
  `HTC initialized with 33 credits`、`FW Version: 1.4`、
  `ieee80211 phy…: Atheros AR9271 Rev:1`，接口 `wlx24ec99a71e4d`。
- `iw phy phy2 info` 的 **Supported interface modes 明确列出 `* monitor`**
  （也列出 managed、AP、AP/VLAN、IBSS 等）。
- 操作：`nmcli dev set wlx24ec99a71e4d managed no` → `ip link set … down`
  → `iw dev … set type monitor`（rc=0）→ `ip link set … up`（rc=0）
  → `iw dev … set freq 2437`（rc=0）。`iw dev … info` 显示 `type monitor`、
  `channel 6 (2437 MHz), width 20 MHz (no HT)`，`/sys/class/net/…/type=803`。
- 用独立 Python `AF_PACKET/SOCK_RAW` socket 绑定该接口抓 8 秒（内建
  `wlp1s0` 同时连接在 channel 6 上，并有 `ping` 产生流量）。21:07:58–21:08:06：
  **`captured_frames=6494 bytes=467535 bad_radiotap=0`**。帧类型含
  231 个 beacon、数据帧、QoS/null、CTS/RTS/BlockAck/ACK 等；beacon 覆盖
  17 个不同 BSSID。前三个 radiotap 样本头长 36、version 0。
  原始摘要记录于 `/tmp/p103_auto_mon_result.txt`（重启前；`/tmp` 为易失）。
- 抓包后已执行 `ip link down` → `iw dev … set type managed` → up
  → `nmcli dev set … managed yes`（rc=0），`iw dev … info` 回到
  `type managed`、`nmcli` 显示 `disconnected`（未连接），随后该次 boot 中
  接口和驱动仍存活，直到我们主动重启。

### 重启与自动加载

- 第 1 次重启：21:08:29 发出；新 boot id `42741a42-84c5-4539-8718-5c87d47d5996`，
  DHCP 改为 192.168.7.131。六个模块文件与哈希保留；启动早期 udev 自行加载
  `ath9k_htc`（dmesg `usbcore: registered new interface driver ath9k_htc`
  及多次 `Transferred FW ... 51008`/`Atheros AR9271 Rev:1`）；当时网卡直连
  反复断链。相机在重启后插入，udev 自动加载 `uvcvideo` 并绑定
  `/dev/video16`，随后成功取到 1280×720 帧（见上）。
- 第 2 次重启：21:16:29 发出；新 boot id
  `6c316bc6-4db2-4b58-b654-5b9d2401cb27`，地址 192.168.7.234。相机接着插在
  480M 口，启动时 dmesg `Found UVC 1.00 device HDH Webcam USB`、
  `usbcore: registered new interface driver uvcvideo`；`lsmod` 有
  uvcvideo/uvc/videobuf2_vmalloc，21:20 再次 `ffmpeg` 取 1280×720 rc=0。
  `extra/p103` 六个 `.ko` 哈希与上表一致。greetd → phoc → phosh 与
  `wayland-0` 正常自动启动（见下节）。

### 重启时发现并恢复的独立桌面问题

第 1 次重启后一度只到 tty：`greetd.service`/`phoc` 均未运行。检查
`/etc/systemd/system/display-manager.service -> /lib/systemd/system/gdm3.service`
（mtime **20:01:12**），而 `gdm3.service` 自 2026-12-26 23:24 起已 mask 到
`/dev/null`。`/var/log/apt/history.log` 显示 **19:55:56–20:01:37 有一次用户
侧的 `apt dist-upgrade`**（不是本轮 USB 模块安装；本轮固件安装是 20:51:25，
仅装 firmware-ath9k-htc）；升级结束前（20:01:12）该别名被重指到 gdm3，
而原运行中的 greetd 不受影响，重启后才暴露（仓库旧文档也记录过 apt 装/升级
gdm3 会重做此覆盖）。

已把 live 链接恢复为
`/usr/lib/systemd/system/greetd.service`（greetd 的 `[Install] Alias=`），
`systemctl daemon-reload` 后 `greetd.service` 与 `display-manager.service`
active，phoc/phosh 重启出现；再执行第 2 次冷启动确认 greetd/phoc/phosh 与
`wayland-0` 自动启动、无需手工 start。**以后 apt dist-upgrade/升级 gdm3
仍可能重做此覆盖；如重启只到 tty，先检查该链接并恢复为 greetd**
（仓库的 from-zero 安装脚本本来就会在此后做同样的修复与 gdm3 mask）。

第二次干净启动后 `systemctl is-system-running=running`、system-level failed
units 0；`systemctl --user is-system-running` 为 `degraded`，唯一 failed 是
`calls-daemon.service`：`gnome-calls --daemon` 报“未知选项 --daemon”，随后
D-Bus 激活的 `org.gnome.Calls` 正常运行。这是与 USB/显示管理修复无关的既有
版本不匹配，本轮未改。

## 硬件边界（重要）与后续复测

- **最初使用的 hub 是 12 Mbit/s 全速。** `05e3:0606` 号称 USB 2.0 hub，但
  `lsusb -t` 显示 root hub 480M、该 hub 下游与上行设备都是 12M；UVC 可兼容
  全速但只报 160×120，AR9271 的 ath9k_htc probe 报
  `Device endpoint numbers are not the expected ones`（全速配置的 EP4 是 bulk，
  高速才是它期望的 interrupt in）。**这不是 monitor 不支持，换高速链路后
  monitor 已抓包成功。**
- **直连 AR9271 的物理链路/供电不稳。** 本次成功取到 firmware 1.4 并抓包
  一次（21:07:58–21:08:06），但此前和第一次重启后多次出现
  `usb 3-1: device descriptor read/64, error -71`、
  `usb usb3-port1: Cannot enable. Maybe the USB cable is bad?`、
  `ath9k_htc: Failed to initialize the device`，并伴随
  `qcom,pmic-typec … vbus vsafe5v fail`。第二次冷启动时 AR9271 已不在总线上，
  只保留相机；monitor 的证明来自第一次重启前成功的那次稳定窗口。
  这指向线缆/端口/供电（尤其监听持续收包功耗更高），不是驱动缺少 monitor。
  建议换 **自带电源的 480 Mbit/s hub** 或质量更好的短线直连；若要同时挂
  相机+网卡，现有全速 hub 一定不够。
- **2026-12-27 21:40 后续复测：换新的 Type-C USB 转接头后直连已稳定，系统设置
  可直接选用。** 用户更换转接头（不是之前那个 12M hub）后，`lsusb -t` 为
  `Driver=ath9k_htc, 480M`；dmesg 成功 `Transferred FW ... 51008`、`HTC
  initialized with 33 credits`、`FW Version: 1.4`、`ieee80211 phy27: Atheros
  AR9271 Rev:1`。从 21:40:16 首次检查到 21:41:39，`wlx24ec99a71e4d` 持续存在，
  NetworkManager 报 `wlx24ec99a71e4d wifi disconnected`，没有再出现 error -71
  或 HTC timeout。
  - 用 USB 网卡实际扫描成功：`nmcli ... dev wifi list ifname
    wlx24ec99a71e4d --rescan yes` 返回 Xiaomi Pad 5、703、404、ChinaNet-Rkjp
    等 SSID，扫描后接口仍在。
  - **GNOME Settings 50.3 的“Wi‑Fi”页顶部出现两个网卡切换按钮：
    `Qualcomm QCA6390`（内置）和 `Qualcomm Atheros AR9271`（USB）**，本轮打开时
    选中的是 AR9271，下方列出可见网络。也就是可以直接在系统设置里选这张 USB
    网卡，并非只能命令行 `nmcli`；同类现象就是 Xiaomi Pad 5 上看到的 `wifi2`。
  - `iw phy phy27 info` 的 Supported interface modes 再次确认含 `monitor`。
  - 因此此前的反复 `error -71` / `Service connection timeout` / `vbus vsafe5v
    fail` 指向旧 Type-C 转接头/线缆链路，不是 AR9271、ath9k_htc 或 monitor 缺陷；
    新转接头下正常使用。没有做长时间 soak，只确认到上述检查时刻一直在线。
- 以上是 live rootfs 修复，不是已重建的 from-zero 镜像：手机当前
  rootfs 已写入 `/lib/modules/7.2.0/extra/p103`、固件包以及恢复的
  display-manager 链接；D 盘 `out/from-zero/` 的 zst/sparse rootfs 与
  boot 产物**没有重打或改动**。重刷旧镜像后需重新安装模块/固件（或按下面
  改过的构建脚本重建）。

## 回滚准备

boot.img、内核、DTB、cmdline、initrd 均未改，**回滚 USB 支持不需要刷写或恢复
任何 boot/内核产物**。若新支持造成问题，可按以下顺序回到原状态：

1. 移除外接相机/网卡；在接口未被 App 占用时执行
   `modprobe -r uvcvideo ath9k_htc`（若 `uvcvideo` 被 PipeWire/Snapshot
   占用而报 in use，先关闭相关 App；也可直接做下一步后重启，让模块自然卸载）。
2. 删除仅属于本次的 `/lib/modules/7.2.0/extra/p103`（其中只有上面表中的
   6 个 `.ko`，没有系统自带模块），执行 `depmod -a 7.2.0`。固件包可直接保留
   （无驱动加载时无害），需要彻底恢复则 `apt-get purge firmware-ath9k-htc`。
3. 重启后 `lsmod` 不再有 uvcvideo/ath9k_htc；相机仍可被 Android/其它系统
   使用，但在本 Linux 内核中恢复为原来的“无 UVC、无 ath9k_htc”行为。
   不要回退 `display-manager.service -> greetd` 的桌面修复（它与 USB 无关）。

仓库侧如要撤回配置/文档，只需 revert 本次提交；不会自动改手机。原有
`out/from-zero` 镜像本来就不含这 6 个模块和固件，不能把它们当作已带 USB
支持的新镜像。回滚动作未实际执行（当前修复验证通过，保留启用状态）。

## 仓库持久化

- `build/build-kernel.sh`：在 olddefconfig 前设置
  `CONFIG_MEDIA_USB_SUPPORT=y`、`CONFIG_USB_VIDEO_CLASS=m`、`CONFIG_ATH9K_HTC=m`，
  olddefconfig 后断言依赖均已解析。以后正常 from-zero 全量内核构建会自带
  uvcvideo/uvc/videobuf2-vmalloc 与 ath9k_hw/ath9k_common/ath9k_htc。
- `config/packages/phosh.list`：加入 `firmware-ath9k-htc`，from-zero 的
  runtime packages 步骤会安装 AR9271 固件。
- 本轮没有重跑全量内核或 from-zero rootfs 构建；live 用的模块-only 编译
  验证了同一份源码/配置下的 6 个模块可以编译、加载、工作。新增脚本修改与
  配置断言只做了 `bash -n`/与实际 `.config` 对照；
  **不能把现有 v6 镜像说成已包含这些支持。** 已在 `README.md`、`WORKLOG.md`、
  `config/p2-candidate.lock.json` 记录本结果。
