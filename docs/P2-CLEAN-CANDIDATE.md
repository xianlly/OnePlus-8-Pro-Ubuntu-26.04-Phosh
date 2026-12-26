# P2 clean candidate rebuild（2026-12-26，已刷机并两次冷启动验证）

这一轮把先前只存在于 live rootfs 的修复重新装进镜像，并首次在**新候选本身**上
拿到了 Windows USB 修复、通知弹窗、重启保留和移动数据自动重连的实机证据。

## 结果摘要

- 新候选：**8GiB ext4 raw / zstd / Android sparse**，UUID 仍为
  `89d1f32b-514d-465e-94a5-39ca88cde79e`，卷标 `oneplus-phosh`。
- 已用 `fastboot -S 256M flash debian` 写入既有 `debian`（sda23）分区：**17/17
  段 OKAY，73.322s**；**没有动 super、GPT、persist、boot_b、dtbo**。
- `boot_a`/dtbo 沿用既有已验证文件，没有重编内核或 boot。
- 新候选**两次冷启动都到 Phosh**；第二次是用 USB SSH 执行 `systemctl reboot`，
  没有回到 fastboot，也没有掉到 Android b。`qbootctl` 两次都成功标记 a 槽。
- **USB Code10 已修复**：Windows 显示
  `USB\VID_1D6B&PID_0103\POSTMARKETOS`，问题码 `CM_PROB_NONE`；
  `UsbNcm Host Device #34` 正常，自动获得 `172.16.42.2/24`，可 `ssh mobian@172.16.42.1`。
- **USB 模式通知已实机验证**：第一次和第二次冷启动都有 usb-moded-notify 用户服务
  active；第二次日志明确有 `Event: USB connected` + 五种模式枚举 + 当前
  `developer_mode`，用户目视确认看到了 `USB mode: Developer` 通知。
- **移动数据自动重连仍有效**：两次冷启动都是 attempt 1 短暂激活后不稳定、attempt 2
  出现 `mobile up and stable`。第二次冷启动后在 `qmapmux0.1` 上 ping `223.5.5.5`
  2/2 收包、均值 51.7ms，HTTPS（baidu）HTTP 200；ModemManager connected / 5gNR / 44%。
- 刷机后 ext4 又是 8GiB，已通过 USB SSH 在线 `resize2fs /dev/sda23`：
  **20971520 个 4K 块 / df 79G 总量、4.1G 已用、75G 可用、6%**；UUID 未变。
- `systemd is-system-running = running`，`systemctl --failed` 空；greetd / phoc /
  phosh / Stevia 0.58 / UIM 输入源 / Flatpak 1.16.6 / qbootctl 等均在位。

## 新候选文件

raw 留在 WSL 原生 ext4（D 盘空间不够再放一份 8GiB raw）；zstd/sparse 已复制到
仓库 `.work/p2-clean/`。

| 文件 | 大小（bytes） | SHA-256 |
|---|---:|---|
| `/home/xiany/oneplus-debian-phosh-work/p2-clean/images/ubuntu-resolute-phosh.img` | 8,589,934,592 | `706066b8cb1760074aa8271c8ea70caaeab2b3d2b58ea98d362c98fbc54b80ce` |
| `.work/p2-clean/ubuntu-resolute-phosh.img.zst` | 1,490,408,223 | `52e4405003352de0afbc057f1ab49f3223909abe9c8b0443bb0f6133be2e9da4` |
| `.work/p2-clean/ubuntu-resolute-phosh.sparse.img`（刷机用） | 4,216,615,812 | `774b76d504f4c1ac6ce2cb2142c172b59224797fb8c59731730abedfab60117a` |
| `.work/p1/boot-ubuntu-probe-initrd.img`（未变） | 32,862,208 | `60d58973c46d6c71e1dbc8777748b1173c8a1e8c769db08faecd8cb2771fc81f` |
| `.work/p1/dtbo.img`（未变） | 272 | `78af8503128b8a1bbaffa11dad0853085b81a4f59da4c30fbc67cb206e9bb668` |

`e2fsck -fn` clean：`99363/524288 files (0.1% non-contiguous),
1081985/2097152 blocks`。`tune2fs` 显示 UUID 正确、block size 4096、filesystem state clean。

## 这一轮如何重建

起点是已准备好的 P1 Ubuntu resolute rootfs 树
`/home/xiany/oneplus-debian-phosh-work/p1/ubuntu-resolute-root`（1092 个已安装包，
含已从源码编译好的 Nura 用户态组件、内核模块和 firmware）。先 `cp -a` 到
`/home/xiany/oneplus-debian-phosh-work/p2-clean/rootfs`，再执行：

1. **`build/install-phosh-runtime-packages.sh ROOTFS`**
   - 按 `config/packages/phosh.list` 安装（不含不是 Ubuntu 包的 `unudhcpd`，它是
     `build/build-runtime-tools.sh` 源码构建的自定义二进制）；
   - resolute：511 个新包、0 升级、0 删除，331MB 下载、+1023MB 磁盘；
   - 临时加 USTC 的 Ubuntu 26.10 `stonking` 源：`apt-get -t stonking install
     phosh-osk-stevia phosh-osk-stevia-uim uim uim-pinyin`，22 升级 / 23 新装 / 1 删除，
     33.6MB 下载；随后删除 stonking source；
   - gdm3 disable+mask，display-manager 强制回 greetd，enable qbootctl；
   - 最终 **1625 个已安装包**，Phosh/Phoc/Stevia `0.58.0-1`、UIM `1:1.9.6-1build7`、
     qbootctl `0.2.2-1build1`、Flatpak `1.16.6-1`、GNOME Software `50.0-1`。
2. **`build/configure-mobian-input-sources.sh ROOTFS`**
   - 以 uid 1000 的 dconf 写入 `('xkb','us'), ('ibus','uim:cn')`、mru 同步、current=1。
3. **`build/apply-nura-device-overlay.sh ROOTFS APPLIED_PMAPORTS`**
   - 输出 `NURA_DEVICE_OVERLAY_DONE`。包含 UCM `VA_DEC0/1=74`、USB/NM/udev 修复、
     usb-moded-notify、移动数据 timer/helper、Flathub SJTU 文件、GNSS 权限、
     modem resume 恢复、bootmac、MHI retry、指纹 PAM/drop-in 等；
   - `oneplus-ota-fetch.service` 仍安装但**不再 enable**（本机到 Google OTA 不可达，
     本地验证用用户备份；tracked overlay 也会删掉旧的 wants symlink）。
4. **重放 `build/finalize-ubuntu-rootfs.sh`**
   - 恢复 `XDG_CURRENT_DESKTOP=Phosh:GNOME XDG_SESSION_DESKTOP=phosh
     DESKTOP_SESSION=phosh` 的 greetd 自动登录命令行；否则 phosh-full 安装后某些
     GNOME 应用会被 desktop 文件过滤掉。
5. **重编 usb-signaller（patch 0003）**
   - 源码已由 `fetch-userland-sources.sh` 按 lock 打 3 个补丁：Nura 0001、
     local 0002（NCM Microsoft OS descriptor 尝试）、**local 0003（serial 清洗）**；
   - 在 chroot 里 `cargo fetch --locked` 后 `cargo auditable build --release
     --frozen -j4`；qemu-user 下 release compile 约 23m52s；
   - 安装的二进制大小 4,307,736 B，SHA-256
     `2b30d95f36da76cdd1f91cb03d9414bcde7bd532ecf038dd0bfa670fbc579871`，
     从新 ext4 提取后 hash 一致，strings 含 `postmarketOS`。
6. **本地专有数据（不提交 Git）**：`build/inject-local-proprietary-data.sh`
   - 从用户 `odm-acdbdata.tar` 生成 13 个 voice 校准文件（含 `hs-lte-wb.bin` 3888 B）；
   - 从用户 `phone-firmware.tar` 的 `gfp9608.*` 拼出 `/usr/lib/firmware/gfp9608.mbn`
     （7,033,563 B，SHA-256
     `5467fdbecb76a912693c855a72974b909d5caa51993ce53318208e4294bc838b`）；
   - **未注入** vendor/odm sensor config、DSP sdsp、persist sensor registry，所以
     本候选 `/dev/iio*` 不存在、`iio-sensor-proxy` inactive；之前 live 传感器通过是在
     额外注入了这些设备专属数据之后。
7. **`build/assemble-p2-rootfs-image.sh ROOTFS OUTDIR`**
   - 清理 apt/cargo/tmp/usr/src，写回 systemd-resolved resolv 链接、空 machine-id；
   - `mke2fs -d` 做 8GiB ext4，e2fsck，`img2simg`，zstd；输出 SHA256SUMS。

同时修正了复现脚本的两个坑：`build/p1-rootfs.sh` 不再把自定义 `unudhcpd` 当作 apt
包；`build/build-userland.sh usb-signaller` 在 `--frozen` 前先 `cargo fetch --locked`，
否则全新 rootfs 没有 cargo cache 会报缺 crate。

## 实机验证（新候选，非旧 live）

### 第一次启动（刚刷完，fastboot → Phosh）

- 用户确认屏幕进入 Phosh（没有黑屏/回 Android）。
- 用户会话：greetd → phoc → /usr/libexec/phosh；phosh-osk-stevia、phosh-tour、
  phosh-antispam、usb-moded-notify（python，uid 1000）均在运行。
- `systemctl is-system-running` 最终 `running`，`systemctl --failed` 空。
- Windows PnP：
  - `USB\VID_1D6B&PID_0103\POSTMARKETOS` — USB Composite Device — **OK / CM_PROB_NONE**
    （此前为 `...\6&19A726CE&0&6`，Code10）；
  - `USB\VID_1D6B&PID_0103&MI_00\7&35172A27&0&0000` — UsbNcm Host Device #34 — **OK**；
  - “以太网 35” Status Up，172.16.42.2/24。
- 手机 `usb0` = 172.16.42.1/16，NM 显示 `usb0 ethernet connected Developer mode`；
  `unudhcpd@usb0.service` active；`ssh mobian@172.16.42.1` 可用。
- qbootctl：`SLOT _a: Marked boot successful`。
- 移动数据：attempt1 激活后 20s 检查不稳定；attempt2 激活后 20s
  `mobile up and stable`。说明 `oneplus-mobile-connect.timer` 在新镜像的第一轮启动中生效。
- `resize2fs /dev/sda23` 在线扩到 20,971,520 4K blocks，df 79G 总 / 4.1G 用 / 75G 可用。
- usb-moded-notify 用户服务已 active 并打印了 Current mode；通知 UI 的目视确认记录在
  第二次冷启动（同一候选镜像）。

### 第二次冷启动（USB SSH 里 `systemctl reboot`）

- 09:56:34Z 发 reboot；约 12 秒内 Windows 重新枚举到同一个正常 NCM 设备；无 fastboot。
- 09:57:16Z uptime 0 min（新 boot）；qbootctl 09:56:41 日志：
  `SLOT _a: already marked successful` + `SLOT _a: Marked boot successful`。
- 再次 USB Composite/UsbNcm OK、172.16.42.2、SSH 可用。
- `systemctl is-system-running` 后来 `running`，`--failed` 空。
- usb-moded-notify 用户 unit active，日志：
  `Event: USB connected`（09:56:50）→ `Available modes: ['developer_mode','tethering_mode',
  'charging_only','mtp_ffs_mode','host_mode']` → `Current mode: developer_mode`；
  **用户目视确认看到通知**。
- 移动数据 attempt2 于 09:59:04 报 `mobile up and stable`。之后 `nmcli` mobile
  `activated`，`ip route get 223.5.5.5` → `dev qmapmux0.1`，ping 2/2 0% loss
  avg 51.7ms；`curl -4 https://www.baidu.com` HTTP 200；ModemManager connected/5gNR。
- gsettings sources 和 mru 在重启后仍为 `[('xkb','us'),('ibus','uim:cn')]`。

## 已知缺口（不要当成已解决）

- **这是一遍“从准备好的 P1 probe rootfs 出发的 clean rebuild”，不是从空 base
  tarball 一遍 CI 完成的最小干净镜像**。rootfs 仍含编译/探测工具；全流程还没有一个
  单命令 CI job，GitHub Actions 尚未实际运行。
- 专有数据不提交 Git：本次候选包含从用户备份本地注入的 voicecal + TA，但**未包含**
  sensor vendor/odm config 与 DSP sdsp/registry，所以 sensor 相关是回归/待续；
  TA 仍需用户重新登记指纹（旧的 left-thumb 登记不在镜像里）。Wi-Fi 凭据有意不存，
  当前 `wlp1s0` disconnected。旧 live 上的扬声器/麦克风/相机/通话/SMS/休眠/GNSS/
  蓝牙/Wi-Fi 证据仍有效但**不是 clean candidate 复测**。
- **Flathub AppStream 未成功**：新候选 boot 时 `oneplus-flathub-sjtu.service` 成功把
  remote 设为 `https://mirror.sjtu.edu.cn/flathub`，但 60s 的 appstream timer 在移动
  数据稳定前运行，立即报 `No such ref 'appstream2/aarch64' in remote flathub`。
  等移动数据可用后手动 `flatpak update --appstream -y` 120s 超时仍未完成，`flatpak
  search` 无结果。检查：`mirror.sjtu.edu.cn/flathub/summary` 现在 302 →
  `ftp.sjtu.edu.cn/flathub/summary` → `dl.flathub.org/repo/summary`（200，13MB），
  镜像不再直接缓存。此项与 timer 顺序/外部镜像都有关，尚未完成；未实际安装 Flathub app。
- apt 触发生成的 `/boot/initrd.img-7.2.0`（24,190,726 B、SHA-256 `7ead62b9…259192`）
  在 rootfs 里，但当前 boot.img 嵌的是之前已验证的 initrd；以后若从 rootfs 重建 boot
  需要重新验证。

机器可读的全部字段、旧候选保留与警告见 `config/p2-candidate.lock.json`
（`rootfs`、`clean_candidate_rebuild`、`current_device_state`、`previous_initial_candidate`）。
