# P2 clean candidate rebuild（v4 历史记录，已被 v5 from-zero 取代）

> **当前候选是 2026-12-27 的 v6 from-zero + 待机修复（见 [P2-STANDBY-POWER.md](P2-STANDBY-POWER.md)）；**
> 本文件保留 v4 的 prepared-rootfs
> 重建记录作对比；v5 从全新 mmdebstrap P1 + 新内核 + 全量 userland 重编，两次冷启动
> 及 Switch to Phosh 2.1 往返通过。当前 hashes、验证和限制见
> [P2-FROM-ZERO.md](P2-FROM-ZERO.md)；v4 hashes 在 lock 的 previous_clean_candidate_v4。

v4 是当前 clean candidate：在 v3（本地传感器 + Flathub AppStream cache）基础上，
补回了 **calibrated camera tuning 真正被 libcamera 0.8 使用** 的相机色彩修复，并把
AppStream 定时刷新改成有 60 秒上限的 best-effort。v4 已刷机，第一/第二次冷启动
验证；公开/GitHub 构建的默认 OTA 路径保持启用，但完整 from-zero Actions 仍未实际跑。

v3 的 image hashes/结果保存在 lock 的 `previous_clean_candidate_v3`。v3 的 Flathub
代理引导与 sensor 流程保留在 v4；不再使用已过时的 v3 sparse 刷机。

## 结果摘要

- **v4 候选**：8GiB ext4 raw / zstd / Android sparse；UUID
  `89d1f32b-514d-465e-94a5-39ca88cde79e`，卷标 `oneplus-phosh`。
- 已用 `fastboot -S 256M flash debian` 写入 `debian`（sda23）：**17/17 段 OKAY，
  73.281s**；current-slot a。没有动 super/GPT/persist/boot_b/dtbo_a；boot_a/dtbo
  沿用既有已验证文件。刷后已在线 `resize2fs /dev/sda23` 到 80GiB（79G 总/4.2G 用/75G 可用）。
- **相机色彩通过**：用户报告 v3 无色彩矫正。根因不是 YAML 缺失，而是 v3 仍装着
  Ubuntu 的 `libspa-libcamera.so`（133,472 B，`libcamera.so.0.7`），日志显示
  `libcamera v0.7.0` 并对五个相机回退 `uncalibrated.yaml`。v4 rootfs 中用
  `build/build-userland.sh camera-spa`（PipeWire 1.6.12）重建了唯一的
  `libspa-libcamera.so`（**231,808 B，sha256 `950c5c8e…`**，链接 `libcamera.so.0.8`），
  与 libcamera0.8 + 五个 Nura tuning YAML 配套。先热替换到 live v3，日志立刻：
  `libcamera v0.8.0`、`Using tuning file .../{imx586,imx471,s5k3m5,imx689,gc5035}.yaml`；
  **用户确认相机颜色正常**。v4 两次冷启动日志仍显示 v0.8 和五个 tuning file。
- **传感器通过**：本地注入 vendor/odm config、dsp_a sdsp 9 文件、604 registry 与
  persist fac_cal；`hexagonrpcd-sdsp`、`iio-sensor-proxy` 两次启动 active。v4 第二次
  冷启动 ssccli：加速度计 `0.980/0.292/9.792 m/s²`、光线 `82.6 lux`、距离 `FAR`、
  陀螺仪 `-0.944/0.336/0.777`、磁力计 `179.53/30.85/-33.30 μT`、指南针 `280.04°`。
  只验证数值/自动启动；遮挡变化、自动旋转、手势未测。
- **Flathub 通过**：v4 内嵌 AppStream cache，`flatpak search org.gnome.Calculator`
  返回 Flathub 51.1；第一次 boot timer 成功（`Pulled appstream2/aarch64`，17s），
  第二次 cold boot timer 成功（GPG summary+commit，11s）。remote 仍 SJTU，无代理。
  实际安装/启动 Flathub app 与 GNOME Software UI 仍未测。另修复 v3 后续某次 boot
  `oneplus-flathub-appstream.service` 300s 超时导致 degraded：v4 unit 用
  `/usr/bin/timeout --kill-after=5s 60s` 包住刷新、`TimeoutStartSec=90`、dash 前缀
  忽略非零；`systemctl is-system-running=running`、`--failed` 空。
- USB 修复/通知事件、两次冷启动、QBootCtl、移动数据自动重连、WiFi 自动连接、
  systemd running/0 failed 均通过。USB：Windows
  `USB\VID_1D6B&PID_0103\POSTMARKETOS` + `UsbNcm Host Device #34` OK，
  `172.16.42.2/24`，SSH `mobian@172.16.42.1`；v4 第二次 boot WiFi 自动
  `192.168.7.100/24`（首次刷后仍需从 USB 恢复本地 WiFi profile）。
- **GitHub/public 默认 OTA**：`build/apply-nura-device-overlay.sh` 的
  `ENABLE_OTA_FETCH` 默认=**1**（enable `oneplus-ota-fetch.service`）；本地 v4 显式
  `ENABLE_OTA_FETCH=0`，使用用户备份。完整 GitHub Actions from-zero **还没实际复测**。

## v4 新候选文件

raw 在 WSL 原生；zstd/sparse 在仓库 `.work/p2-clean/`（D 盘约剩 7GB）。v3/v2/v1 的
hashes 分别在 lock 的 `previous_clean_candidate_v3` / `v2` / `v1`。

| 文件 | 大小（bytes） | SHA-256 |
|---|---:|---|
| `/home/xiany/oneplus-debian-phosh-work/p2-clean/images-v4/ubuntu-resolute-phosh.img` | 8,589,934,592 | `93235dd75081788f9121edd6d3a7b158130e63c9336253030abb438b451cc8e1` |
| `.work/p2-clean/ubuntu-resolute-phosh.img.zst` | 1,547,935,246 | `3308e619b9a955f204161c0a917b8428cf7e81a4fb114ad91f7cac8382ab5f60` |
| `.work/p2-clean/ubuntu-resolute-phosh.sparse.img`（刷机用） | 4,341,011,328 | `a97bfb3691af866b1970f88136f34255560d911de57543985979a09bddf8d32f` |
| `.work/p1/boot-ubuntu-probe-initrd.img`（未变） | 32,862,208 | `60d58973c46d6c71e1dbc8777748b1173c8a1e8c769db08faecd8cb2771fc81f` |
| `.work/p1/dtbo.img`（未变） | 272 | `78af8503128b8a1bbaffa11dad0853085b81a4f59da4c30fbc67cb206e9bb668` |

`e2fsck -fn` clean：`107021/524288 files (0.1% non-contiguous),
1111879/2097152 blocks`，free 985273。v4 含 `/var/lib/flatpak` 110MB 引导状态
（v4 首次/第二次 boot 的 timer 又成功拉取 appstream2/aarch64）；根分区使用 4.2G。

## v4 相机修复（新增）

- v3 rootfs 从未执行 `camera-spa`；`build/build-userland.sh` 有该 component，但 v1-v3
  的 prepared rootfs 没带上。v3 rootfs/phone 中 `/usr/share/libcamera/ipa/softisp/*.yaml`
  （含 Nura 的 imx689/imx586/imx471/s5k3m5/gc5035）和手工 libcamera0.8 都在，但
  `/usr/lib/aarch64-linux-gnu/spa-0.2/libcamera/libspa-libcamera.so` 是 Ubuntu 1.6.2
  包（133,472 B sha `a8254a2d…`），`ldd` 指 `libcamera.so.0.7`；boot journal 每个
  camera 都报 `imx*.yaml not found ..., falling back to .../uncalibrated.yaml`。
- 把 `.work/pipewire-1.6.12` 拷贝进 rootfs `/root/probe-src`，在 chroot 中运行：
  `SKIP_DEPS=1 SRC_DIR=/root/probe-src BUILD_ROOT=/tmp/oneplus-userland-build-camera
  build/build-userland.sh camera-spa`；meson `libcamera found: YES 0.8.0`。
  installed `.so` 231,808 B，sha256
  `950c5c8e28beddcfa9d198db531cbe65b87383d260ce2e909941f85cfb37e46d`，`ldd` =
  libcamera.so.0.8 + libcamera-base.so.0.8。assemble 清理了 probe-src/build 临时目录。
- 先 live 热替换：备份旧 `.so` 到 `/tmp/p96-libspa-libcamera.so.old`，安装新 `.so`，
  `systemctl --user restart pipewire wireplumber`。日志立现 `libcamera v0.8.0` 与五个
  `Using tuning file ...`，**用户确认相机颜色正常**。随后刷 v4，同样 plugin sha、
  两次 boot 同样日志，确认已持久化。
- 旧文档记的 live 手工 build sha `08ac5d68…` 同为 231,808 B；本次 in-rootfs 重编是
  `950c5c8e…`，不声称逐字节相同；功能、soname 和用户颜色确认均已验。
- **注意**：apt upgrade 可能重装 Ubuntu libspa-libcamera，覆盖此 `.so`；以后升级 camera
  相关包要重跑 `camera-spa`。未做动态范围/夜景/全模式测试，只确认颜色矫正。

### 传感器（v2 引入，v3/v4 保留）

- `build/inject-local-sensor-data.sh`（root 对 rootfs）使用不入库的本地专有输入：
  同机 Android vendor/odm sensor dumps（`.work/p92-local-sensors`，sha256
  `eaf50024…`、`55a3cdb0…`）；`dsp_a` 只读导出 sdsp 9 文件（sha256 `2fdc9abe…`）；
  用户 `op8p-backup\phone-firmware.tar` 的 `stk2232_0_platform.ps.fac_cal` 406B。
- 注入 100 config JSON、604 源 registry + 604 seeded `/var/lib` registry（含目录 608）、
  9 sdsp、.from-dsp_a、fac_cal；打包的 `sscregistrygen -p MTP -s 356` 生成 registry。
- `/dev/iio*` 不出现是此 libssc 路径的正常现象；以 `iio-sensor-proxy` +
  `hexagonrpcd-sdsp` active 与 `ssccli` 读数为准。

### Flathub：复用 2026-12-25 Nura 成功技术，v4 加 timer 上限

旧记录在 `D:/oneplus8pro-snapshots/repo/oneplus8pro-trixie/docs/NURA-FLATPAK-2026-12-25.md`；
旧的 `flathub_local_proxy.py` 已复制为 tracker `build/flathub_local_proxy.py`。
Nura 上普通 appstream update 卡在 USTC 302 回源官方的大对象；临时手机
`127.0.0.1:8899` Python 代理，USTC 命中透传、未命中 302 对象用 **16 线程×512KB
HTTP Range** 并行；临时 remote 指 `http://127.0.0.1:8899/flathub` 后完成，恢复 USTC
并停代理。本轮 Debian v2 同样复刻：appstream 14s rc=0，生成
`05bdb49b…/appstream.xml`（50,267,111 B）和 `.gz`（11,094,417 B）；恢复 SJTU、停代理。
详情见 [P2-FLATHUB.md](P2-FLATHUB.md)。
- 将 live `/var/lib/flatpak` 110MB 嵌入 rootfs → v3；v3 后来补做时手动 refresh 成
  commit `c27de8a9…`（xml 50,275,480 B/gz 11,095,939 B）。v4 沿用该缓存。v4 首次
  boot timer 自动成功 17s/11.6MB；第二次 boot 自动成功 11s，GPG summary+commit。
- v3 有一次 WiFi 未就绪时 `flatpak update --appstream` 卡满 300s 导致 systemd degraded。
  v4 将 `build/device-files/oneplus-flathub-appstream.service` 改为
  `ExecStart=-/usr/bin/timeout --kill-after=5s 60s /usr/bin/flatpak update --appstream -y`
  且 `TimeoutStartSec=90`；live 测试 1.9s 返回/不 failed，systemd running；v4 两次 boot
  timer 成功。**实际 `flatpak install`/`flatpak run` 和 GNOME Software UI 仍未测。**

### OTA 默认 / GitHub

- `build/apply-nura-device-overlay.sh` `ENABLE_OTA_FETCH` 默认=1（公开/GitHub 构建
  enable `oneplus-ota-fetch.service`，用 Nura 默认 Google OTA 获取 TA/sensor/voice）；
  本地 v4 显式 0，禁用该 unit，注入本地备份。参考 upstream fetch 未改。
- `build/assemble-p2-rootfs-image.sh` 不再删除 seeded sensor registry，不再断言 OTA
  must disabled，会打印实际状态。`build/p1-rootfs.sh` 跳过非 apt 的 unudhcpd；
  `build/build-userland.sh usb-signaller` 先 `cargo fetch --locked`。
- **完整 GitHub Actions from-zero 仍未实现/实跑**：当前 v4 仍从 prepared P1 probe
  rootfs 重建，用户明确要求做完这些后复测 from-zero；请勿称 one-click/GitHub 已通过。

## v4 真机验证

- 刷机：`fastboot -S 256M flash debian ...sparse.img` 17/17 OK，73.281s；current-slot a。
  未动 super/GPT/persist/boot_b/dtbo；boot_a/dtbo 未变。
- 第一次 boot：USB POSTMARKETOS + UsbNcm #34 + SSH 正常；USB 恢复本地 WiFi profile
  （不入镜像）后连上；在线 resize 20971520 blocks；等待到 `running`/mobile stable 1；
  `--failed` 空。相机 v0.8 五个 tuning file 均加载；sensors active，light 85.8 lux，
  accel 0.981/0.306/9.787；AppStream search 正常；bounded timer 成功（17s，11.6MB）；
  qbootctl already marked successful + Marked boot successful。
- 第二次 cold boot (`systemctl reboot` 13:40:43Z，USB 50s 回)：13:44:49Z state running
  + mobile stable；`--failed` 空；WiFi 自动 `192.168.7.100/24`；plugin 仍 `950c…`，
  `ldd` 0.8，wireplumber+pipewire 日志 `libcamera v0.8.0` + 五个 tuning file；六类
  sensor 读数见首段；AppStream timer 成功 11s GPG summary+commit；search 正常；
  qbootctl `already marked successful` + `Marked boot successful`。
- **Android 切换工具往返**：用外部 fastboot `set_active b` 进 Android（未用
  qbootctl -s），装适配 v4 的 Switch to Phosh 2.0，`.so`/boot hash preflight 全 [OK]，
  用户授权 Magisk root 后点 app 的切换并重启 → 回到 v4 Phosh（slot a，running/
  mobile stable，qbootctl `Marked boot successful`，camera0.8 tuning/sensor/
  Flathub 仍正常）。见 [P2-SWITCH-TOOL.md](P2-SWITCH-TOOL.md)。
- 旧 live 的扬声器/麦克风/通话/SMS/休眠/GNSS/蓝牙/指纹登记等证据未在 v4 全部复测；
  fingerprint TA/voicecal 已注入，TA loader active，但 enrolled print 不在镜像。
- 用户已确认相机颜色正常（在 v3 live 热替换 v4 的同 sha `.so` 后）；v4 刷后没有再次
  人工确认，只有日志证明同一插件/调校加载。

## 仍未完成

1. **完整 from-zero GitHub Actions 复测**：v4 仍从 prepared P1 probe rootfs 重建；
   空 base → build-userland → kernel/initramfs → overlay → default OTA → 8GiB image
   的单命令/CI 流程未验证。公开路径保持 `ENABLE_OTA_FETCH=1`，不能用本地备份替代。
2. 真实 `flatpak install`/`flatpak run` 及 GNOME Software UI 目视未做。
3. 相机只验证色彩矫正（用户确认）；pipeline 全模式、夜景/动态范围、视频/视频通话
   未在 v4 全测。旧 live 的音频/相机/通话/SMS/休眠/GNSS/蓝牙等未全部 v4 复测；
   sensor 动态行为（遮挡、自动旋转、手势）未测。
4. 专有本地数据（sensor/DSP/persist/TA/voicecal）和 WiFi profile 不入库；v4 内
   `/var/lib/flatpak` cache 来自实际引导，不是 Git 输入。
5. 根分区仍为 8GiB raw，刷后需 resize2fs（v4 已执行）；boot 未重编。`/boot` initrd
   由 apt 重生成，但 boot.img 嵌的是旧已验证 initrd。

机器可读记录在 `config/p2-candidate.lock.json`：
`rootfs`、`clean_candidate_rebuild.camera_spa`、`clean_candidate_rebuild.flathub_bootstrap`、
`current_device_state`、`previous_clean_candidate_v3/v2/v1`、`previous_initial_candidate`。
