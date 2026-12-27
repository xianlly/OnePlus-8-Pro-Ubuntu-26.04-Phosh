# Waydroid 本地安装记录（2026-12-27，v6 live）

在 OnePlus 8 Pro 当前运行的 **v6 Ubuntu Phosh（slot a）** 上，用用户指定的本地
Nura 发布目录安装并跑起了 Waydroid。**没有从 Waydroid OTA 下载 system/vendor 镜像**。

> **收尾状态（2026-12-27）**：项目已收尾，Waydroid 安装保留在当前 live v6 rootfs；
> **相机直通不做**（用户决定，仅调研、未实施）。总交接见 [PROJECT-CLOSURE.md](PROJECT-CLOSURE.md)。

- 本地来源：`C:\Users\xiany\Downloads\oneplus-instantnoodlep-nura-unofficial-main`
- 软件：`waydroid 1.6.3`（官方 `https://repo.waydro.id/ resolute main`）、
  `python3-gbinder 1.3.1`、`libgbinder 1.1.45`、`libglibutil 1.0.80`、`lxc 1:6.0.6-1`
- Android 镜像：Nura 本地 **LineageOS 20.0 / Android 13, VANILLA（无 GAPPS）** system +
  **MAINLINE** vendor。下载/本地 zip 均来自该 Nura 目录，镜像安装到
  `/etc/waydroid-extra/images/`（Waydroid `preinstalled_images_paths` 的第一项）。

## 安装验收时的状态（实测）

```text
Session:        RUNNING
Container:      RUNNING
Vendor type:    MAINLINE
IP address:     192.168.240.112
Session user:   mobian(1000)
Wayland display: wayland-0
```

- `waydroid-container.service`: **enabled / active**；`lxc-start` 进程存在。
- `sys.boot_completed=1`；`ro.build.version.release=13`；`ro.product.model=OnePlus 8 Pro`。
- Android `eth0@if13 = 192.168.240.112/24`，网关 `192.168.240.1` ping 通；`8.8.8.8`
  ping 通；Android 内 `curl -I http://example.com` 返回了 Cloudflare HTTP 响应头。
  `1.1.1.1` ICMP 不通是过滤，不是没网。
- 实际截图（Phosh 上 grim 截屏，1440×3168）：
  - [P2-WAYDROID.png](P2-WAYDROID.png)：Android 13 锁屏显示在 Phosh 中。
  - [P2-WAYDROID-APPS.png](P2-WAYDROID-APPS.png)：滑动解锁后的 Android 应用抽屉
    （计算器/浏览器/录音机/日历/设置/时钟/通讯录/图库/文件/相机/音乐）。
    其中出现“未发现设备上的相机，无法启动应用程序”是验证时误点了相机图标；
    Waydroid 没有相机直通，这是预期限制，不影响其余应用。
- 清理临时文件后手机 rootfs：`/dev/sda23 79G，已用 7.6G，可用 72G`；
  `/home/mobian/waydroid-local` 1GB zip 暂存已删除，只保留安装后的
  `/etc/waydroid-extra/images`（2.3GB）。

上述两个 `RUNNING` 是安装验收时的实测。收尾前进行只读相机可行性调查、结束清理后，
设备空闲时最后读到 `Session: RUNNING`、`Container: FROZEN`；`waydroid.cfg` 配置为
`suspend_action=freeze`。没有再验收 FROZEN → 解锁/打开 UI 的恢复，故不写成当前持续
RUNNING；收尾本身没有再改手机上的 Waydroid、镜像或配置。

收尾后为 AMS678 分辨率工具多次重启设备；最终 `waydroid status` 为
`Session: STOPPED`（安装时用 SSH setsid 启动的 session 不会随重启自动拉起，符合
“未做安装后 reboot 复验”的边界）。可从 Phosh 应用抽屉打开 Waydroid 再启动；
这不是卸载或镜像丢失，`waydroid-container.service` 的 enabled 状态未改。

## 本地镜像校验

原目录的 `SHA256SUMS` 只覆盖 Nura install/update tar，**没有覆盖这两个 Waydroid zip**；
所以下面 hash 是本次在主机端计算并核对过的：

| zip | SHA-256 |
|---|---|
| `lineage-20.0-20260927-VANILLA-waydroid_arm64-system.zip`（912,267,974 B，解出 `system.img`） | `5fb8179ed4455f45919c5a2bfbfdd1591619295994ad321217f03bb1dcfc53a7` |
| `lineage-20.0-20260927-MAINLINE-waydroid_arm64-vendor.zip`（147,678,746 B，解出 `vendor.img`） | `20a49c11961a5ac7295320f578764eeab3c982b217f1bfde7473adfc22e747ae` |

传上手机后 `sha256sum` 与本地逐一相等，`unzip -t` 两边均 `No errors detected`。
解出的镜像 SHA-256（手机 `/etc/waydroid-extra/images`）：

```text
ba4da2882999bc09a63eab5f2b02a77cdce13df0b72b98fea58a4d7ccb125f4d  system.img   (~1.9GB)
c5371756f0f97ca56c0d114de14b352eaf926e81c4664d2b3e9862a0ab47642d  vendor.img   (~403MB)
```

## 安装步骤（本次实际执行/已记录）

1. **先扩容 rootfs**：v6 刷入/冷启动后文件系统仍是 8GiB（`df` 7.8G 只有 2.6G 可用），
   执行在线 `resize2fs /dev/sda23` → `79G` 总 / 72G 可用。否则装不下 Waydroid。
2. 添加官方 Waydroid apt 源并托 key：
   `/usr/share/keyrings/waydroid.gpg`、`/etc/apt/sources.list.d/waydroid.list`。
3. `apt-get update && apt-get install -y --no-install-recommends waydroid`。
   实际只装 waydroid + lxc + python3-gbinder/libgbinder/libglibutil 共 7 个包。
4. 由主机用 **USB NCM SSH `172.16.42.1`** 把两个 zip 传到手机
   `/home/mobian/waydroid-local`（WiFi 传 624MB 太慢被取消；USB 几秒完成）。
   在手机重新比对 SHA-256 和 zip 测试后，解压到
   `/etc/waydroid-extra/images/{system.img,vendor.img}`。
5. `waydroid init -f`（rc=0）。因为 `/etc/waydroid-extra/images` 是预装搜索路径，
   `setup_config` 检测到 system/vendor 后设置 `system_ota=None vendor_ota=None`，**不走 OTA 下载**。
   最终 `/var/lib/waydroid/waydroid.cfg` 关键值：
   `arch=arm64, vendor_type=MAINLINE, images_path=/etc/waydroid-extra/images,
   binder=binder, vndbinder=vndbinder, hwbinder=hwbinder, suspend_action=freeze,
   mount_overlays=True, auto_adb=False, binder_protocol=aidl3, system_ota=None, vendor_ota=None`。
6. `systemctl restart waydroid-container`；在 mobian 的 Phosh Wayland 会话以
   `XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
   WAYLAND_DISPLAY=wayland-0 waydroid session start` 常驻启动 session，再执行
   `waydroid show-full-ui`。会话日志：`Android with user 0 is ready`。
7. 截图验证后删除了手机临时 `waydroid-local` zips；为截图 `apt install grim`（15KB 小包），
   不是 Waydroid 依赖。

## 相机直通：停止项（仅调研，未实现）

- 安装验收时 Android `dumpsys media.camera` 报 **0 camera devices**，
  CameraX 日志 `No available camera can be found`；误点相机得到的 toast 是
  “未发现设备上的相机，无法启动应用程序”。
- `cameraserver` 与 `android.hardware.camera.provider@2.7-external-service` 在运行，
  容器能看到 `/dev/video0..15`，但这些是宿主 Qualcomm CAMSS 节点，不是 external
  provider 能枚举的 UVC 摄像设备。宿主内核无 `v4l2loopback` 模块，
  `CONFIG_MEDIA_TEST_SUPPORT` 未开。
- 用户于 2026-12-27 决定**先不做 Waydroid 相机**，项目收尾。本轮只读调研确认了将来
  可另开任务评估的路线（IP 摄像头预览，或 `v4l2loopback` + 移植 ARM 定制 provider），
  **均未实现**。没有安装内核模块/虚拟摄像头，没有改宿主采集、Waydroid provider、
  overlay、external camera XML、boot/kernel 或 rootfs 镜像，也没有新增 APK；临时探针
  已清理。不要将此节当作可用功能或已交付路线。

## 持久化 / 重刷注意事项

- **Waydroid 只安装在当前手机 live v6 rootfs 上；D 盘已交付的 v6 镜像本身不含它。**
  再次刷 `out/from-zero/ubuntu-resolute-phosh.sparse.img` 会丢 Waydroid，需要重跑本文步骤
  （或以后把安装步骤并入 build overlay）。
- `waydroid-container.service` 已 enabled。重启后用户从 Phosh 应用抽屉打开 **Waydroid**
  （`/usr/share/applications/Waydroid.desktop`，Exec=waydroid）即可启动 session/UI；
  本次 session 是通过 SSH 的 setsid 启动的，尚未做安装后 reboot 复验。
- 本次未修改 boot.img/kernel。当前内核满足：`CONFIG_ANDROID_BINDER_IPC=y`、
  `CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"`、PSI/MEMCG/cgroup namespaces 存在；
  **无 binderfs、无 ashmem**。Waydroid session 启动时会自动 `chmod 666` 三个 binder 节点，
 并 probe `memfd` 代替 ashmem；因此可运行（不是依赖 Ubuntu 常见 binderfs）。
- 镜像为 **VANILLA 无 GAPPS**：无 Google Play 服务/商店，侧载 APK 可用（纯本地镜像）。
  若需要 GAPPS 要另用 GAPPS system 镜像重新 init。
- Waydroid **无相机直通**（已决定不实施，见上节）；不要期待 Android 相机/硬件专属传感器完全可用。
  Waydroid 正在运行时也占用内存/CPU，和 v6 待机策略的交互未做长测。
- 手机在安装前已空闲挂起策略为 battery=900s suspend / AC=0；安装了 `grim` 仅用于验证。
