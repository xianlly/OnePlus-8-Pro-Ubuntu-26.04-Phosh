# P2 USB 网络 / USB 模式选择器（2026-12-26）

## 结论速览

> **最终根因（16:30 实测，优先于下方中间结论）**：Windows 的 usbccgp 不能接受
> usb-signaller 用设备树 compatible 串生成的 USB 序列号
> **`oneplus,instantnoodlep`（含逗号）**。Nura 的 g1 gadget serial 是合法的
> `postmarketOS`，所以 Windows 自动绑定 UsbNcm。已在 Nura 上通过后台 A/B 证明：
> 只改 serial 成 `oneplus,instantnoodlep` → `USB Composite Device`/网卡消失/SSH
> 不通；改回 `postmarketOS` → 恢复 OK。bcdUSB、VID/PID、OS descriptor 均已排除。
> 修复见 `build/patches/usb-signaller/0003-sanitize-usb-serial.patch` 与文末。

- Nura 插 USB 后的小弹窗应用叫 **`usb-moded-notify`**（不是 GNOME 设置）。它来自
  postmarketOS 的 `postmarketos-usb-moded` 依赖链：
  `postmarketos-ui-phosh → postmarketos-usb-moded → umtprd + usb-signaller + usb-moded-notify`。
  上游：<https://gitlab.postmarketos.org/postmarketOS/usb-moded-notify>。
  Nura 的 README Windows 指引（设备管理器 → 更新驱动 → Microsoft → **UsbNcm Host
  Device**）说明它的 USB 网络也是 CDC NCM gadget。
- 我们之前只装了 `usb-signaller`，**没装 `usb-moded-notify`**，所以没有模式选择弹窗。
- 我们 `usb0` 之前一直是 **NetworkManager unmanaged**，developer-mode 的 nmcli
  连接激活失败，所以也没有 172.16.42.1 的 USB SSH。原因有两层（见下），已修。
- Windows 侧之前一直 **Code 10**。查到两点：
  1. 老实验把手机 `usbipd bind --force` 成 **Shared** 后没有解绑，当前 Windows
     需要管理员 `usbipd unbind --busid 1-6` 才能清除；本次 session 非管理员，做不到
     （Access denied），可能因此 Windows 没有重新枚举/读取新 descriptor。
  2. 我们的 usb-signaller 原先没有设置 Microsoft OS descriptor，Windows 的 inbox
     `usbncm.inf` 需要 `USB\MS_COMP_WINNCM` 或 `USB\Class_02&SubClass_0d&Prot_00`
     才会自动绑定；Nura README 教手动选驱动。已给 usb-signaller 打补丁，每次创建
     `ncm.*` gadget 时自动设置 `WINNCM` OS descriptor（见下）；原生重编、安装并在
     reboot 后验证 os_desc 自动出现。
- **手机侧已修复并 reboot 验证**（15:09 新 boot）：`usb-signaller.service` active，
  os_desc use=1 / 0xcd / MSFT100 / compatible_id=WINNCM 自动设置，usb0 自动
  managed → **已连接 / Developer mode / 172.16.42.1/16**，`unudhcpd@usb0` active；
  `usb-moded-notify` 随 graphical session 启动并收到 `USB connected` 事件；
  mobile 也由开机 timer 自动恢复。注意重启后 Wi-Fi DHCP 因随机 MAC 改变：
  第一次 reboot .20→**.84**，第二次 reboot .84→**.72**；mDNS 当时不可解析——
  后续用当前 DHCP/扫描（Windows Get-NetNeighbor）找 IP。
- **尚未完成 Windows 端最终验证**（不是管理员；无法 unbind usbipd/重启设备）。
  管理员执行 unbind + 物理重插后的步骤见文末。

## Nura 的 usb-moded 依赖

`pmaports 435205da main/postmarketos-usb-moded/APKBUILD`：

```
depends="umtprd usb-signaller usb-moded-notify"
```

- `usb-signaller`：USB gadget 管理 / D-Bus 服务 `com.meego.usb_moded`。
- `usb-moded-notify`：监听 `com.meego.usb_moded.sig_usb_event_ind`
  （`USB connected` / `mode_requested_show_dialog`），弹 Phosh 通知
  “USB mode: Developer / Select mode to change USB connection.”，按钮可选
  `charging_only`、`developer_mode`、`tethering_mode`、`mtp_ffs_mode`、`host_mode`
  等；点击调用 `set_mode`。屏幕锁定时它跳过通知（logind `LockedHint`）。
- Nura `postmarketos-usb-moded` 默认 profile 可 `developer_default`
  (`usb-signaller.toml default_mode=developer_mode`) 或 `charging_default`。
  我们沿用 Nura README 首启 USB 网络要求：`developer_mode`。

我们安装的 `usb-moded-notify` 源 commit **f97ccef1ec2b8ead05d10907b7fd2b216e4cc2bd**
（2026-11-23，GPL-3.0-or-later，Python 脚本保留原 header），文件：
`build/device-files/usb-moded-notify` → `/usr/bin/usb-moded-notify`；
`build/device-files/usb-moded-notify.service` →
`/usr/lib/systemd/user/usb-moded-notify.service`，为 mobian 用户 enable 到
`graphical-session.target.wants`。该 target 在 Phosh session 里 active；
org.freedesktop.Notifications = **Phosh Notify Daemon 0.58.0**。

运行时依赖 `python3-dbus 1.4.0-1build2`、`python3-gi 3.56.2-1`、
`gir1.2-notify-0.7 0.8.8-1` 都已在手机，且已加入 `config/packages/phosh.list`。

## 手机侧根因：NetworkManager 不管理 usb0

日志（修之前）：

```
NetworkManager: manager: (usb0): new Ethernet device ...
NetworkManager: audit: op="connection-add" name="Developer mode" result="success"
usb-signaller-developer-mode: 连接 "Developer mode" 已成功添加
NetworkManager: op="connection-activate" name="Developer mode" result="fail"
  reason="No suitable device found for this connection (device wlp1s0 not
  available because profile is not compatible with device ...)"
nmcli device status: usb0  ethernet  未托管
nmcli device show usb0: GENERAL.STATE 10; GENERAL.REASON 77 (unmanaged via udev rule)
```

`usb-signaller-developer-mode`（0.4.3 自带脚本）内容要点：

```
nmcli connection add con-name "Developer mode" type ethernet ifname usb0 \
  ipv4.method manual ipv4.addresses 172.16.42.1/16 save no
nmcli connection up "Developer mode"
systemctl start unudhcpd@usb0        # DHCP server: 172.16.42.1 -> .42.2
```

它假设 NM 管理 `usb0`（Nura/postmarketOS 就是如此）。Ubuntu 有两层挡住：

1. `/usr/lib/NetworkManager/conf.d/10-globally-managed-devices.conf`
   `unmanaged-devices=*,except:type:wifi,except:type:gsm,except:type:cdma`
   —— 没有 ethernet。
2. `/usr/lib/udev/rules.d/85-nm-unmanaged.rules`
   `ENV{DEVTYPE}=="gadget", ENV{NM_UNMANAGED}="1"`
   —— 所有 USB gadget 接口被 udev 标记 unmanaged（所以即使加了 ethernet 例外，
   GENERAL.REASON 还是 77）。试过用后面的 99 规则写 `NM_UNMANAGED=0` 不生效；
   正确做法是同名 `/etc/udev/rules.d/85-nm-unmanaged.rules` 覆盖。

修复文件（都已在手机生效，并纳入 overlay）：

- `/etc/NetworkManager/conf.d/10-globally-managed-devices.conf`（同名覆盖 /usr/lib）：
  `unmanaged-devices=*,except:type:wifi,except:type:gsm,except:type:cdma,except:type:ethernet`
- `/etc/udev/rules.d/85-nm-unmanaged.rules`（同名覆盖）：gadget 规则加
  `ENV{INTERFACE}!="usb0"`，只放行 usb0，其它 gadget 仍 unmanaged。
  `udevadm test --action=change /sys/class/net/usb0` 确认 usb0 不再有
  `NM_UNMANAGED=1`。
- 手机现场：`nmcli device show usb0` → STATE **100 (connected)**，CONNECTION
  **Developer mode**，IP4 **172.16.42.1/16**；`unudhcpd@usb0.service` active
  (`/usr/bin/unudhcpd -i usb0 -s 172.16.42.1 -c 172.16.42.2`)。
  `nmcli device set usb0 managed yes` 是修复时的手动临时步骤；**reboot 验证已通过**：
  新 boot 下无需手动执行，usb0 已自动从 unmanaged 变成 `已连接 / Developer mode`，
  并重新有 172.16.42.1/16；unudhcpd active。
- 先前 NetworkManager restart 导致 `qrtr3` GSM 变成 disconnected（mobile 连接
  `autoconnect=false`，仅开机 timer 会调 `/usr/local/bin/oneplus-mobile-connect`）。
  手动重启 NM 后要跑 `sudo oneplus-mobile-connect`；正常开机不需。**这是手动
  重启 NM 的副作用，不是 USB 修复引入的永久问题。**

## usb-moded-notify 安装与验证（手机）

```
sudo install -Dm755 ... /usr/bin/usb-moded-notify
sudo install -Dm644 ... /usr/lib/systemd/user/usb-moded-notify.service
# mobian:
systemctl --user daemon-reload
systemctl --user enable --now usb-moded-notify.service
```

结果：`systemctl --user is-active usb-moded-notify` = **active**，enabled；
user service 文件 `ExecStart=/usr/bin/usb-moded-notify`，加了
`Environment=PYTHONUNBUFFERED=1`。重启服务后 journal：

```
usb-moded-notify[...]: Monitoring USB events...
usb-moded-notify[...]: Available modes: ['developer_mode', 'tethering_mode', 'charging_only', 'mtp_ffs_mode', 'host_mode']
usb-moded-notify[...]: Current mode: developer_mode
```

无异常（说明 `show_notification()` 调用完成，Phosh Notify Daemon 接受通知）。
不插拔或锁屏会跳过（代码设计）。**没有截图/未做人工屏幕目视确认**，但日志显示
实际动作按钮点击（见下）：

**模式切换实测（D-Bus + 通知动作）：**

- 15:13:44 `set_mode(charging_only)` → `UDC state=not attached`、gadget 目录消失、
  usb0/Developer mode connection 消失，没有 usb-signaller 错误 → 我们补丁的
  delete（只删 os_desc symlink）成功，charging 模式切换成立。
- 15:13:47 `set_mode(developer_mode)` → 约 15:13:52 `Gadget enabled`，UDC Developer
  回来（过程约 5 秒；我当时 sleep4 的即刻检查过早，看到 no-udc）。
- 15:13:56 usb-moded-notify 日志 **`Action clicked: host_mode` → `Setting mode:
  host_mode`** → usb-signaller 切到 Host role。本会话只通过 gdbus 发过
  charging_only/developer_mode，**没有**发 host_mode；这是 Phosh 通知上的 Host
  按钮被真实点击（说明通知显示且按钮 → set_mode 链路工作；无截图）。
- 15:14:12 从 Host 调 `set_mode(developer_mode)` → D-Bus 错误 **`UDC failed`**
  （日志 role 从 host→device 了但 gadget 未建立；mode_request 变 charging_only）。
  **Host→Device 的即时切换失败**，随后 reboot（15:16）恢复默认 developer_mode：
  usb0/Developer mode/172.16.42.1、os_desc 自动、通知器 active、mobile 重试
  attempt 2 后 `mobile up and stable`（15:18:37）。Host→Device 即时切回是
  usb-signaller 该版本/本次现场的限制，不阻断默认 developer_mode 和
  charging_only ↔ developer_mode 的切换。

D-Bus 检查（mobian 可调用，usb-signaller D-Bus policy 允许读方法）：
`gdbus introspect --system --dest com.meego.usb_moded ...` 有 `set_mode`,
`mode_request`, `get_modes`, 信号 `sig_usb_event_ind`；`get_modes` 实际返回
`developer_mode,tethering_mode,charging_only,mtp_ffs_mode,host_mode`。

## usb-signaller OS descriptor 补丁

原 gadget（`/sys/kernel/config/usb_gadget/usb-signaller-developer`）：
VID `0x1d6b`, PID `0x0103`, bcdDevice 0x0702, bcdUSB 0x0320, 只含 `ncm.usb0`；
`os_desc/use=0`, `b_vendor_code=0x00`, `qw_sign` 空、NCM
`os_desc/interface.ncm/compatible_id` 空 → Windows 不会自动用 inbox `UsbNcm`。

Windows `C:\Windows\INF\usbncm.inf` 的 Models 是：

```
%UsbNcm.DeviceDesc%=UsbNcm_Device, USB\MS_COMP_WINNCM, USB\Class_02&SubClass_0d&Prot_00
%UsbNcm.DeviceDesc% = "UsbNcm Host Device"
```

手动设置验证（已试，见下）后 `compatible_id=WINNCM`, `use=1`,
`b_vendor_code=0xcd`, `qw_sign=MSFT100`, symlink `os_desc/c.1 → configs/c.1`。
内核 f_ncm 支持这些 configfs attribute（`ncm_os_desc`, `ncm_ext_compat_id`）。

补丁：`build/patches/usb-signaller/0002-ncm-microsoft-os-descriptor.patch`
（在 Nura 0.4.3 patch1 之上）：

- `gadget.rs` create：`default_function.starts_with("ncm.")` 时写 os_desc 属性、
  NCM compatible_id=WINNCM、建 `os_desc/c.1` symlink（在 UDC bind 之前）。
- `gadget.rs` delete：只删 `os_desc/c.1` symlink。**不能 rmdir os_desc**：实测
  configfs `rmdir` 返回 **EPERM**。第一次构建因此踩坑：旧二进制 shutdown 的
  set_mode(charging_only) 因 os_desc link EBUSY；新二进制随后 rmdir os_desc
  EPERM，gadget 残留、usb0 断开。改为只删 symlink 后 delete 成功，os_desc
  随父 gadget 目录一起消失。
- 接入：`build/fetch-userland-sources.sh` 在拷贝 Nura pmaports patch 后追加本地
  patch 并 `apply_glob_patches ... 2`；`components.lock.json` 与
  `userland-sources.lock.json` 的 patch 数 1→2 + `local_patches`。
- 已 `patch -p1 --dry-run` 验证可独立应用。手机上原生 aarch64
  `cargo fetch --locked` + `cargo auditable build --release --frozen`（USTC sparse
  crates mirror，独立 CARGO_HOME）。
  第一次构建（含 rmdir bug）sha256 `73d0b88d…05baf`，安装重启后 usb0 未能恢复；
  修为只删 symlink 后增量重编 10.61s，新二进制 sha256
  **`2dc3d1e5112030c5f251345542b87b492db5f58e592f768bd56479548d605f79`**
  （4,303,848 B，已装 `/usr/bin/usb-signaller`，旧二进制备份在
  `/home/mobian/usb-signaller.0.4.3-orig-nura1.bin`）。
- **新 boot 验证（15:09）**：`usb-signaller.service` active / Result success；
  `/sys/.../os_desc/use=1`, `b_vendor_code=0xcd`, `qw_sign=MSFT100`,
  `compatible_id=WINNCM`, `os_desc/c.1` symlink 自动存在（不是手动写入）；
  UDC `a600000.usb` 已绑定、手机 state addressed（Windows 端仍未完成配置）。
  `nmcli device show usb0` → 已连接 / Developer mode / 172.16.42.1/16；
  usb-moded-notify journal 显示 15:09:43 modes 列表、15:09:44
  `Event: USB connected`、再列 modes；mobile oneplus-mobile-connect 在 15:10 起
  15:11:15 成功激活 mobile。

关于 Windows 2026-09 KB5124008 的 NCM NTB 参数校验：内核 f_ncm 的
`wNdpInDivisor=4`, `wNdpOutDivisor=4`（≥4 且 2 的幂），**不受影响**（不是本次问题）。

## Windows 侧现场与验证阻塞

- PnP：`USB\VID_1D6B&PID_0103\6&19A726CE&0&6`, FriendlyName USB Composite
  Device, Service `usbccgp`, Status Error, Problem **10 (CM_PROB_FAILED_START)**,
  ProblemStatus `0xC000000E`。手机 UDC `state=addressed`（host 没完成 config）。
  Win 日志同一错误自 10:09 起反复。
- 之前 10:11（东八区）尝试过 `usbipd bind --force --busid 1-6`，且 10:14 在设备
  管理器卸载过设备；当前 `usbipd list` 仍显示 `1-6 1d6b:0103 USB Composite Device
  Shared`。`usbipd unbind`/`pnputil /restart-device`/`pnputil /scan-devices` 都
  因非管理员 Access denied。
- 我们在 OS descriptor 手动设置后做过慢速重枚举：UDC unbind 5s（Windows PnP 里
  设备消失）→ rebind（UDC addressed）→ Windows 仍 Error；最近 30 分钟
  Kernel-PnP Configuration 里**没有任何 VID_1D6B 新事件**（只有旧 10:14），
  推测 usbipd 的 Shared VBoxUSB filter 仍在拦截正常枚举。
- 结论：**需要管理员清理 usbipd + 物理重插** 才能知道 OS descriptor 是否足够；
  若仍不识别，按 Nura README 手动为 composite device 选 **Microsoft → UsbNcm
  Host Device**（`usbncm.inf` 在系统 DriverStore 里存在：
  `...\usbncm.inf_amd64_2bbb02e635dbfb61\UsbNcm.sys`）。

## 用户需要做的最后验证（Windows，管理员 PowerShell）

```powershell
# 1) 清除之前实验的 usbipd 绑定（必须管理员）
& 'C:\Program Files\usbipd-win\usbipd.exe' unbind --busid 1-6
& 'C:\Program Files\usbipd-win\usbipd.exe' list     # STATE 应为 Not shared

# 2) 物理拔掉手机 USB 线，等 3 秒，再插回
# 3) 等几秒，查看是否变成 UsbNcm Host Device / 网络适配器
Get-PnpDevice -PresentOnly | Where-Object {$_.InstanceId -like '*VID_1D6B*'} |
  Select-Object Status,Class,FriendlyName,InstanceId,Problem
Get-NetAdapter
```

成功标志：Windows 出现 `UsbNcm Host Device` 且 Status OK；手机 UDC state 应
`configured`，`ip -br addr show usb0` 有 172.16.42.1/16 且 carrier up；Windows
应为 172.16.42.2（unudhcpd DHCP），然后 `ssh mobian@172.16.42.1` 可用。

若仍显示未知/Code 10：设备管理器 → USB Composite Device（或黄色感叹号设备）→
右键 Update driver → Browse my computer → Let me pick → **Network adapters** →
**Microsoft** → **UsbNcm Host Device**（Nura README 的官方步骤）。

## 代码/文件清单

- `build/device-files/usb-moded-notify`（上游脚本）, `.../usb-moded-notify.service`
- `build/device-files/10-globally-managed-devices.conf`
- `build/device-files/85-nm-unmanaged.rules`
- `build/patches/usb-signaller/0002-ncm-microsoft-os-descriptor.patch`
- `build/apply-nura-device-overlay.sh`（安装上述文件 + mobian user wants symlink）
- `build/fetch-userland-sources.sh`（应用本地 usb-signaller patch2）
- `config/packages/phosh.list`（USB runtime: unudhcpd/net-tools/python3-dbus/
  python3-gi/gir1.2-notify-0.7）
- `config/components.lock.json`, `config/userland-sources.lock.json`（usb-signaller
  patch 数 2 + local_patches）

## 仍待

- [x] usb-signaller 原生重编 → 安装 2dc3… → reboot 验证 os_desc（WINNCM, 1, 0xcd, MSFT100, c.1）自动设置
- [x] reboot 验证：udev/NM 自动 managed usb0（Developer mode 172.16.42.1）；usb-moded-notify 随 graphical-session 启动并收到 USB connected；mobile 自动恢复
- [x] ~~用户管理员 `usbipd unbind` + 物理重插~~ → 不再需要；根因是 serialnumber，patch 0003 + clean candidate 已在 Windows 原生复验（见文末）
- [x] 通知动作日志：15:13:56 有真实 `Action clicked: host_mode`；charging_only→developer_mode 的 D-Bus 切换成功（Host→Device 即时切回失败，reboot 恢复）
- [x] 用户目视确认通知 UI（clean candidate 第二次冷启动，见文末；日志 + 用户确认，无截图）

## 最终根因（16:30 实测）：USB serialnumber 含逗号

### 对照步骤与实测结果

1. Nura 官方 `nura-rootfs.sparse.img`（1,015,056,660 B，SHA256 `4d1c718d…`）
   整盘刷进 sda23；Nura 官方 `boot.img` 刷 `boot_a`；`current-slot=a`，未动 super/GPT。
   Nura 的 GPT 是 **4096 字节扇区**（`deviceinfo_rootfs_image_sector_size="4096"`），
   含 `pmOS_boot`（offset `0x800000`, UUID `1ee3121d…`）和 `pmOS_root`
   （offset `0x1e800000`, UUID `89d1f32b…`）。仅刷 root 切片时 initramfs 能起 USB
   但缺 pmOS_boot 到不了 rootfs/SSH；刷完整 sparse 后正常。
2. Nura 完整启动（OS `Nura edge`, kernel `7.2.0 #114-postmarketos-qcom-sm8250`）后：
   - `systemctl is-active usb-signaller` = **inactive** → USB SSH 不是 usb-signaller，
     是 **boot.img/initramfs 的 `g1` gadget**。
   - `/sys/kernel/config/usb_gadget/g1`: `idVendor=0x18d1`, `idProduct=0xd001`,
     `serialnumber=postmarketOS`, manufacturer `OnePlus`, product `OnePlus 8 Pro`,
     `configs/c.1/strings/0x409/configuration=USB network`, function `ncm.usb0`,
     `bcdUSB=0x0210`, `bcdDevice=0x0702`, `max_speed=super-speed-plus`,
     bDeviceClass/SubClass/Protocol = `0x00/0x00/0x00`, `os_desc/use=0`。
   - 启动时 USB `high-speed`, `state=configured`；`usb0 UP 172.16.42.1/16`。
   - Windows: parent `USB\VID_18D1&PID_D001\POSTMARKETOS` USB Composite Device
     **OK**；child `USB\VID_18D1&PID_D001&MI_00\7&…` **UsbNcm Host Device OK**；
     网卡 `以太网 3 / UsbNcm Host Device` **Up**；Windows IP `172.16.42.2/24`；
     `sshd` 172.16.42.1:22 open；`ssh root@172.16.42.1`（README：临时密码 root）成功。
3. Nura g1 上的隔离 A/B（均由 setsid 后台脚本在自身 USB SSH 上执行，30s 后自动回滚，
   防止 unbind 切断 SSH 后无法恢复）：

   | 只改什么 | Windows 结果 |
   |---|---|
   | 无（原样：18d1:d001, serial postmarketOS, bcdUSB 0x0210, high-speed） | UsbNcm Host Device OK，网卡 Up，port22 True |
   | `bcdUSB 0x0210 → 0x0320` | 仍 **UsbNcm Host Device OK**，next boot 速度 **super-speed**，port22 True（不是原因） |
   | `idVendor/idProduct 18d1:d001 → 1d6b:0103`（serial 仍 postmarketOS） | 仍 **USB Composite Device OK + UsbNcm Host Device #34 OK + port22 True**（不是原因） |
   | `serialnumber postmarketOS → oneplus,instantnoodlep`（其它不变） | 立刻变 **USB Composite Device**（usbipd 名称）/ 网卡消失 / port22 不通；日志 `wrote serial=oneplus,instantnoodlep`→ `reverted serial=postmarketOS` 后恢复 OK |

   所以唯一能复现 Code10 的变量是 USB **serial string**。含逗号的序列号使 Windows
   不走 snapshot serial 实例（我们的实例是位置路径
   `USB\VID_1D6B&PID_0103\6&19A726CE&0&6`），usbccgp 启动失败
   Problem10/0xC000000E。Nura 的 `postmarketOS`（仅字母）正常，实例为
   `…\POSTMARKETOS`。

### 修复

- usb-signaller `src/udc.rs` 用 `/sys/firmware/devicetree/base/compatible` 第一串
  （OnePlus：`oneplus,instantnoodlep`）作为所有 gadget 的 serialnumber。
- **新增** `build/patches/usb-signaller/0003-sanitize-usb-serial.patch`：
  仅允许 `[A-Za-z0-9_-]`，否则回退到 A/B 已实测可用的 `postmarketOS`；传给
  `ConfigFsGadget::create` 改为 `&serialnumber`。
- `build/fetch-userland-sources.sh` 拷贝本地 `0002`+`0003` 并应用 **3** 个补丁；
  `components.lock.json`/`userland-sources.lock.json` patch 数 2→3 + local_patches。
- `0002`（WINNCM OS descriptor）**不是**本问题的修复，保留仅作先前尝试记录；
  真正必需的是 0003。Nura g1 原厂没有 os_desc（use=0）也正常。
- 修好后预期：Windows 应显示 parent USB Composite Device OK + child
  `UsbNcm Host Device` OK，网卡 Up 172.16.42.2，`ssh mobian@172.16.42.1` 可用。
  （写这段时的手机是刷回的初始候选；后来 clean candidate 已重打包、装机并两次
  冷启动复验，见下一节。）

### 恢复状态

- 测试后已刷回 `.work/p1/ubuntu-resolute-phosh.sparse.img`（SHA256
  `77fea55e3c1363ed038a0bf8400567738d0eea341c987b31358e5dc26699df46`）到 sda23，
  `.work/p1/boot-ubuntu-probe-initrd.img`（`60d58973…`）到 boot_a 并 reboot。
  Windows 又看到 `USB\VID_1D6B&PID_0103\6&19A726CE&0&6` Code10——即未打 USB 修复的
  “Phosh 原始候选状态”。原 live 上的所有 later fixes 未保留在这个已刷回初候选里。

## clean candidate 最终验证（2026-12-26 18:08）

**旧的“恢复状态”已被后续 clean rebuild 取代。** 手机现在是新候选：

- patch 0003 编进新 usb-signaller，二进制 SHA-256
  `2b30d95f36da76cdd1f91cb03d9414bcde7bd532ecf038dd0bfa670fbc579871`
  （4,307,736 B；从新 ext4 提取 hash 相同，含 `postmarketOS`）；
- 新 sparse `774b76d5…f60117a` 已用 `fastboot -S 256M flash debian` 刷入 sda23，
  17/17 段 OKAY；boot_a/dtbo 未换；
- **第一次启动**：Windows PnP 从 Code10 变成
  `USB\VID_1D6B&PID_0103\POSTMARKETOS` USB Composite Device **OK / CM_PROB_NONE**；
  `UsbNcm Host Device #34` OK；网卡“以太网 35” Up、172.16.42.2/24；SSH
  `mobian@172.16.42.1` 可用；手机 usb0 172.16.42.1/16，NM Developer mode，
  unudhcpd@usb0 active；systemd running、0 failed；mobile attempt2 stable；qbootctl
  `SLOT _a: Marked boot successful`；在线 resize2fs 到 80GiB。
- **第二次冷启动**（USB SSH `systemctl reboot`）：没有回 fastboot 或 Android b；
  Windows 自动重新枚举同一 `...\POSTMARKETOS` OK + `UsbNcm Host Device #34` OK；
  `qbootctl` 报 already marked successful 后又 Marked boot successful；
  usb-moded-notify 用户 unit active，日志 `Event: USB connected` → 五种模式枚举 →
  `Current mode: developer_mode`；**用户目视确认看到通知**；mobile 再次 attempt2
  `mobile up and stable`，之后 qmapmux0.1 ping 223.5.5.5 2/2、HTTPS 200。

结论：Windows USB Code10 的根因修复在真正刷入的 clean candidate 上连续两次冷启动
通过，不只是 Nura g1 A/B 推断。完整复验/未测边界见
[P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md)。

### v2/v3（本地传感器 + Flathub cache）后的再次确认

2026-12-26 19:54：v3 sparse `510b72da…` 也再次通过同样验证；先刷入的 v2
sparse `e7e3001a…8f72e5` 时同样正常。USB 修复、NCM、USB SSH
仍同样正常：Windows PnP 显示 `USB\VID_1D6B&PID_0103\postmarketOS` + UsbNcm
Host Device #34，IP 172.16.42.2/24；第二次冷启动后 `pnputil` 再次确认该
POSTMARKETOS 实例/UsbNcm Host Device #34 正常，qbootctl 成功，`Event: USB connected`
和 developer mode 的日志仍在。usb-signaller 二进制 hash 仍
`2b30d95f…579871`，没有改。通知在 v2 没有让用户再次目视确认（v1 已确认；v2 是同一
候选 lineage，仅增加了本地 sensor 数据）。
