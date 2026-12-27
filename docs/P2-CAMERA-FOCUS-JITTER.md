# P2 主摄对焦抖动：传感器 DSP 与 OIS 陀螺流修复（2026-12-27）

## 结论

用户报告“相机切换到主摄时，对焦模组疯狂抖动”。**根因不是 AF 参数或 AK7375
驱动，而是 AMS678 分辨率切换功能的 initrd 重建额外带入了 Qualcomm remoteproc
驱动；驱动在 initrd 阶段、传感器 DSP 固件还不可见时就 probe 失败，之后再也没有
重试。** SLPI（sensor DSP）离线使 `ssccli --sensor gyroscope` 失败，主摄 OIS
拿不到陀螺仪流，镜头/对焦在预览中持续抖动。

修复只改 live rootfs 与仓库 overlay：在既有 `dsp-firmware.service` 完成后重载
`qcom_q6v5_pas`（并等待 SLPI 和 `/dev/fastrpc-sdsp` 就绪）。**本轮没有再次重建
boot.img，也没有改内核、DTB、cmdline、initrd 或 Switch APK；boot hash 仍为
`720a9e6d…`，Switch to Phosh 仍为 2.2。**

最终冷启动已自动恢复 SLPI/CDSP/ADSP，加速度计与陀螺仪直接可读；用户在冷启动后
实际打开相机复测并确认“没问题”。AF 调试日志里仍会出现连续 AF 的小幅 rescan
记录（见文末“边界”），用户确认物理上的剧烈抖动已消失；本次没有改 AF 算法或 tuning。

## 初始症状与定位过程

- 用户两次复现“切主摄后镜头模组疯狂抖动”。AF 调试日志显示主摄
  `4000x3000-BGGR-10-CSI2P` 的对焦位置在大范围内反复 Climb/Fine，典型约每 1–3 秒出现
  `Sharpness changed ... rescanning`；AK7375/IMX689 的 I2C 没有报错，所以最初怀疑
  AF 连续模式的 `changeThreshold`/`sharpness` 调参。
- 进一步检查发现 OIS 的陀螺仪保活脚本 `ois-gyro.service`（`/usr/local/bin/ois-gyro`）
  虽为 `active`，但主摄打开、I2C `20-0024` OIS 为 `active` 时，**没有常驻的
  `ssccli --sensor gyroscope --timeout 86400` 子进程**。手动读取陀螺仪失败：
  `Unable to initialize gyroscope sensor: SSC QMI Service not found`。
- `/sys/class/remoteproc/remoteproc{0,1,2}` 的 `slpi`、`cdsp`、`adsp` 全为
  `offline`；`/dev/fastrpc-*` 全不存在。`hexagonrpcd-sdsp.service`、两个 adsp
  hexagonrpcd 服务与 `iio-sensor-proxy.service` 在启动时因设备节点不存在被
  systemd Condition 跳过（所以 `systemctl --failed` 仍为空）；加速度计等其余传感器
  也全部不可用。这不是 AF 调参能解释的现象。

## 根因

上一次为 AMS678 分辨率切换重建 initrd 时，`/boot/initrd.img-7.2.0` 相对原 v6
initrd 多出 4 个 remoteproc 模块：

| 文件 | 原 v6 initrd | AMS678 新 initrd |
|---|---:|---:|
| `qcom_q6v5_pas.ko.zst` | 无 | 有 |
| `qcom_q6v5.ko.zst` | 无 | 有 |
| `qcom_common.ko.zst` | 无 | 有 |
| `qcom_pil_info.ko.zst` | 无 | 有 |

（重建的 initrd 同时多出正常的 fsck 更新文件，不相关。）

- 新 initrd 的 udev 在约 `[3.757]` 自动加载 `qcom_q6v5_pas.ko`。内核立即为三颗
  DSP 请求固件，但当时尚在 initrd、root 的 `/lib/firmware/updates/postmarketos`
  不可见，所以 slpi/cdsp/adsp 全部报
  `Direct firmware load for postmarketos/slpi.mbn failed with error -2` /
  `request_firmware failed: -2`，remoteproc 留为 offline。
- root 启动后 `dsp-firmware.service` 才从手机分区把 slpi/cdsp/venus 固件复制到
  `/lib/firmware/updates/postmarketos`。驱动已经绑定且 probe 失败，服务完成复制后
  没有任何重试逻辑。
- 原 v6 initrd 不含这些 qcom 模块，驱动由 root 阶段 udev 在
  `dsp-firmware.service` 之后才加载，因此传感器/OIS 陀螺正常；因此问题只在重建
  initrd 后出现。`dsp-firmware.service` 本来就用
  `Before=systemd-udev-trigger.service` 保证固件先于 root 的 udev，但无法补救
  initrd 已经失败的 probe。
- 所以故障链是：**新 initrd 预加载 qcom_q6v5_pas → 固件未可见，DSP probe -2 →
  SLPI offline/无 fastrpc/QMI → `ssccli gyroscope` 失败、无 OIS 陀螺流 →
  主摄预览中镜头/对焦剧烈抖动**。AF 只是把由此产生的画面变化继续当作对比度变化
  来回重扫。

## 临时验证

- 在手机 live 上执行 `modprobe -r qcom_q6v5_pas && modprobe qcom_q6v5_pas`（14:33），
  此时 dsp-firmware 已使固件可见；SLPI 与 ADSP 成功上线，`/dev/fastrpc-sdsp`、
  `/dev/fastrpc-adsp` 出现，重新启动 `hexagonrpcd-sdsp.service` 后
  `ssccli --sensor accelerometer` 与 `--sensor gyroscope` 都能读到数据。
- 用户随后打开主摄：`20-0024` OIS 为 `active`，`/proc` 中出现
  `ssccli --sensor gyroscope --timeout 86400`（ois-gyro 的子进程），用户确认物理
  抖动已修复并说“已修复，计入仓库”。
- 这一步只是隔离根因的临时操作，重启会恢复旧故障，所以随后做了 rootfs 持久修复。

## 仓库中的持久修复

不重刷 boot，只利用已有 Nura 的启动顺序，在 root 阶段补一次 probe：

| 仓库文件 | 安装到 live rootfs | 作用 |
|---|---|---|
| `build/device-files/oneplus-remoteproc-retry` | `/usr/local/sbin/oneplus-remoteproc-retry`（0755） | SLPI 存在且 offline 时卸载并重新加载 `qcom_q6v5_pas`；等待最多 20 s 直到 slpi 为 `running` 且 `/dev/fastrpc-sdsp` 出现 |
| `build/device-files/dsp-firmware-remoteproc-retry.conf` | `/etc/systemd/system/dsp-firmware.service.d/10-remoteproc-retry.conf` | 给既有 `dsp-firmware.service` 加 `ExecStartPost=/usr/local/sbin/oneplus-remoteproc-retry` |

- `build/apply-nura-device-overlay.sh` 安装这两个文件，所以以后 from-zero/overlay
  构建也会自动带修复。和已有 `oneplus-mhi-retry` 一样，属于“initrd 抢先 probe、
  root 固件可见后重试”的恢复模式。
- `dsp-firmware.service` 本来 `After=systemd-remount-fs.service`、
  `Before=systemd-udev-trigger.service`、`WantedBy=sysinit.target`。其
  `ExecStartPost` 在复制固件成功之后运行，且早于系统继续启动；脚本重载驱动后
  SLPI、CDSP、ADSP 都恢复，hexagonrpcd-sdsp 与 iio-sensor-proxy 能按正常依赖启动。
- 脚本是幂等的：若 `/sys/class/remoteproc` 中没有 slpi（例如原始无 qcom 模块的
  initrd，root udev 还没加载驱动），或 slpi 已经 running，或
  `/lib/firmware/updates/postmarketos/slpi.mbn` 不存在，则直接退出 0，不碰驱动。
  只在“驱动已加载但 SLPI 仍 offline 且固件已就位”的故障路径执行
  `modprobe -r qcom_q6v5_pas && modprobe qcom_q6v5_pas`。
- 第一次版本错误地把 ADSP 检查也指向 `/lib/firmware/updates/postmarketos/adsp.mbn`，
  但该机 ADSP 固件实际在 `/lib/firmware/postmarketos/adsp.mbn`，导致 boot 上脚本
  提前退出；改为只以真正需要的 `slpi.mbn` 为门槛后冷启动通过。以后改此脚本不要
  假设三颗 DSP 的固件在同一目录。

## 最终冷启动验证（2026-12-27 14:43 发出重启 → 手机自行恢复）

- 最终 boot id `50302a26-f0a9-495b-9e6f-2e575017d9c3`；修复脚本 14:42 安装到
  live rootfs。14:44 的 `dsp-firmware.service` journal 自动记录：
  `oneplus-remoteproc-retry: SLPI is offline after the initramfs probe; reloading
  qcom_q6v5_pas` → 约 1 s 后 `oneplus-remoteproc-retry: SLPI is running and
  /dev/fastrpc-sdsp is ready`。这是 systemd 自己调用的，无人手动执行 modprobe。
- 此后 `/sys/class/remoteproc/remoteproc{0,1,2}`：**slpi running、cdsp running、
  adsp running**；`/dev/fastrpc-sdsp`、`-adsp`、`-cdsp`、`-cdsp-secure` 都在。
  `hexagonrpcd-sdsp.service` active running（enabled），`iio-sensor-proxy.service`
  active，`ois-gyro.service` active。
- 无相机运行时手动 `ssccli --sensor accelerometer --timeout 1` 读到
  X=1.0285 Y=0.3783 Z=9.8110 m/s²；`--sensor gyroscope --timeout 1` 读到
  X=-0.9517 Y=0.4459 Z=0.7453 m/s，均 rc=0。说明 SSC QMI 已恢复，不再报
  “SSC QMI Service not found”。
- 用户于 14:50 左右在冷启动后的系统上自行打开相机验证，回复“我已自己验证，没问题”。
  此前临时重载后带 AF debug 的同一路径也见到 OIS 活跃时 `ssccli` 常驻子进程。
- 14:55 最终状态：`systemctl is-system-running=running`、failed units **0**，
  三颗 remoteproc 仍 running，hexagonrpcd-sdsp / iio-sensor-proxy / ois-gyro 均
  active；`/etc/ams678-mode=1`、`/etc/phosh/phoc.ini scale=2`（这是用户 13:47
  通过分辨率工具选的 1080×2376@120/缩放2，不是本次修复改的）。
- 排查用的两个 user PipeWire/WirePlumber `99-af-debug.conf` drop-in 已删除并
  `daemon-reload` + 重启；两服务 active，新进程环境已无 `LIBCAMERA_LOG_LEVELS`。
  临时探测脚本与日志在 ignored `.work/`，未加入仓库。

## 边界与说明

- 本次没有改 `boot.img`/initrd；`out/from-zero/boot.img` 仍是
  `720a9e6da06225fa0f1212c5c41723975585c4c8bb26296fbd8c1c065d268241`
  （41,365,504 B），Switch to Phosh 2.2 的 `EXPECT_BOOT` 仍匹配，不需要升级 APK。
- **修复属于 rootfs overlay + live rootfs 安装，不在 D 盘旧的 zst/sparse rootfs
  产物里**；与 AMS678 工具一样，重刷旧 v6 rootfs 会丢 live 安装，需要重新跑
  overlay（`build/apply-nura-device-overlay.sh` 已包含它）或重跑 from-zero。
  rootfs 内的 `dsp-firmware.service.d` 与 helper 是持久文件；本次没有重新打包
  `out/from-zero/ubuntu-resolute-phosh.{img.zst,sparse.img}`，其 hash 不变。
- **残余**：冷启动后保留 AF debug 时，用户这次约 12 秒主摄预览仍记录 5 次
  `Sharpness changed ... rescanning`（lens 位置依次为 930→960→909→895→1114）；
  日志说明 libcamera 的连续 AF 仍会按阈值做小幅重扫，这不是本修复再次让 DSP
  离线。用户已确认物理上的“疯狂抖动”消失；没有证据需要在此时改 AF tuning，故
  保持 Nura 的 imx689.yaml 与 AF 代码不动。
- 若未来重新 `update-initramfs` 或构建新 boot，建议确认新的 initrd 是否仍包含上述
  qcom 模块；包含时本 rootfs retry 仍会兜底。若要彻底避免失败的第一轮 probe，
  可后续把 qcom_q6v5_pas defer 到 root 阶段（需要再次重建/刷 boot 并升 Switch APK），
  本轮按用户“已修复，计入仓库”的要求采取不动 boot 的最小安全修复。
