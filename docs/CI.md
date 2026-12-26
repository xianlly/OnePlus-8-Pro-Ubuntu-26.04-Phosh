# GitHub Actions 构建工作流

当前情况：仓库还没有配置 GitHub 远程，因此这些 workflow **尚未在 GitHub 上实际跑过**；
本地已实际执行过其对应脚本（P1 的 rootfs 与内核构建记录见相关文档）。
第一次远程运行可能暴露 runner 镜像 clang/mmdebstrap 版本等环境差异，按 CI 日志修。

## 工作流

### 1. `.github/workflows/ci.yml`（push/PR）— 静态检查

- `python3 tests/check_repo.py` 校验 452 个 Nura 参考文件、100 个 pmaports 补丁数量、
  `config/` 元数据与 `components.lock.json` / `base.lock.json` / Ubuntu keyring。
- Python 语法、bash 语法、JSON 可解析性。
- 不构建镜像；不需要 arm64 runner。

### 2. `.github/workflows/build-rootfs.yml`（workflow_dispatch）— Ubuntu/ Debian Phosh rootfs

- `runs-on: ${{ vars.ARM64_RUNNER || 'ubuntu-24.04-arm' }}`；如仓库无 arm64 hosted
  runner 可用，可在 repo variables 定义 `ARM64_RUNNER` 为自有 runner 的标签（例如
  `self-hosted`）。
- 输入：`candidate` = `ubuntu-resolute`（默认，主基线）或 `debian-trixie`。
- 步骤：apt 安装 `mmdebstrap` → `sudo build/p1-rootfs.sh <candidate> phosh` → 上传
  rootfs tar、SHA-256、日志 artifact（名 `phosh-rootfs-<candidate>-<run_number>`）。
- 默认镜像在 GitHub runner 上使用官方 `ports.ubuntu.com` / `deb.debian.org`；
  repo variables `UBUNTU_MIRROR` / `DEBIAN_MIRROR` 可以覆盖。
- 手工触发：仓库 Actions 页面 → build-rootfs → Run workflow → 选 candidate。

### 3. `.github/workflows/build-kernel.yml`（workflow_dispatch 或 `kernel-*` tag）
— Nura 内核

- 步骤：apt 安装 clang/lld/llvm/make/flex/bison/bc/pahole/libssl/libelf/libdw 等；
  curl 下载锁定 kernel tar + pmaports tar；`build/build-kernel.sh` 校验哈希 → 100 个
  pmaports 补丁 → 232 个内核补丁 → olddefconfig → make → modules/dtbs staging；
  上传 `.work/kernel-out/stage-rootfs`、日志、manifest artifact。
- 下载 URL 与 SHA-512/SHA-256 在 workflow 与 `config/kernel-build.lock.json`；
  `build/build-kernel.sh` 会拒绝错误哈希。
- 超时 240 分钟；linux runner 建议 arm64（native）。本地 x86 的 clang 19 交叉
  构建已验证，但 CI runner 的 clang 版本可能不同，`olddefconfig` 会适配并在日志中记录。

## 目前未实现

- 用户态 10 个 Nura fork 的自动化构建/打包 workflow（目前只有手工探针记录与源码）；
  需要整理为 `packaging/` 并加进 CI。
- initramfs、boot.img、dtbo.img 的 CI 产物打包/release 自动化。
- 发布 job：当前 workflow 只上传 Actions artifacts，不创建 GitHub Release。
- 无 secret 使用：没有 WiFi/APN/SSH/账号凭据；这些不能进入仓库。

## 传感器 / OTA 路径约定（2026-12-26 19:08）

- **公开/GitHub 构建保留默认 Nura OTA**：`build/apply-nura-device-overlay.sh`
  的 `ENABLE_OTA_FETCH` 默认是 `1`，会重新 enable
  `oneplus-ota-fetch.service`。公开构建不要传 0，也不要注入本地备份。
  `oneplus-ota-fetch` 需要到 Google 官方 OTA；设计假设 GitHub hosted runner 可达
  Google，但**尚未实际在 GitHub Actions 跑过**。
- 本机离线路径才用 `ENABLE_OTA_FETCH=0` 加
  `build/inject-local-proprietary-data.sh` / `build/inject-local-sensor-data.sh`，
  数据来自用户自己的备份，不入仓库。
- 目前 `.github/workflows/` 仍只有 base rootfs、kernel 和静态检查；还没有把
  build-userland → overlay → finalize → OTA → 8GiB image 串成真正可跑的
  full-candidate/from-zero workflow。v4 仍是 prepared P1 probe rootfs 上重建；
  传感器（v2）、Flathub AppStream（v3，本地代理引导）和相机 camera-spa 0.8
  （v4，用户确认颜色正常）已完成，按用户要求**下一步才**复测 from-zero。
  flathub 的 localhost Range 代理是一次性本地引导，不应成为公开 build 的依赖。

## 运行前检查清单（首次远程）

1. 仓库 public 且 Actions 启用；或设置 `ARM64_RUNNER` 变量指向具备 arm64 的 runner。
2. **Actions → build-rootfs** 先用默认 `ubuntu-resolute` 手动运行，确认 rootfs 可
   在干净 runner 生成；成功后再试 `debian-trixie` 备选。
3. **Actions → build-kernel** 手动运行，检查日志中的 `olddefconfig`、`BUILD_OK`
   和上传的 `build-info.txt`。
4. 把实际 GitHub run URL / artifact 摘要补进 `docs/WORKLOG.md` 与相应结果文档。
