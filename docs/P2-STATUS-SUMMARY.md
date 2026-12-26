# P2 大总结 / 当前状态（2026-12-26 21:45 CST，v4）

**v4** 在 v3（本地 sensors + Flathub AppStream）基础上修复了用户发现的相机色彩问题：
v3 的 PipeWire camera 插件仍链接 Ubuntu libcamera 0.7，导致 Nura tuning 全被忽略、
回退 uncalibrated；v4 在 rootfs 中重编 `libspa-libcamera.so` 链接 libcamera 0.8。
v4 已刷机并两次冷启动验证。详版见 [P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md)，
lock 见 [`config/p2-candidate.lock.json`](../config/p2-candidate.lock.json)。

## 0. 当前设备（v4）

- sparse `a97bfb3691af866b1970f88136f34255560d911de57543985979a09bddf8d32f`
  （4,341,011,328 B）；raw `93235dd7…`；zstd `3308e619…`；8GiB ext4，UUID `89d1f32b…`。
- 刷入 `debian`（sda23）17/17 OK，73.281s；boot_a/dtbo 未换；未动 super/GPT/persist/
  boot_b/dtbo。刷后在线 resize 到 20971520 4K blocks，79G/4.2G 用/75G 可用。
- 两次 boot 后：systemd **running**、`--failed` 空；qbootctl `already marked successful`
  + `Marked boot successful`；USB POSTMARKETOS + UsbNcm #34 OK、SSH 正常；第二次 boot
  WiFi 自动连 Xiaomi Pad 5 `192.168.7.100/24`；mobile stable；USB notify active。
- **相机**：`/usr/lib/aarch64-linux-gnu/spa-0.2/libcamera/libspa-libcamera.so`
  231,808 B、sha256 `950c5c8e28beddcfa9d198db531cbe65b87383d260ce2e909941f85cfb37e46d`，
  `ldd` 指向 libcamera.so.0.8；两次 boot 日志 `libcamera v0.8.0` 并加载五个 tuning：
  imx586/imx471/s5k3m5/imx689/gc5035。用户在线热替换后确认**相机颜色正常**；v4
  含同一插件 sha 且两次启动日志一致。
- **传感器**：两次启动 `hexagonrpcd-sdsp`/`iio-sensor-proxy` active；v4 第二次 boot
  ssccli：accel `0.980/0.292/9.792 m/s²`、light `82.6 lux`、proximity `FAR`、
  gyro `-0.944/0.336/0.777`、mag `179.53/30.85/-33.30 μT`、compass `280.04°`。
- **Flathub**：内嵌 AppStream cache，`flatpak search org.gnome.Calculator` 返回
  Flathub 51.1；v4 第一次 boot timer 成功 17s/11.6MB，第二次 boot 成功 11s
  （GPG summary+commit，`Pulled appstream2/aarch64`）；remote SJTU、无代理。
  **实际安装/启动 app 与 GNOME Software UI 未测。**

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

## 5. 仍未做 / 下一步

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
