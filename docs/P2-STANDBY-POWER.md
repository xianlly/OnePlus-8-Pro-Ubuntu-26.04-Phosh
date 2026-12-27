# P2 待机耗电修复（v6）：SDX55 modem 唤醒中止 s2idle

日期：2026-12-27。用户反馈：v4 午夜约 67%，08:00 只余 6%——约 8 小时掉 61%，
约 **7.6%/小时**。这是实测的异常待机耗电，不是正常使用耗电。

> **收尾后更新（2026-12-27 13:30）**：本文件的 v6 待机证据和原 boot hash `547fc213…`
> 属于最初 v6 交付；随后用户请求的 AMS678 分辨率工具把 `out/from-zero/boot.img` 重建为
> `720a9e6d…`（仅换 initrd，kernel/DTB/cmdline 不变，rootfs 未重打）。新的切换/恢复
> 实测见 [P2-RESOLUTION-SWITCHER.md](P2-RESOLUTION-SWITCHER.md)。

> v4 的 journal 已在刷入 v5 时被覆盖，不能事后从 v4 取日志。下面根因由
> “v4/v5 同配置 + 旧 trixie 已验证的同一问题 + v5 可复现实验”确定；对 v4 的
> 归因是强匹配推断，不声称保留了 v4 日志。

## 根因

旧仓库 [`oneplus8pro-trixie/docs/SLEEP.md`](../../oneplus8pro-snapshots/repo/oneplus8pro-trixie/docs/SLEEP.md)
已记录：SDX55 在 0002:01:00.0（MHI0/MHI1 PCIe）**每 2–4 秒唤醒 SoC**，使 `s2idle`
立刻退出，挂起统计 `success` 不增加而 `fail` 增加。v4/v5 的 Nura overlay **一直没有**
把旧 trixie 的 `modem-wakeup-off` 方案带过来。修复前在当前 v5 上实际读到：

```text
/sys/bus/mhi/devices/mhi0/power/wakeup = enabled
/sys/bus/mhi/devices/mhi1/power/wakeup = enabled
/sys/bus/pci/devices/0002:01:00.0/power/wakeup = enabled
/sys/power/suspend_stats: success=0 fail=2 last_failed_errno=-16
```

另外 GNOME 的 `sleep-inactive-battery-timeout=900` / `sleep-inactive-ac-timeout=900`
（默认来自本 rootfs）意味着**充电时也会尝试 auto-suspend**；充电驱动会因 battery
charging 返回 EBUSY（-16），结果 modem 先被 sleep hook 拆掉却根本没睡。旧 trixie
的电源策略也明确要求 **AC 自动挂起关闭、只保留电池 15 分钟**。

## 修复（已入库并进 v6 镜像）

1. `build/device-files/modem-wakeup-off`（新，安装为
   `/usr/local/sbin/modem-wakeup-off`）：把
   `/sys/bus/mhi/devices/mhi*/power/wakeup` 与
   `/sys/bus/pci/devices/0002:01:00.0/power/wakeup` 写成 `disabled`。
2. `build/device-files/modem-wakeup-off.service`（新）：
   - `Before=sleep.target`，`WantedBy=multi-user.target sleep.target`，
   - **`After=oneplus-mhi-retry.service oneplus-modem-bootstrap.service ModemManager.service`**。
   - 这个 After 很关键：只写 After bootstrap/ModemManager 时，`oneplus-mhi-retry`
     在启动后 30 秒 unbind/rebind PCI 完成 modem 固件加载，驱动会把 mhi0/PCI 的
     wakeup 重新 enable（v6 中间版本实测）；加入 After mhi-retry 后，冷启动到
     `running` 时三者都保持 `disabled`。sleep.target 仍会在每次 suspend 前再跑一次。
3. `build/configure-mobian-power-policy.sh`（新，由 `p2-rootfs-build.sh` 的
   `07b-mobian-power-policy` 调用）：给 mobian 的 dconf 写
   `sleep-inactive-battery-timeout=900`、`battery-type='suspend'`、
   `sleep-inactive-ac-timeout=0`、`ac-type='suspend'`，并读回确认。
4. `build/apply-nura-device-overlay.sh` 安装上述脚本/unit 并建
   multi-user.target 与 sleep.target 的 wants 链接。

## 真机复验（v5 live，同一修复/策略）

在 live v5 安装服务并执行 `systemctl enable --now modem-wakeup-off` 后，读回
MHI0/MHI1/modem PCI wakeup 都 disabled。02:13Z 临时把 battery timeout 设 120 秒并
拔掉 USB（**battery=Discharging**）。02:15:25 systemd-logind 自动发起 suspend，
**没有手动 suspend**：

```text
02:15:25 systemd-logind: The system will suspend now!
02:15:25 systemd: Starting modem-wakeup-off.service ...
02:15:25 systemd: Reached target sleep.target - Sleep.
02:15:25 kernel: PM: suspend entry (s2idle)
02:19:24 kernel: PM: suspend exit          (用户按电源键唤醒)
```

- 持续 **239 秒**，`suspend_stats.success: 0 -> 1`，`fail` 保持 2（两次是更早
  充电中 EBUSY 的失败尝试）。电量 62% → 62%。真正睡住了，不再 2–4 秒醒来。
- 唤醒后 `oneplus-modem-resume-recover`：02:19:29 发现没 modem、重启
  ModemManager；02:19:34 modem recreated；02:19:41 mobile connected。mmcli 有
  Modem/0，连接为 connected。
- 验证完立刻把 live battery timeout 恢复为 900。`systemctl --failed` 空。
- RTC alarm 仍因板子时钟/设置不可靠未成功当唤醒源，由用户按电源键唤醒；这不
  影响 s2idle 修复结论。

## v6 镜像与最终冷启动

最终 v6 为同一个 from-zero rootfs（新 P1 + 新 7.2.0 内核不变）加入以上电源修复后
重新 assemble；boot.img/initrd/内核没有变，dtbo 没刷：

| 文件 | 大小（bytes） | SHA-256 |
|---|---:|---|
| raw（WSL 原件已于 2026-12-27 清理删除；`zstd -dc` 已验证还原为此 hash） | 8,589,934,592 | `5997222b501a261c387d73766da3d20cde1605a0373a7da95fd58957abc16bc7` |
| `out/from-zero/ubuntu-resolute-phosh.img.zst` | 1,554,417,500 | `321d109c9f63912d5955d87443d496be9f4237f05448c84e1b8db8b5856d4cd1` |
| `out/from-zero/ubuntu-resolute-phosh.sparse.img` | 4,354,352,000 | `8dbd24552ca791d69165b423ea2ad451112de48ac3264e6f4df8ecf56be70add` |
| `out/from-zero/boot.img`（未变） | 41,115,648 | `547fc213f245f79576c177044e6a43307559c4c28d7db9da67773403c410e7d7` |

> **2026-12-27 存储清理**：上表的 WSL raw 原件、WSL 中间构建树、旧 v4/v5 镜像和 C 盘重复副本
> 已删除；**D 盘 `out/from-zero` 的 zst/sparse/boot/dtbo 是唯一保留的最新交付副本**。zstd
> 解压流式校验得到 raw hash `5997222b…`，所以 8GiB raw 可由 zstd 还原。删除清单、保留的
> 重建本地输入和最终空间（D 6.74→50.40GB，C 46.17→51.68GB）见
> [P2-STORAGE-CLEANUP.md](P2-STORAGE-CLEANUP.md)。

- e2fsck clean：`110280/524288 files (0.1% non-contiguous), 1114932/2097152 blocks`。
- ext4 内 unit SHA = `148a47121331c8d75c402d7d5a1d98cf30a5bd71d16efe96fe2b9fddf17da161`
  （含 After=mhi-retry 的最终版本）；dconf SHA
  `ceae208dc89a1d056dc67e31ec952548e195aa66491522cf72f8f46bfa3062f5`；
  readback 900 / 0。
- 先用 `fastboot -S256M flash debian` 时在第 10/17 块发生一次 USB
  `AdbWriteEndpointSync` 错误，随后 fastboot 命令端点挂起；重插无效，用户实体
  重启到 bootloader 后恢复。用 **`fastboot -S128M flash debian`** 从头完整重刷
  33/33 块，78.596s，无 FAILED。这是传输重试，不改分区布局/不刷 boot_a。
- 最终 v6 冷启动到 `running` + mobile stable 后：`systemctl --failed` 空；
  mhi0/mhi1/0002:01:00.0 三者 wakeup 全 disabled；battery timeout=900、
  type suspend，AC timeout=0。没有把 v6 重新做一次长时电池实验；上面的 239 秒
  真机自动 s2idle 实验是在 v5 live 装同一套修复做的，最终 v6 只验证了冷启动持久性。
- 还没做整夜掉电百分比测量。建议下次夜间不插 USB、正常待机后观察；不要再把
  “modem 每 2–4 秒唤醒”的旧 v4 当作当前状态。

## 取舍 / 限制

- 禁用 modem wakeup 后，**睡眠期间来电/短信不能唤醒手机**。这是旧 trixie 的已知
  取舍；若要 modem 唤醒会回到高频 s2idle 退出与耗电。可改 unit 的 wakeup 策略，但
  本次按续航优先。
- 每次充电时不再自动挂起（AC=0）；拔线后电池 15 分钟空闲自动 s2idle。唤醒用电源
  键；WiFi magic packet 未必唤醒（未在 v6 重测）。
- resume 后 modem 由 oneplus-modem-resume-recover 重启并重建，mobile 地址会变；
  本次 restore 成功。
- v6 刷的是全新 rootfs，WiFi 凭据不入镜像。恢复脚本把 profile 装回 live
  `/etc/NetworkManager/system-connections` 但热点的 DHCP 当前没给地址/热点后来
  不在范围（`The Wi-Fi network could not be found`）；需用户打开该热点后再连，
  下一次启动 profile 已存在。USB NCM 仍正常。
- 之前 v6 重建中间版本（power 修复但 ordering 不对）的 hashes 已被本文件最终 v6
  替代；README/lock 以最终 v6 为准。上一版 from-zero v5 hashes 保存在
  lock `previous_clean_candidate_v5`。
