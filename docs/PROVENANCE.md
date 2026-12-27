# 来源、哈希与使用边界

本文件记录 2026-12-25 P0 盘点时的事实。哈希是输入可信性的一部分；没有校验过的
来源不进入构建。

## 1. Nura 参考仓库

- 本地来源：`C:\Users\xiany\Downloads\oneplus-instantnoodlep-nura-unofficial-main`
- 上游：<https://github.com/darknagel/oneplus-instantnoodlep-nura-unofficial>
- 本地快照没有 `.git`，所以通过 GitHub API 取上游 `main` 最新 commit：
  - commit `246dbe0967e26b9255f3faaa9505f49b4cf98d69`
  - commit date `2026-11-29T22:28:06Z`
  - 用 GitHub `git/trees/<commit>?recursive=1` 与本地逐文件 `git hash-object` 对比：
    **450 个上游 blob，0 缺失，0 字节差异**。
  - 本地多 7 个文件：`SHA256SUMS`、`update.sh`、`oneplus-instantnoodlep-install.zip`、
    `oneplus-instantnoodlep-update.tar`、`Magisk-v31.1.apk`、两个 Waydroid 压缩包。
    前 2 个是发布说明/更新脚本，其余是 release 二进制。它们不属于上游 Git 树。

### 收进本仓库的内容

`reference/nura/` 收录：

- 上游 450 个 git blob（README、docs、各补丁目录、modem/firmware/sensors/
  fingerprint/system/tests）；
- 额外的 `SHA256SUMS` 和 `update.sh`（文本，便于验证发布附件来源）。

共 **452** 个文件，逐文件哈希在
[`reference/nura-in-scope.sha256`](../reference/nura-in-scope.sha256)。该清单自身
SHA-256 是：

```text
3f79b8919a9f526d198461d61e4411754f6f28a12e55b534841de795bc2d0270
```

**没有**收进 Git 的 Nura 发布附件：安装 zip、update tar、Waydroid 压缩包、
Magisk APK。它们在当前阶段不需要；安装 zip 仅作为行为对照。

### Nura 发布附件

Nura 仓库的 `SHA256SUMS` 期望：

```text
430ba359d48bde5e1ebc1d899a8b104064f4cc995be04d5a8993307fbad1ce20  oneplus-instantnoodlep-install.zip
```

在 Nura 仓库中的同名副本上验证通过（大小 606,819,497，`unzip -t` 所有项 OK）。
其内部 `SHA256SUMS` 和三个条目的实测哈希：

```text
7883883bf2a828fdab81010a82c608d4e1f059a356d930764e9adce978c45e8b  boot.img
78af8503128b8a1bbaffa11dad0853085b81a4f59da4c30fbc67cb206e9bb668  dtbo.img
4d1c718d612e52a46c76f106eec02369487716c097d7707521f72bab69ac4828  oneplus-instantnoodlep-rootfs.img
```

**D 盘输入目录中的同名 zip 不同且损坏**：

- 大小同样 606,819,497，但 SHA-256 是
  `f774b256f7cfae27f52067bedb33751a53ee346ae6ac9c63ed2eb5c0d534e194`；
- `unzip -t` 报 `invalid compressed data to inflate ...rootfs.img`；
- 我已把它解到 `.work/nura-install-ref/` 做校验失败记录；**.work 被忽略，不进入
  Git**。这份副本已标记 **UNUSABLE**，不应使用或从它提取文件。

## 2. pmaports 基线

Nura README 的构建步骤是 `pmbootstrap init`、应用补丁，未固定上游 pmaports
快照。本地有三份 pmaports 归档，逐个尝试按序 `git am` 全部 100 个 Nura 补丁：

| 归档 commit | 提交日期 | 尝试结果 | SHA-256 |
|---|---|---|---|
| `435205da9604633a7691d3cb9489f3aa89262c82` | 2026-10-25 | **100/100 成功**；HEAD `5dd739213ba34bcaa06b0de9cfa67869e4855177` | `38bcb8f3…48bad80` |
| `78bc82924b86aeb51879a1a4b5b68f7d7e798ac2` | 2026-10-14 | 0001 失败（firmware APKBUILD 不匹配） | `8237d9cb…211eed` |
| `2116628388ff9e022908899445497221496e17a1` | 2026-10-10 | 0001 失败（firmware + kernel APKBUILD/config 不匹配） | `7eaa4260…4ff8ac1` |

成功基线是**本地三份里最新的一份**，并完整接受当前 Nura 补丁系列。应用后关键
文件哈希在 [`config/pmaports-after-apply.sha256`](../config/pmaports-after-apply.sha256)
（332 个文件，清单 SHA-256 `7ca65687…4d11338d`）。

上游最新 pmaports（2026-12-25 查询）是
`c5b32a12dd6769856a5aba68cb963d4a25cdc06a`（2026-12-25T09:47:59Z）。
从 `gitlab.postmarketos.org` 下载它的归档极慢（约 10 KB/s；300 秒仅 2.6 MB/19 MB），
**尚未完成补丁验证**，所以未替代 435205da。后续网络条件允许时再跑同一套检查。
这不算失败，也不能宣称它支持补丁。

### 补丁系列构成

`reference/nura/pmaports-patches/` 共 100 个 `.patch`：
- 编号有间隔，是 Nura 仓库原样（不是我们漏导出）；
- `ls` 最后一个文件是 `0112-temp-modemmanager-update-to-git20261117-and-stay-ahe.patch`；
- 全部成功应用后才出现这些最终版本：内核 r113、device r8、ModemManager
  `9999_1.25.95_git20261117`、libcamera `9999_0.8.0`、NetworkManager
  `9999_1.58.0` 等。详见 [COMPONENTS.md](COMPONENTS.md)。

## 3. 内核源码

- 本地输入：`linux-sm8250-7.2.0_git20261010.tar.gz`
- 大小：265,984,302 字节
- SHA-256：`993203d3864fae0652171a5075965efa78e21867bc9c4ef05169e858004234a4`
- 解包顶层：`linux-sm8250-7.2.0_git20261010/`
- Nura APKBUILD 中的 tag/上游：`sm8250-7.2.0_git20261010`，
  <https://gitlab.postmarketos.org/soc/qualcomm-sm8250/linux>。
- 该 tar 是**未应用 Nura 补丁的源码**；补丁来自 pmaports 应用后的
  `device/testing/linux-postmarketos-qcom-sm8250/*.patch`（232 个文件）。
- 该本地 tar 还没在 P0 中解包验证编译器兼容性；P2 内核构建时做。

## 4. 其他本地归档

| 文件 | 大小 | SHA-256 | 用途 |
|---|---:|---|---|
| `pmaports-435205…tar.gz` | 19,683,289 | `38bcb8f3…48bad80` | 选定基线 |
| `pmaports-78bc…tar.gz` | 19,675,098 | `8237d9cb…211eed` | 候选失败，仅记录 |
| `pmaports-211662…tar.gz` | 19,631,412 | `7eaa4260…4ff8ac1` | 候选失败，仅记录 |

完整哈希见 [`config/inputs.lock.json`](../config/inputs.lock.json)。

## 5. 数据边界

归入 Git 的是：scripts、packaging、patch 来源（Nura 及后续适配）、配置和文本
文档。绝不入 Git：设备分区、vendor 固件、wifi/APN 密码、SSH/私钥、生成的
rootfs/boot 镜像、本地大 tarball。首次启动脚本从使用者自己的手机读取固件/校准
数据，或从官方 OTA 按哈希下载。有关许可证与署名，参考 Nura README 的 License
段：每个补丁保留所作用项目的许可证；README 说明为 CC0。我们的新增文件在
`LICENSE` 说明；不改变上游各项许可证。

## 6. Waydroid 本地镜像（2026-12-27 安装，未入 Git）

用户指定本地目录
`C:\Users\xiany\Downloads\oneplus-instantnoodlep-nura-unofficial-main` 的两个 Waydroid
release zip，按原样用于 in-vivo 安装，不进入本仓库 Git、也不属于上述 Nura source
manifest：

| 文件 | 大小（B） | 本地计算的 SHA-256 |
|---|---:|---|
| `lineage-20.0-20260927-VANILLA-waydroid_arm64-system.zip` | 912,267,974 | `5fb8179ed4455f45919c5a2bfbfdd1591619295994ad321217f03bb1dcfc53a7` |
| `lineage-20.0-20260927-MAINLINE-waydroid_arm64-vendor.zip` | 147,678,746 | `20a49c11961a5ac7295320f578764eeab3c982b217f1bfde7473adfc22e747ae` |

原目录 `SHA256SUMS` 只列 Nura install/update tar/update.sh，不覆盖这两个 zip；上表为
主机端实测。传上手机后比对相等，`unzip -t` 均 OK；解出
`system.img` sha256 `ba4da288...`、`vendor.img` sha256 `c5371756...`，装到手机
`/etc/waydroid-extra/images` 后供 Waydroid init 离线使用。安装详见
[P2-WAYDROID.md](P2-WAYDROID.md)。
