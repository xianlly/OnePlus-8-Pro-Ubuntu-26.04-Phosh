# 基线候选：Debian 与 Ubuntu

**历史观察（2026-12-25，当时尚未决定）；最终决定见 [BASE-DECISION.md](BASE-DECISION.md)：
Ubuntu resolute 为主基线，Debian trixie 为已验证备选。** 通过 Debian/Ubuntu 的 madison 接口查询
arm64 源/二进制包版本；未经本仓库构建验证。原始响应快照在
[`config/base-candidates.observed.json`](../config/base-candidates.observed.json)，
可用 [`scripts/probe_distro_versions.py`](../scripts/probe_distro_versions.py) 复查。

| 候选 | 当前 release | suite/codename |
|---|---|---|
| Debian | 13.8，2026-11-21 发布 | `trixie` |
| Ubuntu | 26.04.1 LTS | `resolute` (Resolute Raccoon) |

## 关键包版本观察

| 组件 | Nura 补丁前版本/规格 | Debian trixie | Ubuntu resolute |
|---|---:|---:|---:|
| Phosh / Phoc | Nura 的 `postmarketos-ui-phosh`（版本随 Nura） | 0.46.0 | 0.54.0 |
| phosh-mobile-settings | — | 0.46.0 | 0.53.0 |
| `greetd` | — | 0.10.3-4 | 0.10.3-5 |
| `squeekboard` | Nura 的键盘修复包 `stevia-schemas` 配套 | 1.43.1-1 | 1.43.1-2 |
| `phosh-osk-stub` | — | 0.46.0-1 | **NOT FOUND**（名字或打包需另查） |
| NetworkManager | 1.58.0 + 3 Nura 补丁 | 1.52.1 | 1.54.3 |
| ModemManager | 1.25.95_git20261117 + 7 Nura 补丁 | 1.24.0 | 1.25.95 |
| libqmi | Nura MM 构建依赖 | 1.36.0 | 1.38.0 |
| libcamera | 0.8.0 + 19 Nura 补丁 | 0.4.0 | 0.7.0 |
| iio-sensor-proxy | 3.9 + 1 Nura 补丁 | 3.7 | 3.8 |
| hexagonrpcd | 0.5.0 + 5 Nura 补丁 | 0.3.2 | 0.4.0 |
| libfprint | 1.94.100_git20261116 + 3 Nura 补丁 | 1.94.9 | 1.95.1+tod1 |
| fprintd | Nura 的 D-Bus 适配 | 1.94.5 | 1.94.5 |
| 81voltd | 1.2.0 + 3 Nura 补丁，**arm64 必需** | 1.0.0；快照里只列 **amd64** | 1.1.0，arm64 |
| usb-signaller | 0.4.3 + 1 Nura 补丁 | NOT FOUND | NOT FOUND |
| `gnome-calls` | Calls 应用 | 48.2 | 49.1.1 |
| `gnome-snapshot` | 相机应用（Nura 的 `snapshot`） | 48.0.1 | 50.0 |
| `qbootctl` | A/B 启动标记 | 0.2.2 | 0.2.2 |
| PipeWire / WirePlumber | Nura 的 PipeWire 音频后端 | 1.4.2 / 0.5.8 | 1.6.2 / 0.5.13 |
| feedbackd | 震动/反馈 | 0.8.2 | 0.8.9 |

“NOT FOUND”只表示按该源包名在 madison 的候选 suite 没查到，不等于上游不存在；
P1 会再核对二进制包名或源码可用性。

## 初步判断（尚未锁基线）

- **Ubuntu 26.04.1 LTS 的起点更接近 Nura 源码年代**：Phosh 0.54、ModemManager
  1.25.95、libqmi 1.38、libcamera 0.7、libfprint 1.95；Debian trixie 更旧。
  Debian 的 `81voltd` 查询只列 amd64，Ubuntu 的列 arm64（但 Nura 的 1.2.0 fork
  两边都要自己构建）。
- **不能只按版本号选**：两个候选都必须重建 Nura 的 libcamera 0.8.0、
  iio-sensor-proxy 3.9、hexagonrpcd 0.5.0、libfprint fork、ModemManager fork；
  版本接近只意味着 Build-Depends/API 可能少改一些。还要看 arm64 构建工具链、
  Phosh、systemd 以及 QCSA/GLib 等依赖能否满足。
- 因此执行 **P1 双候选最小实验**：生成最小 arm64 rootfs（Phosh 可安装）、尝试
  编译最关键的 Nura 组件；记录阻塞数量和类型。结论写入 `config/base.lock.json`。
  未完成前，工作流不把任一发行版写死。

## P1 必须记录的最小数据

对每个候选：

- rootfs：生成器/工具版本、包集合、镜像大小；
- `phosh`/`phoc` 是否可装，`phosh --version` 或软件包版本；
- 重要依赖：`libqmi-glib-dev`、`libqrtr-glib-dev`、`libmbim-glib-dev`、`libgudev-1.0-dev`、
  GLib、Mesa、Wayland、PipeWire 开发包等；
- Nura 关键组件源码编译结果与首个失败原因（依赖、API 改变、编译错误、打包问题）；
- 是否必须替换基础库或额外 backport（这是选择基线时权重最大的成本）；
- 能否在不构建全部相机/指纹的前提下，先跑通内核 + 桌面 + 网络。

## 用到的查询

- Debian：<https://qa.debian.org/madison.php>
- Ubuntu：<https://people.canonical.com/~ubuntu-archive/madison.cgi>
- 上游发布版本确认：<https://deb.debian.org/debian/dists/trixie/Release>、
  <https://changelogs.ubuntu.com/meta-release-lts>、<https://releases.ubuntu.com/>。

这是外部规划数据，不是构建输入；每次锁版本前重新核对并由构建脚本验证。
