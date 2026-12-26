# P1 内核构建记录：7.2.0_git20261010 + 232 个 Nura 补丁

日期：2026-12-26。状态：**内核源码 + 配置 + 全部补丁已成功编译**；尚未安装模块树、
打包内核、生成 boot.img/dtbo 或启动测试。

## 输入（全部与 Nura APKBUILD 核对）

| 项 | 值 / 哈希 |
|---|---|
| 源码 tar | `linux-sm8250-7.2.0_git20261010.tar.gz`，265,984,302 B |
| 源码 SHA-512 | `05df1589411d2817fecc403402f1dea2c405c5de102bf92e23089e430fc2c623702bd778fbea5b87f70ea02e9eff7f02a7de292f895d47ff40ae88dafdfbab58`（与 APKBUILD 一致） |
| Nura 原始 config | `config-postmarketos-qcom-sm8250.aarch64`，SHA-512 `2464edaf5030e2b34f75a9e3ff4c3648ac18f50d83142cfdac15f1f75fe41a3789c598da8ee468a937416137f14deabef26cc97edc37a5eca3258a582ba0040e`（与 APKBUILD 一致） |
| 补丁 | 232 个，严格按 APKBUILD `source=` 列表顺序；**232/232 clean** |
| patch 顺序清单 SHA-256 | `73219cce6ae13a01bbf4d621301b81310034466c8e1fb7a10df26ea1e06d8fb6` |
| 工作源码树 | WSL ext4 `/home/xiany/oneplus-debian-phosh-work/kernel/linux-7.2.0-postmarketos-qcom-sm8250`（6.5 GB，不入 Git） |

## 编译环境

- 主机：WSL2 Debian 13 **x86_64**，12 核，约 6.7 GiB RAM（6.1 GiB 可用）
- 交叉编译器：`Debian clang version 19.1.7 (3+b1)` + ld.lld 19.1.7 / llvm-*；
  另有 aarch64-linux-gnu-gcc（binutils 交叉配套）
- 其他包：make、flex、bison、bc、pahole 1.30、openssl、libssl-dev、libelf-dev（选择）、
  zstd、lz4、xz-utils、cpio、kmod；apt 源为清华镜像
- Nura 原构建使用 Alpine clang **23.1.3**（从 config 的 `CONFIG_CC_VERSION_TEXT` 可见）。
  我们的主机 clang 更旧，因此运行了 `make ARCH=arm64 LLVM=1 olddefconfig`。

### olddefconfig 的差异（重点）

- **OnePlus 关键驱动选项全部保留**：`REGULATOR_ONEPLUS_INSTANTNOODLEP=y`、
  `VIDEO_IMX471/IMX586/IMX689/GC5035=m`、`VIDEO_LC898128/217XC=m`、
  `DRM_PANEL_SAMSUNG_AMS678UW01=m`、`TEE_QSEECOM=m`、`SND_SOC_QDSP6_Q6VOICE=m`、
  `MHI_BUS_SATELLITE=m`、`INPUT_GOODIX_FP_SPI=m`、`NFC_NXP_NCI=m` 等 13 个符号，
  原配置与最终配置均为 13 个命中。
- `CONFIG_RMNET=m`、`CONFIG_MHI_NET=m`、`CONFIG_QRTR=y`、`CONFIG_QRTR_MHI=m`、
  `CONFIG_QCOM_FASTRPC=y`、`CONFIG_DRM_MSM=y`、`CONFIG_USB_DWC3_QCOM=y`、
  `CONFIG_ATH11K=m`、`CONFIG_QCOM_SMEM=y` 等关键项在最终 `.config` 中仍为原值。
- 真正的移除/变化主要是编译器能力与 Rust 可用性符号：
  `CONFIG_CC_HAS_COUNTED_BY*`、`CONFIG_CC_HAS_ALLOC_TOKEN`、
  `CONFIG_CC_HAS_MULTIDIMENSIONAL_NONSTRING`、`CONFIG_LD_CAN_USE_KEEP_IN_OVERLAY`、
  `CONFIG_RUST*`、`CONFIG_WARN_CONTEXT_ANALYSIS`；
  `CONFIG_ARM64_LSUI=y` / `CONFIG_AS_HAS_LSUI=y` 因 clang 19 不支持 ARMv9.6 LSUI 被去掉了
  （SM8250 本身不使用这个新扩展）。
- 最终较原配置还新增了若干旧配置没写全的 `n` 网络驱动默认值，以及
  `CONFIG_V4L2_CCI=m`、`CONFIG_V4L2_CCI_I2C=m`、`CONFIG_WWAN_DEBUGFS=y` 等新默认。
- 原始 config 保存为 `.config.nura-original`；最终 `.config` SHA-256：
  `e96d210cafa9b5db8a91fb112afabadac2d2a695ef7f353cb3b6fe9f599ebe86`。
  文本 diff 合计 309 行（含重排）；按键值解析后的真正变更见上。
- **风险**：编译环境不是 Nura 的 clang 23.1.3 原版，`ARM64_LSUI` 等少数能力不启用。
  对 SM8250 的主要功能是否完全无影响仍需运行时/真机验证；后续 arm64 CI 可用 Ubuntu
  自带 clang（比主机新）重放。

## 编译命令与结果

```sh
make ARCH=arm64 LLVM=1 -j8 \
  KBUILD_BUILD_VERSION=114-postmarketos-qcom-sm8250 \
  KBUILD_BUILD_USER=pmos KBUILD_BUILD_HOST=postmarketos
```

- 开始 `2026-12-26T00:09:08Z`，成功结束 `2026-12-26T00:38:02Z`，**28 分 54 秒**。
- 日志成功标记：`BUILD_OK end=2026-12-26T00:38:02Z`（`kernel-build.log` 第 8611 行）。
- `kernelrelease`：**7.2.0**；`KBUILD_BUILD_VERSION` 使 version 字符串为
  `#114-postmarketos-qcom-sm8250`（`include/config/kernel.release` 仍是 `7.2.0`）。
- 产物（工作树内，字节/哈希已核）：

| 产物 | 大小 | SHA-256 |
|---|---:|---|
| `arch/arm64/boot/Image` | 45 MB | `9861a6e1474a2cc2979010514ab0fcbc96c767b30d46fe750cf28b50982d1c5b` |
| `arch/arm64/boot/vmlinuz.efi` | 15 MB | `29068dc2c03e8a40c11cc83a1a57e28735b8578f049e6a4c279620e4e1bf22d8` |
| `arch/arm64/boot/vmlinuz` | 15 MB | `7a0fbb83c4799d607a5c1e6371c78313d863ffd0be801106e98889b9017b44bf` |
| `arch/arm64/boot/dts/qcom/sm8250-oneplus-instantnoodlep.dtb` | 146 KB | `e8c10994441fbd25f39eced846fb2f916d0146f5a9c2ab5895792f6a9974785a` |
| modules | **614 个 `.ko`** | 未逐个登记 |

- 一次脚本尾声的 exit 1 是 `find | head` 在 `pipefail` 下的 SIGPIPE，不是 make 失败；
  `BUILD_OK` 与 make 的 0 返回值说明编译成功。正式脚本需避免这种误报。

## 尚未完成（不能声称可启动）

- `make modules_install` 的模块树/压缩安装与 `/lib/modules/7.2.0`、`depmod` 闭环；
- 生成内核 Debian 包、复制 `vmlinuz.efi`/dtbs 到软件包；
- 生成/验证 `boot.img` 与 `dtbo.img`（还未选择/打包 rootfs initramfs）；
- 与最终的 Phosh rootfs 组装、首启固件提取/传感器/调制解调器集成；
- 任何真机启动、显示、网络、相机或传感器测试。
