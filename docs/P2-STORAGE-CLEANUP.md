# P2 存储清理（2026-12-27）：保留最终 v6，删除历史/中间调试数据

用户要求更新表单/仓库、保留最新数据、删除历史无用调试数据并释放 C/D 盘。
清理对象都是本轮构建产生的旧候选、中间树、日志和重复副本。当前最新候选是
**v6 from-zero + 待机耗电修复**（见 [P2-STANDBY-POWER.md](P2-STANDBY-POWER.md)）。

## 空间结果（Windows 逻辑盘）

| 盘 | 清理前可用 | 清理后可用 | 释放 |
|---|---:|---:|---:|
| C: | 46.17 GB | **51.68 GB** | **约 5.51 GB** |
| D: | 6.74 GB | **50.40 GB** | **约 43.66 GB** |

D 盘的释放来自三部分：删除旧 WSL 构建树约 58.5 GiB（WSL workspace 59GB → 524MB），
在 WSL 内 `fstrim -av` 并在 `wsl --shutdown` 后由 sparse VHDX 回收空块；删除
`D:\Oneplus-debian-phosh\.work` 中 650 个旧日志/脚本/缓存条目（**0.885GB**，只保留
必要输入）。C 盘释放来自删除重复的最终 v6 副本目录
`C:\Users\xiany\OnePlus8Pro-Phosh-v6-artifacts`（7 文件，删除前逐文件与 D 盘比较
SHA-256 相等）。C/D 剩余量按 Windows `Get-PSDrive` 读取；WSL VHDX 逻辑大小仍是
约 147.68GB，但稀疏文件占用的宿主块已回收。

## 保留的最新数据（唯一交付副本在 D 盘）

`D:\Oneplus-debian-phosh\out\from-zero\`：

| 文件 | 大小（bytes） | SHA-256 |
|---|---:|---|
| `ubuntu-resolute-phosh.img.zst` | 1,554,417,500 | `321d109c9f63912d5955d87443d496be9f4237f05448c84e1b8db8b5856d4cd1` |
| `ubuntu-resolute-phosh.sparse.img`（已刷 v6） | 4,354,352,000 | `8dbd24552ca791d69165b423ea2ad451112de48ac3264e6f4df8ecf56be70add` |
| `boot.img`（未变，Switch to Phosh 2.1 匹配） | 41,115,648 | `547fc213f245f79576c177044e6a43307559c4c28d7db9da67773403c410e7d7` |
| `dtbo.img`（未刷） | 272 | `78af8503128b8a1bbaffa11dad0853085b81a4f59da4c30fbc67cb206e9bb668` |
| `e2fsck.log`、`BUILD-INFO.txt`、`SHA256SUMS` | small | 保留；SHA256SUMS 已改为只列实际保留文件的相对路径 |

- **WSL 原始 raw 镜像已删除**（8GiB，随 `from-zero/images` 一起删）。保留的 zstd
  在清理前用 `/usr/bin/zstd -dc … | sha256sum` 验证，解压结果正是 raw SHA-256
  `5997222b501a261c387d73766da3d20cde1605a0373a7da95fd58957abc16bc7`（8,589,934,592B）。
  需要 raw 时：`zstd -d out/from-zero/ubuntu-resolute-phosh.img.zst -o ubuntu-resolute-phosh.img`
  并核对上面的 hash。`SHA256SUMS` 不再列 raw（该文件已不在 D 盘）。
- WSL `from-zero/nura-firmware`（273MB）：已提取的 Nura 专有 firmware 树（本地重建输入，未入 Git）。
- WSL `from-zero/flatpak-state`（110MB）：从旧 `p2-clean/rootfs/var/lib/flatpak` 复制出来保留的
  AppStream/Flatpak seed；以后 `FLATPAK_STATE_DIR` 应指向这里，而不是已删除的 p2-clean。
- WSL `from-zero/kernel-out`（142MB）：v6 使用的内核 staging；`rootfs-state/` markers 很小也保留。
- WSL `p92-local-wifi`（8KB）：本地 WiFi profile 备份。
- D 盘 `.work/src`（约451MB）：已验证的用户态源码准备树（重建 source cache；不入 Git）。
- D 盘 `.work/android-vendor-config`（7.8MB）与 `.work/p92-local-sensors`（2MB）：本地 ODM/传感器注入输入。
- C 盘 `C:\Users\xiany\Desktop\oneplus8pro-debian\backup-phone-20261210\op8p-backup\phone-firmware.tar`：
  用户手机 firmware 备份（本地重建/voicecal/TA 输入），**未触碰**。
- D 盘 `D:\oneplus8pro-snapshots`（27.6GB）：旧项目/旧候选参考快照，**不是本仓库临时目录，未删除**。
  若还要进一步释放，可另确认是否删除它。

## 已删除（历史/中间/调试）

### WSL `/home/xiany/oneplus-debian-phosh-work`（59GB → 524MB）

- `from-zero/images`（9.7GB，v6 raw/zst/sparse 的 WSL 副本；D 盘已有最终 zst/sparse/boot 等，
  raw 可由 zstd 还原）；`from-zero/rootfs`（4.3GB 构建根树）；`from-zero/kernel-work`（6.7GB
  内核源码/编译树）；`from-zero/p1`（3.0GB mmdebstrap tar 缓存）；`from-zero/libssc-restore`（2.6MB）；
  `from-zero/nura-p2-root.ext4`（1.33GB 提取固件用中间盘）；`from-zero/nura-fw-rdump.log`。
- 旧候选 `p2-clean`（14GB：v4 rootfs + v4 images）；旧 `p1`（8.5GB：trixie/resolute 旧解包树）；
  旧 `kernel`（6.7GB）；`kernel-ci-test`（1.9GB）；`kernel-out-test`（0.3MB）；
  `nura-rootfs.raw.img`（1.84GB）与 `nura-rootfs.sparse.img`（1.01GB）——Nura firmware 已保留在
  `from-zero/nura-firmware`，旧 raw/sparse 安装盘副本不再需要。
- 这些是旧候选镜像、编译中间树/缓存/日志，不属于最新 v6 交付物。重建内核或 P1 需要按
  lock 的 URL/哈希重新跑 `build/p1-rootfs.sh` / `build/build-kernel.sh`（输入锁/补丁仍在 Git）。

### D 盘 `.work`（1.274GB → 约0.46GB）

删除 650 个旧脚本/日志/小参考树（`p98_*`/`p99_*` 全部、旧 `nura-install-ref`294MB、
`pmaports`284MB、`p1`184MB、`nura-valid-ref`28MB、旧 `pipewire-*`、`stevia`、
`debug-boot1-journal`16MB 等）。保留的三个目录见上；本轮证据已收进文档/lock/提交，不再依赖这些日志。

### C 盘

删除 `C:\Users\xiany\OnePlus8Pro-Phosh-v6-artifacts` 整个重复副本目录（5.54GB）。删除前
`boot.img`、`dtbo.img`、`BUILD-INFO.txt`、`SHA256SUMS`、`e2fsck.log`、zst、sparse 七个文件
逐一与 D 盘 `out/from-zero` 同名文件 SHA-256 相等；之后只保留 D 盘那一份。

## 清理后核对

- D 盘实际保留物 SHA-256 仍与 v6 最终记录一致（zst `321d109c…`、sparse `8dbd2455…`、
  boot `547fc213…`、dtbo `78af…`）。
- `out/from-zero/SHA256SUMS` 本次清理后重写为相对路径并覆盖 zst/sparse/boot/dtbo 四个实际保留文件。
- 旧版本 v4/v5 的构建产物已不再保留；其 hashes 和验证历史仍在
  `config/p2-candidate.lock.json` 的 `previous_clean_candidate_v4` / `previous_clean_candidate_v5`
  以及 docs 里。当前只有最终 v6 交付副本。
- commit 见仓库 `git log`（清理记录 docs/lock/README/WORKLOG）。清理未修改手机上的 v6。
