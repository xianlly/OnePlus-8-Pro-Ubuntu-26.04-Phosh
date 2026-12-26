# P2 真机首次启动调试记录（2026-12-26）

设备：OnePlus 8 Pro IN2020，serial `c392981e`，Android 13.1
`IN2020_13.1.0.190`，bootloader unlocked，Magisk root 可用。当前 boot target 为
A 槽；rootfs 写在专用 `debian` 分区，不写 `super`，不改 Android `b` 槽。

## 刷写方式（用户确认过、不备份）

- 专用分区：`/dev/block/by-name/debian` = `/dev/block/sda23`，
  **85,899,345,920 B（80 GiB）**，`partition-type: raw`；UUID 仍为
  `89d1f32b-514d-465e-94a5-39ca88cde79e`。
- `boot_a` ← Ubuntu boot.img（boot header v2）；`dtbo_a` ← Nura 参考同字节 dtbo。
- rootfs ← Android sparse 镜像，用 `fastboot -S 256M flash debian <sparse>` 写入；
  8 GiB ext4 的 Android sparse 转储 3.1 GiB，12 chunks OKAY，51.3 秒。
- 第一次尝试 8 GiB raw 直刷 `debian` 时 Windows fastboot 客户端在发送前
  `std::bad_alloc` 崩溃；改用 `img2simg` 生成 sparse 后成功。
- `fastboot set_active a` 后重启。**从未执行 `fastboot flash super`**；`boot_b`、
  `dtbo_b` 未动。中间切回 b 槽时 Android 成功启动（adb + Magisk root 可用）。
- 用户明确表示**不需要备份**；我们仍逐步确认了分区大小和活动 slot。

## 第一次启动（旧镜像，未带 firmware）

启动到文字终端，屏幕上出现：

```text
Failed to start greetd.service - Greeter daemon.
Failed to start oneplus-ota-fetch.service - Fetch the proprietary OnePlus files
(fingerprint TA, sensor configuration, voice calibration) from OnePlus' official OTA.
```

下面大量 `qcom,pmic-typec ... isr: tx_sig` 日志。USB 出现 Linux NCM gadget
`1d6b:0103`；Windows 显示 USB Composite Device（`usbccgp` ProblemCode 10），
usbipd attach 报 "Device in error state"（`usbipd bind --force` 也不行），所以当时
没有 SSH 通道。

### 通过 Android 读回第一次启动的 journal

切回 b 槽启动 Android，adb 恢复；用 Magisk root 将 `debian` 只读挂
（`mount -t ext4 -o ro,noload /dev/block/by-name/debian /data/local/tmp/debian-root`）。
SELinux Enforcing 下读取被拒；临时 `setenforce 0` 后可列目录，但 `cp -a` 仍
Permission denied；改普通 `cp` 再 `chmod 644`，`adb pull` 两份 8 MiB journal 到：

`D:\Oneplus-debian-phosh\.work\debug-boot1-journal\{system,user-1000}.journal`

**journal 根因（未改动任何证据）**：

- `kernel: msm_dpu ... Direct firmware load for qcom/a650_sqe.fw failed with error -2`
  反复出现；`[drm:adreno_request_fw] failed to load a650_sqe.fw`；
  `qcom-venus ... direct firmware load for postmarketos/venus.mbn failed`；
  `remoteproc ... postmarketos/{slpi,cdsp,adsp}.mbn failed with error -2`。
- `dsp-firmware.service`：`dsp-firmware: cannot determine the Android firmware slot`
  失败；我们的 boot cmdline 缺 `androidboot.slot_suffix=_a`（journal 里的 Kernel
  command line 确实没有它）。
- `greetd` 实际错误：`pam_unix(greetd-greeter:session): session opened for user
  mobian`，约 1-2 秒后 `session closed`，`greetd: error: check_children: greeter
  exited without creating a session`，重试 5 次后 `Start request repeated too
  quickly` / `start-limit-hit` / `Failed to start greetd.service`。
- 所以 greetd 本身、用户、PAM 没坏；是 `phosh-session`/phoc 因图形/固件初始化失败
  退出。

### 固件缺口（关键）

我们 Ubuntu rootfs 的 `/usr/lib/firmware` 只有 **3 文件 / 84 KB**；Nura v2026.11.29
参考 rootfs 的同一目录是 **483 文件 / 272 MB**（另 1 文件为我们的包原有但 Nura
没有）。缺的关键项：`qcom/sm8250/OnePlus/instantnoodlep/a650_zap.mbn`（13,964 B）、
`qcom/a650_gmu.bin.zst`、`qcom/a650_sqe.fw.zst`、`postmarketos/adsp.mbn`
（15,921,292 B）、`postmarketos/slpi.mbn`（8,040,772 B）等。此前只安装了
firmware helper（dsp-firmware/OTA），**没有安装 firmware 数据本身**。

### 从 Nura 参考 rootfs 提取固件

Nura 有效安装 zip 的 `oneplus-instantnoodlep-rootfs.img` 是 Android sparse，
`simg2img` 后为 **1.72 GiB 的 4Kn GPT 磁盘镜像**（不是直接 ext4）：
扇区 4096 B；p1 EFI System 480 MiB，从 LBA 2048（offset 8,388,608），
ext2 `pmOS_boot` UUID `1ee3121d-3543-4461-a4d8-6edd76c19618`；
p2 Linux root 1.2 GiB，从 LBA 124928（offset 511,705,088），ext4 `pmOS_root`
UUID `89d1f32b-514d-465e-94a5-39ca88cde79e`。`fdisk -b 4096 -l` 可读。
用 `dd bs=4096 skip=124928 count=324864` 取 p2 → `debugfs rdump /usr/lib/firmware`
（用 sudo 避免 chown 告警）→ 483 files / 272 MB。复制进我们的 rootfs
`/usr/lib/firmware` 后为 484 文件 / 273 MB。这是**Nura 参考输入**，不是旧 rootfs。
Nura 的 firmware 树同样含 181 个相对 symlink（a650_gmu/sqe 等）。

## 修复与第二次启动（成功到 Phosh）

1. 将 Nura 参考 firmware overlay 复制到 rootfs，`chown root:root`。
2. 重建 8 GiB ext4：raw SHA-256 `572fb907…1f87`；zst 1,098,058,375 B
   SHA-256 `7b4c994d…4834`；Android sparse 3,096,920,840 B
   SHA-256 `77fea55e…df46`（`img2simg`）。e2fsck clean，63994 inodes，
   810813 blocks used。
3. 修改 boot cmdline，加 `androidboot.slot_suffix=_a`（原 cmdline 其余不变：
   `quiet clk_ignore_unused pd_ignore_unused cma=256M root=UUID=89d1… rootfstype=ext4
   rootwait rw`）；重打 boot.img，新 SHA-256 `60d58973…7c81f`（大小仍
   32,862,208 B；kernel/ramdisk/dtb 不变）。
4. fastboot 再进入：`flash boot_a` 新 boot；`-S 256M flash debian` 新 sparse rootfs
   （12/12 chunks OKAY）；`set_active a`；reboot。
5. 用户确认屏幕出现 **Phosh 欢迎/登录/图形界面**——这说明内核、firmware、DRM、
   greetd、phoc、phosh 会话在真机上首次跑起来了。

## 当前状态 / 仍待验证

- 设备 active `a`，rootfs 在 `debian`；`super`/`boot_b`/`dtbo_b` 未改。
- 图形界面能到 Phosh（用户目视确认，尚无截图）。**Wi-Fi、蓝牙、移动网络/通话、
  GNSS、传感器、相机、音频、指纹、休眠唤醒均未验证**。
- Windows 的 NCM 驱动未启动（usbipd `bind --force` 后仍 `Device in error state`，
  卸载/重插后 Windows 仍未识别），所以目前没有 USB SSH 通道。
- `oneplus-ota-fetch.service` 在首次 boot 因无网络失败；第二 boot 的日志还未拉取。
- firmware overlay 目前是从 Nura 参考 rootfs 手工提取的，还没有入库的自动化
  脚本；候选仍来源于 probe rootfs（含 dev 工具），不是最终干净可重复镜像。
- 首次失败的 journal 保存在 `.work/debug-boot1-journal`（不进 Git）。
