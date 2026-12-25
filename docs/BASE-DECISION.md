# P1 基线决定

日期：2026-12-26。状态：**主基线 Ubuntu 26.04.1 LTS (`resolute`)；Debian 13.8
(`trixie`) 保留为已验证备选。** 机器可读锁定见
[`config/base.lock.json`](../config/base.lock.json)。

## 决定依据（都是本地实测）

| 检查 | Debian trixie | Ubuntu resolute |
|---|---|---|
| raw arm64 minbase rootfs | 成功 | 成功 |
| upstream Phosh rootfs | 成功，856 包 | 成功，881 包 |
| Phosh / phoc | 0.46 / 0.46 | 0.54 / 0.54 |
| NetworkManager | 1.52.1 | 1.54.3 |
| ModemManager stock | 1.24.0 | 1.25.95 |
| libqmi stock | 1.36.0 | 1.38.0 |
| libcamera stock | 0.4.0 | 0.7.0 |
| iio-sensor-proxy stock | 3.7 | 3.8 |
| hexagonrpcd stock | 0.3.2 | 0.4.0 |
| libfprint stock | 1.94.9 | 1.95.1 |
| libssc 0.4.4 自建+安装 | 成功 | 成功 |
| Nura iio-sensor-proxy 3.9 补丁编译 | 成功 39/39 | 成功 39/39 |
| libqmi main 1.39.1 自建 | 145/145 成功 | 145/145 成功 |
| Nura ModemManager 1.25.95 7 补丁编译 | 自建 libqmi 后 542/542 成功 | 自建 libqmi 后 542/542 成功 |

## 为什么选 Ubuntu

两边**不是**“一个能、一个不能”。真实情况是：

- 两边都必须自建 libssc 0.4.4 与较新的 libqmi（stock 都不够）。
- 两边在补齐这两个依赖后都编过 ModemManager 和 iio。

Ubuntu 胜在**基础软件包时代更接近 Nura 参考年代**：Phosh 0.54、libcamera 0.7、
iio 3.8、hexagonrpcd 0.4、libfprint 1.95 等，比 Debian 13.8 更接近 Nura
（2026-11 源码）。后续还要移植 libcamera 0.8 等更新组件，Ubuntu 起点更近会减少
backport 的表面积。同时它的 stock libqmi 1.38 也仍不够，这一点已写入
`config/transitive-components.lock.json`，不会被“更新一点”掩盖。

Debian 仍然可用：已实际构建 rootfs 并编译过 libssc/iio/libqmi/ModemManager；
它作为 fallback 保留，若后续在 Ubuntu 上遇到不可接受阻塞可以回头。

## 锁定的额外依赖（两个候选共同）

- `libssc` 0.4.4（Codeberg，commit `0cf77b93…`）——来自 Alpine aports，不在
  pmaports 补丁/Nura README 说明的包列表里，但不建它 iio 的 SSC support 不能启用。
- `libqmi` main 1.39.1（commit `1cad4859…`）——stock Debian 1.36 不满足
  `>=1.37.95`；Ubuntu 1.38 的配置能过但缺 `QMI_WDS_PDP_TYPE_NON_IP`（上游注释
  Since 1.40）。探针用 Meson 关闭不需要的 udev/firmware-update/man/introspection
  工具，保留核心 qmi-glib 与 QRTR。

## 未完成 / 复核条件

这是**源码构建可行性选择**，不是完整功能验收。尚未测试 libcamera 0.8.0、libfprint、
hexagonrpcd、81voltd、NetworkManager 补丁，也未做内核/启动/真机验证。如果 Ubuntu
在这些步骤出现“必须替换基础库”的硬阻塞，或 snapshot/包源无法固定，就重新评审，
Debian 的已验证路径仍保留在仓库中。
