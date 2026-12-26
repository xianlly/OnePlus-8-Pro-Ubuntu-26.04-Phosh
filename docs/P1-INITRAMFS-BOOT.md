# P1 Ubuntu initramfs 与首个非 pmOS ramdisk 的 boot.img

日期：2026-12-26。承接 [P1-KERNEL-PACKAGING.md](P1-KERNEL-PACKAGING.md)。
状态：**已生成真正的 Ubuntu initramfs，并用它打包了 boot.img；rootfs 还没有做成
对应 UUID 的 ext4 镜像，未刷机、未启动。**

## 1. Ubuntu rootfs 的内核准备

在 Ubuntu resolute 主基线的 probe rootfs（`/home/xiany/oneplus-debian-phosh-work/p1/ubuntu-resolute-root`）
中：

- 把 stage 的 `/usr/lib/modules/7.2.0` 复制到 rootfs 的 `/usr/lib/modules/7.2.0`；
- `/boot/vmlinuz-7.2.0`（15,254,563 B，来自 `arch/arm64/boot/vmlinuz`）；
- 同样放 `boot/linux.efi-7.2.0`、`boot/config-7.2.0`、kernel release 信息。

内核 config：`CONFIG_EXT4_FS=y`、`CONFIG_SCSI_UFSHCD=y`、`CONFIG_SCSI_UFSHCD_PLATFORM=y`、
`CONFIG_SCSI_UFS_QCOM=y`、`CONFIG_QCOM_SCM=y`、`CONFIG_MODULES=y`。所以根文件系统的
ext4/UFS 是内置的，不依赖 initramfs 模块也能找出 root；initrd 主要需要提供
initramfs-tools 用户空间与必要模块。

## 2. 自己的 initramfs

在 probe rootfs 内：

```sh
apt-get install -y --no-install-recommends initramfs-tools   # 0.151ubuntu1
# initramfs.conf 默认：MODULES=most BUSYBOX=auto COMPRESS=zstd
update-initramfs -c -k 7.2.0 -v
```

输出 `/boot/initrd.img-7.2.0`：

- 大小 **17,446,047 B**，SHA-256
  `04dd6118dac4d02c40366ed873c45521bc19d2a6af4aef29879098ab528b1ecb`
- 结构：**多段 CPIO**。单纯 `file` 只看到第一段 ASCII cpio；宿主
  `lsinitramfs`/`unmkinitramfs` 完整展开 **603 个条目**，包括：
  - `/init`（initramfs-tools 7,827 B）
  - `/usr/bin/busybox`、`run-init`、`switch_root`
  - `scripts/local`、`usr/lib/initramfs-tools`、udev/blkid/dhcpcd 等
- `update-initramfs` 日志仅有 dracut-install 的非阻塞 warning：
  `pmic_glink_altmode`、`gpio_sbu_mux`、`mtk-pmic-wrap` 模块找不到；未导致失败。
- **不是 zstd 单段**（虽然配置写 COMPRESS=zstd）；解包要使用 `unmkinitramfs`。
- 该 initrd 来自 probe rootfs（多次源码安装/编译依赖后）；最终干净 rootfs 会重新生成，
  此文件用于证明 Debian 系 initramfs 流程可行。

## 3. 第一个 Debian 风格 cmdline 的 boot.img

命令使用与参考一致的 boot header v2 参数（写入
[`config/boot-layout.json`](../config/boot-layout.json)）：

```
mkbootimg --header_version 2 \
  --kernel <kernel vmlinuz> --ramdisk <ubuntu initrd> --dtb <our target dtb> \
  --pagesize 0x1000 --base 0 \
  --kernel_offset 0x8000 --ramdisk_offset 0x01000000 \
  --second_offset 0 --tags_offset 0x100 --dtb_offset 0x1f00000 --board '' \
  --cmdline 'quiet clk_ignore_unused pd_ignore_unused cma=256M \
    root=UUID=89d1f32b-514d-465e-94a5-39ca88cde79e rootfstype=ext4 rootwait rw'
```

产物：

`D:\Oneplus-debian-phosh\.work\p1\boot-ubuntu-probe-initrd.img`（位于 WSL 外部缓存，
不入 Git）——**32,862,208 B**，SHA-256
`a660c6762a7565d9a9c186bf207b4b53e0b7817d5b50620d306fbd9d3da3533e`

`unpack_bootimg` 复验：

- header v2，page 4096，kernel size 15,254,563，ramdisk size 17,446,047，
  dtb size 148,942，dtb addr 0x1f00000，cmdline 与上面完全一致；
- 解出 kernel 的 SHA-256 `7a0fbb83…b44bf` 等于输入 `vmlinuz`；
- 解出 dtb 的 SHA-256 `e8c10994…4785a` 等于输入目标 DTB；
- 解出 ramdisk 的 SHA-256 `04dd6118…b1ecb` 等于输入 initrd。

参考根文件系统 UUID **89d1f32b-514d-465e-94a5-39ca88cde79e** 是 Nura 有效
boot.img 的 `pmos_root_uuid`；我们把它冻结为**目标 rootfs 文件系统 UUID**
（`config/boot-layout.json`）。所以下一步创建最终 ext4 镜像时必须
`mke2fs -U 89d1f32b-514d-465e-94a5-39ca88cde79e`，并确保 rootfs 内有
Ubuntu initramfs 所需的 /etc/fstab 等。

## 4. 仍未完成 / 为何不能当作可启动镜像

- 还没有用该 UUID 创建的 ext4 rootfs 镜像；当前 probe rootfs 也没有写进镜像。
- 最终 rootfs 还没有做：干净 base + Nura 用户态包/源码安装、systemd units、greetd
  自动登录/用户、SSH host key、fstab、首启固件提取、区域设置等。
- 生成最终 initramfs 需要在最终 rootfs 重建（probe rootfs 含 build deps）。
- `dtbo.img` 还未构建；安装/刷写脚本未写。
- 未在真机启动。**不要把此 boot.img 刷进手机**；它可能能进入 initrd，但会找不到
  `UUID=89d1…` 的 rootfs，也无法确认最终用户态会启动。
