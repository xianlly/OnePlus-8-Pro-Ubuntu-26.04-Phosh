# P2 大总结 / 当前状态（2026-12-26 19:08 CST，v2）

本页是截至此刻的总览：在 v1 clean candidate（USB 修复）基础上，v2 用本地备份恢复了
传感器数据并再次刷机、两次冷启动；WiFi 已连上并重试 Flathub，AppStream 仍未成功。
详版证据见 [P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md)，机器可读字段见
[`config/p2-candidate.lock.json`](../config/p2-candidate.lock.json)。

## 0. 当前设备

- **当前是 v2 本地传感器恢复候选**（sparse `e7e3001a39bc07f799ac5a36296bab5828c829e1b3f487bfa8a67942be8f72e5`，
  4,224,349,048 B）。8GiB ext4 raw `11a01f68…133440e`，zstd `8683b06d…c864984`。
- boot_a/dtbo 沿用既有已验证文件（`60d58973…` / `78af8503…`）；没有改 super/GPT、
  persist、boot_b、dtbo。只写 `debian`（sda23）。
- 刷机后 ext4 再次 8GiB，已再次通过 USB SSH 在线 `resize2fs /dev/sda23`：
  **20971520 块，df 79G 总 / 4.1G 用 / 75G 可用 / 6%**；UUID 仍 `89d1f32b…`。
- 已冷启动两次；第二次是 USB SSH `systemctl reboot`。当前 systemd `running`、`--failed`
  空；qbootctl 两次成功标记 a 槽（第二次 `already marked successful` + `Marked boot`）。
- WiFi `Xiaomi Pad 5` 已连上（第二次启动自动连到 192.168.7.236/24）；profile 不入镜像，
  是刷机后通过 USB SSH 从本地保存的 profile 手动恢复的（不入 Git）。
- 移动数据两次启动都在 attempt2 达到 `mobile up and stable`（10:58:40Z / 11:07:47Z）。
- USB：Windows `USB\VID_1D6B&PID_0103\postmarketOS` + `UsbNcm Host Device #34` OK，
  172.16.42.2/24，`ssh mobian@172.16.42.1` 可用；`usb-moded-notify` user unit active，
  日志 `Event: USB connected` → 模式枚举 → developer_mode。

## 1. 传感器恢复（v2 新增）

用户在本地使用自己的备份；公开/GitHub 构建仍保留默认 OTA 方式。

- 新增 `build/inject-local-sensor-data.sh`（root，对外 link 的 rootfs；输入都是本地专有数据）。
- 输入（不入 Git）：

  - 用户 `C:\Users\xiany\Desktop\oneplus8pro-debian\backup-phone-20261210\op8p-backup\phone-firmware.tar`
    的 `stk2232_0_platform.ps.fac_cal`（406 B）；
  - 先前保存的同机 Android vendor/odm sensor dumps（`.work/android-vendor-config` →
    `.work/p92-local-sensors`，sha256 `eaf50024…` / `55a3cdb0…`）；
  - 本机 `dsp_a` 只读导出的 `sdsp/` 9 文件 tar（sha256 `2fdc9abe…`，1.7MB）。

- 结果：**100 个 sensor config JSON、604 个 source registry 文件、604 个 seeded
  /var/lib registry 文件（含目录 608）、9 个 sdsp 文件、fac_cal 406B**；
  `mainline_amd_sw_enabled.json` 启用 AMD 软件运动检测、移除 disabled 版本；
  在 qemu-user chroot 用打包 `sscregistrygen -p MTP -s 356` 生成 registry；
  预置 `/var/lib/hexagonrpcd/sensors-registry`（tmpfiles 通过）。
- **真机结果**：首次 boot 后 `hexagonrpcd-sdsp`、`iio-sensor-proxy` 都 active；
  第二次 cold boot 后同样自动 active。`ssccli` 六类读数：加速度计
  `0.837/0.536/9.797 m/s²`、光线 `159.1 lux`、距离 `FAR`、陀螺仪
  `-0.933/0.321/0.773`、磁力计 `193.57/71.62/-36.53 μT`、指南针 `290.99°`
  （第二次 boot；首次也有读数）。只验证有值/自动启动，遮挡变化/自动旋转/手势未测。
- 注意：`/dev/iio*` 不出现是 libssc patched iio-sensor-proxy 路径的正常现象（只有 PMIC
  adc iio 设备）；不应作为 sensor 失败的判据。之前把它当唯一判据不准确。
- **OTA 默认**：`build/apply-nura-device-overlay.sh` 的 `ENABLE_OTA_FETCH` 默认=1 →
  enable `oneplus-ota-fetch.service`（GitHub/公开构建用 Nura 默认 Google OTA）；
  本地 v2 构建显式 `ENABLE_OTA_FETCH=0`。当前手机该 unit disabled。参考 upstream
  `oneplus-ota-fetch` 未改；**完整 GitHub Actions OTA/from-zero 还没实跑**。

## 2. Flathub 重试（WiFi 已连）：remote-ls 可，AppStream 未成功

- `oneplus-flathub-sjtu.service` 正常，`flatpak remote flathub` URL 仍
  `https://mirror.sjtu.edu.cn/flathub`。
- **`flatpak remote-ls --system --app --columns=name,application flathub` 成功列出应用**
  （lm-studio、opencode、BlueBubbles、Cantara、chunker、comaps、calculator 等）；
  remote summary/metadata 通路正常。
- 但 `systemctl start oneplus-flathub-appstream.service` 在 WiFi 下跑满 300s timeout；
  手动 `flatpak update --appstream -y --ostree-verbose` 多轮（SJTU 900s、强 IPv4 +
  `--no-static-deltas` 900s、`http2=false`、临时官方 URL、清空 staging/cache 的新
  staging）都在下载/应用 Flathub static delta 后或 fetch delta part 时卡住，无
  `/var/lib/flatpak/appstream` 文件，`flatpak search` 无结果，实际 Flathub app 未安装。
- 试后已恢复 remote URL=SJTU、移除 `http2=false` 与 partial staging；不把临时试验
  配置留在设备。现象像 Flathub/OSTree indexed delta 的上游问题，本地根因未定。
- 因此 **Flathub 尚未完成**；用户要求先完成该点再谈 from-zero 复测。

## 3. 已经通过/仍由旧 live 提供证据的功能

| 项目 | 当前状态（v2 或旧 live） |
|---|---|
| 启动到 Phosh / greetd 自动登录 | v1 用户目视两次、v2 进入 active Phosh 会话；systemd running，0 failed |
| USB Code10 修复 / USB SSH / 通知事件 | v1 两次冷启动 + v2 两次启动通过（POSTMARKETOS NCM OK, 172.16.42.1/16 手机, 172.16.42.2 host） |
| USB 模式通知目视 | v1 用户确认；v2 日志 Event 同样出现，未再次要求用户点/截图 |
| 传感器六类 | **v2 首次 + 第二次冷启动后实读通过**（ranges above；动态未测） |
| 移动数据自动重连 | v1 两次 + v2 两次 cold boot 都 attempt2 stable；v1/v2 曾 ping/HTTP 200 |
| 根分区扩容 | v1 与 v2 刷后各在线 resize 到 80GiB 通过 |
| WiFi | v2 已连接、第二次 boot 自动连接；profiles 不入库。先前 live 旧 WPA3/休眠保持仍未测 |
| Flathub | remote-ls 通过；AppStream/search/实际安装未通过 |
| Phosh apps / Stevia 0.58 / UIM | 1625 包、105 desktop files（本次 count）、Phosh/Stevia 0.58；gsettings 重启保持；中文候选上屏为旧 live 用户确认，未在 v2 重打 |
| 扬声器/麦克风/通话/SMS/相机/休眠/GNSS/蓝牙/指纹 | 旧 live 有通过证据（见硬件验收）；v2 注入 voicecal/TA、services/TA loader active，未逐项复测 |
| 指纹 | v2 TA `gfp9608.mbn`（sha `5467fdbe…`）注入、loader active；enrolled print 不在镜像，需用户重新登记 |

## 4. 尚未做 / 下一步

1. **Flathub AppStream**：继续查上游 delta stall 或可用镜像；之后复测 `flatpak search`、
   GNOME Software、实际安装/启动。
2. **GitHub Actions from-zero 复测**（用户指定在传感器/Flathub 后再做）：当前还没有
   from empty base → build userland → kernel/initramfs → overlay → default OTA → image
   的单命令流程；GitHub Actions 没实际跑。公开路径要保持 `ENABLE_OTA_FETCH=1` 默认
   OTA，不能依赖本地备份/secret。本地从零构建怎么处理专有 sensor 数据需与公开路径分开。
3. 本地专有数据（sensor config/DSP/persist、TA、voicecal、WiFi profile）未入库；
   当前 v2 含有本地注入的 sensor/TA/voicecal；当前设备 WiFi profile 是刷后手动恢复。
4. 旧 live 上的音频、相机、SMS/通话、休眠/GNSS/蓝牙等未全部在 v2 复测；传感器动态行为
   （遮挡 near/far、自动旋转、方向）未测。
5. rootfs initrd 由 apt 重生成（24,190,726 B），boot 仍用旧的已验证 initrd。

## 5. 可复现性/锁

- git 历史 v1 clean candidate 是 `0b6b6c0`；v2 的代码/文档是后续提交。
- `config/p2-candidate.lock.json` 的 `rootfs`/`clean_candidate_rebuild`/`current_device_state`
  已切到 v2；v1 hashes 在 `previous_clean_candidate_v1`；初始 8GiB 候选在
  `previous_initial_candidate`；旧 warnings 在 `warnings_history`。
- 依然不能声称“一键 from-zero 完全可复现/CI 已跑”：rootfs 起点仍是 prepared P1 probe
  rootfs（含构建工具），Stevia 0.58 临时 stonking 源，部分专有数据本地注入，
  GitHub Actions 未实际运行，Flathub AppStream 仍卡住。
