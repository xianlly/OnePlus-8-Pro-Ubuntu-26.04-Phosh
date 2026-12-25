# 需要构建/适配的组件

来源：把 [Nura pmaports 补丁](../reference/nura/pmaports-patches) 全部应用到
锁定 pmaports `435205da…` 后的结果。机器可读的版本、源码 commit、APKBUILD 哈希和
补丁数量见 [`config/components.lock.json`](../config/components.lock.json)；
应用后的文件哈希清单见 [`config/pmaports-after-apply.sha256`](../config/pmaports-after-apply.sha256)。

| 组件 | Nura 最终版本 / pkgrel | 补丁数 | 判定 |
|---|---|---:|---|
| linux-postmarketos-qcom-sm8250 | 7.2.0_git20261010 / 113 | 232 | 必须从 Nura 源码 + 补丁构建内核、dtb、模块；目标是产出 boot.img 和内核包 |
| ModemManager | 9999_1.25.95_git20261117 / 0；commit `2c0ecd73…` | 7 | 重建为发行版包；SDX55、MHI、QRTR、QMAP、休眠必需 |
| NetworkManager | 9999_1.58.0 / 4 | 3 | 重建；移动数据/Wi-Fi 跨休眠保持 |
| libcamera | 9999_0.8.0 / 21 | 19 | 重建；5 摄、AF、tuning、PDAF |
| iio-sensor-proxy | 3.9 / 10 | 1 | 重建；SSC 传感器启动时 claim 的自动旋转修复 |
| libfprint | 1.94.100_git20261116 / 2；commit `430e24e5…` | 3 | 重建；Goodix 屏下指纹 |
| hexagonrpcd | 0.5.0 / 3 | 5 | 重建；传感器 DSP / 可写 registry |
| 81voltd | 1.2.0 / 5 | 3 | 重建；IMS Data、VoLTE |
| qsee-supplicant | 0.1.1_git20261116 / 0；commit `36e06680…` | 2 | 重建；QSEE/RPMB |
| usb-signaller | 0.4.3 / 10 | 1 | 重建；USB 角色保持 |
| device-oneplus-instantnoodlep | 7 / 8 | — | 将 deviceinfo、cmdline、首次启动/initramfs 行为移植为发行版集成层 |
| alsa-ucm-conf-oneplus-instantnoodlep | 1 / 5 | — | 将 3 个 UCM 文件安装到所选发行版的 alsa UCM 路径 |
| firmware-oneplus-instantnoodlep | 3 / 2 | — | **不公开再分发厂商固件**；改为从用户手机分区/官方 OTA 安全提取的机制 |
| goodix-fp-overlay | Plasma Mobile addon | — | **不放进 Phosh 目标**；README 说 Phosh 没有指纹解锁，fprintd 仍可用 |

## 来源分类

**从 Nura 的临时 fork 构建（9 个 + 内核）**：
- 上游源码 tag/commit 已在 `components.lock.json`。
- 补丁来自 `reference/nura/pmaports-patches` 应用后的 pmaports 目录。
- `Nura` 的版本号常带 `9999_` 前缀（防 Alpine 升级替换），不是实际上游版本。
- 不能在 Debian/Ubuntu 直接套 Alpine 的 `build()`；需要重写 packaging/build flags，
  但尽量保留同一组上游源码补丁。Alpine/musl 专用改动需要逐条分类。

**设备支持/配置文件**：
- `device-oneplus-instantnoodlep`、UCM 等文件直接来自 Nura 的 pmaports 补丁。
- 需要把 `/etc/init.d`、openrc 等 Alpine 形式改为 systemd 服务；路径改为
  Debian/Ubuntu 标准布局。不能确定行为的文件先记录，不硬造。

**不搬运的**：
- `goodix-fp-overlay`（只用于 Plasma Mobile 的屏幕指纹覆盖层）不作为 Phosh 目标。
- `firmware-oneplus-instantnoodlep` 的专有二进制不提交、不重新分发。
- Nura 的安装 zip / update tar / Waydroid / Magisk 不是构建输入。

## 下次要补的精确信息

在开始真正写 `.deb` packaging 时，每个组件还需记录：

- 上游源码 URL 可达性和归档 SHA-512（Nura APKBUILD 有）或本地缓存 SHA-256；
- Debian/Ubuntu 对应的 Build-Depends 与版本差；
- Nura 补丁在所选发行版版本上的应用结果（干净 → 需适配 → 需升级上游版本）；
- 生成的软件包名、文件清单、依赖关系；
- 哪些 Alpine 补丁只是构建方式/ musl 相关，应丢弃或改写。

以上是 P1 工作，不在 P0 里虚填。
