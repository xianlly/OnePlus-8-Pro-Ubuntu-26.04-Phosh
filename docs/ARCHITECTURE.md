# 架构

## 目标

最终由 GitHub Actions 在干净的 arm64 环境从零构建：

- Debian 或 Ubuntu 的 arm64 Phosh rootfs
- Nura 内核（源码 + 补丁）对应的 boot 镜像与模块
- Debian/Ubuntu 原生包形式的 Nura 用户态硬件支持
- 设备集成文件与首次启动逻辑
- 可直接写入手机的镜像、哈希、软件清单

硬件功能达到 Nura 参考项目当前状态（见 [FEATURE-MATRIX.md](FEATURE-MATRIX.md)）。
构建不依赖手机；手机只用于最后验收。仓库不保存厂商固件、用户数据、凭据。

## 为什么不是“把 Nura rootfs 换个发行版 logo”

Nura 是 Alpine/postmarketOS/musl，构建系统是 `pmbootstrap` + `apk`。它把对
OnePlus 8 Pro 的修复做成了这些层：

1. **内核层**：`linux-postmarketos-qcom-sm8250` 源码 + 200 多个内核补丁。
2. **用户态硬件栈**：Nura 对若干上游项目的临时 fork 或补丁，例如 ModemManager、
   NetworkManager、libcamera、iio-sensor-proxy、libfprint、hexagonrpcd、81voltd、
   qsee-supplicant、usb-signaller。
3. **设备集成层**：systemd/init 服务、udev/modprobe、UCM、传感器脚本、固件提取、
   SIM/GNSS/RFS 辅助程序。

第 1 和第 3 层的逻辑可复用；第 2 层必须对 Debian/Ubuntu 重新打包并验证依赖。
因此架构把“参考”与“产品”严格分开。

## 分层

```text
reference/nura/          Nura 只读参考（字节锁定）
        │
        ├─ 功能矩阵 / 验收判据
        ├─ 内核补丁 + 配置 → 内核构建
        ├─ pmaports 补丁 → 组件清单 → Debian/Ubuntu packaging
        └─ firmware/ sensors/ modem/ fingerprint/ system/ → 设备集成层
                                  │
              Debian 候选      /     Ubuntu 候选
                        (G1 比较后只留一个)
                                  │
    ┌─────────────────────────────┼─────────────────────────────┐
    │ base rootfs                 │ 自建 .deb 矩阵               │
    │ systemd, Phosh, NetworkMgr  │ MM/NM/libcamera/fprint/...   │
    └─────────────────────────────┴─────────────────────────────┘
                                  │
              安装 + 设备集成层 + 首次启动初始化
                                  │
             rootfs + boot.img + dtbo.img + manifest/SHA256
                                  │
        CI 静态验证 → 真机验收 → GitHub Release
```

## 输入锁定

- **Nura 源码**：复制到 `reference/nura/`，`reference/nura-in-scope.sha256`
  逐文件校验。Nura 的发布 zip/update tar 等大二进制只在外部作为行为对照。
- **pmaports**：100 个 Nura pmaports 补丁必须干净应用到固定 commit。当前选
  `435205da…`（2026-10-25；本地三份候选中最新的成功项）。`c5b32a1…`
  是最新上游，但未完成验证，不替代成功项。
- **内核源**：Nura 文档指定的 `sm8250-7.2.0_git20261010` 源码归档。
- **上游源码**：各组件按 Nura APKBUILD 中的 URL + commit/tag 固定；若上游搬走，
  我们用 SHA 校验本地/镜像归档。
- **发行版**：候选 Debian 13.8、Ubuntu 26.04.1 LTS。具体快照/包版本将在 P1
  确定并锁定。

所有锁定的字段见 [`config/inputs.lock.json`](../config/inputs.lock.json)。

## 组件包清单（从已应用补丁的 pmaports 抽取）

需要的**额外**打包/移植（详细版本见 docs/COMPONENTS.md 建立后的内容）：

| 组件 | Nura 版本/提交 | 来源 | 原因 |
|---|---|---|---|
| linux-postmarketos-qcom-sm8250 | 7.2.0_git20261010, pkgrel 113 | gitlab.postmarketos.org `soc/qualcomm-sm8250/linux` | 内核、设备树、驱动 |
| ModemManager | 1.25.95_git20261117, commit `2c0ecd73…` | freedesktop GitLab | SDX55/MHI/QRTR、QMAP、休眠恢复 |
| NetworkManager | 1.58.0 + 3 个补丁 | GitHub | Wi-Fi/移动数据跨休眠保持 |
| libcamera | 0.8.0，含 19+ 补丁 | freedesktop GitLab | 五摄、AF、tuning |
| iio-sensor-proxy | 3.9 + 启动时 claim 补丁 | freedesktop GitLab | 传感器/自动旋转 |
| libfprint | 1.94.100_git20261116, commit `430e24e…` | github.com/wrobelda | Goodix 屏下指纹 |
| hexagonrpcd | 0.5.0 + 4 补丁 + serve-sns 补丁 | GitHub `linux-msm/hexagonrpc` | 传感器 DSP 服务 |
| 81voltd | 1.2.0 + 3 补丁 | gitlab.nura.eco | IMS Data/VoLTE |
| qsee-supplicant | 0.1.1_git20261116, commit `36e0668…` | github.com/wrobelda | QSEE/RPMB |
| usb-signaller | 0.4.3 + 1 补丁 | codeberg.org | USB role |
| goodix-fp-overlay | Plasma-specific | Nura pmaports | **不放进 Phosh 目标**；README 说 Phosh 无指纹登录 |
| 设备/UCM/固件配置 | 由 pmaports 生成 | 见 `reference/nura/pmaports-patches` | 路径/服务/UCM/tuning |

（最终精确清单以 `docs/COMPONENTS.md` 为准；这里只示意已发现的规模。）

**重打包策略**：不为未被 Nura 修改的普通包重复造包；使用发行版官方包。
对于 Nura 的 `temp/*` fork，保留对应上游 commit 和语义补丁，在所选发行版
的 buildroot/chroot 内编译成原生 `.deb`。Alpine 专用的 rc 脚本、APKBUILD 和
isolation 逻辑不移植，改用 systemd 和 Debian 风格路径。只适用于 musl 的补丁
会被标注为 drop/adapt，而不是无脑保留。

## 设备集成层

从 Nura 的 `firmware/`、`sensors/`、`modem/`、`fingerprint/`、`system/` 移植：

- 启动时从**手机本身**的分区安全提取 DSP/modem/video 固件；优先按 Nura 的
  `firmware/dsp-firmware.sh` 逻辑和已知 SHA 校验。
- `oneplus-ota-fetch`：联网后从 OnePlus 官方 OTA 取指纹固件、传感器配置与
  通话音学校准（Nura 文档约 40 MB，有已知哈希）；必须保留哈希检查。
- `setup-sensors.sh`、`slpi-guard`、hexagonrpcd 服务、iio-sensor-proxy override。
- `sdx55-*`、SIM、GNSS、RFS、callaudio、81voltd systemd 服务与 udev。
- QSEE supplicant、`qsee-app-loader@gfp9608`、fprintd。
- 音频 UCM/WirePlumber 配置、相机命名和 modprobe 参数、torch/振动配置。
- qbootctl 标记启动成功。
- 首次启动扩容、machine-id、SSH host key 生成。

**不能照搬的**：Nura 要求 UID 10000、`doas`/`wheel`、`/lib/firmware/updates/postmarketos`
等路径；发行版适配层映射这些路径并保持行为。集成文件里若包含个人参数/Wi-Fi/
APN/密钥，必须换成模板或删除。

## 冻结与交付

- Git 不提交：镜像、内核 tarball、vendor 固件、个人凭据、构建工作目录。
- GitHub Actions 上传 artifact，tag 时生成 GitHub Release。单个附件过大时
  用 `.partNN` 分卷并附重组脚本/校验和。
- 每次 release 附：`manifest.json`（版本/哈希）、包清单、构建日志、内核配置、
  对内核源码的 GPL 合规位置。
- 镜像结构（在 P2 定型后写入 `docs/IMAGE-FORMAT.md`）：rootfs tar/img、boot.img、
  dtbo.img。安装步骤单独写且默认不自动刷机。

## 当前阶段

- 已完成：参考源逐文件锁定；输入哈希；pmaports 三候选验证；Nura 上游一致性
  核对；功能/需求矩阵；静态自检。
- 未完成：发行版包版本对照、候选 rootfs 构建、组件重建、镜像/CI 构建流程、
  真机验证。README 的“当前状态”随门槛推进更新。
