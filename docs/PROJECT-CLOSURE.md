# 项目收尾与维护交接（2026-12-27）

用户确认：**项目目标完成，项目收尾**。最终交付版本是 **v6（from-zero + 待机耗电修复）**；
手机 slot a 上运行的是该 v6 live rootfs（另在线安装了 Waydroid）。之后进入**等待用户
反馈的维护状态**：不主动继续功能开发，用户报告设备问题后再复现、修复、验证并更新仓库。

> **2026-12-27 收尾后的用户追加**：用户随后请求做旧 trixie 项目同类的分辨率切换工具。
> 该单独追加项已实现并真机验证（四模式、缩放、备份恢复、initrd 动态模式加载、
> Switch to Phosh 2.2）。最终 `out/from-zero/boot.img` 已由原 v6 `547fc213…` 重建为
> `720a9e6d…`；sparse/zst rootfs 未重打、仍不含新应用。详见
> [P2-RESOLUTION-SWITCHER.md](P2-RESOLUTION-SWITCHER.md)。收尾边界和其余交付说明仍有效。

## 最终交付在哪里

- **代码、补丁、构建脚本与文档**：本仓库的 `main` 分支；收尾提交见 `git log`。收尾时
  （2026-12-27）没有配置 Git remote；之后已配置公开的 GitHub remote 并推送。
- **镜像产物**：收尾时唯一交付副本为本地 [`out/from-zero/`](../out/from-zero/)（Git 忽略，
  不入库），其中 `out/from-zero/SHA256SUMS` 只列下面四个实际保留文件。**下表是收尾时的
  本地 v6 验证产物，不是 2026-12-28 新增的 GitHub Actions 发布链产物，也没有作为
  Release 上传。** 新发布链见 [README](../README.md) 与 [CI.md](CI.md)。

| 文件（`out/from-zero/`） | 大小（bytes） | SHA-256 |
|---|---:|---|
| `ubuntu-resolute-phosh.img.zst` | 1,554,417,500 | `321d109c9f63912d5955d87443d496be9f4237f05448c84e1b8db8b5856d4cd1` |
| `ubuntu-resolute-phosh.sparse.img` | 4,354,352,000 | `8dbd24552ca791d69165b423ea2ad451112de48ac3264e6f4df8ecf56be70add` |
| `boot.img`（收尾后 AMS678 重建；原 v6 `547fc213…`） | 41,365,504 | `720a9e6da06225fa0f1212c5c41723975585c4c8bb26296fbd8c1c065d268241` |
| `dtbo.img`（未刷） | 272 | `78af8503128b8a1bbaffa11dad0853085b81a4f59da4c30fbc67cb206e9bb668` |

- `out/from-zero/BUILD-INFO.txt`、`e2fsck.log`、`SHA256SUMS` 一并保留。
- WSL raw 8GiB 原件已删；zstd 解压后的 raw SHA-256 为
  `5997222b501a261c387d73766da3d20cde1605a0373a7da95fd58957abc16bc7`。
- 收尾时及收尾后 boot 重建/复制完成后都重新计算了四文件 SHA-256，全部与 `SHA256SUMS` 相等。
- 机器可读最终状态：[`config/p2-candidate.lock.json`](../config/p2-candidate.lock.json)
  （`project_closeout`、`status`、`current_device_state`、`waydroid_local_install`）。

## 最终证据入口

| 文档 | 内容 |
|---|---|
| [P2-STANDBY-POWER.md](P2-STANDBY-POWER.md) | v6 根因、修改、239 秒自动 s2idle 实测、最终刷写与保留 hashes |
| [P2-FROM-ZERO.md](P2-FROM-ZERO.md) | 真正从零构建 v5/v6 的本地链路、两次冷启动与验证 |
| [FEATURE-MATRIX.md](FEATURE-MATRIX.md) | 验收矩阵；通过项与未测/部分通过项仍分开记录 |
| [P2-STORAGE-CLEANUP.md](P2-STORAGE-CLEANUP.md) | 历史清理记录：最终 v6 唯一副本、重建输入与释放空间 |
| [P2-WAYDROID.md](P2-WAYDROID.md) | live v6 上本地镜像安装 Waydroid 1.6.3、截图与限制 |
| [P2-SWITCH-TOOL.md](P2-SWITCH-TOOL.md) | Switch to Phosh 2.2（Android b → Phosh a）当前记录；2.0/2.1 历史保留 |

## 当前设备（live v6）与重刷注意

- 手机运行 **v6 from-zero**（slot a）。rootfs 为 v6 原始 ext4 在线 `resize2fs` 扩到
  79G；安装 Waydroid 并删除暂存后约为 `7.6G used / 72G available`。
- **Waydroid 1.6.3 只安装在 live rootfs，不在 D 盘 v6 镜像里**。重新刷
  `out/from-zero/ubuntu-resolute-phosh.sparse.img` 会丢 Waydroid，且刷后需要重跑
  `resize2fs /dev/sda23` 和 [P2-WAYDROID.md](P2-WAYDROID.md) 的安装步骤。
- 安装验收时实测 `Session: RUNNING`、`Container: RUNNING`，Android 13
  `sys.boot_completed=1`，Android 内 ping/curl 成功，截图见
  [P2-WAYDROID-APPS.png](P2-WAYDROID-APPS.png)。安装后未再做 reboot 复验。
- 相机可行性调查结束、设备空闲后曾读到 `Session: RUNNING / Container: FROZEN`
  （Waydroid 配置 `suspend_action=freeze`）。这是收尾前最后一次观察，未做
  FROZEN → UI 恢复的再次验收；不把它写成持续 RUNNING。
- 收尾后分辨率测试多次重启，最终 `waydroid status` 为 `Session: STOPPED`（手动启动的
  session 不自动重启）。应用/镜像仍在 live rootfs；从 Phosh 应用抽屉打开 Waydroid 即可。
- v6 最终镜像本身无 WiFi profile/GAPPS；VANILLA 无 Google Play 服务。

## Waydroid 相机：不实施，仅调研

用户明确决定**先不做 Waydroid 相机直通**。这是停止项，不是已交付功能：

- 安装验收时 Android `dumpsys media.camera` 为 **0 camera devices**，CameraX 报
  `No available camera can be found`，点相机图标出现“未发现设备上的相机” toast。
- `cameraserver` 与 `camera.provider@2.7-external-service` 在运行，但容器里可见的
  `/dev/video0..15` 是 Qualcomm CAMSS 节点，不是 external provider 可用的 UVC；
  宿主内核也没有 `v4l2loopback` 模块或 `CONFIG_MEDIA_TEST_SUPPORT`。
- 本轮只做了只读调研，结论是将来可另开任务验证“IP 摄像头预览（非系统相机 API）”
  或“v4l2loopback + 移植 ARM 定制 provider（系统级虚拟相机，未实现）”。**没有**安装
  内核模块、改宿主采集链路、改 Waydroid provider/overlay/XML、改镜像或新增 APK；
  临时探针文件已清理，没有把任何相机 PoC 留在手机或仓库。
- 若用户以后重新提出相机需求，按新的独立任务评估，不把本轮调研当作完成。

## 已整理的本地文件

- D 盘最终交付只保留 `out/from-zero`（上表四个镜像 + 元数据）；C 盘重复副本已删除。
- `.work/` 顶层只保留 `src/`、`android-vendor-config/`、`p92-local-sensors/` 三个本地
  重建输入目录；探针脚本、临时日志、旧候选/构建树已删，收尾时清除 Python `__pycache__`。
- 仓库根目录的锁定输入归档保留（内核源码、已验证 pmaports 等）；本地损坏且被
  `config/inputs.lock.json` 明确拒绝的 `oneplus-instantnoodlep-install.zip` 不是输入。
- WSL 保留 `from-zero/{nura-firmware,flatpak-state,kernel-out,rootfs-state}` 与
  `p92-local-wifi`；`D:\oneplus8pro-snapshots` 旧参考快照与 C 盘手机备份未动。
- `.work/`、`out/` 均在 `.gitignore` 中，无法从 Git 重建的专有/本地数据不进入仓库。

## 验收边界（收尾不改变事实）

- v6 待机修复有 live v5 同配置的自动 s2idle **239 秒**实测和最终 v6 冷启动读回
  （wakeup 三个 disabled、策略 900/0）；**没有再做整夜电量实测**，不宣称已量化整夜续航。
- 本地 from-zero 构建与真机验证已完成；GitHub Actions 全量 workflow 未远程运行，
  本地构建使用了不入 Git 的 firmware/sensor/Flatpak seed 等输入。
- 历史 live 验证与 v6 复测范围不同；功能矩阵中仍写“未测/部分通过”的项目没有因
  项目收尾变成通过。用户确认的是本次交付目标与当前版本可交接收束。
- 后续设备问题：反馈现象、大致时间、最近操作/刷机历史；从 v6 与当前 live 状态出发
  定位，修复后重新验证、更新文档和 lock，再提交仓库。
