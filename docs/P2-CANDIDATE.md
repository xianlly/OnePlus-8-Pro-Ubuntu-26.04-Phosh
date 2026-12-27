# P2 候选镜像（首版 → clean rebuilt candidate）

日期：2026-12-26。**2026-12-26 真机首启已到达 Phosh 图形界面**（用户目视确认）；
过程中修复了缺失 firmware 与 boot cmdline 槽位参数。详见
[P2-FIRST-BOOT-DEBUG.md](P2-FIRST-BOOT-DEBUG.md)。之后通过 Wi‑Fi SSH 的实测、
蓝牙 bootmac、SDX55 MHI retry、指纹 TA、传感器与语音校准见
[P2-HARDWARE-VALIDATION.md](P2-HARDWARE-VALIDATION.md)。

> **当前最新（2026-12-27，v5 from-zero）**：已从新的 mmdebstrap P1 rootfs + 重新
> 编译的内核 + 全量 userland 构建出 v5，并刷机、两次冷启动 + Switch to Phosh 2.1
> 往返通过。详见 [P2-FROM-ZERO.md](P2-FROM-ZERO.md)。
>
> **v4 历史（2026-12-26 21:45）**：v4 在 v3（本地 sensors + Flathub AppStream）
> 基础上修复相机色彩：重编 `libspa-libcamera.so` 链接 libcamera 0.8（231,808 B，
> sha `950c5c8e…`），五个 Nura tuning YAML 在两次 boot 日志中实际加载，用户在
> live 热替换后确认颜色正常。v4 raw `93235dd7…`、sparse
> `a97bfb3691af866b1970f88136f34255560d911de57543985979a09bddf8d32f`；USB Code10
> 修复、通知、移动数据自动重连、qbootctl、80GiB grow、传感器六类 `ssccli` 读数
> 均通过；Flathub search 可用，两次 boot 的 appstream timer 成功（17s / 11s，GPG），
> 且 timer 刷新加了 60s 上限避免 300s 超时 degraded。实际 Flathub app 安装/
> GNOME Software UI 未测。完整结果与限制见
> [P2-CLEAN-CANDIDATE.md](P2-CLEAN-CANDIDATE.md)。**下面表格是历史首版第一次成功到
> Phosh 的镜像**（早于后来实机修复），保留用于回退/对比；当前设备不是它。
> 下文第 7–10 轮记录保留为首次启动前的准备历史。

## 候选文件（本地 `.work/p1/`，不入 Git）

| 文件 | 大小 | SHA-256 |
|---|---:|---|
| `ubuntu-resolute-phosh.img`（WSL ext4 工作副本） | 8.0 GiB（8,589,934,592 B） | `572fb907cbbc8bd2ce5103fd0a584c820cf6fb6a77a9f377c8d4118b45851f87` |
| `ubuntu-resolute-phosh.img.zst`（D 盘缓存） | 1,098,058,375 B | `7b4c994dc5fc55521c9e418f168c2d258917ea5ee7dae74efe133b6816574834` |
| `ubuntu-resolute-phosh.sparse.img`（用于 fastboot） | 3,096,920,840 B | `77fea55e3c1363ed038a0bf8400567738d0eea341c987b31358e5dc26699df46` |
| `boot-ubuntu-probe-initrd.img` | 32,862,208 B | `60d58973c46d6c71e1dbc8777748b1173c8a1e8c769db08faecd8cb2771fc81f` |
| `dtbo.img` | 272 B | `78af8503128b8a1bbaffa11dad0853085b81a4f59da4c30fbc67cb206e9bb668` |

- rootfs 是 **ext4 8 GiB**，卷标 `oneplus-phosh`，文件系统 UUID
  `89d1f32b-514d-465e-94a5-39ca88cde79e`；`e2fsck -fn` clean（63994 inodes，
  810813/2097152 blocks used）。fstab 的根也是这个 UUID；boot.img cmdline
  的 `root=UUID=` 同样指它。
- `/usr/lib/firmware` 已补 Nura 参考 rootfs 的 483 文件 / 272 MB firmware
  （含 `qcom/sm8250/OnePlus/instantnoodlep/a650_zap.mbn`、`qcom/a650_gmu/sqe`、
  `postmarketos/{adsp,slpi}.mbn`）；此前只有 3 文件/84 KB。
- **dtbo.img 与 Nura 参考 dtbo 逐字节相同**；由 Nura device 包的
  `sm8250-oneplus-instantnoodlep-empty.dts` 经 `dtc` 生成。
- rootfs 的 `/boot` 含 `vmlinuz-7.2.0`（15,254,563 B）、`config-7.2.0`、
  `initrd.img-7.2.0`（17,446,047 B）、`linux.efi-7.2.0`；`/usr/lib/modules/7.2.0`
  有 614 个 `.ko.zst` 与 depmod 元数据。
- boot.img header：v2 / page 4096 / kernel load 0x8000 / ramdisk load 0x1000000 /
  tags 0x100 / dtb 0x1f00000；cmdline
  `androidboot.slot_suffix=_a quiet clk_ignore_unused pd_ignore_unused cma=256M
  root=UUID=89d1… rootfstype=ext4 rootwait rw`。
  解包三段哈希分别等于输入（见 [P1-INITRAMFS-BOOT.md](P1-INITRAMFS-BOOT.md)）。

## rootfs 中做了哪些收尾

- 创建人类用户 **`mobian`**（UID 1000，/bin/bash），加入
  adm/dialout/cdrom/floppy/sudo/audio/video/plugdev/games/users/input/netdev/render/bluetooth/kvm
  等存在的组；
- 设置临时密码（root 与 mobian）。**临时密码只在本地候选 rootfs 中，未写入仓库**；
  拿到 rootfs 的人可以改；不要把它当安全发行镜像。
- `greetd` 自动登录：`/etc/greetd/config.toml` 的 default_session
  `command=/usr/bin/phosh-session`、`user=mobian`；greetd 是
  `display-manager.service`；`default.target` → `graphical.target`；
- hostname `oneplus8pro`、`/etc/hosts` 有 127.0.1.1 条目；
- `/etc/fstab` 为 `UUID=89d1… / ext4 defaults,noatime 0 1`；
- 启用 `ssh.service`（SSH host key 由 Ubuntu 包提供），已有 NetworkManager/
  ModemManager/wpa_supplicant/qrtr-ns 等既有 enable；`/etc/machine-id` 清空等待首启生成；
- 删除 /tmp 构建目录、apt cache/lists、cargo registry、resolv.conf 重置为
  systemd-resolved stub 链接（首启由网络服务填充）；rootfs 约 2.87 GB 实际内容。

## 第七轮新增：Nura firmware/sensor/voice runtime 与 overlay

- 安装 Ubuntu `erofs-utils 1.9.1`（`/usr/bin/dump.erofs`，供 oneplus-ota-fetch
  读 OTA 内的 EROFS 分区）。
- 从 `github.com/linux-msm/pil-squasher` master 构建 arm64 的 `pil-squasher`、
  `pil-splitter`（源 tar SHA-256 `57a9f7e0…86a4`；`/usr/bin/`）。
- 重编 hexagonrpc 0.5.0 并安装 `/usr/bin/sscregistrygen`；创建 system user
  `fastrpc`；把 hexagonrpcd 的 sdsp/adsp-rootpd/adsp-sensorspd 三个 unit 放到
  `/usr/lib/systemd/system/`，并装入 device 的 `writable-registry.conf`、
  `hexagonrpcd-oneplus-instantnoodlep.conf` tmpfiles、libssc udev 规则、
  iio-sensor-proxy restart drop-in。
- 安装 Nura `dsp-firmware`、`oneplus-ota-fetch`、`setup-sensors`、`slpi-guard`、
  `oneplus-voicecal`（以及 SDX55 的 python helpers、modprobe/udev 配置）到 rootfs；
  OTA JSON 放 `/usr/local/share/oneplus-ota-fetch/`。
- 已 enable：`dsp-firmware`（sysinit）、`oneplus-ota-fetch`、`slpi-guard`、
  `hexagonrpcd-sdsp`、`iio-sensor-proxy`（手建 wants 软链，unit 无 [Install]）、
  `qsee-supplicant`、两个条件性 `hexagonrpcd-adsp-*`（有 /dev/fastrpc-sdsp 时跳过）。
  `qsee-app-loader@gfp9608` 由 oneplus-ota-fetch 在固件就绪后启动。
- 这些服务的最终运行仍需真机：`dsp-firmware` 将从手机 modem_/dsp_/persist 分区提取
  SLPI/Venus/CDSP 与 proximity 校准；oneplus-ota-fetch 从 OnePlus 官方 OTA
  下载传感器配置、指纹 TA、语音校准（需要手机联网）。当前**没有运行验证**。
- 已有 UCM/WirePlumber 相机、扬声器规则与 ois-gyro（下节）；SDX55 modem/81voltd
  服务在第九轮安装。

## 第八轮新增：audio UCM、WirePlumber 与相机/OIS

- 按锁定 pmaports 的 `alsa-ucm-conf-oneplus-instantnoodlep` 安装：
  `/usr/share/alsa/ucm2/conf.d/sm8250/OnePlus 8 Pro.conf`（含空格文件名）和
  `/usr/share/alsa/ucm2/OnePlus8Pro/{HiFi.conf,DisplayPort.conf}`；三个源文件
  SHA-512 与 APKBUILD 中锁定值完全一致。
- 安装 Nura WirePlumber 规则到 `/etc/wireplumber/wireplumber.conf.d/`：
  `60-oneplus-instantnoodlep-cameras.conf`（Main/Ultrawide/Telephoto/Colour Filter/Front
  名称）和 `61-oneplus-instantnoodlep-speaker-s16.conf`（TFA9874 扬声器 16-bit）。
- 确认用户 service 默认链：`pipewire.service.wants/wireplumber.service`、
  `pipewire-session-manager.service → wireplumber.service`、default.target 里有
  pipewire/pipewire-pulse。
- `ssccli --help` 在 chroot 中可运行；enable `ois-gyro.service`，它会在主摄 OIS
  活跃时用 ssccli 保持陀螺仪流。modprobe `ak7375.conf`、`qcom-camss-pdaf.conf`
  已在上一轮安装。
- debugfs 确认 UCM（含空格名）、两条 WirePlumber 规则与 ois-gyro 软链在 ext4 内。
  未运行 PipeWire/WirePlumber/相机/OIS 的真机验证；`81voltd` 当时未 enable，
  第九轮已随完整 modem 服务组启用。

## 第九轮新增：SDX55 modem 服务组、81voltd、首启固件导入

- 修正上一轮 helper 命名：`sdx55-gnss`、`sdx55-sim`、`sdx55-modemstate` 现在为
  Nura unit 期望的无扩展名路径（原 `.py` 名删除），全部通过 `py_compile`。
- 按 Nura `modem/install.sh` 的 unit 内容写入 `/etc/systemd/system/`：
  sdx55-rfsd、sdx55-gnss、sdx55-sim、sdx55-callaudio、sdx55-gnss-sleep；
  ModemManager drop-in `sdx55.conf`；`/etc/udev/rules.d/79-sdx55-efssave.rules`；
  `/usr/local/share/dbus-1/services/org.mobian_project.CallAudio.service`；
  `/var/lib/sdx55-rfs/efs` 0700。
- 新增 `oneplus-modem-bootstrap.service`（multi-user，oneshot，ConditionPathExists=
  `/dev/disk/by-partlabel/modem_a`，After=local-fs，Before=ModemManager/sdx55-*），
  在首启运行锁定的 Nura 原版 `/usr/local/share/nura/modem/install.sh`：
  从 modem_a 复制 sdx55m 固件、从 mdm1m9kefs1/2 → efs1/2、mdm1oemnvbktmp → efs3、
  mdmddr → mdmddr.mbn，并再次安装/enable unit。**尚未真机运行。**
- 已 enable：sdx55-rfsd/gnss/sim/callaudio、sdx55-gnss-sleep（sleep.target）、
  81voltd、oneplus-modem-bootstrap。Ubuntu 的 `systemctl enable 81voltd` 曾被
  `/etc/init.d/81voltd`（OpenRC 脚本）干扰；已移除该 OpenRC 文件后正常 enable。
- debugfs 确认上述 unit/软链/helper/state 目录都在 ext4 中。

## 第十轮新增：USB developer_mode 与 fingerprint 栈

- `usb-signaller`：创建 `/usr/lib/usb-signaller/usb-signaller.toml`
  （`default_mode = "developer_mode"`，与 Nura README 的首启 USB 网络
  `172.16.42.1` 对应），enable `usb-signaller.service`（→ usb-gadget.target）；
  `/usr/lib/udev/rules.d/99-systemd.rules` 的 udc 规则会硬件触发 target。
  同时安装了 developer-mode helper 所需的 `unudhcpd`：从上游 tag 0.5.0
  commit `456d6cf0…`（源 tar SHA-256 `fb54fd48…1b42`）用 meson 交叉编译安装
  `/usr/bin/unudhcpd` + `/usr/lib/systemd/system/unudhcpd@.service`；apt 安装
  Ubuntu `net-tools 2.10`（`ifconfig`）。nmcli 已有。
- fingerprint：apt 安装 Ubuntu `fprintd 1.94.5` 和 `libpam-fprintd`。
  **apt 确实覆盖了我们编的 goodixoplus libfprint**，随后从备份恢复了 fork 库，
  校验镜像内 `/usr/lib/aarch64-linux-gnu/libfprint-2.so.2.0.0` SHA-256 =
  `722f14cf74178e18df6db1a8c302dec2fdef1d8f3c29e79c2baf255e8cfd97d7`，并含
  `goodixoplus` 字符串。fprintd.service 是 Type=dbus（D-Bus net.reactivated.Fprint
  激活），不需要 enable。
- 安装 Nura `fingerprint-ta-install`、fprintd goodixoplus drop-in（DeviceAllow +
  StateDirectory=goodix-oplus）、qsee-app-loader@.service 的 TA-present drop-in
  （`ConditionPathExists=/lib/firmware/%i.mbn`）、PAM include 文件
  `/etc/pam.d/{fingerprint-auth,postlogin}`。指纹 TA 仍由 oneplus-ota-fetch
  在真机联网后下载；**未真机验证**。
- debugfs 确认上述文件、软链、unudhcpd/ifconfig、fprintd/PAM 均在 ext4 内。

**候选的局限**：它基于多次源码编译后的 **probe rootfs**，因此含大量开发工具/
调试文件；firmware/DSP/传感器/OTA fetch 的 runtime 与 helper 虽已安装，但**还没
在真机运行**；UCM/WirePlumber/OIS 配置与 SDX55/81voltd 服务已安装但没有真机
测试；USB developer_mode、fprintd/指纹、unudhcpd 也都没有真机运行；首启 modem
bootstrap 是否成功也未验证。这次只能验证：
它是否能过 initramfs、挂载 rootfs、systemd 启动并以 mobian 自动进入 Phosh 的
初始画面；不能据此期望 Wi-Fi/移动网络/相机/音频完全工作。最终干净 rootfs 需要
重做同样的收尾并自动打包。

## 刷机前需要用户确认

本轮**没有**执行 fastboot。Nura 的安装顺序（README）是 `fastboot set_active a` →
`fastboot flash dtbo_a dtbo.img` → `fastboot flash boot_a boot.img` →
`fastboot flash super rootfs.img` → reboot。我们的候选还没验证过。

刷前必须：
1. 确认 `fastboot getvar current-slot`、`fastboot getvar partition-size:super`；
   公开资料中 super 约 14 GiB，8 GiB 镜像理论上可放入，但以本机实测为准；
2. 备份当前 boot_a/rootfs/super（尤其当前系统/手机数据）；不要把 test candidate
   当成可回退的正式发布；
3. 把 `.zst` 解压为 `ubuntu-resolute-phosh.img`（8 GiB）后用 fastboot 写入 super
   （fastboot 不识别 zst；不要直接刷压缩文件）；boot_a/dtbo_a 用候选对应文件；
4. 允许设备启动后我们查看日志/屏幕，可能需要用户反馈黑屏/卡住。
没有用户明确同意不操作手机。

## 下一步

- 用户同意后，做第一次真机启动（只验证到 Phosh 初始画面），根据屏幕/日志
  迭代；然后进入 Nura firmware/DSP 提取服务、传感器、音频等集成。
- 最终干净 rootfs 的自动构建：把已编的用户态组件打包为 .deb 并纳入
  workflow；当前 probe rootfs 是手工构建的临时产物。
