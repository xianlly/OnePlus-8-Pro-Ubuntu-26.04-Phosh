# P1 内核产物树与 boot 格式冒烟

日期：2026-12-26。承接 [P1-KERNEL-BUILD.md](P1-KERNEL-BUILD.md)。本页记录
`modules_install`/`dtbs_install` 结果与 boot.img 打包格式验证。**不是可启动的
Debian 镜像，也未刷写手机。**

## 1. 内核 staging 树

执行（Nura APKBUILD package() 的等价操作）：

```sh
make ARCH=arm64 LLVM=1 INSTALL_MOD_PATH=<stage>/usr INSTALL_MOD_STRIP=1 modules_install
make ARCH=arm64 LLVM=1 INSTALL_DTBS_PATH=<stage>/boot/dtbs dtbs_install
# 另复制 vmlinuz.efi -> boot/linux.efi、vmlinuz -> boot/vmlinuz、Image、config-7.2.0
```

位置：WSL ext4 `/home/xiany/oneplus-debian-phosh-work/kernel/stage-rootfs`（不入 Git）

- 总大小 **135 MB**。
- `/usr/lib/modules/7.2.0/`：
  - **614 个 `.ko` 被 ZSTD 压缩为 `.ko.zst`**，整个模块目录下共 628 个文件；
  - `depmod` 已运行，生成 `modules.dep`/`.bin`、`modules.alias`/`.bin`、
    `modules.order`、`modules.builtin*`、`modules.softdep`、`modules.symbols*` 等；
  - `build` 与 `source` 符号链接已按 Nura 的做法删除（它们原本指向构建源码树）。
- `/boot/dtbs`：**401 个 DTB**（含 `qcom/sm8250-oneplus-instantnoodlep.dtb`）。
- `/boot/`：`linux.efi`（vmlinuz.efi 的副本）、`vmlinuz`、`Image`、`config-7.2.0`；
- `/usr/share/kernel/postmarketos-qcom-sm8250/kernel.release` → `7.2.0`。

尚需在最终包中：内核 Debian 包的 control/postinst（更新模块、initramfs）、从 stage
复制到目标 rootfs、构造自己的 ramdisk/initramfs。模块树本身已验证。

## 2. Nura 参考 boot.img（只用于格式解析）

提取自 Nura 仓库里校验通过的有效安装 zip；文件放在 `.work/nura-valid-ref/`
（不入 Git）。`abootimg -i` + `unpack_bootimg --format info` 的结果：

- 文件大小 **29,659,136 B**；`ANDROID!` boot image **header v2**；
- page size **4096**；header size **1660**；
- kernel：**15,208,655 B**，load address 0x00008000，gzip 压缩；
- ramdisk：**14,287,234 B**，load address 0x01000000，Zstandard；
- second：0；tags：0x00000100；
- **DTB：148,942 B，dtb address 0x0000000001f00000**；
- `product name` 空、`os version`/patch level 未设置；
- cmdline：
  `quiet splash plymouth.ignore-serial-consoles plymouth.prefer-fbcon clk_ignore_unused
  pd_ignore_unused cma=256M pmos_boot_uuid=1ee3121d-3543-4461-a4d8-6edd76c19618
  pmos_root_uuid=89d1f32b-514d-465e-94a5-39ca88cde79e pmos_rootfsopts=defaults`
  这是 Nura/pmOS 的启动参数和 UUID，**不能用于 Debian 最终镜像**。

可用 `mkbootimg` 参数：
`--header_version 2 --pagesize 0x1000 --base 0 --kernel_offset 0x8000
--ramdisk_offset 0x01000000 --second_offset 0 --tags_offset 0x100
--dtb_offset 0x1f00000 --board ''` + kernel/ramdisk/dtb + cmdline（见上）。

我们的 DTB 与参考 boot 内嵌 DTB 的 SHA-256 **完全一致**：
`e8c10994441fbd25f39eced846fb2f916d0146f5a9c2ab5895792f6a9974785a`。
这说明用 clang19 + olddefconfig 构建的目标设备树与 Nura v2026.11.29 参考的 DTB
逐字节相同（至少 md5/sha 对比一致）。

## 3. boot 打包冒烟（format smoke only）

使用**我们编译的 `vmlinuz`（gzip）** + **我们的目标 DTB** + **参考 pmOS ramdisk**
并按参考 cmdline/header 参数执行 mkbootimg，产出：

- `/mnt/d/Oneplus-debian-phosh/.work/p1/boot-smoke-reframdisk.img`
- 大小 **29,704,192 B**；SHA-256
  `fd2c5863a7119c2a5bc3a46eca7c38a2ec05a78cbfa7fbc1c055920cc2f89f81`
- 用 `unpack_bootimg` 重新解析：header v2、page 4096、kernel load 0x8000、
  ramdisk load 0x01000000、tags 0x100、dtb_addr 0x1f00000、dtb_size 148942，
  所有字段与参考一致；只有 kernel size 因新内核编译结果不同而变。
- 解出的 kernel SHA-256 == 输入的 `7a0fbb83…b44bf`；解出的 dtb SHA-256 ==
  输入 DTB；解出的 ramdisk 与参考 ramdisk 相同。

**限制**：ramdisk 仍是 Nura/pmOS initramfs，cmdline 仍是 pmOS 的
`pmos_boot_uuid/pmos_root_uuid`；它没有 Debian/Ubuntu initramfs，不能启动我们的
rootfs，不应刷到手机。它只证明我们能重建正确的 Android boot v2 结构。
正式 boot.img 需要：基于所选 Ubuntu rootfs 生成 initramfs、确定 rootfs 设备
UUID/root= 或 initramfs 自动查找方案、调整 cmdline，并生成匹配的 dtbo。

## 4. 仍待

- 生成/安装 `dtbo.img`（Nura device 包的 empty DTS → dtbo 272 B 的构建步骤）；
- 生成 Debian/Ubuntu initramfs，替换本冒烟测试的参考 ramdisk；
- 最终 rootfs 合并（当前 Ubuntu chroot 是探针 rootfs，已有源码安装的组件但没
  做干净 packaging/overlay）、boot.img、flash 指南；
- GitHub Actions arm64 实际运行、真机启动。
