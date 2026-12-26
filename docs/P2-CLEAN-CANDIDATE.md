# P2 clean candidate rebuild（2026-12-26，v3：传感器 + Flathub AppStream）

v3 是当前 clean candidate：包含本地备份恢复的传感器数据，以及用 **2026-12-25 在 Nura
上成功过的“一次性 localhost Range 代理”** 引导好的 Flathub AppStream 缓存。
v3 已刷机并两次冷启动验证；公开/GitHub 构建的默认 OTA 路径保持启用，但完整
from-zero Actions 仍未实际跑。

## 结果摘要

- **v3 候选**：8GiB ext4 raw / zstd / Android sparse；UUID
  `89d1f32b-514d-465e-94a5-39ca88cde79e`，卷标 `oneplus-phosh`。
- 已用 `fastboot -S 256M flash debian` 写入 `debian`（sda23）：**17/17 段 OKAY，
  72.639s**；current-slot a。没有动 super/GPT/persist/boot_b/dtbo；boot_a/dtbo 沿用既有
  已验证文件。刷后已再次在线 `resize2fs /dev/sda23` 到 80GiB（79G 总/4.2G 用/75G 可用）。
- **传感器通过（v2 与 v3）**：本地注入 vendor/odm config、dsp_a sdsp 9 文件、604 个
  registry 文件与 persist 校准；`hexagonrpcd-sdsp`、`iio-sensor-proxy` 两次启动都 active。
  v3 第二次冷启动 `ssccli`：加速度计 `0.867/0.373/9.782 m/s²`、光线 `149.5 lux`、
  距离 `FAR`、陀螺仪 `-0.933/0.321/0.773`、磁力计 `86.79/91.32/-228.28 μT`、
  指南针 `318.32°`。只是数值/自动启动验证；遮挡变化、自动旋转、手势未测。
- **Flathub 通过**：v3 内嵌 AppStream cache，`flatpak search org.gnome.Calculator`
  返回 Flathub 51.1；第二次 cold boot（WiFi profile 已在 rootfs）时
  `oneplus-flathub-appstream.service` 自动成功：
  `libostree pull from 'flathub' for appstream2/aarch64 complete`、
  `security: GPG: summary+commit`、`system: Pulled appstream2/aarch64 from flathub`
  （11s）。remote URL 已恢复 SJTU，代理已停止。**实际安装/启动一个 Flatpak app 与
  GNOME Software UI 仍未测。**
- USB 修复/通知事件、两次冷启动、QBootCtl、移动数据自动重连、WiFi 自动连接、
  systemd running/0 failed 均通过。USB：Windows
  `USB\VID_1D6B&PID_0103\POSTMARKETOS` + `UsbNcm Host Device #34` OK，
  `172.16.42.2/24`，SSH `mobian@172.16.42.1`；WiFi 第二次 boot 自动 `192.168.7.142/24`。
- **GitHub/public 默认 OTA**：`build/apply-nura-device-overlay.sh` 的
  `ENABLE_OTA_FETCH` 默认=**1**（enable `oneplus-ota-fetch.service`）；本地 v3 显式
  `ENABLE_OTA_FETCH=0`，使用用户备份。完整 GitHub Actions from-zero **还没实际复测**。

## v3 新候选文件

raw 在 WSL 原生；zstd/sparse 在仓库 `.work/p2-clean/`（D 盘只剩约 7GB）。
v2 的 hashes 保存在 lock 的 `previous_clean_candidate_v2`，v1 在 `previous_clean_candidate_v1`。

| 文件 | 大小（bytes） | SHA-256 |
|---|---:|---|
| `/home/xiany/oneplus-debian-phosh-work/p2-clean/images-v3/ubuntu-resolute-phosh.img` | 8,589,934,592 | `d3fe37f0d7dc196b0e1b21a9c9a303273456421c8b092b857377d5eac46689fe` |
| `.work/p2-clean/ubuntu-resolute-phosh.img.zst` | 1,547,846,014 | `7d335cee6a9cf078728892345e28b116e7ebc44f23bfcd0b4e1be57a8fc7c8b5` |
| `.work/p2-clean/ubuntu-resolute-phosh.sparse.img`（刷机用） | 4,340,953,984 | `510b72daaf7e49056d2aa7fe36e99faeb487c18d6c34886932f1917e2fc16d04` |
| `.work/p1/boot-ubuntu-probe-initrd.img`（未变） | 32,862,208 | `60d58973c46d6c71e1dbc8777748b1173c8a1e8c769db08faecd8cb2771fc81f` |
| `.work/p1/dtbo.img`（未变） | 272 | `78af8503128b8a1bbaffa11dad0853085b81a4f59da4c30fbc67cb206e9bb668` |

`e2fsck -fn` clean：`107020/524288 files (0.1% non-contiguous),
1111865/2097152 blocks`。v3 含 `/var/lib/flatpak` 110MB 引导状态；根分区使用 4.2G。

## v3 如何重建

起点仍为已准备的 P1 Ubuntu resolute rootfs（prepared probe rootfs，不是从空 base 的
from-zero）。v1 重建应用集/Stevia 0.58/UIM/overlay/finalize/usb-signaller patch 0003
与 voicecal/TA；v2 在此基础本地注入 sensors；v3 再加 Flathub AppStream cache。

### 传感器（v2 引入，v3 保留）

- 新增并跟踪 `build/inject-local-sensor-data.sh`（root 对 rootfs）。本地专有输入
  不入 Git：
  - 同机 Android vendor/odm sensor dumps（`.work/android-vendor-config` →
    `.work/p92-local-sensors`，sha256 `eaf50024…`、`55a3cdb0…`）；
  - `dsp_a` 只读导出的 `sdsp/`（9 文件，sha256 `2fdc9abe…`）；
  - 用户 `op8p-backup\phone-firmware.tar` 的 `stk2232_0_platform.ps.fac_cal` 406B。
- 注入结果：100 config JSON、604 源 registry + 604 seeded `/var/lib` registry
  （含目录 608）、9 sdsp、.from-dsp_a、fac_cal 406B；qemu-user chroot 中运行打包的
  `sscregistrygen -p MTP -s 356`；tmpfiles 预置 registry。
- `/dev/iio*` 不出现是此 libssc 路径的正常现象；以 `iio-sensor-proxy` +
  `hexagonrpcd-sdsp` active 与 `ssccli` 读数为准。

### Flathub：复用 2026-12-25 Nura 的成功技术

旧记录在
`D:/oneplus8pro-snapshots/repo/oneplus8pro-trixie/docs/NURA-FLATPAK-2026-12-25.md`：
当时 Nura（Alpine，Flatpak 1.18.6）上 `remote-ls` 正常，但
`flatpak update --appstream` 卡在 USTC 未缓存的官方回源大对象；于是在手机上临时起
`127.0.0.1:8899` 的 Python 代理：USTC 命中内容直接透传，未命中 302 回官方的大对象用
**16 线程 × 512KB HTTP Range** 并行取回再拼接返回；临时把 remote 指向
`http://127.0.0.1:8899/flathub`，AppStream 在约 3 分钟完成；完成后恢复 USTC URL 并
停代理，之后 search/remote-info 均正常。当时没实际安装 Flatpak app。

本轮 Debian v2 复刻成功（旧代理代码已复制为跟踪的
`build/flathub_local_proxy.py`）：

- WiFi 连上后先确认普通重试仍会卡（详见 P2-FLATHUB 的历史记录）。
- 将旧 `flathub_local_proxy.py` 传到手机 `/tmp/p93_flathub_local_proxy.py`，清 partial
  staging 后启动：`nohup python3 /tmp/p93_flathub_local_proxy.py ...`，PID 9195；
  代理日志 `proxy starting on 127.0.0.1:8899`。
- `flatpak remote-modify --system flathub --url=http://127.0.0.1:8899/flathub`。
- 代理日志：`summary.idx PASS 200 10001 0.3s`、`delta-index FASTDONE 500 9.9s`、
  `commitmeta FAST` 等；`flatpak update --appstream -y --ostree-verbose` **rc=0、
  约 14s**，生成
  `/var/lib/flatpak/appstream/flathub/aarch64/05bdb49b…/appstream.xml`
  （50,267,111 B）及 `.xml.gz`（11,094,417 B）；`flatpak search org.gnome.Calculator`
  返回 Flathub 51.1。
- 然后 `flatpak remote-modify --system flathub --url=https://mirror.sjtu.edu.cn/flathub`，
  停止代理（`pgrep` 无进程）；缓存状态约 110MB。将 live 的 `/var/lib/flatpak` 打包
  取回 WSL（tar sha256 `c4b9a56a…`），替换 rootfs 的 `/var/lib/flatpak`，确认
  chroot 中 `flatpak search org.gnome.Calculator` 可离线返回结果。再执行
  `assemble-p2-rootfs-image.sh` 得 v3。
- v3 第一次启动：嵌入式 cache 已让 `flatpak search` 可用；因镜像不含 WiFi 凭据，
  首次 timer 在 WiFi 恢复前失败一次（No such ref）。通过 USB SSH 恢复本地保存的
  WiFi profile 后，手动 `sudo flatpak update --appstream -y` rc=0，并把 cache 从
  05bdb49b commit 更新到 `c27de8a9…`（xml 50,275,480 B / gz 11,095,939 B）。
- **v3 第二次 cold boot**（WiFi profile 已在 rootfs）：自动连上 Xiaomi Pad 5
  `192.168.7.142/24`；systemd running/0 failed；AppStream timer 自动成功，日志：
  `libostree pull from 'flathub' for appstream2/aarch64 complete`、
  `security: GPG: summary+commit`、`system: Pulled appstream2/aarch64 from flathub`
  （11s）；`flatpak search org.gnome.Calculator` 仍返回 Flathub 51.1。没有代理进程。
- **限制**：代理是一次性本地引导，不常驻；现在镜像内已有缓存，后续可直接正常更新。
  实际安装/启动 Flathub 应用与 GNOME Software 界面目视仍未做。

### OTA 默认 / GitHub

- `build/apply-nura-device-overlay.sh` 的 `ENABLE_OTA_FETCH` 默认=1（公开/GitHub
  构建 enable `oneplus-ota-fetch.service`，走 Nura 默认 Google OTA 获取 TA/sensor/
  voice）；本地 v3 显式用 0，禁用该 unit，注入本地备份。参考 upstream fetch 脚本未改。
- `build/assemble-p2-rootfs-image.sh` 不再删除 seeded sensor registry，也不再断言
  OTA 必须 disabled，会打印当前状态。`build/p1-rootfs.sh` 跳过自定义非 apt 包
  unudhcpd；`build/build-userland.sh usb-signaller` 先 `cargo fetch --locked`。
- **完整 GitHub Actions 从零构建流程仍未实现/实跑**，用户要求传感器/Flathub 后复测；
  本页是本地 prepared-rootfs 重建，GitHub runner 默认 OTA 是否可达/工作未验证。

## v3 真机验证

- 刷机：`fastboot -S 256M flash debian ...sparse.img` 17/17 OK，72.639s；current-slot a；
  qbootctl 成功；未动 super/GPT/persist/boot_b/dtbo。
- 首次 boot：USB POSTMARKETOS + UsbNcm Host #34 OK；172.16.42.2；SSH 正常。通过
  USB 恢复 WiFi profile（不 baked）后连上 Xiaomi Pad 5 192.168.7.16/24。在线
  resize2fs 到 20971520 块，df 79G/4.2G/75G。sensors active，light 149.5 lux，
  accel 0.88/0.38/9.78。嵌入 AppStream cache 后 search 直接可用；手动 refresh 成功。
- 第二次 boot：systemd running、`--failed` 空；USB POSTMARKETOS NCM + SSH 正常；
  qbootctl `already marked successful` + `Marked boot successful`；WiFi 自动连接；
  mobile stable；sensors active 且六类读数见首段；AppStream timer GPG 成功；search 正常。
- 旧 live 的扬声器/麦克风/相机/通话/SMS/休眠/GNSS/蓝牙/指纹登记等证据仍保存于
  P2-HARDWARE-VALIDATION 等文档，**未在 v3 全部复测**；指纹 TA 与 voicecal 已注入，
  TA loader active，但 enrolled print 不在镜像。

## 仍未完成

1. **完整 from-zero GitHub Actions 复测**：当前 v3 仍从 prepared P1 probe rootfs
   重建；空 base → 用户态组件 build → kernel/initramfs → overlay → default OTA →
   8GiB image 的单命令/CI 流程未验证。公开路径保持 `ENABLE_OTA_FETCH=1`；本地备份
   路径不得替代公开 OTA。
2. 实际 `flatpak install`/`flatpak run` 一个 Flathub 应用，以及 GNOME Software 界面
   查看/安装未做；`flatpak remote-info` 本次未取出有效输出（search 已成功）。
3. 旧 live 的音频/相机/通话/SMS/休眠/GNSS/蓝牙等未全部在 v3 复测；传感器动态行为
   （light/proximity 遮挡、自动旋转、指南针移动）未测。
4. 专有本地数据（sensor config/DSP/persist、TA、voicecal）与 WiFi profile 不入库；
   v3 内 `/var/lib/flatpak` AppStream cache 来自实际引导，不是 Git 输入。
5. 根分区仍为 8GiB raw，刷后需 resize2fs（已在 v3 执行）；boot 未重编。`/boot`
   initrd 由 apt 重生成但 boot.img 嵌的是旧已验证 initrd。

机器可读记录在 `config/p2-candidate.lock.json`：
`rootfs`、`clean_candidate_rebuild`、`clean_candidate_rebuild.flathub_bootstrap`、
`current_device_state`、`previous_clean_candidate_v2`、`previous_clean_candidate_v1`、
`previous_initial_candidate`。
