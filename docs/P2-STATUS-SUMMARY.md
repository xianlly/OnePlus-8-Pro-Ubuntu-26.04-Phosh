# P2 大总结 / 最终状态（2026-12-27 收尾，v6 + 存储清理）

> **项目已收尾**：用户确认目标完成，最终交付为 **v6**。项目不再主动推进功能；
> 用户反馈设备问题后再修复、验证并更新仓库。完整交接见
> [PROJECT-CLOSURE.md](PROJECT-CLOSURE.md)。Waydroid 相机直通已列入停止项：
> 仅调研、未实现，当前 Android `dumpsys media.camera` 仍为 0 个设备。

> **2026-12-27 收尾后追加：AMS678 分辨率切换工具（Phosh，已真机验证）**。新增独立
> 设置应用 + root helper + initrd 动态模式 hook；boot.img 重建为 `720a9e6d…`
> （41,365,504 B），原 `547fc213…` 备份于 `.work/ams678-boot/`。实测 1080×2376@120
> + 缩放2、1080×2376@60 保持缩放2、1440×3168@60 + 缩放3、恢复原始 mode3 全部
> 正常（0 failed units）。Switch to Phosh 更新为 2.2（boot 前22,831,104字节
> `e7dadde3…`），已 ADB 安装、PREFLIGHT_OK、真机点按钮回到 Phosh a。应用/helper/
> hook 只在 live rootfs 与构建 overlay；D 盘 zst/sparse rootfs 未重打、不含工具。
> 详见 [P2-RESOLUTION-SWITCHER.md](P2-RESOLUTION-SWITCHER.md)。

> **2026-12-27 收尾后修复：主摄对焦/镜头异常抖动（用户确认通过）**。根因是 AMS678
> 新 initrd 相对原 v6 多带入 `qcom_q6v5_pas` 等 remoteproc 模块，在 initrd 阶段
> 固件不可见时 probe 返回 -2，SLPI（sensor DSP）保持 offline；无 fastrpc/QMI，
> `ssccli --sensor gyroscope` 失败，ois-gyro 没有常驻陀螺流，主摄 OIS 失去陀螺输入
> 后镜头/对焦剧烈抖动。修复只在 rootfs：给既有 `dsp-firmware.service` 加
> `ExecStartPost` 调 `oneplus-remoteproc-retry`（卸/重载 qcom_q6v5_pas，等待 SLPI
> 和 `/dev/fastrpc-sdsp` 就绪），并安装到 live rootfs 和 build overlay。14:44 冷
> 启动的日志自动记录重载成功；slpi/cdsp/adsp 全 running，加速计/陀螺仪可读，
> 用户打开相机确认问题消失。**本轮不再改 boot.img/initrd/APK**（boot 仍
> `720a9e6d…`、Switch 2.2）；D 盘旧 zst/sparse rootfs 不含修复，重刷需跑 overlay。
> AF 连续模式仍会记录少量 rescan，用户确认物理抖动消失，本轮不动 AF tuning。
> 详见 [P2-CAMERA-FOCUS-JITTER.md](P2-CAMERA-FOCUS-JITTER.md)。

> **2026-12-27 19:20 补充：glmark2 只跑第一个场景**。用户所装是 `glmark2-x11`，
> 通过 Phoc 的 XWayland/GLX 运行；glmark2 2023.01 将任意 X ClientMessage 视作关闭
> 窗口，首场景后即打印 Score 退出（[上游 #207](https://github.com/glmark2/glmark2/issues/207)，
> 修复 PR 未合并）。已安装原生 `glmark2-wayland` 并加 `/usr/local/bin/glmark2`
> wrapper；完整默认 33 场景、rc=0、Score 1126 已验证。仅 live 基准工具配置，不改
> 内核/GPU 驱动/boot/镜像；旧 terminal 需 `hash -r`。详见
> [P2-GLMARK2.md](P2-GLMARK2.md)。

> **2026-12-27 21:49 内置相机调色再次丢失：已恢复并加 dpkg-divert 防护**。
> 用户侧 `apt dist-upgrade` 在 19:57:22 把定向重编的
> `libspa-libcamera.so` 覆盖回 Ubuntu 133,472 B/libcamera 0.7 插件；journal
> `libcamera v0.7.0` 且五个内置相机全回退 `uncalibrated.yaml`。从 v6 镜像提取
> 并恢复 231,808 B 的 libcamera 0.8 插件（sha `950c5c8e…`），备份 0.7 到
> `/var/backups/p105/`，`dpkg-divert` 已登记；重启 pipewire/wireplumber 后
> 五路 tuning 全部重新加载，重开 Snapshot 可见预览颜色恢复，`build-userland.sh`
> 已同步加入防护。未改内核/boot/tuning 文件；详见
> [P2-CAMERA-TUNING.md](P2-CAMERA-TUNING.md)。

> **2026-12-27 21:20 外接 USB：UVC 相机 + AR9271 监听（已真机验证）**。原内核
> 关闭 `MEDIA_USB_SUPPORT`、`USB_VIDEO_CLASS`、`ATH9K_HTC` 且缺固件。用锁定源码
> 同配置只编译安装 6 个匹配模块到 live 的 `extra/p103` 并装
> `firmware-ath9k-htc`；boot/内核/DTB/cmdline/initrd 未改（仍 `720a9e6d…`）。
> 480M 直连时 uvcvideo 自动绑定，Snapshot 以 `HDH Webcam USB (V4L2)` 建流，
> ffmpeg 1280×720 取帧成功、最高 1920×1080；AR9271 固件 1.4 成功，wiphy 含
> monitor，切换到 monitor/2437MHz 后 8 秒抓 6494 帧（231 beacon/17 BSSID），
> 恢复 managed。最初那个 hub 只有 12M 全速：相机限 160×120，AR9271 probe 被拒；
> 旧 Type-C 转接头直连另有供电/线缆型 error -71 断链；**21:40 换新的转接头后
> 直连稳定，GNOME 设置顶部已出现 QCA6390 / AR9271 两个网卡切换项，可选中
> AR9271 扫描网络，wiphy 仍含 monitor（旧转接头/线缆问题已解决）。** 已两次冷启动
> 验证模块保留、相机自动加载；另恢复被用户侧 apt dist-upgrade 指到 gdm3 的
> display-manager → greetd（第一次重启暴露，第二次冷启动 greetd/phoc 自动启动）。
> build-kernel.sh 与 phosh.list 已写入 from-zero 配置，但现有 v6 镜像未重打；
> 详见 [P2-USB-UVC-AR9271.md](P2-USB-UVC-AR9271.md)。

**v6 = from-zero + 待机耗电修复**：用户反馈 v4 午夜 67% → 08:00 6%（约 7.6%/小时）。
根因是 SDX55 PCIe/MHI 唤醒每 2–4 秒中止 s2idle（旧 trixie SLEEP.md 已记录同一问题），
且 GNOME 的 AC 自动挂起=900s 在充电时 EBUSY。v6 在 v5 的 fresh P1 + 新内核上加入
`modem-wakeup-off`（禁 mhi0/mhi1/modem PCI wakeup，unit After=oneplus-mhi-retry/
bootstrap/ModemManager，Before=sleep.target）和 mobian 策略（battery900s suspend、
AC0）。live v5 实测自动 s2idle 239 秒、success 0→1、电量 62→62%，醒来 modem 恢复。
最终 v6 raw `5997222b…`、sparse `8dbd2455…`、zstd `321d109c…`；**原始 v6** boot.img
`547fc213…`（现已被上面的 AMS678 重建 `720a9e6d…` 取代）；已刷并冷启动确认 wakeup
三者保持 disabled、策略 900/0。暂无整夜新测量。
详见 [P2-STANDBY-POWER.md](P2-STANDBY-POWER.md)。

**2026-12-27 存储清理**：只保留最新 v6 交付副本在 D 盘 `out/from-zero`
（zst/sparse/boot/dtbo + manifests）；WSL raw 原件、旧 v4/v5 镜像、WSL/P1/内核
中间树以及 `.work` 旧日志脚本已删，C 盘重复副本已删。zstd 已验证可还原 raw
hash `5997222b…`。C 可用 46.17→51.68GB，D 可用 6.74→50.40GB；本地重建输入
（`.work/src`、sensor/ODM 数据、Nura firmware、Flatpak seed、手机备份）保留。
见 [P2-STORAGE-CLEANUP.md](P2-STORAGE-CLEANUP.md)。

**Waydroid（2026-12-27 12:05，live v6）**：按用户指定的本地 Nura 目录安装官方
`waydroid 1.6.3`，使用本地 VANILLA system + MAINLINE vendor 镜像
（`system_ota=None vendor_ota=None`，无 OTA 下载）。Session/Container RUNNING，
Android 13、`sys.boot_completed=1`、IP `192.168.240.112`，Android 内 ping/curl 成功；
截图确认 Phosh 中可见 Android 锁屏和应用抽屉。安装验收时 Session/Container 均为
RUNNING；收尾前设备空闲后曾读到 `Session RUNNING / Container FROZEN`
（`suspend_action=freeze`）。安装只在手机 live rootfs，**D 盘 v6 镜像不含 Waydroid**；
VANILLA 无 GAPPS、Waydroid 无相机直通（用户决定不实施，仅调研）；安装前手机
rootfs 已在线扩到79G（7.6G used /72G free）。详见 [P2-WAYDROID.md](P2-WAYDROID.md)。

**上一版 v5 = 首次真正 from-zero 本地构建**：新的 mmdebstrap Ubuntu Phosh P1 根树 + 重新编译的
7.2.0 内核（614 个 `.ko.zst`、401 DTB）+ 全量 userland 重编 + overlay/firmware/
local data/Flatpak cache + fresh Ubuntu initramfs + 8GiB ext4 + fresh boot.img。
已刷 `debian` 和 `boot_a`，两次冷启动及 Switch to Phosh 2.1 往返通过。当前 **slot a
v5 正在运行**。详版 [P2-FROM-ZERO.md](P2-FROM-ZERO.md)，机器可读 lock 见
[`config/p2-candidate.lock.json`](../config/p2-candidate.lock.json)。

## 0. 上一版 v5 from-zero 设备（历史；当前 v6 见文首与 P2-STANDBY-POWER.md）

- sparse `82d6140f4cbce11f1c1a8d3cf8f6e5008757119a36e0d092364bce610c411af3`
  （4,354,343,808 B）；raw `f143bb9079…`；zstd
  `b623ba4a37003f5f0b862c4cc4bbca6ecdc3e65c8117da0ea5b2eba94d3455b0`
  （1,554,438,068 B）；8GiB ext4，UUID `89d1f32b…`。e2fsck clean 110276 files /
  1114930 blocks。
- boot.img `547fc213f245f79576c177044e6a43307559c4c28d7db9da67773403c410e7d7`
  （41,115,648 B）已刷 `boot_a`；boot_a 前缀 **`acb245…`**。dtbo_a 实际仍为
  e227…（未刷 from-zero 生成的 78af… 272B dtbo）。刷 debian sparse 17/17 OK
  73.150s；boot_a flash OK；未动 boot_b/super/GPT/persist/dtbo。resize2fs →
  20971520 blocks（79G/4.3G 用/75G 可用）。
- 两次 cold boot：systemd **running**、`--failed` 空；USB POSTMARKETOS + UsbNcm #34
  OK/SSH 正常；qbootctl `_a`；mobile stable。WiFi 首次恢复后 192.168.7.190，第二次
  自动；2.1 往返后 192.168.7.72。`uname -a`：7.2.0 #114-postmarketos-qcom-sm8250
  SMP PREEMPT Sat Dec 26 22:47:22 CS 2026 aarch64。
- **相机**：camera-spa 231,808 B sha `950c5c8e…`，libcamera 0.8；v5 两次 boot 均加载
  五个 tuning（imx586/imx471/s5k3m5/imx689/gc5035）。用户颜色确认来自 v4 的同 sha
  插件，v5 未另行拍照确认。
- **传感器**：v5 第二 boot 六类读数：accel `0.739/-1.532/9.691 m/s²`、light
  `91.8 lux`、proximity FAR、gyro `-0.933/0.421/0.773`、mag
  `262.94/64.65/28.42 μT`、compass `285.04°`。fastrpc 账户存在，604 registry seeded。
- **Flathub**：search `org.gnome.Calculator` 返回 51.1；第一次 boot 在 WiFi 恢复前
  timer no-ref，恢复后手动 timer 成功 7s/11.7MB；第二 boot timer 自动成功。
  **实际 Flathub app 安装/GNOME Software UI 未测。**
- **Switch to Phosh 2.1**：APK sha `7f68a590…`，versionCode 3；预检新 boot hash
  `acb245…`；在 Android b 显示 PREFLIGHT_OK，点按钮后 10s USB ping 回、v5 slot a
  running/mobile stable，camera/sensor/Flathub 仍正常。旧 2.0 会正确拒绝。
- **仍未验证**：GitHub Actions full-candidate workflow 没远程跑；本地 from-zero 用了
  不入 Git 的 Nura firmware 483文件/273MB、voice/sensor 备份、Flatpak state seed、
  WiFi profile（`ENABLE_OTA_FETCH=0`）；public OTA=1 未测；rootfs 仍含 build deps
  （1635 packages）；旧 live 音频/通话/休眠/GNSS/蓝牙/指纹登记等未在 v5 全复测。

## 0.1 上一个 v4（历史，已被 v5 from-zero 取代）

v4 在 v3（本地 sensors + Flathub AppStream）基础上修复相机色彩：重编
`libspa-libcamera.so` 链接 libcamera 0.8。v4 sparse `a97bfb36…`、boot `60d58973…`，
详见 [P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md)；其 hashes 保留在 lock
`previous_clean_candidate_v4`。以下 v4 段保留作历史/对比。

## 1. 相机色彩修复（v4）

- 用户发现 v3 相机没有色彩矫正。v3 的 `/usr/share/libcamera/ipa/softisp/*.yaml`
  和 libcamera 0.8 都在，但 `libspa-libcamera.so` 是 Ubuntu 1.6.2 包（133,472 B，
  sha `a8254a2d…`）并链接 **libcamera.so.0.7**；journal 对五个 camera 都报
  `Configuration file ...yaml not found ... uncalibrated.yaml`，即完全没用 Nura 调校。
- 在 rootfs `/root/probe-src` 放 `.work/pipewire-1.6.12`，chroot 里
  `SKIP_DEPS=1 build/build-userland.sh camera-spa`（仅编/装一个插件），meson 检测
  libcamera 0.8.0；输出 231,808 B `950c5c8e…`，ldd 链接 `.so.0.8`。
- 先热更新 live v3（备份旧 `.so` 到 `/tmp/p96...old`，`systemctl --user restart
  pipewire wireplumber`），日志立刻 `libcamera v0.8.0` + 五个 `Using tuning file ...`；
  **用户确认相机颜色正常**。然后组装 v4、刷机，日志同样加载调校两次 boot。
- 旧 P2-CAMERA-TUNING 记的 live 构建 sha `08ac5d68…` 大小同为 231,808；本次 in-rootfs
  build 为 `950c5c8e…`（不称逐字节相同），功能和 soname 已验。
- apt 升级 `libspa-0.2-libcamera` 可能覆盖此 `.so`，以后要重跑 `build-userland.sh camera-spa`。
- 训练文件在: `/usr/share/libcamera/ipa/softisp/{imx689,imx586,imx471,s5k3m5,gc5035}.yaml`；
  libcamera 0.8 手工装在 `/usr/lib/aarch64-linux-gnu/libcamera*.so.0.8*`。
- 只验证色彩矫正；夜景/动态范围/视频/全相机模式未测。

## 2. 传感器（v2 引入，v3/v4 保留）

- `build/inject-local-sensor-data.sh` 以不入 Git 的本地输入（vendor/odm dump、
  dsp_a sdsp 9 文件、`phone-firmware.tar` fac_cal 406B）注入 100 config JSON、604
  源 registry + 604 seeded registry（含目录 608）、9 sdsp；构建时 chroot
  `sscregistrygen -p MTP -s 356`。
- libssc 路径没有 `/dev/iio*` 是正常现象（只有 PMIC adc iio）；判据是两服务 active
  与 `ssccli` 六类有值。v3 六类读数已测，v4 第二次 boot 六类读数见上。
- 动态遮挡/自动旋转/手势未测。

## 3. Flathub（Nura 旧法成功复刻）

**Nura 2026-12-25 旧法**：Flatpak 1.18.6 + gnome-software 插件 + Flathub remote 指
USTC；`remote-ls` 很快返回 3175 apps，但 `flatpak update --appstream` 卡在 USTC
302 回源官方大对象。手机临时 `127.0.0.1:8899` Python 代理：USTC 命中透传，未命中
官方对象用 **16 线程×512KB HTTP Range** 并行下载拼接；临时 remote 指向本地代理，
完成后恢复 USTC 并停代理。旧代理代码现跟踪为
[`build/flathub_local_proxy.py`](../build/flathub_local_proxy.py)；旧记录在旧仓库
`docs/NURA-FLATPAK-2026-12-25.md`。

**Debian v2/v3/v4**：v2 live 复刻代理 14s 成功，生成 50,267,111 B appstream.xml
+ 11,094,417 B gz，search 51.1；恢复 SJTU、停代理，把 110MB `/var/lib/flatpak`
嵌入 rootfs 做 v3。v3 首次 boot 恢复 WiFi 后手动 refresh 更新 cache 到 c27de8a9…；
第二次 boot timer 11s 成功（GPG summary+commit）。v3 后来一次 boot timer 卡满 300s
导致 degraded；**v4 将 service 改为 `timeout --kill-after=5s 60s flatpak update ...`、
TimeoutStartSec=90、dash 前缀**，live 测试 1.9s 返回且不 failed；v4 两次 boot timer
均成功。**实际 Flathub app 安装/启动和 GNOME Software UI 未测。**

## 4. 历史/总表

| 项目 | 状态 |
|---|---|
| 启动/greetd/Phosh | v1 用户确认；v2/v3/v4 active；v4 两次 boot systemd running/0 failed |
| USB Code10/SSH/通知 | serial patch 0003；v1-v4 通过；Windows POSTMARKETOS + UsbNcm #34；USB 172.16.42.1 SSH |
| 相机颜色 | v3 失败（uncalibrated）→ v4 camera-spa 0.8 修复；用户确认颜色正常，v4 两次 boot 加载 5 tuning |
| 传感器六类 | v2 引入，v3/v4 两次 boot active + 六类读数（v4 值见上） |
| Flathub | v3/v4 AppStream cache + search + timer 通过；v4 timer 有上限；实际 app install/UI 未做 |
| Android→Phosh 切换 | Switch to Phosh 2.0 APK：ColorOS b → v4 Phosh a 已真机点按钮验证；Linux→Android 仍用 fastboot，不开 qbootctl -s |
| 移动数据 | v1/v2 自动重连；v4 第二 boot wait mobile stable（旧 v1 ping/HTTP 200） |
| WiFi | v4 第二 boot 自动 192.168.7.100；profile 本地恢复、不入镜像；WPA3/休眠未测 |
| 根分区 | v4 刷后 resize2fs 到 80GiB |
| qbootctl | v4 两 boot 已成功/Marked boot successful |
| Phosh 组件/Stevia/UIM | 1625 包、105 desktop（v2）；gsettings 两 boot 保持；中文候选旧 live 用户确认，v3/v4 未重打 |
| 音频/通话/SMS/休眠/GNSS/蓝牙/指纹登记 | 旧 live 有证据，v4 注入 TA/voicecal 且 loader active；未在 v4 全复测 |
| GitHub Actions 默认 OTA | 默认=1 代码已留，当前离线未实跑；from-zero 待复测 |

## 5. v4 阶段历史遗留清单（不代表 v6 收尾状态）

以下为 v4 当时记录的遗留项，保留供追溯；最终交付与 v6 的已知边界以
[PROJECT-CLOSURE.md](PROJECT-CLOSURE.md) 和文首为准。后续项目已按用户决定收尾在 v6，
不再把这些旧项列作待办。

1. **完整 from-zero GitHub Actions**：v4 仍从 prepared P1 probe rootfs 重建；
   空 base → build-userland → kernel/initramfs → overlay → 默认 OTA → 8GiB image
   的单命令/CI 未跑。公开路径必须默认 `ENABLE_OTA_FETCH=1`，不能用本地备份替代。
2. 实际 Flathub `install`/`run` 和 GNOME Software UI 目视未做。
3. 相机色彩已用户确认；其它模式/夜景动态范围未测。旧 live 音频/通话/SMS/休眠/
   GNSS/蓝牙等未在 v4 全复测；传感器动态行为未测。
4. 专有本地 sensor/DSP/persist/TA/voicecal 与 WiFi profile 不入库；AppStream cache
   在 v4 rootfs `/var/lib/flatpak`（非 Git）。
5. 8GiB raw 仍要 resize；boot/dtbo 未重编；rootfs apt initrd 不是 embedded boot initrd。

## 6. 锁/候选

- 当前 v4 hashes 见上及 [P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md)；lock 里
  `previous_clean_candidate_v3/v2/v1` 保存前代。v4 新增
  `clean_candidate_rebuild.camera_spa`，记录根因/编译/用户确认/两次 boot。
- **仍然不能声称一键 from-zero 可复现或 GitHub Actions 已跑绿**：起点还是 prepared
  P1 probe rootfs、Stevia 0.58 临时 stonking、专有数据本地注入，实际 CI 未执行。
