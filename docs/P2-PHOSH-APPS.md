# P2 Phosh 常用应用安装记录（实机，2026-12-26）

目标：让真机 Phosh 从只有 20 个 desktop 项的最小环境变成可日常使用的手机桌面。
本记录对应当前**实机 rootfs**；`config/p2-candidate.lock.json` 顶部的旧候选镜像 hashes
还不包含这些包（仍需重打包）。

## 安装命令

SSH 到 `mobian@192.168.7.218`（当时的 DHCP 地址；重启会变）后：

```bash
sudo apt-get update            # 中科大 ubuntu-ports resolute 镜像，18.2 MB / 7s
sudo env DEBIAN_FRONTEND=noninteractive apt-get -y \
  -o Dpkg::Options::=--force-confold install \
  phosh-full phosh-phone gnome-terminal nautilus gnome-text-editor \
  gnome-calculator gnome-weather gnome-maps gnome-software loupe papers \
  showtime gnome-music gnome-system-monitor gnome-disk-utility gnome-logs \
  gnome-characters file-roller wl-clipboard
```

结果：`APT_INSTALL_RC=0`，**465 个新包 / 0 个升级 / 0 个删除**，下载 321 MB，
新增磁盘 970 MB；根分区 3.1G 可用（61% used）。desktop 项 **20 → 103**。
被升级的旧版本：无。`phosh`/`phoc` 仍是已构建的 0.54.0-1；元包是 52。

## 安装了什么

- **Phosh 元包**：`phosh-full`、`phosh-phone`、`phosh-core`、`phosh-pim`（依赖）、
  `phosh-games`、`phosh-plugins`、`phosh-tour`、`phosh-wallpapers`、`phosh-mobile-settings`。
- **终端**：`gnome-terminal`（以及 phosh-core 推荐的 `gnome-console`）。
- **文件与文本**：`nautilus`、`gnome-text-editor`、`file-roller`、`wl-clipboard`。
- **PIM**：`gnome-calendar`、`gnome-contacts`（原本已装）、`gnome-clocks`。
- **网络/信息**：`epiphany-browser`（GNOME Web；Firefox/Chromium 的 Ubuntu 包只是
  snap 过渡包，本 rootfs 没装 snap，所以选 epiphany）、`gnome-weather`、`gnome-maps`。
- **媒体**：`loupe` 图片查看器、`papers` PDF 查看器、`showtime` 视频播放器、
  `gnome-music`、`livi`（Phosh 小视频播放器）。
- **系统工具**：`gnome-software`、`gnome-system-monitor`、`gnome-disk-utility`、
  `gnome-logs`、`gnome-characters`、`gnome-usage`。
- 已有：`chatty`、`gnome-calls`（Calls desktop）、`snapshot`（相机）、
  `phosh-mobile-settings`、`iio-sensor-proxy` 等。

## 安装副作用与已修复

1. **gdm3 抢了 display-manager**：安装依赖把 `gdm3`、`gnome-shell`、`ubuntu-session`
   拉进来，并把 `/etc/systemd/system/display-manager.service` 重指向
   `/lib/systemd/system/gdm3.service`。这会让下次启动进 GDM 登录而不是我们的
   greetd 自动 Phosh。
   - 修复：`systemctl disable gdm3.service`；`systemctl enable greetd.service`
     （greetd 的 `[Install] Alias=display-manager.service`）；强制
     `ln -sfn /usr/lib/systemd/system/greetd.service /etc/systemd/system/display-manager.service`；
     `systemctl mask gdm3.service`。
   - 验证：`readlink -f` → `/usr/lib/systemd/system/greetd.service`，
     `greetd enabled`；当前 greetd 仍 active。
   - 第一次重启验证：greetd active、gdm3 inactive/masked，**但** `phosh-core` 推荐的
     `phrog` 装了 `/usr/lib/systemd/system/greetd.service.d/phrog.conf`，把 greetd
     改成 `--config /etc/greetd/phrog.toml`，启动的是 phrog 手机登录 greeter
     （`phoc ... -E gnome-session --session=phrog`），不是原有 mobian 自动 Phosh。
   - 一开始用 `/etc/systemd/system/greetd.service.d/90-oneplus-autologin.conf` 覆盖失败：
     systemd 的 drop-in 按**文件名**排序，90-… 排在 phrog.conf 之前，最后仍是 phrog
     的 ExecStart 生效。改用**同名** `/etc/systemd/system/greetd.service.d/phrog.conf`
     后，`systemctl show greetd.service -p ExecStart` 确认是
     `/usr/sbin/greetd --config /etc/greetd/config.toml`。
   - 再次重启验证成功：greetd active，gdm3 inactive/masked，mobian 自动 Phosh；
     进程为 `phoc ... /usr/share/phosh/phoc.ini -E gnome-session --session=phosh`、
     `/usr/libexec/phosh`、`phosh-tour --run-once` 等；systemd 0 failed。
   - 同名覆盖文件已加入仓库 overlay（`build/device-files/greetd-phrog.conf`）。
2. **initrd 被 apt 触发更新**：某包触发 `update-initramfs -u -k 7.2.0`，
   `/boot/initrd.img-7.2.0` 从原 17,446,047 B 变成 **24,421,053 B gzip cpio**
   （日志：`W: No zstd in /usr/bin:/sbin:/bin, using gzip`）。当前 boot.img 的内嵌 initrd
   未变，所以当前运行不受影响；但**新的 rootfs initrd 未经过启动验证**，未来重建
   boot.img 时要重新打包并注意 zstd/initramfs hooks。
3. apt 还安装了 gnome-shell/ubuntu-session/gdm3 等依赖包（约占前面 970 MB 磁盘）。
   它们的存在本身不冲突，但不要启动 gdm3。
4. 安装没有改 `super`、boot_a/boot_b、dtbo 或 Android b 槽。

## 重启验证结果（2026-12-26）

- 已重启两次：最终 greetd active、gdm3 inactive/masked，自动进入 mobian 的 Phosh
  session；desktop 项仍 103；systemd 0 failed。
- 首次进 Phosh 时 `phosh-tour --run-once` 正在运行（新装的欢迎/介绍），属正常。
- 应用已注册在 desktop database 中；**逐个启动/打开文件仍需用户目视验收**（Files、
  Terminal、Console、Calculator、Clocks、Calendar、Contacts、Maps、Weather、Epiphany、
  Software、Image Viewer、Papers、Showtime、Music、System Monitor 等）。
- 相机拍照（Snapshot）、电话/SMS、移动数据（`ctnet` bearer）、音频、指纹登记、
  休眠等仍按 `P2-HARDWARE-VALIDATION.md` 的待办继续。
- 这些 app 安装目前只存在于实机 rootfs，**不在旧 raw/sparse 镜像里**；下次生成
  candidate 时需把此包清单加入 rootfs 构建（或确认可接受从备份动态安装）。
