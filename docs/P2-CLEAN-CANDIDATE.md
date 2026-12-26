# P2 clean candidate rebuild（2026-12-26，v2：传感器本地恢复 + 两次冷启动）

这一轮在 v1 clean candidate 的基础上，用**用户自己的本地备份/分区数据**恢复了传感器
专有配置，重新生成 v2 镜像、刷机并做了第二次冷启动验证。Flathub 在连上 WiFi 后做了
多轮 AppStream 重试：remote-ls 已能列出应用，但 AppStream 拉取仍卡在 Flathub 的
delta 下载，**尚未解决**。GitHub Actions 的完整 from-zero 路径尚未实际跑。

## 结果摘要

- **v2 候选（传感器本地恢复）**：8GiB ext4 raw / zstd / Android sparse；UUID 仍
  `89d1f32b-514d-465e-94a5-39ca88cde79e`，卷标 `oneplus-phosh`。
- 已用 `fastboot -S 256M flash debian` 写入 `debian`（sda23）：**17/17 段 OKAY，
  72.223s**；没有动 super、GPT、persist、boot_b、dtbo；boot_a/dtbo 沿用既有文件。
- **传感器通过（clean candidate v2 真机）**：`hexagonrpcd-sdsp`、`iio-sensor-proxy` 在
  首次启动和第二次冷启动后都 active；`ssccli` 实测加速度计、光线、距离、陀螺仪、
  磁力计、指南针都有读数。第二次冷启动：加速度计 `0.837/0.536/9.797 m/s²`、光线
  `159.1 lux`、距离 `FAR`、陀螺仪 `-0.933/0.321/0.773`、磁力计
  `193.57/71.62/-36.53 μT`、指南针 `290.99°`。这些是瞬时读数，遮挡变化/自动旋转/
  手势等动态行为未重新测。
- USB 修复仍生效：Windows 显示 `USB\VID_1D6B&PID_0103\postmarketOS`，USB NCM
  adapter Up、`172.16.42.2/24`、SSH 正常；日志仍收到 `Event: USB connected`。
- **WiFi 已重新连上**：刷完 v2 后用本地保存的 NetworkManager profile 通过 USB SSH
  恢复，首次连到 `192.168.7.146/24`；第二次冷启动后自动连到 `192.168.7.236/24`
  （配置文件不入 Git/镜像）。
- 移动数据自动重连仍通过：首次 boot attempt2 于 10:58:40Z 报
  `mobile up and stable`；第二次 cold boot 11:07:47Z 再次 stable。第二次 boot
  `systemctl is-system-running=running`、`--failed` 空；qbootctl 11:05:16Z 报
  `SLOT _a: already marked successful` + `Marked boot successful`。
- 刷 v2 后 ext4 再次是 8GiB，已通过 USB SSH 在线 `resize2fs /dev/sda23`：
  **20971520 个 4K 块，df 79G 总 / 4.1G 用 / 75G 可用 / 6%**；UUID 未变。
- **Flathub：仍部分失败。** `flatpak remote-ls` 可列出真实应用（lm-studio、opencode、
  BlueBubbles 等），说明 remote summary/metadata 可用；但 AppStream 刷新在 WiFi 下
  仍超时/卡死，`flatpak search` 无结果，未创建 `/var/lib/flatpak/appstream` 数据。见下文。
- **OTA 默认值已恢复**：`build/apply-nura-device-overlay.sh` 的
  `ENABLE_OTA_FETCH` 默认=1，会 enable 原来的 `oneplus-ota-fetch.service`（给
  GitHub/公开构建走 Nura 默认 Google OTA）。本次**本地**构建显式传
  `ENABLE_OTA_FETCH=0`，用用户备份，所以当前手机上的 unit 是 disabled。
- GitHub Actions 的完整 from-zero 全链路**还没实际跑**；用户要求先完成传感器/Flathub
  这两点后再复测。本页如实记录当前进度。

## v2 新候选文件

raw 留在 WSL 原生 ext4（D 盘空间不够再放一份 8GiB raw）；zstd/sparse 已复制到
仓库 `.work/p2-clean/`。v1 的 hashes 见 lock 的 `previous_clean_candidate_v1`。

| 文件 | 大小（bytes） | SHA-256 |
|---|---:|---|
| `/home/xiany/oneplus-debian-phosh-work/p2-clean/images-v2/ubuntu-resolute-phosh.img` | 8,589,934,592 | `11a01f689584068fa1b51a7f5dae5f7aad0e1c16b2ea55729eeb51b94133440e` |
| `.work/p2-clean/ubuntu-resolute-phosh.img.zst` | 1,491,095,250 | `8683b06d180dfb076c10530ca1f824dcd872fb766c360e64aa5d25567c864984` |
| `.work/p2-clean/ubuntu-resolute-phosh.sparse.img`（刷机用） | 4,224,349,048 | `e7e3001a39bc07f799ac5a36296bab5828c829e1b3f487bfa8a67942be8f72e5` |
| `.work/p1/boot-ubuntu-probe-initrd.img`（未变） | 32,862,208 | `60d58973c46d6c71e1dbc8777748b1173c8a1e8c769db08faecd8cb2771fc81f` |
| `.work/p1/dtbo.img`（未变） | 272 | `78af8503128b8a1bbaffa11dad0853085b81a4f59da4c30fbc67cb206e9bb668` |

`e2fsck -fn` clean：`100704/524288 files (0.1% non-contiguous),
1083791/2097152 blocks`。v2 之前 v1（无 sensor 数据）的 raw `706066b8…` / sparse
`774b76d5…` 已验证过 USB 修复，已被 v2 取代。

## v2 如何重建（在 v1 clean rebuild 基础上）

起点仍是 WSL native prepared P1 Ubuntu resolute rootfs（1092 包）→ v1 的
应用/Stevia/UIM 安装、overlay、finalize、usb-signaller patch 0003 编译、voicecal/TA
注入（见 git 历史 `0b6b6c0` 与 lock）。

### 1. 本地传感器恢复（新增 `build/inject-local-sensor-data.sh`）

本地输入（全部是用户自己的设备数据，**不入 Git**）：

- `C:\Users\xiany\Desktop\oneplus8pro-debian\backup-phone-20261210\op8p-backup\phone-firmware.tar`
  — 只取 `mnt/vendor/persist/sensors/registry/registry/stk2232_0_platform.ps.fac_cal`
  （406 B，距离工厂校准）。
- `.work/android-vendor-config/{vendor-sensors.tar,odm-sensor.tar}`（同机 Android b
  的本地 dump；复制到 `.work/p92-local-sensors/`）：
  - vendor sensors sha256 `eaf500248ba6aa41aace15b1c2b7cca7525d8faf037a6864bb1692eb32f3a743`
  - odm sensor sha256 `55a3cdb08ef60da12a8f504964d8cbbb650eea1537ede65ba114638e8c787872`
- 手机 `dsp_a` 分区只读挂载导出 `sdsp/` → `.work/p92-local-sensors/p92-dsp-sdsp.tar`，
  sha256 `2fdc9abeb1f01d976cb1fffd76567db6739ec0b75af2bf0882d27686e5e2ebda`，
  9 个文件/1.7MB（含 `.from-dsp_a` 标记）。
- 该脚本以 root 在 rootfs 上运行，复制/编辑与 Nura `setup-sensors.sh` 相同：
  合并 vendor/odm config，移除 `kona_amd_sw_disabled.json`，加
  `mainline_amd_sw_enabled.json`；写 `sns_reg.conf`、`socinfo` 六项；在 qemu-user
  chroot 中运行打包的 `sscregistrygen -p MTP -s 356` 生成 registry；复制 sdsp 与
  `.from-dsp_a`；复制 fac_cal；执行
  `systemd-tmpfiles --create hexagonrpcd-oneplus-instantnoodlep.conf` 预置可写
  registry。结果：**100 个 config JSON、604 个 source registry 文件、604 个
  /var/lib seeded registry 文件（含目录共 608）、9 个 sdsp 文件、fac_cal 406 B**。
- 注意：`/dev/iio*` 在 libssc patched iio-sensor-proxy 路径下本来就不出现（只有 PMIC
  ADC iio 设备）；判断传感器应看 `hexagonrpcd-sdsp`、`iio-sensor-proxy` 和 `ssccli`，
  不能只看 `/dev/iio*`。之前把它当唯一判据不准确。

### 2. OTA 默认路径与本地备份路径分开

- `build/apply-nura-device-overlay.sh`：`ENABLE_OTA_FETCH` 默认=**1** → 创建
  `/etc/systemd/system/multi-user.target.wants/oneplus-ota-fetch.service`（Nura 默认，
  GitHub/公开构建用）。设为 0 时删除该 link，仅供本地备份注入。
- 本地 v2 构建时传 `ENABLE_OTA_FETCH=0`；当前手机该 unit disabled。
- 公开/GitHub 路径的意图是保留默认 OTA（不修改参考脚本、不注入本地备份），让
  `oneplus-ota-fetch` 用 Google 官方 OTA 获取 TA/sensor config/voice。**GitHub runner
  实际跑这条路径仍未验证**（当前本地网络无法到 Google；完整 GitHub Actions 也没跑）。
- `build/assemble-p2-rootfs-image.sh` 不再删除预置的 `/var/lib/hexagonrpcd/sensors-registry`，
  并打印当前 OTA fetch 是 enabled 还是 disabled。

### 3. 镜像重建与刷机

`build/assemble-p2-rootfs-image.sh ROOTFS OUTDIR` 产出 v2（与 v1 相同流程：清理
transient、mke2fs 8GiB fixed UUID、e2fsck、zstd、img2simg）。刷机通过
USB SSH `systemctl --reboot-argument=bootloader reboot` 进入 fastboot，再刷
v2 sparse 到 `debian`。

## v2 真机验收

### 首次启动

- 进入 Phosh 会话：greetd/phoc/phosh/Stevia 运行；Phosh、USB NCM、USB SSH 正常。
- 传感器：`hexagonrpcd-sdsp`、`iio-sensor-proxy` 都 active；`ssccli` 首测加速度计
  `0.81/0.50/9.80 m/s²`、光线 `51.8 lux`、距离 `FAR`、陀螺仪、磁力计、指南针都有读数。
- USB：Windows `USB\VID_1D6B&PID_0103\postmarketOS` + `UsbNcm Host Device #34` OK，
  adapter 172.16.42.2；SSH `mobian@172.16.42.1` 可登录；usb-moded-notify 用户服务
  active，日志仍有 `Event: USB connected` → 模式枚举 → developer mode。
- 移动数据：attempt1 不稳定，attempt2 于 10:58:40Z `mobile up and stable`。
- 恢复 WiFi profile（不入镜像）后 `wlp1s0 connected Xiaomi Pad 5`，
  `192.168.7.146/24`，默认路由经 wlp1s0。
- qbootctl：`already marked successful` + `Marked boot successful`；在线 resize2fs
  到 20971520 块（79G 总/4.1G 用/75G 可用）。

### 第二次冷启动（USB SSH `systemctl reboot`，11:05:10Z）

- 启动后 `systemctl is-system-running=running`，`--failed` 空；USB NCM 又自动出现、
  `172.16.42.2`、SSH 正常；qbootctl 11:05:16Z 成功。
- 传感器**自动恢复**：`hexagonrpcd-sdsp`、`iio-sensor-proxy` active；第二次 ssccli
  读数见首段（加速度/光/距离/陀螺/磁力/指南针全部有值）。
- WiFi 自动连接：`wlp1s0` → `192.168.7.236/24`，default via WiFi。
- 移动数据：11:07:47Z `mobile up and stable`，mobile connected。
- 用户此前在 v1（同一修复 lineage）已目视确认 USB mode 通知；v2 本次没有再次让用户
  点开通知/截图，但用户 unit active 与日志事件相同。

## Flathub 重试（WiFi 已连）：remote 可用，AppStream 仍被上游卡住

- 启动 ensure：`oneplus-flathub-sjtu.service` 成功，remote URL 正常设为
  `https://mirror.sjtu.edu.cn/flathub`。`flatpak remotes --system` 确认。
- **`flatpak remote-ls --system --app --columns=name,application flathub` 能列出应用**
  （lm-studio、opencode、BlueBubbles、Cantara、chunker、comaps、calculator 等），
  说明 remote summary/metadata 与 WiFi 通路基本正常。
- `systemctl start oneplus-flathub-appstream.service`（WiFi 已连）：跑满
  `TimeoutStartSec=300` 后 timeout/failed，无 AppStream 文件；`flatpak search` 仍无结果。
- 手动 `flatpak update --appstream -y --ostree-verbose` 多轮：
  - 900s（SJTU，普通）：先下载/应用约 50MB 静态 delta、写 commit，随后连接停在
    SJTU/Flathub endpoints，长时间不再前进，timeout；无 appstream 文件。
  - 900s（SJTU，IPv4 only + `--no-static-deltas`）：仍在 delta 路径上停住（该选项没有
    阻止 AppStream 的 delta index/part）。
  - 900s（SJTU，repo config `http2=false`）：下载并 execute 一个 50MB delta、写
    commit，随后卡在下一个 delta part；仍然无 appstream。
  - 900s（v2，临时把 remote 指向官方 `https://dl.flathub.org/repo/`，http2=false）：
    同样在 fetch delta part 1 时停住。
  - 清空 staging/cache summaries 后 `--no-static-deltas`：新 staging 仍拉 delta，
    停在写 commit 后。
- 结论：不是 WiFi 没连，也不是 remote URL 没设；现象很像 Flathub/OSTree 特定 indexed
  delta 下载的上游问题（与外部 issue 现象相似，但本地无法确定根因）。**没有成功
  AppStream cache，`flatpak search` 无结果，实际安装 app 未做。**
- 测试后已把 remote URL 恢复为 SJTU、移除 `http2=false` 和临时 partial staging；
  不把这个本地试验改动保留在设备/镜像配置里。

## 已知缺口 / 下一步

1. **Flathub AppStream** 仍未解决；需要进一步排查上游 delta 下载/镜像与 OSTree 版本，
   或换可用镜像；之后才能重新验收 `flatpak search`、GNOME Software 和实际安装。
2. **GitHub Actions from-zero**：用户要求先把上面两点做好后再复测。当前 v2 仍是在
   prepared P1 probe rootfs 上重建；从空 base rootfs → build-userland → kernel/initramfs
   → overlay → OTA → 8GiB image → CI artifact 的全 from-zero 全链路还没有实际跑。
   公开构建应保持 `ENABLE_OTA_FETCH=1`（默认 OTA），不得依赖本地备份路径。
3. 本地专有数据（sensor DSP/config、persist 校准、TA、voicecal）与 WiFi profile
   均不提交 Git；当前 v2 包含本地注入的 sensor/TA/voicecal，live 上恢复了 WiFi profile。
4. 相机/扬声器/麦克风/通话/SMS/休眠/GNSS/蓝牙/指纹登记等旧 live 验收未在 v2 全部复测；
   传感器本次只做读数和自动启动验证，未做遮挡/自动旋转/手势。
5. v2 raw 仍 8GiB；刷完仍需要 resize2fs（本次已再次在线扩到 80GiB）。boot 未重编，
   rootfs 的 apt 重生成 initrd 仍未作为 boot initrd 使用。

机器可读记录在 `config/p2-candidate.lock.json` 的 `rootfs`、`clean_candidate_rebuild`、
`current_device_state`、`previous_clean_candidate_v1`、`previous_initial_candidate`。
