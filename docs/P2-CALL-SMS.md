# P2 电话 / SMS 验收（2026-12-26，用户确认通过）

## 结果

- GNOME Calls、Chatty、Contacts 已安装（`org.gnome.Calls.desktop`、`sm.puri.Chatty.desktop`、
  `org.gnome.Contacts.desktop`）。
- **SMS 通过**：用户通过 Chatty 实测并确认短信可用。
- **语音通话通过**：用户实测呼出电话并确认可通话；`sdx55-callaudio.service` 日志证明
  OnePlus vocproc 校准实际生效。

## 通话日志证据（本次开机）

`journalctl -b` 中 `sdx55-callaudio`（systemd service，`/usr/local/bin/sdx55-callaudio`）
和 ModemManager 的时间线：

```text
13:24:28 systemd: Started sdx55-callaudio.service
13:24:28 python3: echo cancellation on
13:29:38 ModemManager: [modem0/call0] call state changed: unknown -> dialing (outgoing-started)
13:29:38 ModemManager: [modem0/call0] call is started
13:29:40 ModemManager: [modem0/call0] call state changed: dialing -> ringing-out
13:29:41 python3: voice path on
13:29:44 python3: calibration oneplus-instantnoodlep/voice/hs-lte-wb.bin
13:29:45 ModemManager: [modem0/call0] call state changed: ringing-out -> active
13:29:49 ModemManager: [modem0/call0] call state changed: active -> terminated (terminated)
13:29:49 python3: voice path off
```

- 这说明 `sdx55-callaudio` 在通话时打开了 CS-Voice hostless PCM + 两个麦克风
  （`VA DEC0/1 MUX=VA_DMIC`, `VA_DEC0/1 Volume 120`, 双麦 topologies）。
- 路由为听筒、**LTE 宽带**（`hs-lte-wb.bin`），`q6cvp` 收到 OnePlus ACDB 生成的
  校准；用户确认这次通话能互相听见，说明通话音频链路（含回声消除）实际工作。
- 检查时 `mmcli -m any`：ModemManager state connected，access tech **5gnr**，
  signal quality 49%。`sdx55-callaudio` 的 `network()` 把 lte/5gnr 都选为 `lte`
  校准，故此次使用 hs-lte-wb。**未逐项验证**：呼入、紧急呼叫、2G/3G 回落、
  外放（speakerphone）路由、长通话稳定性、双 SIM。
- 普通麦克风录音的 VA_DEC=74 调校是在**通话外**的 `hw:0,2` 普通 capture 上做的；
  `sdx55-callaudio` 在通话时会自行设回 `VA_DEC0/1 Volume=120`，通话结束由
  `voice path off` 退出。两者不冲突。

## 短信

- Chatty 应用与 `sm.puri.Chatty-daemon.service` 已安装/运行；用户确认短信发送/接收
  实测通过。检查时 `mmcli -m any --messaging-list-sms` 显示 “No sms messages were
  found”（可能 MM 存储中没有保留，Chatty 已处理），因此没有 modem 侧的 SMS 副本可
  导出；结论以用户界面实测为准。
- 尚未单独验证：MMS、群组 SMS、双 SIM SMS、长短信分段。

## 之前问题 / 现在状态

- 旧版 `P2-HARDWARE-VALIDATION.md` 中“SMS、电话、VoLTE/通话音频未测试”是早期状态。
  当前已通过以上通话/SMS 测试；**VoLTE 的 IMS 注册细节**未从 modem 日志中逐项
  证实，但已观察到 5GNR access-tech 下通话使用 `hs-lte-wb` 校准并成功。
- 后续 2026-12-26 已修复开机移动数据自动重连竞态（见 `P2-HARDWARE-VALIDATION.md`
  的 mobile 小节与 [P2-MOBILE-AUTOCONNECT.md](P2-MOBILE-AUTOCONNECT.md)）；该问题
  与 CS 通话/SMS 验证无关。
- 相关文件：`reference/nura/modem/sdx55-callaudio.py`、
  `/lib/firmware/oneplus-instantnoodlep/voice/` 13 个校准文件、
  `docs/P2-AUDIO-MIC-GAIN.md`（普通录音增益）。
