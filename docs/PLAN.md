# 构建计划与门槛

状态：**P0 已完成（本地检查通过）；P1 的基线可行性对比已完成并选定主基线
Ubuntu 26.04.1 LTS (`resolute`)，Debian 13.8 为已验证备选。**
详细结果见 [P1-RESULTS.md](P1-RESULTS.md)、[P1-COMPILE-PROBE.md](P1-COMPILE-PROBE.md)
和 [BASE-DECISION.md](BASE-DECISION.md)。全部 Nura 用户态 fork 与内核 7.2.0 +
232 补丁已编译成功（[P1-KERNEL-BUILD.md](P1-KERNEL-BUILD.md)），并已生成 Ubuntu
initramfs 与首个 boot.img 原型（[P1-INITRAMFS-BOOT.md](P1-INITRAMFS-BOOT.md)）；
尚无匹配 UUID 的最终 ext4 rootfs、dtbo 或可启动/真机验证镜像。
所有阶段以可核对的产物和检查为准，不以“写好了脚本”算通过。

## 原则

1. **参考源单一**：本地只使用 `reference/nura/`（来自指定 Nura 快照）和
   `D:\Oneplus-debian-phosh` 的归档。其他历史仓库/设备 rootfs 不进入输入。
2. **构建与硬件验收分离**：CI 可以证明镜像结构/软件依赖正确；传感器、通话、
   相机等只能真机验收。
3. **基线由实际构建决定**：两候选 P1 验证后选 Ubuntu 为主基线；若后续硬阻塞，
   按 `config/base.lock.json` 的复核条件重评，Debian 的已验证路径保留。
4. **不搬运旧结论**：之前设备上的“已验证”、“默认 Debian”、“保留某槽”等一律
   不算本仓库的证据。
5. **不追求超过 Nura**：Nura README 的已知限制保留为目标边界。
6. 每个阶段都留出：输入锁定、脚本、构建产物清单/哈希、检查输出、失败原因。

## P0 — 参考源与仓库骨架（本地已完成）

验收条件：

- [x] Nura 本地副本与上游 `main@246dbe0…` 的源文件一致（450 blobs，0 缺失/差异）；
- [x] `reference/nura/` 是 452 个受控源文件（上游 450 + `SHA256SUMS` + `update.sh`）
      并可由 `reference/nura-in-scope.sha256` 校验；
- [x] Nura 的 100 个 pmaports 补丁对 `435205da…` 全部应用 (100/0)；
      另外两个本地 pmaports 候选失败并记录；
- [x] 内核源归档、各输入归档哈希已登记；
- [x] 损坏的 D 盘 Nura install zip 被识别并禁用（保留有效参考副本哈希）；
- [x] 功能/验收矩阵、架构、来源说明；
- [x] 组件清单（带精确源码 URL/commit/补丁/依赖）与 `tests/check_repo.py` CI；
- [ ] 验证脚本在当前机器和 GitHub Actions 都通过（本地已通过；CI 待推送后验证）。

**下一步**：提交 P0 文件；完成组件锁定 JSON；查询两发行版包版本；搭 CI。

## P1 — 基线可行性对比（已完成到基线选定）

为 Debian 13.8 (`trixie`) 和 Ubuntu 26.04.1 LTS (`resolute`) 各做最小实验：

1. 干净 arm64 rootfs（debootstrap/mmdebstrap 或等价工具）能生成；
2. Phosh 元包可安装（或记录缺少什么）；
3. 核心 Nura 用户态源码能在该发行版工具链/依赖上编译：至少
   ModemManager、libcamera、iio-sensor-proxy、libfprint、hexagonrpcd；
4. 内核构建工具链可用（clang/lld、pahole、python3、dtc 等）；
5. 记录每项：包版本、需要的 build-deps、补丁适配、阻塞、耗时/磁盘估算。

**选择规则**：优先选择能编译最多关键组件、需要最少基础库替换/额外 fork 的
基线；同分时再看 Phosh 版本/工具链可维护性。选择后写入 `config/base.lock.json`，
另一条成为未启用候选。若两者都有不可接受阻塞，停下来报告，不盲目继续。

**实际结果**：两边 rootfs、libssc 0.4.4 + iio 3.9、libqmi 1.39.1 + ModemManager
1.25.95 都编过；两边 stock libqmi 都不够。基于 Phosh 0.54 等基础包更新、更接近
Nura 源码年代，选定 **Ubuntu resolute 为主基线**，Debian 保留为备选。原始证据和
适配点（python3-dev、udev.pc 别名、udevdir、xsltproc、libqmi）均已记录。
libcamera 0.8.0、libfprint fork、hexagonrpcd、81voltd、qsee-supplicant、
usb-signaller、NetworkManager 等全部用户态 fork 已编过；内核 7.2.0 + 232 补丁也
已交叉编译成功（614 个模块）。仍待：modules_install/内核包、boot.img/dtbo、
完整 rootfs 组装、真机启动。

## P2 — 最小可启动镜像

- 内核：Nura 源 + 补丁；编译 `Image`、dtb、模块，产出内核包。
- rootfs：所选发行版 + Phosh + 必需语音/网络组件。
- 设备集成最小集：首启固件提取、sensors、UCM、网络/SSH、qbootctl。
- boot 镜像：按 Nura README 的 A 槽模型（`set_active a`、`dtbo_a`、`boot_a`、
  rootfs）设计；安装说明独立。**是否保留其他系统/使用哪个分区不在本阶段
  假设，需另有干净设备事实才写入。**
- 门槛：可生成完整镜像；在真机上能到 Phosh；显示、触摸、Wi-Fi、SSH 能工作。
- 真机前：镜像/脚本必须通过静态检查与（若可行）`systemd-nspawn` 启动检查。

## P3 — 核心硬件

- 音频（扬声器、3 麦、PipeWire/UCM、通话音）、蓝牙、震动、手电筒。
- 传感器：加速度计、光、距离、指南针、自动旋转（hexagonrpcd + iio）。
- 休眠/唤醒、Wake-on-WLAN、RTC、Modem wake、充电策略、qbootctl。
- 门槛：每项有真机命令与结果，记为“已验证”或“待修”。

## P4 — 移动通信

- ModemManager（MHI/QRTR/QMAP 补丁）、NetworkManager 保持连接补丁。
- 81voltd、SDX55 固件、MHI 加载、SIM、RFS、callaudio、GNSS。
- 门槛：移动数据、SMS、VoLTE/2G 通话、GNSS 真机验证；休眠后保持/恢复。
- 注意：这里涉及的 81voltd 等也是 GPL/上游源码，需记录来源和许可。

## P5 — 完整功能

- libcamera 0.8.0 与全部相机补丁/tuning：五摄取流、AF、OIS、白平衡。
- 硬件视频编解码（Venus/Iris）、ffmpeg/V4L2 补丁如需要。
- libfprint/Goodix、QSEE、`fprintd`、TA 首次联网安装。
- NFC 读取、USB-C DisplayPort、USB host/signaller、USB-C 音频。
- 门槛：对齐 Nura README 的可用状态，不要求超过其限制。

## P6 — 可重复发布

- 固定快照/包版本、源码哈希。
- 两个连续干净构建应产生相同 manifest（允许时间/日志差异，记录原因）。
- GitHub Actions 全绿；发布 rootfs、boot、dtbo、清单、SHA256、SBOM/许可信息。
- 可选的镜像分卷与重组工具、校验脚本。
- 文档含刷机、回退/救援、真机验收记录。

## 首个可执行任务队列（按顺序）

1. 完成 `config/components.lock.json` + `docs/COMPONENTS.md`（本阶段）。
2. 在 WSL/Debian 和 CI 上跑 `tests/check_repo.py` 并修到全绿。
3. 查询 Debian/Ubuntu 候选的关键包版本；写 `docs/BASE-CANDIDATES.md`。
4. 获取/确认上游关键源码可达性（GitHub 本地目前经 Watt 的网关可用但不是持久
   方案；CI 从 GitHub 正常下载，本地脚本不依赖 hosts hack）。
5. 实现最小 arm64 rootfs 脚本并在 P1 跑两基线。
6. 实现内核构建，优先使用 Nura 源码 tar 的本地缓存，哈希不符即停。
7. 之后按 P2–P5 推进，逐项真机验收。

## 需要用户协助的触发条件

遇到以下情况立即向用户发问，不自行绕过：

- 关键源码/资料网络不可达或极慢；
- 需要本机管理员/代理/账号/真实设备状态；
- 需要下载较大（> 数百 MB）的来源或凭据；
- 需要在真机刷写、备份或读取设备分区；
- 任何会改变现有手机/Windows 设置的操作。

已记录的用户协助请求：
1. 2026-12-25：GitHub 被 host 映射到 127.0.0.1 → 用户重启 Watt 加速；
   WSL 仍需走 Windows 网关并容忍 Watt 本机证书，仅作只读核对；不作为构建依赖。
2. 2026-12-25：上游最新 pmaports 下载过慢（~10 KB/s）→ 暂时保留已验证基线，
   不阻塞 P0。
