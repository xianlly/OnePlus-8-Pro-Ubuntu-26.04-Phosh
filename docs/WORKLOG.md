# 工作日志

只记录已经执行/验证的事，不写预期为事实。

## 2026-12-25 — P0 启动

### 输入盘点

- 列出 `D:\Oneplus-debian-phosh` 根目录 5 个归档并计算 SHA-256：
  - 内核源码 `linux-sm8250-7.2.0_git20261010.tar.gz`（265,984,302 B）：
    `993203d3…4234a4`
  - 三份 pmaports 快照（~19.6 MB each）
  - Nura install zip（606,819,497 B）：`f774b256…34e194` → **损坏**
- 对 `oneplus-instantnoodlep-install.zip` 用 `unzip -t` 验证：
  - D 盘副本：rootfs 项 `invalid compressed data to inflate`；外层哈希不符合 Nura
    `SHA256SUMS`；**已弃用**。
  - Nura 仓库同名副本：外层 hash `430ba359…ad1ce20`，`unzip -t` 全 OK；仅供行为对照。
- 把 Nura 可参考的 452 个文本/补丁/配置源复制到 `reference/nura/`，生成
  `reference/nura-in-scope.sha256`（SHA-256 `3f79b891…c2d0270`）。

### Nura 是否最新

- 本地 Nura 无 `.git`；通过 GitHub API 取 `main` 最新 commit `246dbe0…`。
- 将上游 git tree（450 blob）与本地逐个 `git hash-object`：0 缺失、0 差异；
  本地多 7 个发布附件（不属于上游 Git 树）。
- 因此本地 Nura 源和上游最新主分支一致。

### pmaports 候选核对

- 三份本地 pmaports 归档分别在隔离副本中 `git am` 100 个 Nura 补丁：
  - `435205da…`（2026-10-25）：**100 成功，0 失败**；post-patch HEAD `5dd73921…`
  - `78bc829…`（2026-10-14）：0001 失败
  - `2116628…`（2026-10-10）：0001 失败
- 成功树最终关键版本：kernel `7.2.0_git20261010` r113、device r8、
  ModemManager `9999_1.25.95_git20261117`、libcamera `9999_0.8.0` 等。
- 生成 post-apply 文件哈希 `config/pmaports-after-apply.sha256`（332 项，
  manifest SHA-256 `7ca65687…11338d`）。
- 上游 pmaports 最新（2026-12-25）是 `c5b32a1…`，比成功项新。下载极慢
  （~10 KB/s；curl 两次 300s 超时，仅 ~2.6/19 MB），**未完成验证**。不替换。

### 网络 / 用户协助记录

- WSL 原先把 `github.com` 等解析到 127.0.0.1（Windows hosts 中大量 GitHub 域名
  指向 127.0.0.1）。向用户提问后，用户重新打开 Watt Toolkit 加速。
- Windows 上 `Steam++.Accelerator` 监听 443；WSL 网关为 `172.24.32.1`。在 WSL
  用 `curl --resolve host:443:172.24.32.1 -k` 可以读取 GitHub API（Watt 本机
  MITM 证书；未加入系统信任，仅作 read-only 核对，不写入构建依赖）。
- GitLab postmarketos 正常但下载慢；Debian/Ubuntu 包查询、Codeberg、freedesktop
  GitLab 可达。GitHub Actions 的标准 runner 网络不受本机 hosts 影响。

### 候选基线包版本（arm64 的 madison 快照）

- Debian trixie 13.8：Phosh 0.46、phoc 0.46、MM 1.24.0、libqmi 1.36、
  libcamera 0.4、iio 3.7、hexagonrpcd 0.3.2、libfprint 1.94.9、fprintd 1.94.5、
  nm 1.52.1、pipewire 1.4.2、wireplumber 0.5.8。
- Ubuntu resolute 26.04.1 LTS：Phosh 0.54、phoc 0.54、MM 1.25.95、libqmi 1.38、
  libcamera 0.7、iio 3.8、hexagonrpcd 0.4、libfprint 1.95.1、nm 1.54.3、
  pipewire 1.6.2、wireplumber 0.5.13。
- 两边都缺 `usb-signaller` 的现成包；两边都必须重建 Nura 的 fork 包。
- 观察快照保存为 `config/base-candidates.observed.json`，查询脚本为
  `scripts/probe_distro_versions.py`。**尚未选定基线**。

### 静态检查

- 运行 `python3 tests/check_repo.py --local-inputs`：452 个参考文件校验通过，
  100 个 pmaports 补丁文件符合锁定，两个大归档哈希符合；损坏 zip 匹配记录；
  **OK**。
- 后续：把检查放进 GitHub Actions；准备组件源可达性验证/P1 构建。

### 当前明确的未完成项

- 根据用户要求，“每一步构建过程文字反馈”继续在每轮汇报；
- 上游最新 pmaports 候选验证未完成（网络）；
- 还未写任何构建 rootfs/内核/软件包的实际脚本；
- 还未确定 Debian vs Ubuntu；
- 真机验收无记录。
