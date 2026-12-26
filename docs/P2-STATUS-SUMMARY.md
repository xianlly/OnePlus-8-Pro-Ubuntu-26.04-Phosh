# P2 大总结 / 当前状态（2026-12-26 16:44 CST）

本页是**截至此刻**的总览。历史细节见各 P2 文档与 `docs/WORKLOG.md`；
[FEATURE-MATRIX.md](FEATURE-MATRIX.md) 已同步按证据更新“当前”列。

## 0. 最重要的一句

**手机现在实际运行的是“最初刷入的 Phosh 8GiB 候选镜像 + Phosh boot”，不是
之后在 live rootfs 上验证过的那套完整系统。** 为和 Nura 做 USB A/B 对比，我们临时
把 Nura 完整 rootfs/boot 刷上了；测完后按约定刷回了初始候选。所有后续修复
**已提交到仓库并写进 lock/doc**，但**还没有重新打包进候选镜像**，所以当前手机
重现了原始问题（Windows USB Code10 等），这是预期的“恢复原始状态”。

- 现行 HEAD：**`8140a6c`**（本总结的文档 commit 在其后）。
- 仓库 `git status`：写总结前是 clean。
- 手机：sda23 = `.work/p1/ubuntu-resolute-phosh.sparse.img`（SHA256 `77fea55e…`）；
  boot_a = `.work/p1/boot-ubuntu-probe-initrd.img`（SHA256 `60d58973…`），
  current-slot=a；未动 super/GPT/persist/Android b。
- 当前初始候选的 ext4 只有 **8GiB**（后来又 reflash 过，之前的 80GiB grow 不在
  当前文件系统里）；`resize2fs /dev/sda23` 需要再跑一次（然后 df 应回到 79G/73G）。
- 当前 Windows：`USB\VID_1D6B&PID_0103\…` USB Composite Device Code10（旧
  usb-signaller + 非法 serial 的原始状态）。修复还不在镜像里。

## 1. 已归档/已验证的成果（live rootfs 证据，未全部进当前候选）

详细验收与限制见 [P2-HARDWARE-VALIDATION.md](P2-HARDWARE-VALIDATION.md)。

| 领域 | 结果 | 主要文档/提交 |
|---|---|---|
| 第一次真机启动到 Phosh | 通过：A 槽启动、触摸/显示、GPU firmware、greetd 自动登录、Phosh 锁屏/解锁 | `P2-FIRST-BOOT-DEBUG.md`, P2-CANDIDATE, b093d82 |
| qbootctl / A 槽成功标记 | 通过：重启不再被 bootloader 判 unbootable | P2-HARDWARE-VALIDATION, 7f7f058 |
| Wi-Fi + SSH | 通过：连接 DHCP、SSH、重连；mDNS 曾可用（后来因随机 MAC/DHCP 变动） | P2-HARDWARE-VALIDATION |
| 移动数据 + 开机自动重连 | 通过：ctnet IPv4+IPv6；autoconnect=false + timer/helper 等注册+20s稳定重试（resume 共用） | P2-MOBILE-AUTOCONNECT, 3cd7505 |
| 传感器（有值） | 部分通过：accelerometer/gyro/light/proximity/magnetometer/compass 有连续值；自动旋转/遮挡变化未验 | P2-HARDWARE-VALIDATION |
| 相机 | 部分通过：Front+Main Snapshot 实拍；5 个 libcamera tuning YAML 加载、用户重拍颜色正常；其余 3 摄实拍/AF/OIS 未逐项验 | P2-CAMERA-TUNING, 9062710 |
| 扬声器/麦克风 | 部分通过：speaker 440Hz 用户确认；mic UCM VA_DEC0/1 108→74 后用户确认清晰；耳机/路由未单测 | P2-AUDIO-MIC-GAIN, d993aa3 |
| 电话/SMS | 出站通话通过（sdx55-callaudio/hs-lte-wb）；SMS 用户实测通过；来电/免提/回声未验 | P2-CALL-SMS, a0868b1 |
| 指纹 | fprintd left-thumb 登记+verify-match；**Phosh 锁屏无指纹解锁入口** | P2-FINGERPRINT, de44d3c |
| 休眠唤醒/GNSS/蓝牙 | suspend+RTC 唤醒通过（resume modem 重启恢复已加）；GNSS NMEA 权限修好、12 星无 fix；蓝牙扫描/配对/连接 1+13 成功 | P2-SLEEP-GNSS-BT, 8c3752f |
| 中文输入 | 通过：Phosh/Stevia 0.58 + uim Pinyin，用户确认候选词上屏 | P2-CHINESE-INPUT, c47fba4 |
| Phosh 应用套件 | 安装 phosh-full/phone + 常用 GNOME apps（实机 103 desktop 项）；之后又按 Nura 推荐补齐 6 个包 | P2-PHOSH-APPS, P2-NURA-PHOSH-ALIGNMENT, 6abd472 |
| Flathub | remote 已指 SJTU 镜像（1.77MB/s）；AppStream/search 正常；**未实际 flatpak install 应用** | P2-FLATHUB, befbff6 |
| 根分区扩容 | sda23 80GiB，ext4 8GiB→80GiB（df 79G/73G）；**当前 reflash 后需再 resize2fs** | P2-ROOTFS-GROW, befbff6 |
| USB 模式选择器 | usb-moded-notify 已安装 user service，日志有 USB connected + 真实 `Action clicked: host_mode` | P2-USB-NETWORK, 915ad02 |
| USB 手机侧网络 | NM/udev 两层 unmanaged 修复，reboot 验证 usb0 自动 Developer mode 172.16.42.1/16、unudhcpd active、mobile 自动重连 | P2-USB-NETWORK, 915ad02 |
| **USB Windows Code10 根因** | **usb-signaller 的 USB serialnumber = 设备树 compatible `oneplus,instantnoodlep`（含逗号）**导致 usbccgp 失败；Nura initramfs g1 serial=`postmarketOS` 正常。A/B 已排除 bcdUSB、VID/PID、OS descriptor | P2-USB-NETWORK, 8140a6c |
| USB 修复 | 新 patch 0003 清洗 serial（非法回退 postmarketOS），已进 fetch/lock；**未重打包/装机复验** | 8140a6c |
| Nura USB 对比证据 | Nura 完整 boot 到 `Nura edge`；其 USB SSH 来自 boot.img/initramfs 的 g1（18d1:d001，bcdUSB 0x0210，usb-signaller inactive）；Windows UsbNcm Host Device OK + IP 172.16.42.2 + ssh root@172.16.42.1 成功 | P2-USB-NETWORK |

## 2. 还没做/未验证（不要当成通过）

- **clean candidate 重打包 + 更新所有 hashes + CI 实际跑绿**（最大缺口）。
- **USB patch 0003 部署后验证**：需在重打包的 Phosh 上确认 Windows UsbNcm 正常；
  usb-moded-notify 截图/目视 UI 仍无；Host→Device 即时切换失败（reboot 恢复）。
- 硬件未测/未全测：五摄其余三颗实拍、AF/OIS、视频硬解、WPA3、Wi-Fi 休眠保持、
  GNSS outdoor fix/gpsd、volte 来电/回声、耳机/DP 音频、外接显示、NFC、手电筒/震动、
  充电/电量、自动旋转等（FEATURE-MATRIX 已逐行标出）。
- 一些软件差异：Decibels 仅 Flathub 未装；firefox-esr 无 apt，用 epiphany-browser；
  tuned-ppd 与 PPD 冲突（保留 PPD）；Aurora/其他 apps 不在 Nura 推荐里，我们保留为
  superset（gnome-terminal/music/system-monitor/files 等）。

## 3. 归档 / 可复现性（诚实口径）

**已归档**：源码/补丁/config 文件、所有 lock、文档、验收结果均 commit。
`tests/check_repo.py` / `validate_json.py` / `git diff --check` 通过（最后一次在
8140a6c 前后）。`config/p2-candidate.lock.json` 的 `hardware_validation` 含详细证据；
本次 USB 根因/证据在 `usb_network`、`docs/P2-USB-NETWORK.md`、`docs/WORKLOG.md`。

**但还不是一键可复现镜像**：
1. 当前 8GiB 初始候选 ≠ 最新 live 状态；clean candidate 尚未重打包/CI。
2. 有些 live 步骤尚未完全自动进 build（例如 Stevia 0.58 来自临时 stonking 源，
   中文输入/升级未并入自动构建；部分硬件专有数据来自用户备份/Android vendor，
   不入仓库；Flathub/overlay/patch 已入仓，但需走重打包）。
3. 在重打包并用 lock/hash 校验、真机验收通过前，不能声称“已完成正式可复现镜像”。

## 4. 最近提交顺序（最新在上）

```
8140a6c P2: fix USB Code10 root cause — sanitize usb-signaller serialnumber
915ad02 P2: fix USB gadget networking and add usb-moded-notify mode picker
6abd472 P2: align Phosh app set with Nura postmarketos-ui-phosh recommended software
befbff6 P2: add Flathub via SJTU mirror …; grow root ext4 to 80GiB
3cd7505 P2: fix boot mobile autoconnect race …
8c3752f P2: verify suspend/GNSS/Bluetooth; add GNSS permissions and modem resume recovery hooks
…
```

## 5. 下一步（建议）

1. **clean candidate 重打包**（用仓库：kernel/boot 不变，base rootfs + 所有已入仓
   overlay/patch：phosh.list+notify/udev 配置、USB serial patch0003、Flathub 配置、
   Stevia/中文输入若已可脚本化、应用包等），更新 `raw/sparse/boot` hashes 与 lock。
2. 刷到真机；重启后 `resize2fs /dev/sda23` 恢复 80GiB。
3. 真机回归：Phosh 启动、Wi-Fi/SSH、移动数据 auto、语言键盘、USB 修复：
   Windows 期望 USB Composite Device OK + UsbNcm Host Device OK + 172.16.42.2/24；
   `ssh mobian@172.16.42.1`；通知弹窗 UI 目视/截图确认。
4. 再逐个补 FEATURE-MATRIX 的未测项；最后挂 CI。
