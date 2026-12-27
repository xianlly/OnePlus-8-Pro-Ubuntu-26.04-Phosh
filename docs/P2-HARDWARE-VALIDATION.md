# P2 真机硬件验收记录（2026-12-26，持续更新）

> **v6 待机修复（2026-12-27 11:20，当前）**：用户报告 v4 午夜 67% → 08:00 6%。
> 根因 SDX55 MHI/PCIe wakeup 每 2–4s 中止 s2idle；v6 加 modem-wakeup-off
> + battery900/AC0。live v5 自动 s2idle 239 秒 success0→1、62→62%，醒来 modem
> 恢复；最终 v6 冷启动确认 wakeup 三者 disabled、策略900/0。尚缺整夜新测量；
> 详见 [P2-STANDBY-POWER.md](P2-STANDBY-POWER.md)。下面 v5/v4 记录为历史。

设备：OnePlus 8 Pro IN2020，serial `c392981e`。A 槽为 Linux（`debian` 分区，80 GiB），
Android b 槽仍可启动。`super`、`boot_b`、`dtbo_b` 未改。前序首启记录见
[P2-FIRST-BOOT-DEBUG.md](P2-FIRST-BOOT-DEBUG.md)。本文是之后通过 Wi‑Fi SSH 的实测。

> **2026-12-27 09:35 更新（v5 from-zero）**：手机当前运行从全新 mmdebstrap P1 +
> 新编译内核 + 全量 userland 构建的 v5（sparse `82d6140f…`、boot.img `547fc213…`、
> boot_a 前缀 `acb245…`）。两次冷启动：最新内核 7.2.0 #114、camera 0.8 五个 tuning、
> 六类 sensors、Flathub search/timer、USB Code10/SSH、移动数据 stable、WiFi 自动、
> qbootctl、80GiB grow、systemd running/0 failed 均通过；Switch to Phosh 2.1 往返
> 也通过。下面较旧的 v4/live 记录保留作历史；音频/通话/SMS/休眠/GNSS/蓝牙/指纹
> 登记等未在 v5 全复测。新证据见 [P2-FROM-ZERO.md](P2-FROM-ZERO.md) 与
> [P2-STATUS-SUMMARY.md](P2-STATUS-SUMMARY.md)。
>
> **v4 历史（2026-12-26 21:45）**：sparse `a97bfb36…`，修复 camera-spa 颜色；
> 两次冷启动、sensors、Flathub、Switch to Phosh 2.0 通过。v4 详见
> [P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md)。

## 网络发现与访问

Windows WLAN 地址为 `192.168.7.141/24`，网关 `.130`。手机每次重启 DHCP 地址会变
（曾为 `.240`, `.132`, `.52`, `.226`, `.218`），**不要写死 IP**。Windows 上
`Resolve-DnsName oneplus8pro.local` 通过 mDNS 可得当前 IPv4（也有 IPv6 link-local），
然后 `sshpass -p <临时密码> ssh mobian@<IP>`（WSL Debian 内）访问。

- `wlp1s0` 连接 SSID `Xiaomi Pad 5`，NetworkManager `wifi:connected`，能
  `ping` 同网段并 SSH；`sshpass` 验证可用。
- `systemctl is-system-running` = `running`，`systemctl --failed` = **0 loaded units**。
- 访问 Google OTA endpoint（`android.googleapis.com`）一直 `SYN-SENT`，国内基本不可达；
  所以使用用户提供的本地备份 `C:\Users\xiany\Desktop\oneplus8pro-debian\backup-phone-20261210\op8p-backup\phone-firmware.tar`
  替代 `oneplus-ota-fetch`，并在实机 `systemctl disable --now oneplus-ota-fetch.service`。
- Windows 的 USB NCM 驱动仍 Code 10，`usbipd` 仍 `Device in error state`；本次是 Wi‑Fi SSH。

## 已验证的硬件/功能

### 图形与显示（已确认）

- A 槽启动到 Phosh 图形界面（用户目视确认），DRM `/dev/dri/card1`、`renderD128`；
  a650 GPU firmware 成功加载，systemd 0 failed。GPU 渲染/视频硬解性能未测。

### Wi‑Fi（已确认连通，Google 不可达）

- 接口 `wlp1s0`，DHCP 得到 `192.168.7.x/24`，mDNS `oneplus8pro.local` 可解析。
- SSH 到手机成功；能读 systemd/journal，Wi‑Fi 链路/关联正常。
- 外网到 Google 被阻断/超时，不能以此推断 WiFi Internet 整体；`oneplus-ota-fetch` 依赖 Google。

### 传感器（实测有值）

最初 `/dev/iio*` 不存在、`iio-sensor-proxy` 退出；安装后：

1. `build/apply-nura-device-overlay.sh` 原有 unit/tmpfiles + `10-fastrpc.rules` 装好，
   `/dev/fastrpc-sdsp` 归 `fastrpc:fastrpc`（否则 hexagonrpcd `NOPERMISSION`）。
2. 从 Android b 的 `/vendor/etc/sensors`（`config/` 100 个 JSON、`hals.conf`、`sns_reg_config`）
   与 `/odm/etc/sensor`（`config/`、`sensor_config.json`）经 `adb root` tar → pull，作为
   `sensors-src/{vendor,odm}` 运行 Nura `setup-sensors`。它生成 `$F/sensors/config`、
   `sns_reg.conf`、`socinfo/`、`sensors/persist/registry`（801 个 registry 文件）。
3. `setup-sensors` 在最后一步报缺实际 `persist` 分区的
   `stk2232_0_platform.ps.fac_cal`；从备份 `phone-firmware.tar` 中取出
   `mnt/vendor/persist/sensors/registry/registry/stk2232_0_platform.ps.fac_cal`（406 B）
   放到 `$F/sensors/persist/registry/`，再 `systemd-tmpfiles --create hexagonrpcd-oneplus-instantnoodlep.conf`、
   重启 `hexagonrpcd-sdsp` 与 `iio-sensor-proxy`。之后 reboot。

`ssccli` 实测（03:28 UTC）：

- accelerometer：`X≈0.94 Y≈0.39 Z≈9.81 m/s²`
- light：`57.8 lux`
- proximity：`FAR`
- gyroscope、magnetometer、compass：都有连续测量值
- reboot 后 `hexagonrpcd-sdsp.service` 和 `iio-sensor-proxy.service` **自动 active**。
- `monitor-sensor` 在 SSH 的 non-session D-Bus 被 polkit 拒（`Sensor claim not allowed`），
  属 SSH 会话无 seat 的授权问题，不是传感器驱动失败——`ssccli` 同一时刻能读数。

### 指纹（TA 已加载；登记与 fprintd 验证已通过；Phosh 锁屏不支持指纹解锁）

- 从备份 tar `odm/vendor/firmware/gfp9608.{mdt,b00..b07}` 抽出 → `fingerprint-ta-install`
  → 生成 `/lib/firmware/gfp9608.mbn`（7,033,563 B，SHA-256
  `5467fdbecb76a912693c855a72974b909d5caa51993ce53318208e4294bc838b`）。这份是 IN2020 CN
  本机备份，hash 与 Nura 脚本里国际 OTA 常量不同；loader 报告 `Trusted application available`。
- `qsee-app-loader@gfp9608.service` active，并已 enable（`multi-user.target.wants`），
  重启后仍 active。`fprintd-list mobian` 找到 `Goodix optical under-display sensor (Oplus QSEE TA)`；
  初始 “User mobian has no fingers enrolled”。后续用户已在 Settings 中登记
  **left-thumb**，`fprintd-list` 列出 `#0 left-thumb`，`fprintd-verify` 返回
  **verify-match**；但 Phosh 锁屏无指纹入口/提示，**指纹解锁仍不支持**。
  详见 [P2-FINGERPRINT.md](P2-FINGERPRINT.md)。

### 语音校准与音频

- 从 Android b 的 `/odm/etc/acdbdata` 取 `Global_cal.acdb`、`Handset_cal.acdb`、`Speaker_cal.acdb`
  等 → `oneplus-voicecal` → 写出 13 个文件到
  `/lib/firmware/oneplus-instantnoodlep/voice/`（topologies.bin、hs/spk × gsm/wcdma/lte × nb/wb）。
- PipeWire 可见 Built-in Audio Speaker、Stereo Microphones 与 5 个 libcamera 视频源。
- 后续播放、录音、通话音频和相机拍照均已实测（见后文与对应 P2 文档）。

### 蓝牙（bootmac 后可用）

最初 QCA firmware 下载完成、`hci0` 存在，但 `hciconfig` 为 `DOWN RAW`、ACL MTU 0:0，
`btmgmt info` 0 controllers，BlueZ `No default controller available`，`hciconfig hci0 up`
报 `Operation not supported (95)`。Nura 文档说明蓝牙地址由 `bootmac` 设置，芯片自己没有
地址，“Without it, BlueZ ignores the controller”。

安装 `vendor/bootmac-0.7.1`（上游 v0.7.1，归档 hash 见 SOURCE.md）的
`bootmac`、`bootmac@.service`、`90-bootmac-bluetooth.rules`，reload udev 后
`bootmac@bluetooth.service` 成功：

- BD Address 从占位 `00:00:00:00:5A:AD` 变为 `02:00:F9:D2:68:95`
- `hciconfig hci0`: **UP RUNNING**, ACL MTU 1024:7, SCO 240:4, HCI 5.2, Qualcomm
- `btmgmt info`: 1 controller；`bluetoothctl list`: `Controller ... oneplus8pro [default]`
- 重启后 bootmac 自动执行，hci0 自动 UP RUNNING。
- 后续实测扫描/配对/连接已通过（`bluetoothctl --timeout 15 scan on` 发现 20 台，
  与一加 13 配对并连接成功），见 [P2-SLEEP-GNSS-BT.md](P2-SLEEP-GNSS-BT.md)。

### SDX55 调制解调器（已 connected；普通数据未证实）

- 首次启动时 `mhi mhi0: Direct firmware load for qcom/sdx55m/sbl1.mbn failed -2`。
  `oneplus-modem-bootstrap` 确实从 `modem_a` 复制了 SDX55 固件到
  `/lib/firmware/postmarketos/qcom/sdx55m`（包含 sbl1.mbn 等 547,904 B），但内核请求的
  路径是 `/lib/firmware/qcom/sdx55m/...`。
- 修复 1：`/lib/firmware/qcom/sdx55m -> /lib/firmware/postmarketos/qcom/sdx55m` 软链接。
- 修复 2：initramfs 已包含 `mhi-pci-generic`，在真实 rootfs 可见之前启动并失败；配置
  `deviceinfo.modules-initfs` 只有 `qcom-spmi-adc5`（Nura 没有让 MHI 进 initramfs）。
  实机加了 `oneplus-mhi-retry.service`（After `oneplus-modem-bootstrap`）在启动后
  unbind/bind `0002:01:00.0` 到 `mhi-pci-generic`。**重启后自动成功**，无需手工 rebind：
  Sahara 下载完成 → Mission Mode → MHI M0 → `sdx55-sim` `load mhi_net: 0` →
  `/run/sdx55-net-ready` → `ModemManager.service` active。
- 实测：`mmcli -L` 有 Modem/0；`modem.generic.state: connected`，signal 42–46，
  operator-code `46011`（中国电信），registration-state `home`，默认 APN 字段 `ctnet`。
- **但** `mmcli -m 0 --bearer=0` 当前 bearer 为 **APN `IMS`、ipv6 only**，接口
  `qmapmux0.0` 仍 **DOWN**，`nmcli` 状态 `unmanaged`，`ip addr` 只有 Wi‑Fi 地址（默认路由
  仍 wlan）。所以“ModemManager 已 connected/已注册”成立，“普通移动数据上网可用”**未成立/未验证**；
  当时 `SMS`、电话、VoLTE/通话音频也未测试；后续这些已实测通过，见文末
  “电话 / SMS 验收”。需要正确 APN（如 `ctnet`）的 bearer 和 NetworkManager/qmapmux
接口接管的问题后来也已单独验证。开机自动连接竞态随后在 2026-12-26 修复
（`autoconnect=false` + timer/helper，见 [P2-MOBILE-AUTOCONNECT.md](P2-MOBILE-AUTOCONNECT.md)）。

## 目前已写入仓库的自动化修复

见 `build/apply-nura-device-overlay.sh` 本轮新增：

- `10-fastrpc.rules`（FastRPC 节点 owner/group `fastrpc`）
- `vendor/bootmac-0.7.1` + `bootmac@.service` + `90-bootmac-bluetooth.rules`
- `/lib/firmware/qcom/sdx55m` symlink
- `build/device-files/oneplus-mhi-retry(.service)` 并把 `oneplus-mhi-retry.service` enable
- enable `qsee-app-loader@gfp9608.service`（受 `25-ta-present.conf` 条件约束）

**当时未纳入旧镜像**（历史）：指纹 TA/Android vendor sensor config/ACDB/proximity
校准来自本机的 `backup-phone-20261210` 与 Android b 分区，属于设备专属专有数据，
不应写进普通 Git 镜像；当轮是在实机上通过 SSH 安装的。**后续 v2 本地构建已通过
`build/inject-local-proprietary-data.sh` 与 `build/inject-local-sensor-data.sh`
本地注入 TA/voicecal/sensor config/dsp/persist 校准；它们仍不在 Git。**
`oneplus-ota-fetch` 在本地实机被 disable（本地覆盖 `ENABLE_OTA_FETCH=0`），
tracked overlay 默认已恢复为 enable（公开/GitHub OTA 路径）。

**历史注记**：写这一段时以上实机修改尚未重打包；后续 v1（USB 修复）与 v2（本地传感器
恢复）已重打包、刷机并更新 lock/hash。当前状态以 [P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md)
和 lock 的 `clean_candidate_rebuild` 为准。

## 移动数据后续（2026-12-26，已通过）

上文 modem 小节说“普通数据未证实”是当时状态。后续在应用安装/重启后进一步实测：

1. **手工 ctnet bearer 成功**：`mmcli -m 0 --create-bearer="apn=ctnet,ip-type=ipv4v6"` → Bearer/1；`mmcli -m 0 --bearer=1 --connect` → connected，得到 IPv4
   `10.24.33.241/30`、gw `10.24.33.242`、IPv4 DNS `202.96.128.86/202.96.134.133` 和 IPv6 地址。接口 `qmapmux0.1` 起初仍 DOWN、无地址（MM 没自动应用）；`ip link set qmapmux0.1 up` + `ip addr replace <address>/<prefix> dev qmapmux0.1` 后：
   - `ping -I qmapmux0.1 223.5.5.5`：成功，50.8 ms
   - `ping -6 -I qmapmux0.1 2400:3200::1`：成功
   - `curl --interface qmapmux0.1 https://www.baidu.com`：**HTTP 200** (0.25s)
   - 没有把 WiFi 默认路由改掉；当时只加了临时主机路由测试。
2. **切换到 Nura 推荐的 NetworkManager 方式并持久**：清理手工 bearer/路由后，按 Nura
   `README.md`“Mobile data and SMS”：
   `nmcli con add type gsm ifname '*' con-name mobile apn ctnet gsm.pin-flags 4`，然后
   `nmcli con up mobile` → 成功 activated；NM 日志有 `modem IP method unsupported`，
   IPv4 没有配置，但 IPv6 成功：
   - `qrtr3:gsm:connected:mobile`
   - `qmapmux0.1` IPv6 `240e:47e:34d3:5081:fc7a:85a1:ef03:63d6/64`，IPv6 default via
     `240e:47e:34d3:5081:6c72:7a40:5587:eb9b`
   - `curl -6 https://www.baidu.com` → **HTTP 200**；`curl -6 https://ipv6.baidu.com` → 200
   - Nura 文档本来也写 mobile data（IPv6 only，tests congstar），与我们 NM 行为一致。
   - NM connection 文件：`/etc/NetworkManager/system-connections/mobile.nmconnection`
     (`id=mobile, type=gsm, apn=ctnet, pin-flags=4, ipv4/ipv6 method=auto`)
     已持久；仓库 `build/device-files/mobile.nmconnection` 有同样内容，overlay 安装到相同路径
     (mode 600)。
3. 为了测 ping 装了 `iputils-ping`，为了 `curl` 装了 `curl`（两个小包，已同样只存在于
   实机 rootfs 和文档，不在旧镜像）。

当前状态：**移动数据普通上网已验证**。NetworkManager 连接激活后 `qmapmux0.1`
拿到 IPv6 地址/默认路由，`curl -6` HTTP 200；随后一次手工 `nmcli con up mobile`
在系统稳定后还拿到双栈（IPv4 `10.2.160.200/28` gw `10.2.160.201` + IPv6），
`curl -4` 也 200。手工 ctnet ipv4v6 bearer 同样 IPv4+IPv6。

**重启自动重连有启动竞态（2026-12-26 后续已修复，见
[P2-MOBILE-AUTOCONNECT.md](P2-MOBILE-AUTOCONNECT.md)；下面为原现象）**：一次完整重启后，NetworkManager 的 `mobile`
曾自动 activating → activated，IPv6 curl 200；约 20 秒后 `qmapmux0.0` 接口被重建，
旧 ifindex 6 消失，NM l3cfg 报 `No such device` → `modem-no-carrier` 失败；NM 立即
反复重连，被 ModemManager/carrier 以 `pdn-ipv4-call-throttled`/`pdn-ipv6-call-throttled`
限流，最终 disconnected。等系统稳定后 `nmcli con up mobile` 立刻恢复（且双栈）。
这说明数据通路没问题，但**开机自启 NetworkManager 连接与 modem/81voltd 启用时序冲突**；
Nura 文档也描述了此类取消/限流问题（81voltd 等待 registered 并重试）。
后来已实现：`autoconnect=false` + `oneplus-mobile-connect.timer` 等 modem
registered 后 `nmcli con up mobile`，做 20s 稳定性验证并重试（见下节）。
后续电话/SMS/通话音频均已实测通过；休眠已通过（resume 后 ModemManager 丢失 modem
已由 `oneplus-modem-resume-recover.service` workaround 自动重启恢复，见
[P2-SLEEP-GNSS-BT.md](P2-SLEEP-GNSS-BT.md) 与 [P2-CALL-SMS.md](P2-CALL-SMS.md)）。

## 设置图标缺失 → XDG_CURRENT_DESKTOP 缺失（已修复）

用户报告“桌面/应用列表看不到设置，但 GNOME Software 里显示 Settings 已安装”。

- `org.gnome.Settings.desktop`（GNOME Software 里的 “Settings”，`gnome-control-center`）
  有 `OnlyShowIn=GNOME;`，在 Phosh 下会被 Gio 过滤；**Phosh 的手机设置是
  `mobi.phosh.MobileSettings.desktop`（Name=Mobile Settings，Exec=phosh-mobile-settings，
  OnlyShowIn=Phosh）**。
- 但当前 Phosh 进程环境里 **没有 `XDG_CURRENT_DESKTOP`**（我们直接 greetd 启动
  `phosh-session`，没经过 display manager 设置 DesktopNames）。实测 Gio：
  - env 未设：MobileSettings `should_show=False`，GNOME Settings `should_show=False`
  - `XDG_CURRENT_DESKTOP=Phosh`：MobileSettings True；GNOME Settings False
  - `XDG_CURRENT_DESKTOP=Phosh:GNOME`：两者 True（desktop 文件
    `/usr/share/wayland-sessions/phosh.desktop` 的 `DesktopNames=Phosh;GNOME;`）
- 修复：`/etc/greetd/config.toml` 的 command 改为
  `/usr/bin/env XDG_CURRENT_DESKTOP=Phosh:GNOME XDG_SESSION_DESKTOP=phosh DESKTOP_SESSION=phosh /usr/bin/phosh-session`；
  `build/finalize-ubuntu-rootfs.sh` 同步修改。
- 重启后验证：Phosh `/proc/<pid>/environ` 有 `XDG_CURRENT_DESKTOP=Phosh:GNOME`；
  Gio 中 MobileSettings 和 GNOME Settings 均 `should_show=True`。用户界面是否看到
  “Settings”/“Mobile Settings” 图标待用户目视确认。

## a 槽被 bootloader 判 unbootable → 安装 qbootctl（关键）

加上 XDG env 后重启，系统进了 Android b。用户提供 `售后故障说明.md`，其中记录了
上一次 GPT sde 损坏事故的教训（**不要动 GPT/EDL、尤其不要刷 persist**）。本次
`fastboot getvar` 证明**不是 GPT 故障**：

- `current-slot: b`；`slot-unbootable:a: yes`；`slot-successful:a: no`；
  `slot-retry-count:a: 0`；`slot-successful:b: yes`；`unlocked: yes`
- 结论：Linux a 槽多次启动但**从未被标记 successful**（qbootctl 未安装），
  bootloader 用完重试次数后判 a 槽 unbootable 并回退 Android b。
- 修复：`fastboot set_active a` 后 getvar 确认 `slot-unbootable:a: no`、
  `slot-retry-count:a: 7`、current-slot a（**未刷任何分区，未改 GPT**）；重启回 Linux。
- `apt-cache policy qbootctl` 有 Ubuntu 包 **0.2.2-1build1**；已安装。apt 自动启用
  `qbootctl.service`（`ExecStart=/usr/bin/qbootctl -m`, Type=oneshot）。
  手动 `systemctl enable --now qbootctl.service` 后日志：
  `qbootctl[5654]: SLOT _a: Marked boot successful`，active(exited)。
- 已把 `qbootctl` 与 Phosh 完整应用包加入 `config/packages/phosh.list`，以后重建 rootfs
  也应带 boot-success 服务。**后续一次 `systemctl reboot` 已回到 Linux a 槽**；开机时
  qbootctl.service 自动运行（日志 `SLOT _a: already marked successful`），`qbootctl`
  dump：`Current slot: _a`, `Active 1`, `Successful 1`, `Bootable 1`。
- 没有修改 GPT、super、persist、modemst 或任何分区；与上次售后故障不同。

## 中文屏幕键盘（2026-12-26，用户确认通过）

用户反馈默认 OSK 无中文。原 Stevia 0.53 只有 hunspell/presage/varnam 无 uim，
IBus `libpinyin` source 又被 Stevia 忽略；升级（用户同意）到 **Phosh/Stevia 0.58**
并安装 `phosh-osk-stevia-uim` + `uim-pinyin` 后，输入源
`[('xkb','us'), ('ibus','uim:cn')]` 显示为 **Pinyin**，从键盘 bottom-left layout menu
选择 Pinyin、切换 中/英、输入 `nihao` 并选候选词上屏，用户确认成功。
固定步骤、apt 源与版本见 [P2-CHINESE-INPUT.md](P2-CHINESE-INPUT.md)；app lock 的
`post_uim_upgrade` 也记录了 0.58 版本。stonking 源升级后已 disabled；升级后
greetd/qbootctl/sensors/hexagonrpcd/MHI retry/bluetooth/qsee 等服务仍 active、0 failed。

## 相机验收与颜色调校（2026-12-26，用户确认通过）

Snapshot 先以 Front Camera 与 Main Camera 实拍，用户确认预览/拍照正常；随后用户反馈
颜色偏淡/未校准。根因与修复见 [P2-CAMERA-TUNING.md](P2-CAMERA-TUNING.md)：

- Nura 0.8 tuning YAML 已在 `/usr/share/libcamera/ipa/softisp`，但 apt 的 PipeWire
  1.6.2 `libspa-libcamera.so` 链的是 Ubuntu **libcamera 0.7**（uncalibrated fallback）。
- 用 PipeWire **1.6.12** 源码为 Nura libcamera 0.8 重编该插件并只替换这一个 .so
  （sha256 `08ac5d68…023c`，`ldd` → libcamera.so.0.8）。
- 重启 PipeWire/WirePlumber 后日志：`libcamera v0.8.0`，每颗相机
  `Using tuning file .../softisp/{imx689,imx586,imx471,s5k3m5,gc5035}.yaml`；
  5 个相机仍存在；用户重拍确认颜色正常。
- 修复与源码已入仓库：`config/userland-sources.lock.json` 增 PipeWire 1.6.12
  source archive，`build/fetch-userland-sources.sh` 与 `build/build-userland.sh
  (camera-spa)` 已有步骤；旧候选镜像尚未重打包。

## 音频验收：扬声器通过、麦克风增益修复（2026-12-26）

- **扬声器输出通过**：`pw-play` 默认 Speaker playback 播 2 秒 440Hz，用户确认听到。
  PipeWire/WirePlumber/pipewire-pulse active，UCM Speaker 与 16-bit 规则生效。
- **麦克风录音**最初在 Nura UCM 默认 `VA_DEC0/1 Volume = 108 (24dB)` 时严重削波：
  静默 RMS ~15544–16900、峰值 32768，用户听回放称“人声全是高频噪音，只剩说话顿挫”。
  软件输入音量降到 0.5 只能压 RMS（~1490），ADC 已削波救不回。
- 逐级下调硬件 `VA_DEC0/1 Volume`（amixer numid 5/6），每步录音回放给用户听：
  96 (12dB) 仍破音 → 84 (0dB) 清楚很多但仍破音 → 78 (-6dB) 好很多但 13 个满幅样本
  → **74 (-10dB) 用户确认“人声清楚，没有明显破音，可以接受”**。
  静音段 RMS ~300，录音 RMS ~1366，仅 2 个满幅样本（首尾瞬态）。
- 最终：`VA_DEC0/1 Volume = 74`，在手机
  `/usr/share/alsa/ucm2/OnePlus8Pro/HiFi.conf` 已改，并由
  `build/apply-nura-device-overlay.sh` 的 sed 持久化；其他 UCM 路由/音量不变。
  PipeWire source volume 保持 1.0。
- Nura 通话校准的 13 个文件（`/lib/firmware/oneplus-instantnoodlep/voice/`）属于
  `CS-Voice` + q6cvp 的 ADSP vocproc 链路，由 `sdx55-callaudio` 在通话时使用；
  普通录音 `hw:0,2` 不经过 q6cvp，**不能**直接用这些校准解决普通录音噪声。
  正常录音的解决方法是上面的硬件增益/避免 ADC 削波。通话音频仍待测。
- **重启后已验证**（新 DHCP IP 192.168.7.140）：重新打开 capture 触发 UCM 后
  `amixer cget numid=5/6` 为 `values=74`，UCM 文件仍 74；`/proc/cmdline` 的
  `androidboot.slot_suffix=_a` 确认仍在 Linux slot a，greetd/qbootctl active。
- 详见 [P2-AUDIO-MIC-GAIN.md](P2-AUDIO-MIC-GAIN.md)。

## 电话 / SMS 验收（2026-12-26，用户确认通过）

- **SMS 通过**：Chatty 安装并运行，用户实测确认短信可用。检查时
  `mmcli -m any --messaging-list-sms` 没有列出短信（MM 存储无副本），结论以用户
  Chatty 实测为准。
- **语音通话通过**：用户用 GNOME Calls 实测呼出。`journalctl -b`：
  - `13:24:28` `sdx55-callaudio.service` started，`echo cancellation on`
  - `13:29:38` ModemManager: `unknown -> dialing` / call started
  - `13:29:40` `dialing -> ringing-out`
  - `13:29:41` `sdx55-callaudio`: `voice path on`
  - `13:29:44` `sdx55-callaudio`: `calibration oneplus-instantnoodlep/voice/hs-lte-wb.bin`
  - `13:29:45` `ringing-out -> active`
  - `13:29:49` `active -> terminated`；`voice path off`
- 即通话时启用了 CS-Voice hostless PCM/双麦克风 topologies，OnePlus ACDB 的
  **hs-lte-wb.bin** vocproc 校准被 ADSP 接受，用户确认可通话；说明通话音频/回声消除
  链路确实工作，不再只是“已安装校准文件”。`mmcli` 检查时 modem connected、
  access tech 5gnr、signal 49%。
- 未单独验证：呼入、紧急呼叫、2G/3G 回落、免提（speakerphone）路由、长通话稳定性、
  双 SIM、MMS、群组 SMS。VoLTE 的 IMS 注册细节没有逐项抓取。
- 详细证据与适用范围见 [P2-CALL-SMS.md](P2-CALL-SMS.md)。

## 指纹登记与验证（2026-12-26，用户登记；解锁受 Phosh 限制）

- 初始 `sudo fprintd-list mobian` 显示没有已登记手指；TA/goodix_fp/fprintd 正常。
  （非 root 的 SSH 会话查询会被 polkit 拒，是授权问题，不是设备故障。）
- 用户在本地 GUI Settings → Users → Fingerprint Login 录入 **left-thumb**。
  `fprintd-list mobian` 现在列出 `#0 left-thumb`。
- `sudo fprintd-verify -f left-thumb mobian` 第一次 no-match，第二次稳按 → 输出
  `Verify result: verify-match (done)`，exit 0。**指纹登记与识别通过。**
- Phosh 0.58 锁屏没有指纹入口（用户实测确认）；`loginctl lock-session 1` 返回
  “Session does not support lock screen”，用会话 D-Bus `org.gnome.ScreenSaver.Lock`
  可锁屏但不能指纹解锁。Nura README 亦说明 Phosh 没有 goodix-fp-overlay（蓝环提示
  只在文本控制台）；**Phosh 锁屏指纹解锁不支持，不计为通过**。
- 详见 [P2-FINGERPRINT.md](P2-FINGERPRINT.md)。重启后模板保留尚未复测。

## 休眠唤醒 / GNSS / 蓝牙（2026-12-26，用户确认/实测）

- **休眠唤醒通过**：电池 84% Discharging；先用 `rtcwake -m no -s 15` 设 RTC，再
  `systemctl suspend` 走 systemd sleep.target。13:39:58 `sdx55-gnss-sleep` 停 GNSS、
  进入 `PM: suspend entry (s2idle)`，13:40:05 `PM: suspend exit` 并自动重启 GNSS；
  用户确认屏幕亮起回到锁屏。`rtcwake -m mem` 直接写 `/sys/power/state` 绕过
  sleep hooks，不适用于此验证。WoWLAN 已设 magic 并在 resume 后 `iw` 显示 enabled，
  但没有实际发送 magic packet 测试唤醒。RTC 时钟仍为 1970，休眠时长不精确。
- **resume 后 ModemManager 丢 modem（已 workaround）**：resume 后 `mmcli -L` 无 modem，
  MM 只用 generic 插件/AT 探测失败（“Failed to find primary AT port”）。手动
  `systemctl restart ModemManager` 可恢复。新增 sleep.target hook
  `oneplus-modem-resume-recover.service`：resume 等 5s，无 modem 才重启 ModemManager；
  第三次 suspend 自动执行并恢复（13:47:36 无 modem → 13:47:41 modem 重建 → mobile
  connected，qmapmux0.0 IPv4 10.2.239.155/29 + IPv6 ping 通）。地址会变；
  root cause 仍未修进 Nura 补丁或 ModemManager。
- **GNSS**：20s 读到 162 行/6288B NMEA（含 GPGGA/GSV 等，12 卫星，室内无 fix）。
  普通用户读 `/dev/gnss-sdx55` 曾被拒（PTY root:tty 0600）；新增
  `sdx55-gnss-fix-permissions` + unit drop-in，服务重启后自动 `chgrp dialout; chmod 640`，
  mobian 已直接读到 NMEA。未验证 gpsd/室外 fix。
- **蓝牙**：`bluetoothctl --timeout 15 scan on` 发现 20 台设备；与 **一加 13**
  (`74:E1:47:AB:57:6C`) 配对成功（Paired/Trusted yes），
  `bluetoothctl connect` → Connection successful、Connected yes。蓝牙音频等未测。
- 完整记录见 [P2-SLEEP-GNSS-BT.md](P2-SLEEP-GNSS-BT.md)。

## 移动数据开机自动重连竞态（2026-12-26 已修复）

- 原现象：`mobile` 的 NM autoconnect 在 modem enabling 阶段抢跑，13:26:00 成功后
  13:26:26 `mmgdsi-card-event` 掉线，并快速重试触发 `pdn-ipv4/ipv6-call-throttled`；
  直到约 13:31:28（boot 后约 6 分钟）NM 才自动重连成功。数据通路本身正常。
- 修复：`build/device-files/mobile.nmconnection` 加 `autoconnect=false`；
  `oneplus-mobile-connect.timer` 在 `OnBootSec=30s` 调一次性
  `oneplus-mobile-connect.service`（TimeoutStartSec=600）。helper 等 mmcli
  `state: registered|connected`（最多 240s），等 5s，若 mobile 未 active 则
  `nmcli connection up mobile`，**再观察 20s 仍 active 才成功**；掉线则重新等
  registered 后重试，最多 12 次。resume 时 `oneplus-modem-resume-recover` 重启 MM 后
  等最多 60s 确认 modem，并始终调用同一 helper；resume service TimeoutStopSec=600。
- 开机实测：14:03:26 timer 启动 service → 14:04:39 attempt1 成功 → 14:05:00 检测到
  `connection not stable (attempt 1)` → 14:05:10 attempt2 → 14:05:11 激活 →
  **14:05:31 `mobile up and stable`**。qmapmux0.1 10.24.52.64/25 + IPv6，IPv4/IPv6
  ping 通。由 timer 开始到稳定约 2.5 分钟（原 ~6 分钟）。
- resume 实测：14:07:35 suspend → 14:07:42 no modem → 重启 MM → 14:07:48 modem
  recreated → 14:07:53 mobile-connect 尝试 → 14:07:54 激活 →
  **14:08:14 `mobile up and stable`**（qmapmux0.1 10.7.186.111/27 + IPv6，ping 通）。
- 限制：这是等待/重试 + 关闭 autoconnect 的 workaround（非 QMI/NM 根因修复）；
  首次尝试后掉线仍会发生，靠 20s 验证+重试收敛；12 次都失败时无移动数据；
  只做了一轮开机+resume 验证，尚未统计多次冷启动成功率。详见
  [P2-MOBILE-AUTOCONNECT.md](P2-MOBILE-AUTOCONNECT.md)。

## Flathub（SJTU 镜像）与根分区 ext4 扩展（2026-12-26）

- **根分区**：用户提醒为 Linux 分了 80GB 但 df 只有 7.8G。检查 `sda23` 分区 =
  85,899,345,920 B（80.00GiB）而 ext4 `Block count` 2,097,152×4096 = 8GiB。
  已在线 `resize2fs /dev/sda23` 扩到 20,971,520 blocks（80GiB），df →
  **79G total, 5.8G used, 73G avail, 8%**；只改 ext4 元数据，未改 GPT。详见
  [P2-ROOTFS-GROW.md](P2-ROOTFS-GROW.md)。
- **Flathub（最终 SJTU）**：`flatpak 1.16.6-1`、`gnome-software 50.0-1`、
  `gnome-software-plugin-flatpak 50.0-1` 已安装并加入 `config/packages/phosh.list`。
  `flatpak remotes` → `flathub https://mirror.sjtu.edu.cn/flathub system`。
  vendored `flathub-sjtu.flatpakrepo`（官方 GPGKey、仅改 URL）+ systemd ensure
  service（`--from` 后必须显式 remote-modify 到 SJTU）+ `oneplus-flathub-appstream.timer`
  （OnBootSec=60s）。`flatpak search org.gnome.Calculator` 返回 flathub 51.1，
  `remote-info` 正常；timer 日志 `Pulled appstream2/aarch64 from flathub` 成功；
  gnome-software.service 已重启。
- USTC 先试过：`flatpak remote-ls` 可工作，但 AppStream 的 appstream2 delta 未命中，
  302 到 dl.flathub.org 官方仅 ~90KB/s (180s 超时)；SJTU 同对象 1.77MB/s 且命中，
  经用户确认改用 SJTU。**未实际 `flatpak install` 应用/从 GNOME Software 界面点装**，
  需用户打开 Software 看 Flathub 列表/安装一项。详见 [P2-FLATHUB.md](P2-FLATHUB.md)。

## USB 网络 / USB 模式选择器（2026-12-26，Windows 端仍待管理员验证）

- **Nura 的 USB 弹窗**：`usb-moded-notify`（`postmarketos-ui-phosh` →
  `postmarketos-usb-moded` → `umtprd` + `usb-signaller` + `usb-moded-notify`）。
  我们已从上游 f97ccef1 安装 Python daemon 到 `/usr/bin/usb-moded-notify`、
  user service 到 `/usr/lib/systemd/user/` 并为 mobian enable 到
  `graphical-session.target.wants`。`systemctl --user` active；journal 显示
  `Monitoring USB events...`、`Available modes: [...]`、`Current mode: developer_mode`
  并无异常；15:09 新 boot 的 journal 还显示 `Event: USB connected` 并再次列出 5 种
  模式（Phosh Notify Daemon 可用；无截图）。15:13:56 的日志更有真实
  `Action clicked: host_mode` → 说明通知显示且动作按钮到达 set_mode（本会话没发
  host_mode 的 gdbus 调用）。无截图/未目视。
- **手机端 USB 网络根因（已修）**：Ubuntu 的
  `/usr/lib/NetworkManager/conf.d/10-globally-managed-devices.conf` 只放行
  wifi/gsm/cdma，加上 `/usr/lib/udev/rules.d/85-nm-unmanaged.rules` 对所有
  devtype=gadget 设 `NM_UNMANAGED=1`，导致 usb0 unmanaged（GENERAL.REASON 77）、
  usb-signaller developer-mode 的 nmcli connection 激活失败。已用同名 `/etc`
  文件覆盖（NM 加 `except:type:ethernet`；85 udev gadget 规则加
  `ENV{INTERFACE}!="usb0"`），`udevadm test` 无 NM_UNMANAGED。**reboot 验证通过**：
  新 boot（15:09）`nmcli device show usb0` = 已连接 / Developer mode /
  172.16.42.1/16（无需手动 nmcli），`unudhcpd@usb0` active（172.16.42.1→.42.2 的
  DHCP）；mobile timer 也在 15:11:15 自动重连。
- 模式切换实测：15:13:44 `set_mode(charging_only)` 成功（UDC not attached、gadget
  目录消失、usb0 消失、无错误）→ 15:13:47 `set_mode(developer_mode)` 约 5s 后
  `Gadget enabled`/UDC Developer 回来。之后用户点击了通知的 Host 按钮（日志
  `Action clicked: host_mode`）切到 Host role；15:14:12 从 Host 调
  `set_mode(developer_mode)` 返回 **`UDC failed`**（role 回 Device 但 gadget 未建，
  mode_request 变 charging_only）；15:16 reboot 才恢复默认 developer_mode
  （os_desc/usb0/通知器都自动回来，mobile attempt 2 后 `mobile up and stable`）。
  **Host→Device 即时切换失败**，属于 usb-signaller 该版本/现场限制；充电 ↔
  developer 的切换可用。
- **Windows 端仍未解决验证**：PnP `USB\VID_1D6B&PID_0103\...` = USB Composite
  Device, usbccgp Problem 10, ProblemStatus 0xC000000E；手机 UDC 只到 addressed。
  Win 还有之前实验遗留的 `usbipd` Shared（`1-6`）；本 session 非管理员无法
  `usbipd unbind` 或 `pnputil /restart-device`。Windows inbox usbncm 要求
  `WINNCM` OS descriptor；本地 patch2 已设置 os_desc（WINNCM, use=1,
  b_vendor_code=0xcd, qw_sign=MSFT100, os_desc/c.1）+ 原生 aarch64 重编
  （sha256 2dc3d1e5…）并在 reboot 后验证 os_desc 自动存在、usb0 自动
  Developer mode 172.16.42.1/16、usb-moded-notify 收到 USB connected、mobile
  自动恢复。第一次 73d0… 构建因 delete 里 rmdir os_desc 报 EPERM 导致 usb0
  断开，已修正为只删 symlink。需用户管理员 `usbipd unbind --busid 1-6` + 物理重插
  来验证 Windows；如仍不行，按 Nura
  README 在设备管理器手动选 Microsoft → UsbNcm Host Device。详见
  [P2-USB-NETWORK.md](P2-USB-NETWORK.md)。
- **最终根因更新（16:30，Nura A/B 实测）**：不是 bcdUSB/VID/PID/OS descriptor；是
  usb-signaller 把设备树 compatible `oneplus,instantnoodlep`（含逗号）当 USB
  serialnumber，Windows usbccgp 启动失败 Code10。Nura boot.img 的 initramfs g1
  用 serial `postmarketOS` 正常（Windows USB Composite Device OK + MI_00
  UsbNcm Host Device OK，网卡 Up，ssh root@172.16.42.1 成功）。在 Nura g1 只改
  serial 为 oneplus,instantnoodlep 立刻复现 USB Composite Device/无网卡/port22
  失败，改回 postmarketOS 恢复；改 bcdUSB=0x0320、VID=1d6b:0103 都仍 OK。
  修复：本地 usb-signaller patch 0003 清洗 serial（非法回退 postmarketOS）。
  手机已刷回 Phosh 初始候选（8GiB，boot 60d58973，sparse 77fea55e），当前是未
  打 USB 修复的原始 Code10 状态；patch 0003 尚待重新打包/装机验证。详见
  [P2-USB-NETWORK.md](P2-USB-NETWORK.md) 末尾“最终根因”。
