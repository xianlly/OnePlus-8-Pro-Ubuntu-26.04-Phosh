# P2 相机颜色调校修复（2026-12-26，用户确认通过）

结论：相机颜色偏淡/未校准，不是 Nura tuning 文件缺失，而是 **Ubuntu 的 PipeWire
`libspa-libcamera.so` 链接了 libcamera 0.7，没有使用 Nura 的 libcamera 0.8 调校**。
用 PipeWire 1.6.12 源码重编该插件并链接 libcamera 0.8 后，日志显示每个相机都加载
`/usr/share/libcamera/ipa/softisp/*.yaml`，用户确认相机拍照通过。

## 根因证据

- 已安装 Nura 的 libcamera 0.8（手工构建，`/usr/lib/.../libcamera.so.0.8`）和
  tuning YAML `/usr/share/libcamera/ipa/softisp/{imx689,imx586,imx471,s5k3m5,gc5035}.yaml`。
  这些 YAML 是 Nura pmaports 补丁 0055/0068/0082/0111 等带入的 OnePlus stock tuning：
  color matrices (CCM), lens shading tables, AGC，AWB 使用 nearly-grey 像素/允许 gain<1；
  main/ultrawide/telephoto/front 都覆盖。文件内容注释为
  `com.qti.tuned.semco_imx689.bin` 等。
- apt 安装的 `libspa-0.2-libcamera` (1.6.2-1ubuntu1) 的插件 `ldd` 却指到
  `libcamera.so.0.7`；`journalctl` 相应出现
  `Configuration file 'imx689.yaml' not found for IPA module 'simple',
  falling back to '/usr/share/libcamera/ipa/simple/uncalibrated.yaml'`。
  即相机实际走的是 Ubuntu libcamera 0.7 的无调校 IPC，颜色未校准。
- Nura 参考 rootfs 的 APK DB 显示其版本为 **pipewire 1.6.12-r1**（libcamera 0.8.0）；
  Ubuntu resolute 只有 pipewire 1.6.2 / libcamera0.7。

## 修复过程

1. 先尝试用 Ubuntu PipeWire 1.6.2 Ubuntu 源码（orig.tar.gz + debian.tar）重编
   `libspa-libcamera.so`，但 1.6.2 源码用旧 libcamera API，编译报
   `CameraLocationFront` / `Span is not a member of libcamera`（0.8 已改名/变更）；
   此路不可行。
2. 取 **PipeWire 1.6.12** 上游源码（GitHub archive，sha512 锁在
   `config/userland-sources.lock.json`），验证其代码带 libcamera 0.8 兼容
   （`properties::LocationFront` 等）。
3. 在手机上最小构建（不安装整个 PipeWire）：

```bash
cd /home/mobian/pipewire-1.6.12
meson setup build-spa --prefix=/usr --libdir=lib/aarch64-linux-gnu \
  --buildtype=release -Dauto_features=disabled -Dlibcamera=enabled \
  -Dexamples=disabled -Dtests=disabled -Dsession-managers=
ninja -C build-spa spa/plugins/libcamera/libspa-libcamera.so
```

`meson setup` 日志：`libcamera found: YES 0.8.0`。产物 231,808 B，
sha256 `08ac5d68f17f46f37a08a9ea732f9de534229c4de2ece1d2a8c29972623a023c`，
`ldd` 显示链接 **libcamera.so.0.8 / libcamera-base.so.0.8**。
4. 将原 Ubuntu 0.7 插件拷贝到 `/tmp/libspa-libcamera.so.ubunt-0.7` 备查，
   `install -m755` 新插件到
   `/usr/lib/aarch64-linux-gnu/spa-0.2/libcamera/libspa-libcamera.so`（只替换这个
   .so，没有升级整个 PipeWire 运行时；仍为 1.6.2）。
5. `systemctl --user restart pipewire wireplumber` 后日志：
   - `libcamera v0.8.0`
   - 对每个相机：`Using tuning file /usr/share/libcamera/ipa/softisp/{imx689,imx586,imx471,s5k3m5,gc5035}.yaml`
   - 5 个相机 source 仍在 `wpctl status`（Main/Ultrawide/Telephoto/Colour Filter/Front）
6. 用户重新打开 Camera 拍照确认颜色正常通过。

仍可能出现 `Awb: Failed to parse 'colourGains'` 和 `Ccm: Failed to parse 'offsets'`
warning；Nura docs 说明没有 manual colour temperature curve、AWB 自动 only。
这些 fallback（grey world / zero offsets）是 Nura 当前 tuning 已知状态，不是本次
回退。

## 仓库固化

- `build/fetch-userland-sources.sh` 新增 pipewire-1.6.12.tar.gz（sha512
  `4dc757e8…9533`，无补丁）。
- `config/userland-sources.lock.json` 增 archive_sources `pipewire 1.6.12`。
- `build/build-userland.sh` 新增组件 `camera-spa`（必须位列在 `libcamera` 之后）：
  只 configure + ninja `libspa-libcamera.so` + install 单个 .so，并断言
  `ldd` 链接 libcamera.so.0.8；不安装整个 PipeWire 1.6.12、不改变所有其他组件。
- 原 apt `libspa-0.2-libcamera` 包文件被单个 .so 覆盖；未来 `apt upgrade` 可能
  重装旧插件，需重新运行 `build-camera-spa`。
- **v4 已纳入并真机复验（2026-12-26 21:45）**：v3 的 clean rootfs 实际上没有带上
  该插件（仍是 Ubuntu 1.6.2 + libcamera0.7，journal 回退 uncalibrated），用户发现
  “相机没有色彩矫正”。先在 v3 live 重装用 `build/build-userland.sh camera-spa` 在
  rootfs 中重编的 231,808 B `.so`（sha256 `950c5c8e…`，ldd libcamera.so.0.8），
  日志出现 `libcamera v0.8.0` + 五个 `Using tuning file ...`，用户确认相机颜色正常；
  随后组装 v4（sparse `a97bfb36…`）刷机并两次冷启动，日志两次均加载五个 tuning。
  旧的 live-only 手工 build sha 是 `08ac5d68…`，本次 in-rootfs build 是 `950c5c8e…`，
  大小同为 231,808 B；不声称逐字节相同。v4 已在 clean candidate 中持久化。
- apt upgrade 可能重装 Ubuntu `libspa-0.2-libcamera`，以后要重新跑
  `build/build-userland.sh camera-spa`。v4 只验证颜色矫正，夜景动态范围等未测。

## v5 from-zero 再次确认

2026-12-27 的 v5 from-zero 从干净 P1 rootfs 全量重编后，camera-spa 仍是 231,808 B、
sha `950c5c8e…`，`libcamera.so.0.8` 链接正常；两次冷启动日志均加载五个 tuning
YAML。用户确认颜色正常的记录仍是 v4 的同 sha 插件；v5 未另行拍照复验。详见
[P2-FROM-ZERO.md](P2-FROM-ZERO.md)。

## 后续：主摄异常抖动不是 AF tuning 问题

2026-12-27 用户报告切主摄后对焦模组疯狂抖动。最终定位为 AMS678 新 initrd 预加载
qcom_q6v5_pas 导致 SLPI/sensor DSP 启动失败、OIS 陀螺流消失；恢复 SLPI 后用户确认
抖动消失。本轮未改 imx689.yaml、AF 代码或 AK7375 驱动。修复和残余 rescan 日志说明见
[P2-CAMERA-FOCUS-JITTER.md](P2-CAMERA-FOCUS-JITTER.md)。
