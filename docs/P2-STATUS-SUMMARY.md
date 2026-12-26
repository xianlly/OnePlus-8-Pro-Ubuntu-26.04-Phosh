# P2 大总结 / 当前状态（2026-12-26 19:54 CST，v3）

本页是截至此刻的总览。**v3** 在 v2 本地 sensor 恢复的基础上，复用了 **2026-12-25
在 Nura 上成功的 localhost Range 代理** 引导 Flathub AppStream，并把缓存嵌入镜像；
已再次刷机并两次冷启动验证。详版见 [P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md)，
机器可读字段见 [`config/p2-candidate.lock.json`](../config/p2-candidate.lock.json)。

## 0. 当前设备

- **v3 当前候选**：sparse `510b72daaf7e49056d2aa7fe36e99faeb487c18d6c34886932f1917e2fc16d04`
  （4,340,953,984 B）；raw `d3fe37f0…`；zstd `7d335cee…`。8GiB ext4，UUID `89d1f32b…`。
- 已刷入 `debian`（sda23），17/17 OK 72.639s；boot_a/dtbo 未换；未动 super/GPT/
  persist/boot_b/dtbo。刷后在线上 `resize2fs` 再扩到 **20971520 4K 块**，df
  79G/4.2G 用/75G 可用。
- 第二次冷启动后：`systemctl is-system-running=running`，`--failed` 空；qbootctl
  `already marked successful` + `Marked boot successful`；USB PnP
  `USB\VID_1D6B&PID_0103\POSTMARKETOS` + UsbNcm Host Device #34 OK，172.16.42.2；
  SSH 正常；WiFi 自动连接 Xiaomi Pad 5 `192.168.7.142/24`（profile 本地恢复，不入镜像）；
  mobile stable；usb-moded-notify active、`Event: USB connected` 日志仍在（v1 用户已
  目视确认通知，v3 未再次要用户确认）。
- **传感器 active**：hexagonrpcd-sdsp、iio-sensor-proxy；第二次启动 ssccli：
  accel `0.867/0.373/9.782 m/s²`、light `149.5 lux`、proximity `FAR`、gyro
  `-0.933/0.321/0.773`、mag `86.79/91.32/-228.28 μT`、compass `318.32°`。
- **Flathub 成功**：内嵌 AppStream cache，`flatpak search org.gnome.Calculator` →
  Flathub 51.1；第二次 boot 的 `oneplus-flathub-appstream.service` 自动
  `Pulled appstream2/aarch64 from flathub`（GPG summary+commit，11s）。remote URL
  恢复 SJTU，代理已停止。**实际安装/启动 app 与 GNOME Software UI 未测。**

## 1. 传感器（v2 引入，v3 保留）

- 用户要求：公开/GitHub 保持默认 OTA，本机用本地备份。本机注入数据全部不入 Git：
  - vendor/odm sensor dumps（`.work/android-vendor-config` → `.work/p92-local-sensors`）
  - `dsp_a` 只读导出的 sdsp（9 文件 1.7MB）
  - `op8p-backup\phone-firmware.tar` 的 `stk2232...fac_cal` 406B
- 新增 `build/inject-local-sensor-data.sh`：100 config JSON、604 源 registry、604
  seeded `/var/lib` registry（含目录 608）、9 sdsp、fac_cal、AMD 软件运动检测启用。
- **注意**：libssc 路径没有 `/dev/iio*` 是正常的（只有 PMIC adc iio）；验证看
  `hexagonrpcd-sdsp`、`iio-sensor-proxy` active 和 `ssccli` 读数。v3 两次 boot 都 active。
- 只验证有值，遮挡 near/far、自动旋转、指南针移动等动态行为未测。

## 2. OTA 默认 / 公开构建

- `build/apply-nura-device-overlay.sh`：`ENABLE_OTA_FETCH` 默认=**1** → enable
  `oneplus-ota-fetch.service`（Nura 默认 Google OTA，给 GitHub/public）。本地构建传
  `ENABLE_OTA_FETCH=0`，当前手机该 unit disabled。
- `build/assemble-p2-rootfs-image.sh` 不再删除 seeded sensor registry、不再断言 OTA
  disabled，并打印实际 enabled/disabled。
- **GitHub Actions 完整 from-zero 流程仍未实现/实际运行**；本轮只完成本地参数化与
  prepared-rootfs 的 v3 重建/真机验证。用户要求的下一步是在上面两项完成后复测 from-zero。

## 3. Flathub：回顾 Nura 旧法并成功复刻

**2026-12-25 在 Nura（Alpine，Flatpak 1.18.6）成功做法：**

1. `apk add flatpak flatpak-systemd gnome-software-plugin-flatpak flatpak-xdg-utils`；
2. Flathub 官方 flatpakrepo 加 GPG/remote，再把 URL 指 USTC；
3. `remote-ls` 返回 3175 apps，但 `flatpak update --appstream` 卡在 USTC 302 回源的
   官方大对象；
4. 在手机 `127.0.0.1:8899` 起一次性 Python 代理：USTC 命中透传，未命中的 302 大对象用
   **16 线程 × 512KB HTTP Range** 并行下载再拼接；
5. 临时把 remote 改为 `http://127.0.0.1:8899/flathub`，运行 appstream update；
6. 完成后恢复 USTC URL，停止/清理代理。此前未实际安装 Flatpak app。

原记录：`D:/oneplus8pro-snapshots/repo/oneplus8pro-trixie/docs/NURA-FLATPAK-2026-12-25.md`；
代理代码已复制进本仓库 [build/flathub_local_proxy.py](../build/flathub_local_proxy.py)。

**本轮 Debian v3：**

- v2 WiFi 下普通重试仍卡（官方/SJTU、http2=false、--no-static-deltas 等，900s timeout）；
  改用上述代理后 `flatpak update --appstream` **14s 成功**，生成 50,267,111 B
  appstream.xml + 11,094,417 B gzip；search 返回 Flathub 51.1；随后恢复 SJTU、
  停代理。将 live `/var/lib/flatpak` 110MB 嵌入 rootfs 并组装 **v3**。
- v3 首次 boot 在恢复 WiFi 前 timer 失败一次；恢复 WiFi 后手动 refresh rc=0，cache
  更新到 c27de8a9…。第二次 cold boot WiFi 自动连接后 timer 自带更新成功（11s，
  `Pulled appstream2/aarch64 from flathub`，GPG summary+commit），`flatpak search`
  仍正常。没有代理常驻。
- 未做：实际 `flatpak install`/`flatpak run`、GNOME Software UI 目视。

## 4. 历史/其他功能

| 项目 | 状态 |
|---|---|
| 启动/greetd/Phosh | v1 用户两次确认；v2/v3 active Phosh 会话；systemd running/0 failed |
| USB Code10/USB SSH/通知 | v1 两次、v2 两次、v3 两次通过；serial patch 0003；UsbNcm Host #34 OK |
| 传感器六类 | v2/v3 本地注入后两次 boot active + ssccli 有值（v3 读数见上） |
| 移动数据自动重连 | v1、v2 两次 cold boot attempt2 stable；v3 第二次 boot stable；旧 v1/v2 ping 223.5.5.5/HTTP 200 |
| WiFi | v3 第二次 boot 自动连接 192.168.7.142；旧 WPA3/休眠保持未测 |
| Flathub | **v3 AppStream/search/timer 通过**；实际 app install/UI 未测 |
| 根分区 | v1/v2/v3 每次刷后都 resize2fs 到 80GiB |
| qbootctl | 各次 boot 成功标记/已成功 |
| Phosh apps/Stevia 0.58/UIM | 1625 包、105 desktop（v2 count）；gsettings 两次 boot 保持；中文候选为旧 live 用户确认，v2/v3 未重打 |
| 音频/相机/通话/SMS/休眠/GNSS/蓝牙/指纹 | 旧 live 有证据；v3 注入 voicecal/TA，TA loader active；未在 v3 全复测 |
| GitHub Actions 默认 OTA | 代码默认=1 已留，当前离线未执行；from-zero 待复测 |

## 5. 尚未做 / 下一步

1. **完整 from-zero（用户指定下一步）**：从空 base rootfs → build-userland → kernel/
   initramfs → overlay → 默认 OTA → images/artifacts 的本地/CI 流程尚未实际跑。
   必须保持公开路径默认 `ENABLE_OTA_FETCH=1`，不能依赖本地备份/secret。
2. 实际 Flathub 安装/启动 app + GNOME Software UI 目视；`remote-info` 本次输出未取出。
3. 旧 live 的音频/相机/通话/SMS/休眠/GNSS/蓝牙等未在 v3 复测；传感器动态行为未测。
4. 本地专有 sensor/DSP/persist/TA/voicecal 与 WiFi profile 不入库；AppStream cache
   在 v3 rootfs `/var/lib/flatpak`（非 Git）。
5. 8GiB raw/zstd/sparse，刷后需 resize；boot/dtbo 未变；rootfs apt initrd 未作为 boot。

## 6. 锁/提交

- v3 commit 见 git log；`config/p2-candidate.lock.json` 的 rootfs/clean_candidate_rebuild/
  current_device_state 已切到 v3；`flathub_bootstrap` 记录 Nura 旧法与本轮 14s 成功；
  v2/v1/初始候选 hashes 分别在 previous_clean_candidate_v2/v1/previous_initial_candidate。
- 仍不能声称一键 from-zero 可复现/GitHub Actions 已跑绿：起点还是 prepared P1 probe
  rootfs，Stevia 0.58 临时 stonking，专有数据本地注入，实际 CI 未执行。
