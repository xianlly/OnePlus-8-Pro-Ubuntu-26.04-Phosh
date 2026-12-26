# P2 休眠唤醒 / GNSS / 蓝牙验收（2026-12-26）

## 休眠唤醒（s2idle）

- 预检：电池 84% **Discharging**（Nura 文档明确充电时内核会拒绝 suspend）；`/sys/power/state`
  含 `freeze mem disk`，`mem_sleep=[s2idle]`；只有 delay 类 inhibitors，无 block sleep 的 inhibitor。
- 按 Nura README 设置 Wi‑Fi WoWLAN：
  `nmcli connection modify "Xiaomi Pad 5" 802-11-wireless.wake-on-wlan magic`
  之后（resume 重连后）`iw phy0 wowlan show` → **WoWLAN is enabled: wake up on magic packet**。
  **没有实际发送 magic packet 验证网络唤醒**。
- 第一次用 `rtcwake -m mem -s 15`：13:39:18 `PM: suspend entry (s2idle)` → 13:39:21
  `PM: suspend exit`（约 3 秒），`sdx55-gnss-sleep` 没有运行。原因：`rtcwake -m mem`
  直接写 `/sys/power/state`，绕过了 systemd 的 sleep.target。

### 正确路径（systemctl suspend）

先用 `rtcwake -m no -s 15` 设 RTC alarm，再 `systemctl suspend`（走 systemd sleep.target）。
关键日志：

```text
13:39:58 systemd: Finished sdx55-gnss-sleep.service - Stop the SDX55 GNSS session for system sleep.
13:39:58 systemd: Reached target sleep.target - Sleep.
13:39:58 systemd: Starting systemd-suspend.service - System Suspend...
13:39:58 kernel: PM: suspend entry (s2idle)
13:40:05 systemd: systemd-suspend.service: Deactivated successfully.
13:40:05 kernel: PM: suspend exit
13:40:05 systemd: Started sdx55-gnss.service - SDX55 GNSS: NMEA on /dev/gnss-sdx55.
```

- `sdx55-gnss-sleep.service`（Before=sleep.target）先停 `sdx55-gnss`，resume 后其 ExecStop
  `systemctl --no-block start sdx55-gnss` 把 GNSS 恢复：符合 Nura “GNSS 1Hz 会提前唤醒，
  sleep hook 要停/启”的说明。
- 用户确认屏幕亮起并回到锁屏/正常画面。**休眠后系统唤醒 + GNSS sleep hook 通过**。
- 实际 RTC 时钟仍是 1970，`rtcwake` 报的 alarm 时间不是 15 秒后的墙钟；实测睡了约 7 秒。
  这说明 RTC alarm 不可精确当秒表；我们没有做长时（分钟/小时）休眠测试。

### resume 后 ModemManager 丢失 modem（本次发现并 workaround）

第二次 `systemctl suspend` 成功后，移动网络消失：

- `mmcli -L` → **No modems were found**；`qmapmux0.0/0.1` DOWN 且未托管。
- ModemManager 日志：
  ```
  13:40:09 [device /sys/.../0002:01:00.0] creating modem with plugin 'generic' and '3' ports (17cb:17cb:0306)
  13:40:09 [modem2] teardown not called before dispose
  13:40:09 [base-manager] couldn't create modem ... Failed to find primary AT port
  ```
  QRTR 服务仍在（`qrtr-lookup` 有 node 3 的服务），MHI 设备存在。Nura 文档说移动数据
  应保持连接；本机是 resume 后 ModemManager 没有重新用 qcom-soc/qrtr3 探测。
- **手动 `systemctl restart ModemManager.service` 后恢复**：`qcom-soc` 插件创建 Modem/0，
  connected/5gnr，`mobile` 自动回到 `qrtr3`，qmapmux0.0 获得 IPv4+IPv6，ping/curl 通。
- 临时 workaround（已装到手机并入仓库）：
  - `build/device-files/oneplus-modem-resume-recover` →
    `/usr/local/bin/oneplus-modem-resume-recover`
  - `build/device-files/oneplus-modem-resume-recover.service` →
    `/etc/systemd/system/oneplus-modem-resume-recover.service`，并 enable 到
    `sleep.target.wants`（与 Nura 的 gnss-sleep 同样 Before=sleep.target，
    RemainAfterExit=yes，StopWhenUnneeded=yes，resume 时 ExecStop 运行）。
  - 脚本：resume 后等 5 秒；若 `mmcli -L` 没有 `/Modem/`，`systemctl restart ModemManager.service`，
    最多再等 15 秒；只有当没有 modem 才重启，正常时不动。
- 第三次 suspend 验证 workaround：13:47:29 sleep → 13:47:30 resume → 13:47:36
  `oneplus-modem-resume-recover: no modem after resume; restarting ModemManager` →
  13:47:41 `modem recreated after ModemManager restart` → mobile connected；
  qmapmux0.0 新 IPv4 `10.2.239.155/29` + IPv6，ping IPv4/IPv6 都成功。
- **限制/副作用**：ModemManager 重启后移动数据地址会变化（Nura 的 0103 设计本来希望
  suspend 保持同一地址）；长期频繁休眠稳定性、来电唤醒、power button 唤醒、真实
  magic-packet 唤醒均未验证。该 workaround 是对本机 MM 恢复失败的兜底，不是 Nura 原补丁。

## GNSS

- `sdx55-gnss.service` active，`/dev/gnss-sdx55 -> /dev/pts/0`；`sdx55-gnss-sleep.service`
  enabled，挂 sleep.target。Nura NMEA 读法（Nura README）：`cat /dev/gnss-sdx55`。
- 20 秒 sudo 读取得到 **162 行 / 6288 B**：
  `$GPGGA`（无 fix）、`$GNGNS`、`$GPVTG`、`$GPRMC`、`$GPGSA`、`$GNGSA`、`$GPGSV`；
  GPGSV 显示 **12 颗卫星**。这是 GNSS engine 在工作并输出 NMEA 的证据。室内无 fix
  （Nura 说室外首次 fix 需几分钟）；**实际定位 fix / gpsd 未验证**。
- 普通用户 `cat` 最初被拒：PTY `/dev/pts/0` 是 **root:tty 0600**，mobian 虽在 dialout 组
  也读不了；Nura `sdx55-gnss.py` 用 `os.openpty()` 未 chmod/chown，unit 以 root 运行，
  这是 Nura 的一个小缺陷。
- 修复：`build/device-files/sdx55-gnss-fix-permissions` 在每次服务启动后等待
  `/dev/gnss-sdx55` 出现，把目标 PTY `chgrp dialout; chmod 640`；unit drop-in
  `build/device-files/sdx55-gnss-permissions.conf`
  → `/etc/systemd/system/sdx55-gnss.service.d/10-nmea-permissions.conf`
  （`ExecStartPost=/usr/local/bin/sdx55-gnss-fix-permissions`），并已写入
  `build/apply-nura-device-overlay.sh`。
- 重启 `sdx55-gnss.service` 验证 drop-in 生效：`/dev/pts/0` → **root:dialout 0640**，
  mobian 能直接读 300B NMEA（GPGGA 等）。起服务/唤醒后同样会自动设置。

## 蓝牙扫描、配对、连接

- BlueZ **5.85**；controller `02:00:F9:D2:68:95` (public)，QCA6390 固件下载完成，
  hci0 Powered yes、无 rfkill block。
- `bluetoothctl --timeout 15 scan on`（内置 timeout，非交互必需）→ Discovery started，
  发现 **20 台**周边设备（如 Q_BASH_…、midea、HBB… 等）。
- 用户把 **一加 13**（`74:E1:47:AB:57:6C`）配对成功；`bluetoothctl info`：
  `Paired: yes`、`Trusted: yes`。之后执行
  `bluetoothctl --timeout 15 connect 74:E1:47:AB:57:6C` → **Connection successful**，
  `Connected: yes`。**扫描/配对/连接通过**。
- 未验证：蓝牙音频/A2DP、文件传输、HID 输入、重连稳定性、Wi‑Fi+BT 共存压力测试。

## 仓库变更

- `build/device-files/sdx55-gnss-fix-permissions`
- `build/device-files/sdx55-gnss-permissions.conf`
- `build/device-files/oneplus-modem-resume-recover`
- `build/device-files/oneplus-modem-resume-recover.service`
- `build/apply-nura-device-overlay.sh`：上述 helper/drop-in 的 install、enable sleep.target 链接。

旧候选 raw/sparse 镜像仍不含这些实机修改；需要重新打包/更新 hashes。

## 后续：autoconnect=false 与 resume 共享 helper

修复开机自动重连时把 `mobile` 的 `connection.autoconnect` 设为 **false**（见
[P2-MOBILE-AUTOCONNECT.md](P2-MOBILE-AUTOCONNECT.md)）。因此 resume 的
`oneplus-modem-resume-recover` 在重启 ModemManager 后不再直接退出：最多等 60s 看
modem 出现（超时也继续），然后调用 `oneplus-mobile-connect` 等注册并通过 20s active
验证。`oneplus-modem-resume-recover.service` 加 `TimeoutStopSec=600`
（helper 可能等 >90s）。2026-12-26 14:07 再次 suspend 验证：14:07:42 no modem →
restart MM → 14:07:48 modem recreated → 14:07:53 mobile-connect attempt 1 →
14:07:54 active → **14:08:14 `mobile up and stable`**，qmapmux0.1 10.7.186.111/27 +
IPv6，IPv4/IPv6 ping 通。这替代/扩展了上文 resume hook 仅“restart ModemManager”的描述。
