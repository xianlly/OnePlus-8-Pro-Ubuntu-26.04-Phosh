# P2 AMS678 分辨率切换工具（Phosh，项目收尾后追加）

日期：2026-12-27。用户问新 Ubuntu Phosh 项目能否也做旧
`oneplus8pro-trixie` 的“屏幕分辨率”工具。**已实现并在当前设备真机验证四模式、
Phosh 缩放与备份恢复；这是独立于旧 KDE KCM 的 Phosh 版本。**

![屏幕分辨率设置应用（首次启动，1440×3168@120，缩放 3×）](P2-RESOLUTION-SELECTOR.png)

## 结论

- 同一块 AMS678UW01 面板、同一 Nura 内核驱动已经支持四种厂商时序：

| mode | 输出 | 刷新率 | 推荐 Phosh 缩放 |
|---:|---:|---:|---:|
| 0 | 1080×2376 | 60 Hz | 2.0× |
| 1 | 1080×2376 | 120 Hz | 2.0× |
| 2 | 1440×3168 | 60 Hz | 3.0× |
| 3 | 1440×3168 | 120 Hz | 3.0×（默认） |

- 旧 KDE KCM 不能直接用于 Phosh：它调用 `kscreen-doctor` 并写
  `/etc/modprobe.d/ams678-mode.conf`。Phosh 版本改用 GTK4/libadwaita，并把持久缩放
  写入 `/etc/phosh/phoc.ini`。
- **关键启动差异**：v6 的 initramfs 在挂载根文件系统前就自动加载并 probe 面板驱动
  （日志 `using mode` 在 `EXT4-fs (sda23) mounted` 之前）。因此旧“只写 modprobe.d
  再重启”的方法在当前 Android boot 镜像上不生效。本工具重建 boot.img 的 initramfs：
  initrd 内先 blacklist 自动 probe，等 root 挂载后由 local-bottom 读取
  `/etc/ams678-mode`，再带 `mode=N` 显式加载。**不是运行时热切换；每次切换仍需要重启。**
- 已验证的最终 boot 仍用同一内核二进制、DTB 与 cmdline，只更换 initrd；
  `Switch to Phosh` 因 boot prefix 改变而更新为 **2.2** 并真机点按钮成功回到 Phosh。

## 实现位置

源码与安装文件均在 [`tools/ams678-resolution-switcher/`](../tools/ams678-resolution-switcher/)：

| 文件 | 安装到 | 作用 |
|---|---|---|
| `ams678-resolution-switcher` | `/usr/bin/` | GTK4/libadwaita 设置应用，独立桌面入口 |
| `org.oneplus8pro.Ams678Resolution.desktop` | `/usr/share/applications/` | “屏幕分辨率”，Categories=Settings，OnlyShowIn=Phosh |
| `ams678-mode-helper` | `/usr/libexec/` | Python 标准库后端：状态、原子写、备份/恢复、reboot |
| `ams678-mode.sudoers` | `/etc/sudoers.d/ams678-mode` | 只允许 mobian 免密执行固定 helper；helper 再校验全部参数 |
| `initramfs/ams678-mode-hook` | `/etc/initramfs-tools/hooks/ams678-mode` | 把面板模块、限制配置与 local-bottom 脚本放入 initrd |
| `initramfs/ams678-mode-local-bottom` | `/etc/initramfs-tools/scripts/local-bottom/ams678-mode` | root 挂载后读取模式并显式 `modprobe ... mode=N` |
| `initramfs/ams678-defer.conf` | `/usr/share/ams678-mode-switcher/`（仅 hook 复制进 initrd） | initrd 专用 `blacklist panel-samsung-ams678uw01` |

- `build/apply-nura-device-overlay.sh` 已安装所有这些文件；下一次 from-zero 构建会
  在 `install-kernel-into-rootfs.sh` 运行 `update-initramfs` 前带上 hook。
- 运行期文件：`/etc/ams678-mode`（纯数字模式；不存在即默认 3）、
  `/etc/phosh/phoc.ini`（仅切换分辨率档位时写入/更新 `[output:DSI-1] scale`）、
  `/var/lib/ams678-mode-switcher/{backup.json,history.log}`。
- 应用读当前输出缩放用 Phoc 的 Mutter 兼容 D-Bus
  `org.gnome.Mutter.DisplayConfig.GetCurrentState`；实测当前输出名 `DSI-1`。
- 单元测试：[`tests/test_ams678_resolution.py`](../tests/test_ams678_resolution.py)，
  13 项通过（phoc.ini 合并、首次备份、模式/缩放校验、只改刷新率保留缩放、
  原始配置逐字恢复、无备份拒绝等）；全部在临时目录，不碰真机。

## 应用行为

- 显示当前运行模式/刷新率/Phosh 缩放，以及下次启动配置；选中的模式为当前已配置
  且无待生效变更时，“应用并重启”禁用。
- 在 1080p 与 1440p 之间切换时自动把 Phosh 缩放设为推荐值（2.0 / 3.0）；
  **只换刷新率（1080↔1080 或 1440↔1440）保留当前缩放**并保留现有 phoc.ini。
- 第一次应用前只备份一次原始配置：原始 mode（无文件时为内核默认3）、原始输出缩放、
  原 `/etc/ams678-mode` 文本、原 `/etc/phosh/phoc.ini` 文本。helper 先原子写
  `phoc.ini`（存在则只更新 `[output:DSI-1]` 的 scale，其他段保留；不存在则以
  `/usr/share/phosh/phoc.ini` 为底追加），再原子写 mode 文件；第二步失败会回滚第一步。
- “恢复初始备份并重启”把两个文件恢复成原始内容；原始不存在则删除。按旧工具惯例，
  `backup.json` 与 `history.log` 保留（首次使用后备份仍可辨）。
- 所有修改路径固定、mode 只接受 0–3、scale 只接受有限 1–8；sudoers 只授权这一个
  helper，不开放任意 shell/路径参数。
- 真机测试后已恢复原始配置：`/etc/ams678-mode` 与 `/etc/phosh/phoc.ini` 当前均不存在，
  `running=3 configured=3`、实际 Phosh scale 3.0；备份/历史保留。

## initrd / boot 重建（本次实际执行）

旧 v6 boot：`41115648 B`，SHA-256
`547fc213f245f79576c177044e6a43307559c4c28d7db9da67773403c410e7d7`，
boot_a 前 22,831,104 字节 hash `acb245aabd69b0d2721cd3a72bb4c86259a60cc96f58149376f65e52923eed80`。
原镜像及整个 boot_a 的刷前备份保存在
`.work/ams678-boot/{boot-v6-original.img,boot_a-before.img}`（本地、不入 Git）；
`boot_a-before.img` 整分区 hash `3c506bcb5e3f3ba68aaebf6a933149a96048b059f030ea8a586500ba36063c68`。

实际步骤：

1. overlay 文件安装到 live rootfs；`update-initramfs -u -k 7.2.0` 重新生成
   `/boot/initrd.img-7.2.0`。
2. `initrd-new.img`：`25950924 B`，SHA-256
   `81507372a9ed0eb55396c6575203e2478bedcd189e570062030bdbab198670bb`。
   `lsinitramfs` 确认含模块、`etc/modprobe.d/ams678-defer.conf`、
   `scripts/local-bottom/ams678-mode`；解包确认 `scripts/local-bottom/ORDER`
   第一项是 `/scripts/local-bottom/ams678-mode "$@"`。
3. 用原 boot.img 解出的同一 kernel（`83e74e95…`，15,254,549 B）和 DTB
   （`e8c10994…`，148,942 B），加上新 initrd，按
   [`build/build-boot-img.sh`](../build/build-boot-img.sh) 相同 mkbootimg 参数重组；
   `BOOT_IMG_PAYLOADS_VERIFIED`。新 boot.img：**41,365,504 B**，SHA-256
   **`720a9e6da06225fa0f1212c5c41723975585c4c8bb26296fbd8c1c065d268241`**；
   boot_a 前 22,831,104 字节 hash **`e7dadde35e80a21c558c8566deebb5ee2a1877bd6224d6a40ddf87be1b557e7c`**。
   内核、DTB 与原镜像逐字节 hash 相等，cmdline 未改。
4. 从运行中的 Linux 用 root 向 `/dev/disk/by-partlabel/boot_a` 写入，`sync` 后
   `head -c 41365504 boot_a | sha256sum` 读回等于 `720a9e6d…`。该 boot 已多次重启
   到 Phosh；原 rootfs/内核不受影响。
5. **踩坑记录**：第一版 initrd 在 local-bottom 显式 `modprobe mode=1` 时，initrd 内
   blacklist 也让 modprobe 静默跳过，随后 root 阶段 udev 又以默认 mode3 加载；
   日志显示“requested mode=1”但驱动 `using mode 1440x3168@120`，`/etc/ams678-mode`
   与 `/etc/phosh/phoc.ini` 已写但未生效。修正版在显式加载前只删除 **initrd 中的**
   `/etc/modprobe.d/ams678-defer.conf`，再 `modprobe ... mode=N`；最终 boot 验证
   `using mode 1080x2376@120` 与 root 挂载顺序正确。不要退回这个第一版 boot。

最终 [`out/from-zero/boot.img`](../out/from-zero/boot.img) 已替换为新 boot；
`SHA256SUMS` 与 `BUILD-INFO.txt` 已更新。**zst/sparse rootfs 文件未重打**：它们仍是
v6 原 rootfs，不含本应用/helper/hook；live rootfs 已安装。新 boot 对旧 rootfs 向后兼容：
无 `/etc/ams678-mode` 时 hook 和驱动回退 mode3。若重刷旧 v6 rootfs 再装入工具，
必须重跑 overlay 并再次 `update-initramfs` + 重组/刷 boot，或从仓库重新 from-zero 构建。

## 真机实测（2026-12-27，USB NCM，全部为实际重启）

| 阶段 | 配置 | 重启后内核/驱动日志 | Phosh DisplayConfig | failed units |
|---|---|---|---|---:|
| v6 原始（未配置） | mode 无文件 → 默认 3 | `using mode 1440x3168@120` | 1440×3168@120，scale 3.0 | 0 |
| 应用 mode1 + 2× | `/etc/ams678-mode=1`，phoc.ini scale=2 | `ams678-mode: ... from rootfs mode=1` → `using mode 1080x2376@120` | 1080×2376@120，scale 2.0 | 0 |
| 仅刷新率→mode0 | mode=0；**不重写 phoc.ini**，scale 仍2 | `using mode 1080x2376@60` | 1080×2376@60，scale 2.0 | 0 |
| 跨档→mode2 + 3× | mode=2，phoc.ini scale=3 | `using mode 1440x3168@60` | 1440×3168@60，scale 3.0 | 0 |
| `restore` | 两文件删除，备份保留；重启 | `from rootfs mode=3` → `using mode 1440x3168@120` | 1440×3168@120，scale 3.0 | 0 |

- 每次启动的 `journalctl -b -k -o short-monotonic` 顺序均为：
  `EXT4-fs (sda23): mounted filesystem` → `ams678-mode: loading panel-samsung-ams678uw01
  from rootfs mode=N` → `panel-samsung-ams678uw01 ... using mode ...`；例如 mode1 的
  `mounted 3.742415`、hook 3.742425、`using mode 1080x2376@120` 3.742572。
- 1080×2376@120 锁屏画面截图（实拍，无应用窗口）保存于本地
  `.work/ams678-boot/evidence/ams678-ui-1080-lock.png`，
  文档主截图是首次启动应用时的 1440×3168 原图（300,603 B，sha256
  `e1c2e0ceebf433ef0d7037c11967e294fa76ed07becb748088cbf0dcfdb608b5`）。
- 恢复后状态读回：`running=3, configured=3, mode_file_present=false, phoc_scale=null,
  backup_present=true, backup_mode=3, backup_scale=3.0`；systemd failed 0 项。
- 还测过 sudo helper 作为 mobian 的 `sudo -n`、UI 进程启动（GTK4 4.22.2 / Adw 1.9.0）
  和 GUI 初始状态渲染；测试后 UI 脚本重新部署了最终的错误提示/pending 逻辑修正。

## Switch to Phosh 2.2（boot hash 适配）

- boot 重建使旧 prefix `acb245aabd…` 失效；已把
  `tools/switch-to-linux-android/app/src/main/assets/switch-to-linux.sh` 的
  `EXPECT_BOOT` 更新为 **`e7dadde35e80a21c558c8566deebb5ee2a1877bd6224d6a40ddf87be1b557e7c`**；
  dtbo 未刷，仍 pin `e227e0c8…`。版本 code 从3→**4**，name 2.1→**2.2**。
- 新 APK：[`out/switch-to-linux-android/SwitchToPhosh-2.2-debug.apk`](../out/switch-to-linux-android/SwitchToPhosh-2.2-debug.apk)
  `20,978 B`，SHA-256 `d24635b6ccbff6aa49d3352a39b6bd27ee0338a149c744b73a6e07393e8f4e11`；
  v2 签名验证通过，仍是同一 debug keystore。
- 真机流程：从 Phosh `systemctl --reboot-argument=bootloader reboot` → Windows
  `fastboot set_active b` / `fastboot reboot` → Android b 上 `adb install -r` 2.2
  **Success**（versionCode4/versionName2.2）→ 启动后 UI dump 含
  `[OK] boot_a 前 22831104 字节匹配已验证 Linux boot`、`[OK] dtbo_a …`、**PREFLIGHT_OK**。
  通过 `adb input` 点“切换并重启进入 Linux →”和确认“切换并重启”（13:29:03），
  **13:29:38 USB NCM `172.16.42.1` 回来**；当前是 Phosh slot a，新 boot 的 hook 默认
  `from rootfs mode=3` → `using mode 1440x3168@120`，0 failed。即 **2.2 的 hash 校验
  和按钮切槽均真机通过**。
- 旧 2.0/2.1 APK 已因 boot hash 变化失效，已移到
  `.work/ams678-boot/superseded-switch-apks/`，不在 `out/switch-to-linux-android` 交付。
  以后若再次改 boot（包括重编 initrd），必须再更新 `EXPECT_BOOT`、版本号、重建/安装 APK。

## 维护 / 陷阱

- `update-initramfs` 只改 rootfs 的 `/boot/initrd.img-7.2.0`，**不会更新已刷的
  boot_a**；本机 bootloader 读 Android boot 镜像。改模式读取逻辑或内核后，要在主机用
  `mkbootimg` 重组 boot.img 再刷 boot_a/fastboot，或重新走 from-zero 构建。
- initramfs-tools 的自定义 local-bottom 脚本必须放在
  `/etc/initramfs-tools/scripts/local-bottom/`（并带 `prereqs()`/`prereqs` 参数处理），
  hook 再复制到 `${DESTDIR}/scripts/local-bottom/`；仅直接写 DESTDIR 会被
  `get_source` 跳过，不会出现在 ORDER。
- 不要把 initrd 专用 blacklist 写进 rootfs 的 `/etc/modprobe.d`；它只用于阻止早于 root
  的自动 probe，local-bottom 显式加载前会删掉 initrd 自己那一份。
- 重刷 rootfs/重装系统会丢 live 安装的 app/helper/hook（D 盘 v6 rootfs 产物不含）；
  从新构建或重新安装 overlay 后可恢复。回滚原 boot 用
  `.work/ams678-boot/boot-v6-original.img`（若 recovery 需要 fastboot，先确认设备状态）。

## 后续发现与修复：重建 initrd 还带入了 qcom remoteproc 模块

2026-12-27 用户报告主摄对焦模组疯狂抖动。对比确认本轮重建的 initrd 相对原 v6
initrd 额外包含 `qcom_q6v5_pas`、`qcom_q6v5`、`qcom_common`、`qcom_pil_info`；
它们在 initrd 阶段因 DSP 固件尚不可见而 probe 失败，导致 SLPI offline、OIS 陀螺流
缺失（不是本工具的面板 defer hook 造成）。已在 rootfs 加入
`oneplus-remoteproc-retry` + `dsp-firmware.service.d` 重试并真机冷启动验证；
**没有再改本节的 boot.img/initrd/APK**，boot hash 仍为 `720a9e6d…`。
细节见 [P2-CAMERA-FOCUS-JITTER.md](P2-CAMERA-FOCUS-JITTER.md)。

另：13:47 的 `history.log` 记录用户又执行了 `apply 1 scale=2`；最终 live 状态为
`/etc/ams678-mode=1`、`/etc/phosh/phoc.ini` scale2（1080×2376@120），不是上表
13:21 恢复后的 mode3。相机修复测试在此用户所选模式下进行，本轮未改该选择。
