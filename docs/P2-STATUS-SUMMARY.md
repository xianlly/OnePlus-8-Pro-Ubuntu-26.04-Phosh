# P2 大总结 / 当前状态（2026-12-26 18:08 CST）

本页是**截至此刻**的总览，已在 16:44 旧总结的基础上反映 clean candidate 重建、刷机与
两次冷启动结果。实机新证据详见 [P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md)，
完整机器可读字段见 [`config/p2-candidate.lock.json`](../config/p2-candidate.lock.json)。
历史轮次与较早 live 验收记录仍保留在各 P2 文档和 `docs/WORKLOG.md`。

## 0. 当前设备运行什么

- **clean rebuilt candidate 已刷入 `debian`（sda23），boot_a 沿用已验证的
  `boot-ubuntu-probe-initrd.img`；两次冷启动都到 Phosh，直接 boot a、没有掉到 Android b。**
- 当前 sparse SHA-256：`774b76d504f4c1ac6ce2cb2142c172b59224797fb8c59731730abedfab60117a`
  （4,216,615,812 B，`.work/p2-clean/ubuntu-resolute-phosh.sparse.img`）。
- 当前 ext4 raw（WSL 原生，未回拷 D）：8GiB，SHA-256
  `706066b8cb1760074aa8271c8ea70caaeab2b3d2b58ea98d362c98fbc54b80ce`；zstd
  `.work/p2-clean/ubuntu-resolute-phosh.img.zst` SHA-256
  `52e4405003352de0afbc057f1ab49f3223909abe9c8b0443bb0f6133be2e9da4`。
- boot/dtbo 没变：boot `60d58973…2771fc81f`，dtbo `78af8503…9bb668`。
- 刷机完成后 ext4 曾回到 8GiB，已通过 USB SSH 在线 `resize2fs /dev/sda23`：
  **20971520 个 4K 块；df 79G 总 / 4.1G 用 / 75G 可用 / 6%**。UUID 仍
  `89d1f32b-514d-465e-94a5-39ca88cde79e`。
- `/dev/sda23` 仍是 80GiB 分区；没有动 super、GPT、persist、boot_b、dtbo。
- 当前工作树 = 本次 clean rebuild 文档/脚本提交（见 git log）。

## 1. clean candidate 做了什么

起点是 P1 已编好的 Ubuntu resolute rootfs 树（1092 个包，含全部已编 Nura 用户态
组件/内核模块/firmware）。新脚本与 tracked overlay 把此前只在 live rootfs 的修复
重放进镜像，并**首次在新候选本身**上做两轮启动验证。

- `build/install-phosh-runtime-packages.sh`：resolute 新装 **511 包**（0 upgraded）；
  然后临时 stonking 安装 **Stevia/UIM 0.58**（22 升级 / 23 新装 / 1 删除）；
  最终 **1625 个已安装包**。
- gsettings 写入 `('xkb','us'), ('ibus','uim:cn')`（uid 1000 dconf）；第二次启动后
  仍保持。
- `build/apply-nura-device-overlay.sh` 重放成功：USB NM/udev、usb-moded-notify、
  mobile timer/helper、Flathub SJTU 文件、UCM 74、GNSS 权限、modem resume、
  bootmac/MHI retry、指纹 PAM/drop-in 等；`oneplus-ota-fetch.service` 安装但禁用。
- `build/finalize-ubuntu-rootfs.sh` 恢复 greetd 的 Phosh 环境变量
  `XDG_CURRENT_DESKTOP=Phosh:GNOME …`；gdm3 disabled+masked；greetd 是
  display-manager。
- **重编 usb-signaller（patch 0003）**：`cargo fetch --locked` +
  `cargo auditable build --release --frozen`（QEMU 下 23m52s）。新二进制
  SHA-256 `2b30d95f36da76cdd1f91cb03d9414bcde7bd532ecf038dd0bfa670fbc579871`，
  从 ext4 提取后 hash 一致、含 `postmarketOS`。
- 本地专有数据（不提交 Git）：voicecal 13 个文件 + Goodix TA `gfp9608.mbn`
  （SHA-256 `5467fdbe…4bc838b`，与之前实机相同）用
  `build/inject-local-proprietary-data.sh` 注入候选。
- `build/assemble-p2-rootfs-image.sh` 清 rootfs、生成 8GiB ext4 raw、e2fsck、zstd、
  Android sparse；`e2fsck -fn` clean。zstd/sparse 已复制到 `.work/p2-clean/`。

## 2. 这次真机验收（新候选）

| 项目 | 结果（clean candidate） |
|---|---|
| 启动到 Phosh | 用户确认两次都进 Phosh；greetd/phoc/phosh 运行；systemd running、0 failed |
| Windows USB Code10 | **通过**：`USB\VID_1D6B&PID_0103\POSTMARKETOS` USB Composite Device，CM_PROB_NONE；`UsbNcm Host Device #34` OK；网卡“以太网 35”Up，172.16.42.2/24；无旧 Code10 |
| USB SSH | **通过**：`ssh mobian@172.16.42.1`；usb0=172.16.42.1/16；NM `Developer mode`；unudhcpd@usb0 active |
| USB 模式通知 | **通过**：usb-moded-notify 用户 unit active；第二次冷启动日志 `Event: USB connected` → 五种模式 → current developer_mode；用户目视确认看到通知 |
| 第二次冷启动 | **通过**：USB SSH `systemctl reboot`，boot 0min；USB 重新枚举正常；qbootctl：`already marked successful` + `Marked boot successful`；未回 fastboot/Android b |
| 移动数据自动重连 | **通过**：两次启动都是 attempt1 短暂 active 后不稳定、attempt2 20s 稳定；第二次 `mobile up and stable` 09:59:04；qmapmux0.1 ping 223.5.5.5 2/2、avg 51.7ms；HTTPS HTTP 200；ModemManager connected/5gNR/44% |
| 根分区扩容 | **通过**：20971520 blocks；df 79G/4.1G used/75G avail |
| 中文输入源 | `gsettings` sources/mru = us + uim:cn，重启后保持；中文候选输入本身仍是旧 live 用户实测（新候选未重新打字验证） |
| Flathub | **部分/待续**：remote flathub URL 正确指向 SJTU（boot ensure service 成功），但 appstream timer 在移动数据稳定前失败（No such ref），手动刷新 120s 超时（SJTU summary 现在 302→ftp.sjtu→dl.flathub.org）；flatpak search 暂无结果、未装 app |
| 传感器 | **本候选回归/未注入**：缺 vendor/odm sensor config + DSP sdsp/registry；`/dev/iio*` 不存在，iio-sensor-proxy inactive。旧 live sensor 通过是用本地专有数据注入后 |
| 旧 live 的其他验收 | Wi-Fi、音视频、相机、通话/SMS、休眠/GNSS/蓝牙、指纹登记等证据仍有效，但**本次 clean boot 未全复测**；Wi-Fi 凭据有意不在镜像，当前 wlp1s0 disconnected |

## 3. 已归档/已验证的历史成果（旧 live rootfs 证据）

详细验收与限制见 [P2-HARDWARE-VALIDATION.md](P2-HARDWARE-VALIDATION.md)。

| 领域 | 历史结果 | 主要文档/提交 |
|---|---|---|
| 首次启动/Phosh/qbootctl 修复 | 通过：A 槽、触摸/显示、greetd 自动登录；qbootctl 修 a 槽 unbootable | P2-FIRST-BOOT-DEBUG, P2-HARDWARE-VALIDATION |
| Wi-Fi + SSH | 通过：连接 DHCP、SSH、重连；mDNS 曾可用（MAC/DHCP 变） | P2-HARDWARE-VALIDATION |
| 移动数据 + 自动重连 | 先前 live 验证；clean candidate 两轮冷启动再次通过 | P2-MOBILE-AUTOCONNECT, 3cd7505, P2-CLEAN-CANDIDATE |
| 传感器 | 先前 live 注入 vendor/odm + persist proximity 后 ssccli 有值；clean candidate 未注入 | P2-HARDWARE-VALIDATION |
| 相机 | 先前 live Front+Main Snapshot 实拍；5 tuning YAML 加载、用户重拍颜色正常；其余 3 摄/AF/OIS 未验 | P2-CAMERA-TUNING |
| 扬声器/麦克风/通话/SMS | 先前 live 通过：speaker 440Hz；mic VA_DEC0/1 108→74；出站通话 hs-lte-wb；SMS 用户确认 | P2-AUDIO-MIC-GAIN, P2-CALL-SMS |
| 指纹 | 先前 live left-thumb 登记 + fprintd verify-match；Phosh 锁屏无指纹解锁入口 | P2-FINGERPRINT |
| 休眠唤醒/GNSS/蓝牙 | 先前 live：systemctl suspend+RTC 唤醒；GNSS NMEA 有数据（12 星无 fix，权限修好）；蓝牙扫描/配对/连接一加 13 成功 | P2-SLEEP-GNSS-BT |
| 中文输入 | 先前 live Stevia 0.58 + UIM Pinyin 用户确认候选上屏；clean candidate 已装且 gsettings 重启保持 | P2-CHINESE-INPUT |
| Phosh apps / Nura 对齐 | 先前 live 103→108 desktop 项；对齐 6 包补齐；clean candidate 1625 包（本次 find desktop=105） | P2-PHOSH-APPS, P2-NURA-PHOSH-ALIGNMENT |
| Flathub | 先前 live 在 WiFi 下 SJTU AppStream/search 验证；clean candidate remote 设置成功但 appstream 未完成（见上） | P2-FLATHUB |
| USB Windows Code10 | 根因锁定：usb-signaller serial 用 DT compatible 含逗号；patch 0003 清洗；**clean candidate 已真机验证 Windows OK** | P2-USB-NETWORK, 8140a6c, P2-CLEAN-CANDIDATE |
| 根分区扩容 | 本候选首次刷入后在线 8→80GiB 再次通过 | P2-ROOTFS-GROW, P2-CLEAN-CANDIDATE |

## 4. 还没做/未验证（不要当成通过）

1. **sensor 专项**：恢复 clean candidate 的 vendor/odm sensor config、DSP sdsp 文件、
   persist registry（设备专属，需本地备份/Android b 数据）并在新候选复测。
2. **Flathub AppStream**：调整 timer 顺序或重试并查明 SJTU→official redirect 的下载；
   等 AppStream/search 后实际安装/启动一个 Flathub app；GNOME Software UI 目视。
3. **完整 from-zero CI**：目前 clean rebuild 从准备好的 P1 probe rootfs 出发，组件
   全部从头编译 + base tarball → image 仍未单命令串起来；GitHub Actions 还没实际跑绿。
4. **clean candidate 上的硬件复测**：Wi-Fi（需连网络，不入仓库凭据）、扬声器/麦克风、
   相机、通话/SMS（已注入 voicecal/TA）、休眠/GNSS/蓝牙、指纹重新登记、其余 3 摄/AF/OIS、
   视频硬解、WPA3、GNSS outdoor fix、充电、震动/手电、外接显示等。
5. 可选：把系统 OTA 抓取或本地备份注入做成显式本地步骤，并决定能否把 proprietary
   sensor files 从 Android b/备份重新取回，不作为公开仓库内容。
6. apt 重生成的 rootfs `/boot/initrd.img-7.2.0` 尚未用于 boot；当前 boot 仍嵌旧已验证
   initrd。若以后从 rootfs 重新打 boot，需专门验证。

## 5. 归档/可复现性口径

- 已入 Git：所有 tracked overlay/scripts/patch/lock/文档；clean rebuild 增加的脚本为
  `install-phosh-runtime-packages.sh`、`configure-mobian-input-sources.sh`、
  `inject-local-proprietary-data.sh`、`assemble-p2-rootfs-image.sh`，并修了
  `p1-rootfs.sh`（unudhcpd 非 apt 包）与 `build-userland.sh`（cargo fetch）。
- lock 的 `rootfs`/`clean_candidate_rebuild`/`current_device_state` 已换为新候选及两轮
  实机证据；旧候选 hashes 留在 `previous_initial_candidate`；旧 warnings 在
  `warnings_history`。
- 仍不能声称“一键从零完全可复现”：rootfs 起点含 probe/build tools；Cargo 首次
  `cargo fetch` 需网络；Stevia 0.58 来自临时 stonking；部分专有本地数据不在 Git；
  CI 未实跑；Flathub AppStream 与传感器有上述缺口。
