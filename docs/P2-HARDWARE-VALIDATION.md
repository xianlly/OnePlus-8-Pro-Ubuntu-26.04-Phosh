# P2 真机硬件验收记录（2026-12-26，持续更新）

设备：OnePlus 8 Pro IN2020，serial `c392981e`。A 槽为 Linux（`debian` 分区，80 GiB），
Android b 槽仍可启动。`super`、`boot_b`、`dtbo_b` 未改。前序首启记录见
[P2-FIRST-BOOT-DEBUG.md](P2-FIRST-BOOT-DEBUG.md)。本文是之后通过 Wi‑Fi SSH 的实测。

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

### 指纹（TA 已加载，未登记手指）

- 从备份 tar `odm/vendor/firmware/gfp9608.{mdt,b00..b07}` 抽出 → `fingerprint-ta-install`
  → 生成 `/lib/firmware/gfp9608.mbn`（7,033,563 B，SHA-256
  `5467fdbecb76a912693c855a72974b909d5caa51993ce53318208e4294bc838b`）。这份是 IN2020 CN
  本机备份，hash 与 Nura 脚本里国际 OTA 常量不同；loader 报告 `Trusted application available`。
- `qsee-app-loader@gfp9608.service` active，并已 enable（`multi-user.target.wants`），
  重启后仍 active。`fprintd-list mobian` 找到 `Goodix optical under-display sensor (Oplus QSEE TA)`；
  “User mobian has no fingers enrolled”。**未做指纹登记/解锁测试**。

### 语音校准与音频

- 从 Android b 的 `/odm/etc/acdbdata` 取 `Global_cal.acdb`、`Handset_cal.acdb`、`Speaker_cal.acdb`
  等 → `oneplus-voicecal` → 写出 13 个文件到
  `/lib/firmware/oneplus-instantnoodlep/voice/`（topologies.bin、hs/spk × gsm/wcdma/lte × nb/wb）。
- PipeWire 可见 Built-in Audio Speaker、Stereo Microphones 与 5 个 libcamera 视频源。
- **未做播放/录音/通话音频和相机拍照测试**。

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
- **实际扫描/配对未验证**。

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
  `SMS`、电话、VoLTE/通话音频也未测试。后续需要正确 APN（如 `ctnet`）的 bearer 和
  NetworkManager/qmapmux 接口接管。

## 目前已写入仓库的自动化修复

见 `build/apply-nura-device-overlay.sh` 本轮新增：

- `10-fastrpc.rules`（FastRPC 节点 owner/group `fastrpc`）
- `vendor/bootmac-0.7.1` + `bootmac@.service` + `90-bootmac-bluetooth.rules`
- `/lib/firmware/qcom/sdx55m` symlink
- `build/device-files/oneplus-mhi-retry(.service)` 并把 `oneplus-mhi-retry.service` enable
- enable `qsee-app-loader@gfp9608.service`（受 `25-ta-present.conf` 条件约束）

**未纳入镜像**：指纹 TA/Android vendor sensor config/ACDB/proximity 校准来自本机的
`backup-phone-20261210` 与 Android b 分区，属于设备专属专有数据，不应写进普通 Git
镜像；它们是在实机上通过 SSH 安装的。`oneplus-ota-fetch` 在实机已被 disable，等可正常
访问 Google 的环境再决定是否恢复。

**重要**：以上实机运行时修改尚未重新打包成 raw/sparse；`config/p2-candidate.lock.json`
顶部的 hashes 仍是第一次成功启动到 Phosh 的镜像（不含这些后加文件）。下一步需在
chroot 中镜像同样的静态 overlay 并生成新 raw/sparse，更新 lock 与 SHA；然后才可声称
“新候选包含全部修复”。实机当前 rootfs 已含修复并已重启验证。
