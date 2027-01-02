# OnePlus 8 Pro · Ubuntu 26.04 LTS / Phosh

**简体中文** · [English](README.en.md)

独立、非官方的 OnePlus 8 Pro（`instantnoodlep`）源码构建项目：把 **Ubuntu 26.04 LTS
（resolute） + Phosh**、适配的 Linux 内核与 `boot.img` 放到这部手机上运行，并保留
原机的 Android ColorOS 作为另一个启动槽。设备适配大量参考 Nura 的非官方移植；本项目
和 OnePlus、Nura 项目均无关联，也不受它们支持。

> [!WARNING]
> **实验性、高风险、无保修。** 只适合已经解锁 bootloader、已备份数据、并且已经拥有专用
> `debian` 分区的 `instantnoodlep`。刷机会清掉该分区原内容；本文不提供从原厂 ColorOS
> 创建分区的已验证步骤。**不要把 Nura 上游的 `fastboot flash super ...` 流程套用到
> 这个项目的镜像上**，那会覆盖 Android。请先读下面的[适用范围](#适用范围与前置条件)和
> [已知限制](#已知限制与后续工作)。

## 项目状态（2027-01-02）

| 项目 | 现状 |
|---|---|
| 真机验证基线 | 本地 from-zero **v6**。基线机器是 OnePlus 8 Pro **IN2020（CN）**，ColorOS `13.1.0.190(CN01)` + Magisk 在 Android **slot b**，Ubuntu 26.04 LTS resolute + Phosh 在 **slot a**；面板为 Samsung **AMS678UW01**。 |
| GitHub Actions | `build-release` 第十一次 run [53251298739](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/53251298739)（提交 `13c0dd7`，`publish=true`）**全步骤成功**，由独立 `publish` job **创建公开预发布 [v0.1.0-rc.1](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/releases/tag/v0.1.0-rc.1)**。第十次 artifact-only run（[53244101313](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/53244101313)）也已全步骤成功；第十一次在 runner 上再次从源码构建，publish job 下载本轮 artifact、重验 SHA-256 后发布 4 个附件。**新镜像尚未真机刷写验收。** 逐轮记录见 [docs/CI.md](docs/CI.md)。 |
| 本 README 的镜像 | 下文刷入步骤、目标布局和首次启动要求来自已有真机验证；**没有声称某个新的 GitHub Actions 产物已真机验证**。新镜像会在当前 `main` 上重新编译，仍需首次实机验收。 |

已有真机记录见[功能验收矩阵](docs/FEATURE-MATRIX.md)、[v6 项目收尾记录](docs/PROJECT-CLOSURE.md)
和 [from-zero 构建记录](docs/P2-FROM-ZERO.md)。历史 v6 本地镜像不是这个工作流的产物，
也没有作为本仓库的 Release 上传；公开的 `v0.1.0-rc.1` 是由 Actions runner 源码构建的产物。

## 下载

当前公开预发布：**[v0.1.0-rc.1](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/releases/tag/v0.1.0-rc.1)**
（由 `github-actions[bot]` 于 2027-01-02 创建；`prerelease=true`，不是稳定版）。完整
发布列表见 [GitHub Releases](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/releases)。
它由第十一次 `build-release` run 在 runner 上从源码构建、由其 publish job 发布；
也可按[从源码构建与发布](#从源码构建与发布)手动生成后续候选。

`v0.1.0-rc.1` 的 4 个附件：

| 附件 | 大小（bytes） | 用途 |
|---|---:|---|
| `ubuntu-resolute-phosh.sparse.img.zst` | 1,495,744,648 | **zstd 压缩的 Android sparse rootfs 镜像**。校验后解压，再用 `fastboot flash debian` 刷入。它包含 Ubuntu/Phosh 系统，不是 Android 的 `super` 镜像。SHA-256 `00e00369c2cb411e4d7737687c1cefb12b0a6744000ad80826105487874532ec`。 |
| `boot.img` | 41,594,880 | Ubuntu 内核、DTB 和 initramfs；刷到 `boot_a`。SHA-256 `a403bd6a5c49ba553aeb2eccc5a652828a18c730eca7b4c8a8551eeac6ef0df1`。 |
| `SHA256SUMS` | 259 | 上面系统压缩包、`boot.img` 和 `BUILD-INFO.txt` 的 SHA-256。 |
| `BUILD-INFO.txt` | 1,378 | 构建来源（commit `13c0dd7…`）、输入的哈希及发布边界说明。SHA-256 `647cc691d9723fa03d25300e47b392e5d543340eb036fade35f4c68bf32f7426`。 |

Release **故意不包含** `dtbo.img` 或 Switch to Phosh APK，也不包含本地构建的旧 v6 镜像。
GitHub 要求 Release 每个附件小于 2 GiB（[官方说明](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases#storage-and-bandwidth-quotas)）；
未压缩的 8 GiB ext4 raw 镜像和 4 GiB 以上的 sparse 镜像都不适合直接当附件，所以发布的是
**压缩的 sparse 镜像**。Release 正文会给出当次下载、校验和解压步骤。

## 分区教程（单独文档）

主 README 的刷机步骤**假设手机已有一个专用的 `debian` ext4 分区**（验证机为 80 GiB，
节点 `/dev/block/by-name/debian`，一般为 `/dev/sda23`）。如何从原厂 ColorOS 创建这个
分区、如何备份原分区表是另一篇独立教程，不在本页展开：

**入口 → [分区教程（独立文档，暂为占位）](docs/PARTITIONING.md)**

该文档目前明确标记为**尚未编写/未验证**，请不要按猜测执行分区、`dd` 写 GPT 或
`sgdisk`/`parted` 命令。还没有 `debian` 分区的手机**现在不要开始刷入**。

## 适用范围与前置条件

只在下面这个基线范围内有真机证据：

- **设备**：OnePlus 8 Pro，代号 `instantnoodlep`，实测型号 **IN2020（CN）**。
  IN2023 等其它销售版本没有在本项目复测。面板必须是 Samsung **AMS678UW01**；其它面板
  Nura 上游也提示可能黑屏，本项目未验证。仅“同样是 8 Pro”不构成保证。
- **Bootloader 已解锁**：解锁会清空手机全部数据。本文不把解锁命令列为已验证步骤；请自行
  确认设备、数据备份和风险。bootloader 仍锁定时停止。
- **已有专用 `debian` 分区**：baseline 为 80 GiB 的 ext4；系统镜像本身初始 ext4 只有
  8 GiB，刷后必须在线扩容。没有此分区请先看[分区教程占位](docs/PARTITIONING.md)，当前
  没有可照抄的公开创建流程。
- **双系统基线**：Android ColorOS `13.1.0.190(CN01)` + Magisk 从 **slot b** 启动；
  Ubuntu Phosh 从 **slot a** 启动。这个组合是切换实验和 `Switch to Phosh` 预检的前提。
  `super`、`boot_b`、`dtbo_a`、`dtbo_b`、`userdata`、`persist` 和 GPT 都不应被本流程改动。
- **电脑工具**：Android platform-tools 的 `fastboot`、能传数据的 USB 线；若要用 USB 网络
  登录，Windows 可能还需要 *UsbNcm Host Device* 驱动。使用前备份个人数据，机器保持足够电量。
- **分区布局警告**：Nura 上游自己的安装说明会刷 `dtbo_a`、`boot_a` 并把 rootfs 刷进
  `super`。**那些命令不是本项目的方法**；本项目保留 `super` 给 Android，使用独立的
  `debian` 分区，并且不发布、不要求刷 `dtbo`。

## 刷入步骤（仅已有 `debian` 分区）

以下顺序在本地 v6 基线真机通过：先刷 `debian`，再刷 `boot_a`，设为 a 槽后重启。
对新的 Actions 产物，第一次刷机仍请按[已知限制](#已知限制与后续工作)先验收。

1. **校验并解压系统镜像**。在下载目录（Linux/macOS 或装有 GNU coreutils 的 shell）：

   ```sh
   sha256sum -c SHA256SUMS
   zstd -d -T0 ubuntu-resolute-phosh.sparse.img.zst -o ubuntu-resolute-phosh.sparse.img
   ```

   Windows 可以用 `zstd.exe` 解压，并用 `Get-FileHash -Algorithm SHA256` 对照
   `SHA256SUMS`。解压结果是给 fastboot 用的 **sparse** 镜像 `ubuntu-resolute-phosh.sparse.img`，
   不需要再转 raw。

2. **进入 bootloader**。在已运行的 Phosh 里：

   ```sh
   systemctl --reboot-argument=bootloader reboot
   ```

   已关机时 Nura 参考步骤是按住 **音量上 + 音量下 + 电源** 约十秒。电脑上先确认
   `fastboot devices` 能看到设备；`fastboot getvar current-slot` 可用于确认槽位。

3. **只写这两处**：

   ```sh
   fastboot -S 128M flash debian ubuntu-resolute-phosh.sparse.img
   fastboot flash boot_a boot.img
   fastboot set_active a
   fastboot reboot
   ```

   `-S 128M` 是 v6 最终成功使用的分块大小（v6 曾在 `-S 256M` 时遇到一次端点挂起，改用
   128M 后完整刷完）；仍卡住时先换线/换 USB 口并重新进 bootloader，不要改成乱写其它分区。
   以上步骤已验证为**只写 `debian` 和 `boot_a`**：不要执行 `fastboot flash super ...`，
   不要刷 `dtbo`/`dtbo_a`/`dtbo_b`、`boot_b`、`userdata`、`persist`，也不要动 GPT。

## 首次启动、登录与改密码

- 首次启动后进入 Phosh。**本仓库 Actions release 工作流的初始账号是 `mobian`，初始密码是
  `1234`**（沿用 Nura release 的公开默认密码约定）。它是公开密码，不是秘密。锁屏和
  `sudo` 使用同一账号密码；**首次登录后立刻打开终端或 SSH 运行 `passwd` 修改**。
- **USB 网络 / SSH**：连 USB 后，手机侧 `usb0` 地址是 `172.16.42.1`，电脑通过 NCM DHCP
  得到 `172.16.42.2`；可先运行 `ssh mobian@172.16.42.1`，密码 `1234`，然后 `passwd`。
  Windows 若没有自动出现网卡，可在设备管理器给设备选择 *UsbNcm Host Device* 驱动；
  排查见 [USB 网络记录](docs/P2-USB-NETWORK.md)。
- **立即扩容 ext4**：刷入的 rootfs 只有 8 GiB，但 `debian` 分区有 80 GiB。第一次启动后运行：

  ```sh
  sudo resize2fs /dev/disk/by-partlabel/debian
  df -h /
  ```

  成功后根文件系统应接近 79 GiB 可用。每次重新刷入 rootfs 后都要再做一次；此操作只扩
  ext4 元数据，**不改 GPT**。证据见[根分区扩容记录](docs/P2-ROOTFS-GROW.md)。
- 镜像**不含** WiFi 密码、APN、SSH 密钥或个人数据。在 Setting/网络设置中自己连 WiFi；
  移动数据 APN 按运营商填写。公开构建保留 `ENABLE_OTA_FETCH=1`：首次联网后由
  `oneplus-ota-fetch.service` 获取部分额外固件/传感器/通话校准数据；这条公开联网路径
  还没有在全新 Actions 构建上做端到端验证。
- 全新 from-zero 镜像不预装 Waydroid；历史上 Waydroid 是在 live rootfs 另行安装的，不在
  本发布链的交付物里。完整硬件验收范围和未复测项看[功能验收矩阵](docs/FEATURE-MATRIX.md)。

## 双系统、切换与回滚

**本项目不是 Nura 的 `super` 根文件系统布局。** 验证机的布局如下；启动槽 a/b 与系统
镜像存放位置是两件事：

| 位置 | 内容 | 标准流程是否写入 |
|---|---|---|
| slot a / `boot_a` | Ubuntu 26.04 + Phosh 的引导镜像 | 刷 `boot.img` |
| slot b / `boot_b` | 原机 ColorOS 的 Android 引导镜像 | **不写** |
| 独立 `debian` ext4 分区 | Ubuntu rootfs（`/dev/block/by-name/debian`，基线 `/dev/sda23`） | 刷 rootfs sparse 镜像 |
| `super` | Android 系统；仍归 Android 使用 | **不写** |

### Linux（Phosh） → Android

这条路径在真机上通过，而且只是改 active slot，不重刷分区：

```sh
# 1) 在 Phosh 终端或 SSH 中，让手机重启到 bootloader
systemctl --reboot-argument=bootloader reboot

# 2) 电脑等 fastboot 出现后
fastboot set_active b
fastboot reboot
```

回到 Ubuntu 时仍然用外部 fastboot：先把手机重启进 bootloader，再
`fastboot set_active a`、`fastboot reboot`。**不要使用 `qbootctl -s`**：旧版
`qbootctl 0.2.2-1` 存在写 GPT/XBL/active GUID 的风险，本项目没有启用它。

### Android（ColorOS b） → Ubuntu Phosh a

- `tools/switch-to-linux-android/` 里有单向的 **Switch to Phosh** 源码和构建脚本：在
  ColorOS 上通过 Magisk `su` 调用 ColorOS 的厂商
  `update_engine_client --oplus_switch_slot`，成功后才重启。
- 它每次都在手机上做严格预检：基线 ColorOS/IN2020/虚拟 A/B/电量、`debian` 节点、
  `boot_a` 前 22,831,104 字节的 SHA-256 和 `dtbo_a` 整分区 SHA-256 等。**只要重新编译或
  刷了不同的 `boot_a`/`dtbo_a`，旧 APK 就会按设计拒绝。** 目前源码里的 2.2 预检对应
  维护者旧的真机 `boot.img`，**不能用于本工作流新编出的 boot**；发布 bundle 也**不包含
  APK**。
- 为新镜像提供 Android → Phosh 按钮之前，需要先从已刷机设备读取新的 `boot_a` 前缀和
  `dtbo_a` 哈希，更新预检并重建、真机验证 APK。步骤与边界见
  [切换工具说明](docs/P2-SWITCH-TOOL.md) 和 [工具目录 README](tools/switch-to-linux-android/README.md)。
  在配套 APK 就绪之前，Android 上最稳妥的返回方式仍是重启进 bootloader 后
  `fastboot set_active a`、`fastboot reboot`。

**关于 `dtbo`**：当前生成器产出的 `dtbo.img` 只有 272 字节，**本轮从未刷入真机**；设备的
实际 `dtbo_a` 仍来自旧布局。它不在发布附件里，README 也不要求刷它。若你的手机来自另一
个原厂固件版本，已有 `dtbo_a` 是否能配合新 boot 未经验证。不要为了“试试看”而覆盖它，
否则可能黑屏并破坏切换预检。

## 从源码构建与发布

工作流文件：[`.github/workflows/build-full-candidate.yml`](.github/workflows/build-full-candidate.yml)
（显示名 `build-release`）。仓库不保存、也不从本地上传已构建的镜像。

**手动触发步骤**：GitHub → **Actions** → **build-release** → **Run workflow**。

| 输入 | 含义 |
|---|---|
| `release_tag` | 必填，标签必须以 `v` 加数字开头（例如 `v0.1.0-test`），最长 65 字符。 |
| `publish` | 默认 `false`：只上传 Actions artifact，不创建 Release。 |
| `draft` | 默认 `true`：`publish=true` 时先建 draft Release。 |
| `prerelease` | 默认 `true`：`publish=true` 时先标为预发布。 |

**工作流做什么**

1. 在 ARM64 runner 上安装 ARM64 构建工具，下载锁定版本的
   `linux-sm8250-7.2.0_git20261010.tar.gz` 和
   `pmaports-435205da9604633a7691d3cb9489f3aa89262c82.tar.gz`。
2. 从 Nura 非官方移植仓库的 release `v2026.11.29` 下载
   `oneplus-instantnoodlep-install.zip`（固定 SHA-256），只在 runner 上解包、校验并从 Nura
   rootfs 的 `/usr/lib/firmware` 提取 483 个固件文件（约 273 MB）。这些文件用于补全新
   mmdebstrap rootfs 缺少的 GPU/DSP 等启动必需固件；不会提交到 Git，也不会作为单独附件
   发布。固件提取由 [`build/fetch-nura-firmware.sh`](build/fetch-nura-firmware.sh) 完成。
3. 调用 [`build/p2-from-zero-build.sh`](build/p2-from-zero-build.sh)，在 runner 上重新生成
   P1 rootfs、编译锁定内核、构建和安装 userland、生成 initramfs、`boot.img` 和 ext4
   raw/zstd/sparse。构建环境设置 `MOBIAN_PASSWORD=1234`，所以发布镜像带上面的公开初始密码。
4. [`build/prepare-release-assets.sh`](build/prepare-release-assets.sh) 压缩 sparse 镜像，
   拷贝 `boot.img` 和 `BUILD-INFO.txt`，生成新的 `SHA256SUMS` 与 Release 正文，并检查每个
   附件 < 2 GiB。上传的 artifact 仅来自这个 run 新构建的 `out/release/`。
5. 只有 `publish=true` 才会运行单独的 `publish` job：它用该 run 的 artifact 下载、重新
   `sha256sum -c` 校验，再以 `GITHUB_TOKEN` 创建 Release。构建 job 仅有 `contents: read`；
   发布 job 才临时获得 `contents: write`。若同名 tag 已存在，工作流拒绝继续，不移动 tag。
   `publish=true` 只允许从 `main` 分支触发；其它分支只能构建 artifact。不需要配置 PAT
   或 SSH 密钥。

**Runner 与运行状态**：默认 `runs-on` 是 `ubuntu-24.04-arm`，也可在仓库 Variable 设置
`ARM64_RUNNER` 后使用该标签。2026-12-28 首次 run 的实际日志显示该标准 runner 为
4 vCPU、约 15 GiB 内存，`/dev/root` 为 **145 GB、启动时可用 106 GB**（
[run 日志](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/52302682952)；
它和官方规格页当时列出的 14 GB 不同，以 run 自身报告为准）。这次失败**不是磁盘不足**。
第一次仍请用 `publish=false` 跑通；成功后在本地下载并真机验证，再用 `publish=true`、
`draft=true`、`prerelease=true` 创建预发布。更详细的 CI 状态和运行前清单见
[docs/CI.md](docs/CI.md)。

**公开 Release 的校验**：`v0.1.0-rc.1` 由 `github-actions[bot]` 于 2027-01-02T05:24:56Z
创建，`draft=false`、`prerelease=true`，tag 指向提交 `13c0dd7…`。workflow 的 publish job
已重新 `sha256sum -c` 两个镜像附件并成功创建 Release；GitHub API 的 asset digest 与
公开下载的 `SHA256SUMS` 中三项逐一相同。我还从公开 URL 下载了 `SHA256SUMS`、
`BUILD-INFO.txt`、`boot.img`：`boot.img` 的 SHA-256 为
`a403bd6a…0df1`、魔数 `ANDROID!`；`BUILD-INFO.txt` 的 `git_commit=13c0dd7…` 且注明
初始账号 `mobian/1234`。压缩 rootfs 的 SHA-256
`00e00369…32ec` 同时出现在 `SHA256SUMS` 和 GitHub API digest 中（它的完整 1.50 GB
文件未在此 README 中重新列出结构；第 10 次同流程 artifact 已做完整 zstd/sparse 校验，
见 [docs/CI.md](docs/CI.md)）。**该 Release 是实验性预发布，且这些校验不等于真机刷写
验收**；旧本地 v6 的验证不能当成本次 Release 的真机验证。

## 已知限制与后续工作

- **Actions 发布链已跑通，但新镜像未真机验收**：第十一次 run 的 `publish=true` job
  已创建公开预发布 `v0.1.0-rc.1`，附件哈希经独立核对；它还没有被刷入手机做硬件验收。
  请仍按下面的警告与已知限制行事。
- **分区教程还是占位**：[docs/PARTITIONING.md](docs/PARTITIONING.md) 没有从原厂 ColorOS
  分区/备份/回滚的已验证步骤。当前只适用于已经在维护者基线上有 `debian` 分区的设备。
- **Switch APK 不配套**：现有预检绑定旧 `boot_a`/`dtbo_a`；新 boot 必须重建并验证 APK，
  否则只会拒绝切换。发布工作流目前不生成 APK。
- **`dtbo` 未验证**：不发布，标准流程不刷；不同原厂固件的 `dtbo_a` 兼容性仍未知。
- **公开联网路径**：`ENABLE_OTA_FETCH=1` 的首次启动取数尚未在全新 runner 镜像上端到端
  验证；本地旧 from-zero 验证用了不入库的传感器/语音等备份。
- **镜像不是精简系统**：rootfs 仍包含约 1635 个构建/运行包，未做 slim/拆包；Waydroid 不在
  新镜像中；硬件项目并不都已在每一次新构建上复测，逐项状态见
  [功能验收矩阵](docs/FEATURE-MATRIX.md)。

如果上述任一项让你无法确定是否继续，**先停在 bootloader 之前**；不要凭猜测刷 `super`、
`dtbo` 或改 GPT。

## 致谢与参考文件

特别感谢非官方 Nura 参考仓库
[**darknagel/oneplus-instantnoodlep-nura-unofficial**](https://github.com/darknagel/oneplus-instantnoodlep-nura-unofficial)
的维护者 **darknagel** 及贡献者。本项目的设备适配、Nura 内核与 postmarketOS 构建方法、
内核/用户态补丁、固件与服务配置都大量参考了它；那是一个独立非官方移植，不代表 Nura 项目。
也感谢 **Nura 项目**、其 [OnePlus 8 Pro 官方 wiki](https://wiki.nura.eco/wiki/OnePlus_8_Pro_(oneplus-instantnoodlep))
的维护者和贡献者（Kouling、Simplefluorine、denvit 等），以及 postmarketOS/pmaports、
Mobian、Ubuntu/Debian、GNOME、Phosh、`linux-msm/hexagonrpc`、iio-sensor-proxy、libcamera、
libfprint 等上游项目。

本仓库实际参考或使用的文件/输入（来源和哈希另见 [docs/PROVENANCE.md](docs/PROVENANCE.md)）：

- [`reference/nura/README.md`](reference/nura/README.md)：Nura 非官方移植的设备说明、限制和
  验证声明。字节锁定的参考快照还包含
  [`reference/nura/kernel-patches/`](reference/nura/kernel-patches/)、
  [`reference/nura/pmaports-patches/`](reference/nura/pmaports-patches/)（100 个补丁）、
  [`reference/nura/libcamera-patches/`](reference/nura/libcamera-patches/)、
  [`reference/nura/hexagonrpc-patches/`](reference/nura/hexagonrpc-patches/) 及其它设备
  文档/服务脚本。许可各自保留，见仓库 [LICENSE](LICENSE) 的第三方说明。
- 锁定源码归档 `linux-sm8250-7.2.0_git20261010.tar.gz` 与
  `pmaports-435205da9604633a7691d3cb9489f3aa89262c82.tar.gz`：由工作流下载并校验；
  对应锁文件为 [`config/kernel-build.lock.json`](config/kernel-build.lock.json) 与
  [`config/inputs.lock.json`](config/inputs.lock.json)。不提交大归档。
- Nura release `v2026.11.29` 的 `oneplus-instantnoodlep-install.zip`：工作流只用于提取其
  `/usr/lib/firmware`（483 文件）；下载后先验 SHA-256
  `430ba359…3dfad1ce20`，内部 rootfs 也验 `4d1c718d…9ac4828`。它不属于本仓库的源码或
  发布附件。
- [`build/patches/`](build/patches/)（如 USB-C/AR9271 与相机相关适配补丁）与
  [`build/device-files/`](build/device-files/)（systemd 服务、配置等）；用户态源码固定
  版本在 [`config/userland-sources.lock.json`](config/userland-sources.lock.json) 等
  `config/*.lock.json`。

本仓库新增的脚本和文档按 [MIT License](LICENSE) 发布；`reference/nura/` 以及各第三方
补丁和固件保留原许可证，不因收录而改为 MIT。
