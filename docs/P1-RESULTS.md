# P1 基线可行性实验记录

日期：2026-12-25/26（Asia/Shanghai）。执行环境：WSL Debian 13 x86_64，12 核，
约 6.2 GiB 可用内存，`mmdebstrap 1.5.7`，`qemu-aarch64-static 10.0.13`，内核
`binfmt_misc` 已启用 aarch64。宿主机不是 arm64；chroot 中的 arm64 dpkg 通过
qemu-user 执行。

## 构建脚本

[`build/p1-rootfs.sh`](../build/p1-rootfs.sh)：

```sh
# 普通用户（fallback fakeroot + chrootless）
bash build/p1-rootfs.sh debian-trixie minbase
# root（真实 chroot；本地用 sudo，CI 上 runner 本来就是 root）
sudo bash build/p1-rootfs.sh debian-trixie phosh
```

- 默认镜像：Debian `http://mirrors.ustc.edu.cn/debian/`，
  Ubuntu `http://mirrors.ustc.edu.cn/ubuntu-ports/`；可由 `DEBIAN_MIRROR` /
  `UBUNTU_MIRROR` 覆盖。全部使用 HTTP + APT 的 archive 签名验证（不是跳过签名）。
- 版本：Debian `trixie` 13.8；Ubuntu `resolute` 26.04.1 LTS。
- Phosh 包集合：`config/packages/phosh.list`（Phosh/Phoc/greetd/squeekboard、
  GNOME Calls/Chatty/Contacts/Snapshot、NetworkManager/ModemManager/BlueZ、
  PipeWire/WirePlumber、feedbackd 等）。Phosh profile 启用 Apt recommends。
- Ubuntu 传入 Ubuntu 官方的 `ubuntu-archive-keyring.gpg`（从
  `ubuntu-keyring_2026.08.18_all.deb` 提取，文件与 deb 的 SHA-256 都在
  `config/inputs.lock.json`），并把 `ubuntu-keyring` 安装进 rootfs，保证 boot 后
  apt 仍信任 Ubuntu archive。
- root 模式是真正 chroot，rootfs 维护脚本在 chroot 内跑。非 root 的
  `fakeroot mmdebstrap --mode=chrootless` 仅用于本地验证。

## 运行结果

| 候选 / profile | 结果 | 大小（字节） | SHA-256 | 耗时 | 包数/条目 |
|---|---|---:|---|---:|---|
| debian-trixie / minbase | 成功（root/chroot） | 145,661,440 | `fa5c2c148c0e7302476627f91ef5175d75c2fbd8224a75b7f3f952109476c83b` | 138.6 s | — |
| debian-trixie / phosh | 成功（root/chroot） | 1,895,923,200 | `dc8e35cf6f8524996a2a60dbc0aac43c930d2b245e196fd470d9753a0d1f5178` | 1768.1 s | **856 installed packages, 44,281 tar entries** |
| ubuntu-resolute / minbase | 成功（root/chroot） | 130,147,840 | `1fb29210923cea9c1cf4c5b84e8915d49d5c851d7b5efe95097843caa06ce01a` | 153.0 s | — |
| ubuntu-resolute / phosh | 成功（root/chroot） | 1,770,329,600 | `755a85cbb998c2b1ce3e43fb1463a7ce94fa71ae268e19dbca631f0cfb9a7bbd` | 1672.6 s | **881 installed packages, 45,102 tar entries** |

本地中间的几次失败（不计入结果）：

1. `mmdebstrap --mode=unshare`：缺 `newuidmap`（uidmap 未安装）。
2. 手动 `unshare -Urm` + `--mode=root`：apt 下载/解包能跑，但 gid 映射不足，
   tar/脚本 chown 失败。
3. `--mode=chrootless` 直接运行：部分包 postinst 的 chown 失败。
4. `fakeroot -- mmdebstrap --mode=chrootless`：**成功**（100.6 s），但这是
   weaker 模拟，不是最终构建路径；后来拿到了 sudo，正式结果换用 root chroot。

## Debian trixie Phosh 包实际版本（来自 rootfs 的 dpkg status）

- phosh 0.46.0-3+deb13u1
- phoc 0.46.0-1、greetd 0.10.3-4、phosh-mobile-settings 0.46.0-1
- squeekboard 1.43.1-1
- network-manager 1.52.1-1、modemmanager 1.24.0-1+deb13u1
- pipewire 1.4.2-1、wireplumber 0.5.8-2
- libcamera0.4 0.4.0-7、iio-sensor-proxy 3.7-3
- gnome-calls 48.2-1、chatty 0.8.7-2、gnome-snapshot 48.0.1-1
- systemd 257.13-1~deb13u1

Nura 所需的定制版本（ModemManager 1.25.95_git20261117、libcamera 0.8.0、iio 3.9、
libfprint fork、hexagonrpcd 0.5.0 等）当然**不在**这个 upstream 包集里；这 856 个
包只证明 clean upstream rootfs 可生成，不代表最终镜像。

## Ubuntu resolute Phosh 包实际版本（来自 rootfs 的 dpkg status）

- phosh 0.54.0-1、phoc 0.54.0-1、greetd 0.10.3-5、phosh-mobile-settings 0.53.0-2
- squeekboard 1.43.1-2
- network-manager 1.54.3-2ubuntu3、modemmanager 1.25.95-1ubuntu1
- pipewire 1.6.2-1ubuntu1、wireplumber 0.5.13-1ubuntu1
- libcamera0.7 0.7.0-1ubuntu2、iio-sensor-proxy 3.8-1
- gnome-calls 49.1.1-1ubuntu1、chatty 0.8.9-2、gnome-snapshot 50.0-0ubuntu1
- systemd 259.5-0ubuntu3、ubuntu-keyring 2023.11.28.1build1

## 已证明 / 未证明

**已证明**

- 两个候选的 arm64 minbase rootfs 可从国内 USTC 源干净生成。
- 两个候选的 upstream Phosh 包集合都可以在真实 chroot 中安装（Debian 856、
  Ubuntu 881 packages）；关键包状态为 installed，tar 可完整读取，日志没有命中
  warning/error/failed 行。
- 关键包版本与 madison 查询一致：Debian 的 Phosh 是 0.46、包集更旧；Ubuntu 是
  0.54、ModemManager/libqmi/libcamera 等更接近 Nura 源码年代。
- 两边都尚未安装 Nura 的定制 fork。
- 因为本机是 x86_64+QEMU 用户模拟，这不能替代 arm64 CI runner；需要在 GitHub
  Actions 或 arm64 机器上重放确认。也还没有内核、boot 镜像或任何真机启动测试。

**未证明**

- 任一发行版能否编译 Nura 的用户态 fork（这是基线选定的关键）。
- 内核 7.2.0 + 232 个补丁能否编译/链接、boot。
- 任何硬件功能。

## 下一步

1. 对照两候选的 Build-Depends，搭 `Nura` 关键源码的最小编译测试：
   ModemManager、libcamera、iio-sensor-proxy、libfprint、hexagonrpcd。
2. 基于实际编译/依赖阻塞选择 `config/base.lock.json`。
3. 在 GitHub Actions arm64 上建立相同的 rootfs CI job。
