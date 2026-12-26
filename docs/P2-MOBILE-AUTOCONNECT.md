# P2 移动数据开机自动重连竞态修复（2026-12-26）

## 原问题（修复前）

- `mobile`（ctnet，NetworkManager gsm）原来 `connection.autoconnect=yes`（默认）。
- 开机 13:25:49，NetworkManager 见 modem 还是 **enabling** 就激活 `mobile`。
  13:26:00 一度成功拿到 IPv4+IPv6（qmapmux0.0），但 13:26:26 被
  `mmgdsi-card-event` 断开。
- 随后 NetworkManager 快速重试，每次都和 ModemManager/QMI 的简单连接搅在一起，连续
  得到 `pdn-ipv4-call-throttled` / `pdn-ipv6-call-throttled` / `CallFailed` 等，
  最终 `disconnected`。
- 系统后来自己恢复：**13:31:28** NM 的 auto-activating 再次成功，距 boot 约 **6 分钟**。
  所以“开机自动重连竞态”不是永久掉网，而是开头可能几分钟无移动数据。
- 早期人工在系统稳定后 `nmcli con up mobile` 可立即恢复；这成为修复基础。

## 修复

### 1. `mobile.nmconnection`：关闭 NM 自动激活

`build/device-files/mobile.nmconnection` 的 `[connection]` 增加：

```
autoconnect=false
```

手机端用 `nmcli connection modify mobile connection.autoconnect no` 同步（结果持久
写回 `/etc/NetworkManager/system-connections/mobile.nmconnection`，已读回 `no`）。
这样 NM 不会在 modem enabling 阶段抢跑、快速重试被限流。

### 2. 新 boot 一次性 timer + helper

- `build/device-files/oneplus-mobile-connect.timer`：`OnBootSec=30s`、`Unit=oneplus-mobile-connect.service`，
  `WantedBy=timers.target`（不阻塞开机/图形会话）。
- `build/device-files/oneplus-mobile-connect.service`：oneshot，`TimeoutStartSec=600`，
  `After/Wants NetworkManager.service ModemManager.service`。
- `build/device-files/oneplus-mobile-connect`：
  1. 循环等 `mmcli -m any` 出现 `state: registered` 或 `connected`（最多 240s）。
  2. 再等 5s 让注册稳定；若 `mobile` 已 active 则跳过 up。
  3. 否则执行 `nmcli connection up mobile`。
  4. **观察 20 秒**：仍然 active 才记 `mobile up and stable` 成功并退出；否则记
     `connection not stable (attempt N)`，等 5s，重新等 registered，最多 **12 次**。
- `build/apply-nura-device-overlay.sh` 已安装脚本/service/timer 并链接到 timers.target。

### 3. resume 共享同一 helper

- `build/device-files/oneplus-modem-resume-recover.service` 加 `TimeoutStopSec=600`。
- resume 时 `oneplus-modem-resume-recover`：等 5s → 若 `mmcli -L` 无 `/Modem/`，重启
  ModemManager → 最多等 60s 看 modem 出现（超时也继续）→ **调用
  `/usr/local/bin/oneplus-mobile-connect`** 等注册并通过 20s active 验证后退出。
  因为 `autoconnect=false`，resume 的 mobile 必须由这个 helper 拉起。

## 实测（两次重启 + 一次 suspend）

### 第一次开机测试（失败点暴露）

- timer 14:03:26 启动 service；14:04:39 attempt 1 `nmcli up` 成功（ActiveConnection/2）。
- 14:05:00 helper 判 **connection not stable (attempt 1)**（mmcli 掉到 searching）。
- 14:05:10 attempt 2 → 14:05:11 active → **14:05:31 `mobile up and stable`**。
- qmapmux0.1 地址 10.24.52.64/25 + IPv6，IPv4/IPv6 ping 通。
- 第一次测试也从失败中确认：只等一次 registered 就成功退出不够，必须验证连接保持。
- 实测从 timer(start 30s after boot) 到 stable 约 **2.5 分钟**（14:02:5x boot → 14:05:31），
  相比原来的 ~6 分钟明显更快。

### 第一次 suspend 测试（修改 resume hook 的过程）

- 14:06:10 suspend → 14:06:15 exit；resume 后 helper restart MM 14:06:20，等了 15s
  到 14:06:36 说 modem missing 并退出；但 14:06:42 左右 modem 出现 registered。
  这次失败原因是旧 resume hook 只等 15s 就放弃且不再调用 mobile-connect——已修复
  （等 60s，超时也继续调 helper）。

### 第二次 suspend 测试（通过）

- 14:07:35 sleep.target service start → 14:07:37 PM exit（s2idle）。
- 14:07:42 `oneplus-modem-resume-recover`: no modem → restart ModemManager。
- 14:07:48 modem recreated；14:07:53 `oneplus-mobile-connect` attempt 1；14:07:54 激活。
- **14:08:14 `mobile up and stable`**（一个 helper 进程），之后 qmapmux0.1
  10.7.186.111/27 + IPv6、default route，ping 通。
- 说明 resume hook → mobile-connect 的 autoconnect=false 新链路有效。

### 第二次开机的最终验证

- 14:05:31 stable 后 `nmcli -t` active 行 `mobile:gsm:qrtr3`；
  qmapmux0.1 10.24.52.64/25 + IPv6，IPv4 ping 223.5.5.5、IPv6 ping 2400:3200::1 均通。
- 之后 14:07 suspend/resume 也复用同一 helper 成功。

## 限制 / 未验证

- 这次修复是**等待/重试 + autoconnect=false**，不是找到 QMI/NM 在开机早期失败的根因。
  网络刚注册时第一次连接仍可能 6 秒后掉线（实测），helper 通过 20 秒观察+重试收敛；
  最快恢复约 2.5 分钟，仍需等待 modem 注册/稳定。
- 如果 12 次（或用完 600s timeout）都失败，会退出且无移动数据；当前未见过。
  resume 后若 modem 在 60s 内仍未出现，`mobile-connect` 的 240s 等注册兜底。
- 开机自动连接成功的实测来自一次重启（第一次）；14:06/14:07 的 resume 又验证两次。
  尚未跨多次冷启动统计成功率/最长时延；也未见测试换 APN/运营商场景。
- 移动数据在 suspend 后地址会因 ModemManager 重启而变化（Nura 0103 希望保持；仍是
  已知 workaround 而非上游修复，见 `docs/P2-SLEEP-GNSS-BT.md`）。
- 候选镜像尚未重打包；上述脚本/配置目前在实机并已加入 overlay。

## 相关文件

- `build/device-files/{oneplus-mobile-connect,oneplus-mobile-connect.service,oneplus-mobile-connect.timer}`
- `build/device-files/mobile.nmconnection`
- `build/device-files/oneplus-modem-resume-recover{,.service}`
- `build/apply-nura-device-overlay.sh`
- `config/p2-candidate.lock.json` hardware_validation.modem / warnings

## clean candidate 复验（2026-12-26 18:08）

- 上述“尚未重打包”已被 clean rebuild 取代：新候选 sparse `774b76d5…` 已刷入 sda23。
- 第一次启动：attempt1 激活后 20s 检查不稳定，attempt2 激活后
  `mobile up and stable`（phone clock 18:35:20）。
- 用 USB SSH `systemctl reboot` 第二次冷启动：qbootctl 保 a 槽；attempt1 active 后
  不稳定，attempt2 于 09:58:44 激活、09:59:04 `mobile up and stable`。
- 第二次启动后 `nmcli` mobile `activated`；`ip route get 223.5.5.5` → `dev qmapmux0.1`；
  `ping -I qmapmux0.1 -c2 223.5.5.5` 2/2 收包、0% loss、avg 51.7ms；`curl -4
  https://www.baidu.com` HTTP 200；`mmcli` connected/5gNR/44%。clean candidate
  两轮冷启动都成功，见 [P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md)。
- **v2（sensor-local，sparse `e7e3001a…`）**：再次两次启动都通过——
  attempt2 于 10:58:40Z `mobile up and stable`（首次启动）、11:07:47Z 再次
  `mobile up and stable`（第二次 cold boot）；第二次 boot `systemd running`、0 failed，
  mobile `connected`。
