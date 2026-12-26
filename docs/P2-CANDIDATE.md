# P2 候选镜像（未刷机、未启动）

日期：2026-12-26。这是第一个具备“内核 + Ubuntu initramfs + Ubuntu 回退 rootfs +
用户/greetd 自动登录”的**候选**镜像集合；用途是下一次真机首启测试。它还不是
功能完整的 Nura 等价系统，也没有经过任何真机启动。

## 候选文件（本地 `.work/p1/`，不入 Git）

| 文件 | 大小 | SHA-256 |
|---|---:|---|
| `ubuntu-resolute-phosh.img`（WSL ext4 工作副本） | 8.0 GiB（8,589,934,592 B） | `1f63c40ff7d4a3d0da5a5f4e26f554af0a074597e2c539952ff3ed719c97186b` |
| `ubuntu-resolute-phosh.img.zst`（D 盘缓存） | 792 MB | `cdf1f6711369945826ad574002307ce235a14ab24b3ffdbfe00ff7b87197a65f` |
| `boot-ubuntu-probe-initrd.img` | 32,862,208 B | `a660c6762a7565d9a9c186bf207b4b53e0b7817d5b50620d306fbd9d3da3533e` |
| `dtbo.img` | 272 B | `78af8503128b8a1bbaffa11dad0853085b81a4f59da4c30fbc67cb206e9bb668` |

- rootfs 是 **ext4 8 GiB**，卷标 `oneplus-phosh`，文件系统 UUID
  `89d1f32b-514d-465e-94a5-39ca88cde79e`；`e2fsck -fn` clean（62989 inodes，
  740994/2097152 blocks used）。fstab 的根也是这个 UUID；boot.img cmdline
  的 `root=UUID=` 同样指它。
- **dtbo.img 与 Nura 参考 dtbo 逐字节相同**；由 Nura device 包的
  `sm8250-oneplus-instantnoodlep-empty.dts` 经 `dtc` 生成。
- rootfs 的 `/boot` 含 `vmlinuz-7.2.0`（15,254,563 B）、`config-7.2.0`、
  `initrd.img-7.2.0`（17,446,047 B）、`linux.efi-7.2.0`；`/usr/lib/modules/7.2.0`
  有 614 个 `.ko.zst` 与 depmod 元数据。
- boot.img header：v2 / page 4096 / kernel load 0x8000 / ramdisk load 0x1000000 /
  tags 0x100 / dtb 0x1f00000；cmdline
  `quiet clk_ignore_unused pd_ignore_unused cma=256M root=UUID=89d1… rootfstype=ext4 rootwait rw`。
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

**候选的局限**：它基于多次源码编译后的 **probe rootfs**，因此含大量开发工具/
调试文件，且 Nura 的 firmware/DSP 首启提取、传感器 setup、音频/相机 UCM、
ModemManager/81voltd/指纹服务等设备集成**尚未安装启用**。这次只能验证：
它是否能过 initramfs、挂载 rootfs、systemd 启动并以 mobian 自动进入 Phosh 的
初始画面；不能据此期望 Wi-Fi/移动网络/相机/传感器工作。最终干净 rootfs 需要
重做同样的收尾并叠加设备集成。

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
