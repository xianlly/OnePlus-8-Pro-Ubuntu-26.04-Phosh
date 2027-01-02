# P2 from-zero 构建（2026-12-27，v5）：从干净 rootfs 到真机启动

> **后续（2026-12-27 11:20，当前 v6）**：v5 从 from-zero 生成后，用户报告 v4
> 夜间 67%→6% 的耗电。v5 的 fresh rootfs 加入 modem-wakeup-off 与 battery900/AC0
> 策略后重建为 **v6**，已刷最终镜像并验证冷启动 wakeup 保持 disabled；详见
> [P2-STANDBY-POWER.md](P2-STANDBY-POWER.md)。本文件下面保留 v5 from-zero 的
> 完整构建/首次启动记录；**当前产物 hashes 以 P2-STANDBY-POWER / lock 为准**，
> v5 hashes 在 lock `previous_clean_candidate_v5`。
> **2026-12-27 存储清理**：本文件表中的 v5 artifacts 以及 WSL `from-zero` 的原始
> raw/rootfs/kernel-work/p1 等构建中间树均已删除（只保留 hashes/文档）；当前只保留
> D 盘 `out/from-zero` 的 v6 zst/sparse/boot/dtbo。见
> [P2-STORAGE-CLEANUP.md](P2-STORAGE-CLEANUP.md)。

这是此前一直挂起的 from-zero 复测结果。**本轮实际上从新的 mmdebstrap rootfs 和
重新编译的内核开始，完整产出并刷入了 v5 candidate，两次冷启动和 Android 切换
往返都通过。** 它不再使用 prepared P1 probe rootfs，也不再沿用旧的内核 staging。

仍然有限制：v5 本地构建使用了不入 Git 的 Nura firmware overlay、用户备份数据、本地
Flatpak cache 和 WiFi profile；这段 v5 记录出现时，GitHub Actions workflow 尚未远程
执行。后续见文末 Actions 段：2027-01-02 第十一次 run 已成功创建公开预发布
`v0.1.0-rc.1`，新镜像仍待真机刷写验收，public OTA 路径也仍未经设备端到端验证。

## 结果 / v5 初次 from-zero 候选（历史）

| 文件 | 大小（bytes） | SHA-256 |
|---|---:|---|
| WSL raw `/home/xiany/oneplus-debian-phosh-work/from-zero/images/ubuntu-resolute-phosh.img` | 8,589,934,592 | `f143bb907966f37bb50a578bb575912d87d0803740f31cc04de88c3ec53ba94c` |
| `out/from-zero/ubuntu-resolute-phosh.img.zst` | 1,554,438,068 | `b623ba4a37003f5f0b862c4cc4bbca6ecdc3e65c8117da0ea5b2eba94d3455b0` |
| `out/from-zero/ubuntu-resolute-phosh.sparse.img`（已刷） | 4,354,343,808 | `82d6140f4cbce11f1c1a8d3cf8f6e5008757119a36e0d092364bce610c411af3` |
| `out/from-zero/boot.img`（已刷 boot_a） | 41,115,648 | `547fc213f245f79576c177044e6a43307559c4c28d7db9da67773403c410e7d7` |
| `out/from-zero/dtbo.img`（生成，**未刷**） | 272 | `78af8503128b8a1bbaffa11dad0853085b81a4f59da4c30fbc67cb206e9bb668` |

- rootfs ext4：UUID `89d1f32b-514d-465e-94a5-39ca88cde79e`，卷标 `oneplus-phosh`；
  `e2fsck -fn` clean：`110276/524288 files (0.1% non-contiguous), 1114930/2097152 blocks`；
  free 982222 blocks。1635 installed packages，105 desktop entries。
- boot.img：Android boot v2，kernel 15,254,549 B（vmlinuz sha `83e74e95…`），
  ramdisk 25,701,536 B（`d8247195…`），dtb 148,942 B，cmdline 含
  `androidboot.slot_suffix=_a` 和 UUID root=。`unpack_bootimg` 对 kernel/dtb/ramdisk
  校验全部相等；`boot_a` 前 22,831,104 B hash = **`acb245aabd69b0d2721cd3a72bb4c86259a60cc96f58149376f65e52923eed80`**。
- **dtbo_a 没有刷**。设备实际仍是 e227… full partition sha（v4 的 dtbo，切换 app
  preflight 也绑定它）；from-zero 生成的 272B dtbo 与 Nura 参考相同 78af…，留作产物/验证。

## 流水线（本轮新增的跟踪脚本）

入口：`build/p2-from-zero-build.sh`。它按阶段执行，RESTART/续跑使用 rootfs-stage
marker；实际本机运行在 WSL Debian 13 x86_64、qemu-user binfmt、12 vCPU/6.7GB RAM。

```text
build/p2-from-zero-build.sh
 ├─ 缺 P1 tar 时：build/p1-rootfs.sh ubuntu-resolute phosh
 │    → 全新 mmdebstrap --mode=root --arch=arm64 Phosh tar
 ├─ 缺 kernel stage 时：build/build-kernel.sh
 │    → 100 pmaports + 232 kernel patches，modules/dtbs staging
 ├─ 缺 sources 时：fetch-userland-sources.sh + fetch-runtime-tools.sh
 ├─ 解包 P1 tar 到新 ROOTFS_DIR
 ├─ build/p2-rootfs-build.sh ROOTFS_DIR
 │    ├─ finalize-ubuntu-rootfs.sh（建 mobian + fastrpc）
 │    ├─ copy prepared sources → /root/probe-src
 │    ├─ build-runtime-tools.sh（pil-squasher + unudhcpd）
 │    ├─ install-phosh-runtime-packages.sh（80 packages，Stevia 0.58+UIM via stonking）
 │    ├─ build-userland.sh（12 components，含 camera-spa 链接 libcamera 0.8）
 │    ├─ [NURA_FIRMWARE_DIR] 483 files/273MB firmware overlay（local-only）
 │    ├─ apply-nura-device-overlay.sh（本地 ENABLE_OTA_FETCH=0）
 │    ├─ finalize-ubuntu-rootfs.sh（再跑，确保 greetd/XDG env）
 │    ├─ [LOCAL_BACKUP=1] inject-local-proprietary-data.sh + inject-local-sensor-data.sh
 │    │      + optional FLATPAK_STATE_DIR seed
 │    └─ install-kernel-into-rootfs.sh（fresh modules + initramfs-tools + update-initramfs）
 ├─ build-boot-img.sh fresh vmlinuz + DTB + fresh Ubuntu initrd → boot.img（payload verify）
 ├─ build-dtbo.sh → dtbo.img（272B，与 Nura 参考相同）
 └─ assemble-p2-rootfs-image.sh → 8GiB ext4 raw / zstd / sparse
```

本轮实际使用（都在 `.work`，不入 Git；`MOBIAN_PASSWORD`只是本地临时凭据，绝不写仓库）：

```sh
WORK_DIR=/home/.../from-zero \
SRC_DIR=/mnt/d/Oneplus-debian-phosh/.work/src \
ENABLE_OTA_FETCH=0 LOCAL_BACKUP=1 \
NURA_FIRMWARE_DIR=/home/.../from-zero/nura-firmware/firmware \
FLATPAK_STATE_DIR=/home/.../p2-clean/rootfs/var/lib/flatpak \
MOBIAN_PASSWORD=<local-only> \
bash build/p2-from-zero-build.sh
```

本地 runner 将 `OUT_DIR` 设为 WSL 原生
`/home/xiany/oneplus-debian-phosh-work/from-zero/images`；完成后复制到
`D:/Oneplus-debian-phosh/out/from-zero/`。**不要把 assemble/img2simg 直接输出到
`/mnt/d` drvfs**：本轮曾在 D 上的 img2simg 卡 5 分钟（0 字节输出），改 WSL ext4 后
正常完成。

## 新 P1 rootfs（真正干净 base）

`build/p1-rootfs.sh ubuntu-resolute phosh` 重跑成功，输出
`from-zero/p1/ubuntu-resolute-phosh.tar`：**3,116,572,160 B，SHA-256
`b4bdae8c3fb62fa4a56b169725da2cbff8e4eb6888ed4dfa545d6f38c236db1c`**，
mmdebstrap 1.5.7，耗时 **2514.9107s**（约 42 分钟；比旧的 1092 包 P1 大，因为
`config/packages/phosh.list` 现在已扩到 80 包+recommends）。

- 第一次失败：默认 `/tmp` 是 3.4GB tmpfs，装 GNOME/Phosh 大包时 `No space left on
  device`（dpkg failed）。**非包清单错误**。设置 `TMPDIR=$WORK_DIR/tmp`（WSL ext4）
  后成功；`build/p2-from-zero-build.sh` 现在默认这样做。手动单跑 `p1-rootfs.sh`
  也要设置 TMPDIR，否则低内存 WSL 下可能再次失败。
- 初次 `prepared P1` 使用的旧 rootfs 仍保留（用于对比/flatpak state 等），但 v5
  **没有复制它**；只使用了新 tar 解出的 rootfs。

## 新内核

`build/build-kernel.sh` 从锁定的 `linux-sm8250-7.2.0_git20261010.tar.gz` +
`pmaports-4352…tar.gz` 重新做：100 pmaports patches、232 kernel patches，
kbuild version `114-postmarketos-qcom-sm8250`，**614 个 .ko.zst、401 个 DTB**。
kernelrelease 7.2.0；新 vmlinuz 15,254,549 B，SHA-256
`83e74e95b07a16b21cc79d058bb3f476758e5f41312a0d10ea384a74bf3e915a`；
config sha `e96d210c…`。旧的 v4 vmlinuz 是 `7a0fbb83…`；本轮 from-zero 是重新编译的
v5（uname `7.2.0 #114 … Sat Dec 26 22:47:22 CS 2026`），不要用 v4 的旧 boot.img
验证 v5 内核/模块。

## 全量 userland 构建与本轮修掉的 clean-rootfs 缺口

11 个用户态组件逐个成功构建（libssc → iio → libqmi → ModemManager → libcamera →
camera-spa → hexagonrpc → libfprint → 81voltd → qsee → usb-signaller → NetworkManager）。
`usb-signaller` 4,307,736 B hash 仍是 `2b30d95f…`；camera-spa 231,808 B
`950c5c8e…`；libcamera 0.8. 这些说明编译脚本和输入一致。本轮发现并修复：

1. `build-userland.sh` 的 `strings … | grep -q goodixoplus` / `ldd | grep -q` 在
   `set -o pipefail` 下会因上游 SIGPIPE 变成 exit 141（编译其实成功）。改为先写
   `strings.txt` / `ldd.txt` 再 grep；`grep -n | head` 改为 `sed -n '1,3p'`。
2. qsee 的 Makefile 把 `qsee-supplicant`/`qsee-app-loader` 安装到 `/usr/sbin`，旧检查
   查 `/usr/bin` 报错；改为 `/usr/sbin`（service 也是 `/usr/sbin`）。
3. NetworkManager 的 wwan 插件实际装在
   `/usr/lib/aarch64-linux-gnu/NetworkManager/1.58.0/libnm-device-plugin-wwan.so`；
   旧检查漏 multiarch 目录。插件实际上在，已修正检查。
4. **fastrpc 系统账户缺失**：Nura 的 Alpine `hexagonrpcd.pre-install` 会建
   `fastrpc:fastrpc`，源码 userland 构建不跑 APK hook；init 里的 sensor tmpfiles 报
   `Failed to resolve user 'fastrpc'`。`finalize-ubuntu-rootfs.sh` 现在幂等创建
   system group/user（home `/var/lib/fastrpc`，shell `/usr/sbin/nologin`），随后
   sensor registry 604 成功 seeded、tmpfiles 成功。
5. 本地 cache 补齐：`pipewire-1.6.12` 原本在 `.work/` 没在 `.work/src/`；一次 git
   fetch 因 drvfs `safe.directory` 失败把 libssc 目录清空；从锁定 commit
   `0cf77b93…` 重新取回（172 files），source cache 完整后继续。CI fresh fetch 时
   不存在这些本地缓存问题。
6. `mmdebstrap` 用 `TMPDIR=$WORK_DIR/tmp`；`img2simg` 用 WSL 原生文件系统。

## 本地专有数据 / 缓存（不在 Git）

- Nura firmware：从已验证 Nura rootfs 的 `/usr/lib/firmware` 用 debugfs 提取到
  `from-zero/nura-firmware/firmware`，**483 files / 273MB**；关键项
  a650_zap/a650_gmu/a650_sqe/adsp/slpi 均在。这是 GPU/remoteproc/摄像头启动的关键。
- 用户 `phone-firmware.tar`：生成 TA `gfp9608.mbn` 7,033,563 B sha
  `5467fdbecb76a912693c855a72974b909d5caa51993ce53318208e4294bc838b`；voicecal 13 文件。
- sensor：vendor/odm config、dsp_a sdsp 9 文件、persist fac_cal 406B；最终 100 JSON、
  604 源 + 604 seeded registry、9 sdsp。
- Flatpak state：从 v4 本地 rootfs 复制 110MB `/var/lib/flatpak`（schema 已经过
  proxy 引导）；属于本地验证 seed，不是 Git 输入。
- WiFi profile：刷机后通过 USB SSH 恢复；from-zero rootfs 初始不含凭据。恢复后
  WiFi 192.168.7.190；第二次 boot 自动连接；后续 2.1 往返后 192.168.7.72。
- `ENABLE_OTA_FETCH=0`（本地备份路径），公开默认=1 未改。

## 真机验证（2026-12-27，v5 from-zero）

- **刷写**：`fastboot -S 256M flash debian out/from-zero/…sparse.img` 17/17 OK，
  73.150s；`fastboot flash boot_a out/from-zero/boot.img` OK（总 fastboot 194s）。
  current-slot a；不碰 boot_b/dtbo/super/GPT/persist；dtbo_a 仍 e227…（未刷）。
- **第一次 boot**：USB NCM 恢复后 systemd 到 running、mobile stable；uname 7.2.0 #114
  (`Sat Dec 26 22:47:22 CS 2026`)，boot_a 前缀 `acb245…`；camera 0.8 五个 tuning
  全加载；sensor active；Flathub search 可用（缓存）。首次 boot timer 在 WiFi 恢复
  前 No such ref（wrapper 忽略了退出码，不 failed）；恢复 WiFi 后手动 timer 成功：
  `GPG summary+commit`，Pulled appstream2/aarch64，7s/11.7MB。之后 `--failed` 空；
  `resize2fs` 到 20971520 blocks（79G / 4.3G /75G）；WiFi 192.168.7.190。
- **第二次 cold boot**：USB 19s 回；systemd running、0 failed；WiFi 自动；timer
  自动成功；camera logs `libcamera v0.8.0` + 五个 tuning（wireplumber+pipewire）；
  六类 sensor：accel `0.739/-1.532/9.691 m/s²`、light `91.8 lux`、proximity FAR、
  gyro `-0.933/0.421/0.773`、mag `262.94/64.65/28.42 μT`、compass `285.04°`；
  Flathub search 51.1；qbootctl `_a`；USB NCM/SSH。
- **2.1 Android 切换往返**：fastboot set_active b → Android b；安装
  **Switch to Phosh 2.1**（新 boot hash `acb245…`）。界面 all [OK]、PREFLIGHT_OK；
  点确认后 ADB 消失，USB ping 10s 回，回到 v5 from-zero Phosh：running/mobile stable，
  uname 7.2.0 #114，boot_a 前缀 acb245…、dtbo e227…；camera/sensor/Flathub 仍正常；
  timer over WiFi 又成功。当前设备 slot a，v5 正在运行。
- **静态镜象校验**：ext4 内 camera-spa 950c…、usb-signaller 2b30…、qsee、
  NetworkManager wwan、fastrpc、dconf user、AppStream cache、initrd/vmlinuz/config
  的 SHA 都在；boot.img 解包后的三个载荷与输入一致。

## 更新后的 Switch to Phosh 2.1

因为 v5 `boot_a` 前缀从 `6669623c…` 变为 **`acb245…`**，旧 2.0 APK 的 preflight 会
正确拒绝。已重建：

- `out/switch-to-linux-android/SwitchToPhosh-2.1-debug.apk`，20,978 B，
  SHA-256 `7f68a59019147e4cd7185d128154df2f48b2ceaa20366342a8ec4a95de6640b2`
- versionCode 3 / versionName 2.1；同 package/key；boot hash acb245…；dtbo hash 仍 e227…
- helper fake tests pass；真机在 v5 上 **PREFLIGHT_OK** 并一键回 a 槽成功（见上）。
- 以后换 `boot.img`/`dtbo_a` 都必须重新算这两 hash、重编 APK；旧 APK 的拒绝是
  预期行为。详见 [P2-SWITCH-TOOL.md](P2-SWITCH-TOOL.md)。

## GitHub Actions / 仍未验证

- 新增 `.github/workflows/build-full-candidate.yml`（workflow_dispatch），调用
  `build/p2-from-zero-build.sh`；安装 mmdebstrap、内核工具、dtc、mkbootimg 等，
  下载 kernel/pmaports 锁定 tar、构建并上传产物。**收尾时的这个版本只上传 artifact，
  不创建 Release。**
- 收尾时没有配置 GitHub remote；之后已配置。**2026-12-28/29/30 和 2027-01-02 共十一次
  远程 run 均已实际运行**：前九次逐步解决归档、镜像、网络、userland 和 mkbootimg 工具
  路径问题；第十次 run 53244101313（提交 `95ddea3`，`publish=false`）全步骤成功并上传
  artifact `oneplus-phosh-release-10`；第十一次 run 53251298739（提交 `13c0dd7`，
  `publish=true`）再次从源码构建并**成功创建公开预发布
  [v0.1.0-rc.1](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/releases/tag/v0.1.0-rc.1)**。
  Release 由 publish job 下载本轮 artifact、重验后发布，共 4 个附件；boot.img 已从公开
  URL 下载核对 digest，SHA256SUMS/BUILD-INFO 与 API digest 相符。**该新构建尚未真机
  验收**。运行用 GitHub 托管 `ubuntu-24.04-arm`，日志显示 4 vCPU/约15GiB RAM、
  `/dev/root` 145G（启动时可用 106G），失败不是磁盘不足。本地旧 from-zero 仍是
  WSL x86_64+qemu 完成，不能替代新 Actions 产物真机验收。
- **2026-12-28 更新**：workflow 已扩展为 `build-release`，新增
  `build/fetch-nura-firmware.sh` 从固定版本 Nura `v2026.11.29` release 下载并校验
  `oneplus-instantnoodlep-install.zip`，只提取 `/usr/lib/firmware`（483 文件/约 273MB）
  给 runner 构建使用；还增加 zstd 压缩 sparse 发布包、tag 冲突保护和显式
  `publish=true` 的 Release job，公开构建仍设置 `ENABLE_OTA_FETCH=1`。
  **public OTA 路径仍未验证**，见 [CI.md](CI.md) 和主 README。
- v5 仍包含编译依赖（1635 packages，比 v4 1625 多），还未做 slim 清理/包拆分。
- 旧 live 的音频/相机各模式/通话/SMS/休眠/GNSS/蓝牙/指纹登记等未在 v5 全复测；
  实际 Flathub app install/GNOME Software UI、sensor 动态行为仍未测。

详见 lock `clean_candidate_rebuild.from_zero`、`boot`、`rootfs`、`android_switch_tool`；
历史 v4 hashes 在 `previous_clean_candidate_v4`。
