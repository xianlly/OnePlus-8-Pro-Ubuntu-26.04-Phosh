# Switch to Phosh — Android ColorOS b 槽 → Ubuntu Phosh a 槽

这是从旧 `oneplus8pro-trixie/dualboot-switch/switch-to-linux-android` 适配到当前
OnePlus 8 Pro **v6 from-zero Ubuntu Phosh** 的单向 Android 应用。旧应用/流程此前已由用户真机
验证有效；2026-12-26 首次适配 v4，2026-12-27 为 v5 的 boot hash 更新到 2.1；v6
收尾后新增 AMS678 动态模式 boot，又更新到 **2.2** 并真机安装、通过预检、点按钮返回 Phosh。

> **范围只有 Android → Phosh。** 它不调用 `qbootctl` / Android `bootctl`，不写
> `/dev` 块设备。唯一的状态改动是 Magisk root 下执行 ColorOS 厂商自身
> `/system/bin/update_engine_client --oplus_switch_slot`，返回 0 后才
> `sync; sleep 1; reboot`。Linux → Android 仍使用 PC/外部 fastboot `set_active b`，
> 详见 [docs/P2-SWITCH-TOOL.md](../../docs/P2-SWITCH-TOOL.md)。

## 产物

- 源码：`tools/switch-to-linux-android/`
- APK（构建产物在忽略目录）：
  `D:\Oneplus-debian-phosh\out\switch-to-linux-android\SwitchToPhosh-2.2-debug.apk`
- SHA-256：`d24635b6ccbff6aa49d3352a39b6bd27ee0338a149c744b73a6e07393e8f4e11`
  （20,978 B，debug 签名）
- package：`org.oneplus8pro.switchtolinux`；label **Switch to Phosh**；
  versionCode **4** / versionName **2.2**；minSdk 26，targetSdk 35
- 截图：[docs/P2-SWITCH-TOOL-ANDROID.png](../../docs/P2-SWITCH-TOOL-ANDROID.png)

## 当前 v6 + AMS678 boot 适配改了什么（2.2）

旧源码的 preflight 绑定旧 trixie/Plasma 的 `boot_a` 前 22,831,104 字节哈希
`e7f03b8d…`，不能用于现在的 Ubuntu Phosh。2.1 曾绑定 v5/v6 原 boot 的 `acb245…`；
收尾后为 AMS678 分辨率工具重建的 boot.img 改变了 boot_a 前缀，因此 **2.2** 更新为：

| 项 | 当前 v6 + AMS678 boot 值 |
|---|---|
| `boot_a` 前 22,831,104 字节 SHA-256 | `e7dadde35e80a21c558c8566deebb5ee2a1877bd6224d6a40ddf87be1b557e7c` |
| 新 `boot.img` 完整 SHA-256 / 大小 | `720a9e6da06225fa0f1212c5c41723975585c4c8bb26296fbd8c1c065d268241` / 41,365,504 B |
| `dtbo_a` 整分区 SHA-256 | `e227e0c866d764bdc605ff4cd4f353b48b20b390d7d50531745e1d7bdbdf4d17` |
| 型号 / build | `IN2020` / `IN2020_13.1.0.190(CN01)` |
| Virtual A/B | `true` |
| 当前 Android 槽 | `ro.boot.slot_suffix=_b` 且 `/proc/cmdline` 一致 |

历史：v4 为 2.0（`6669623c…`），v5/v6 原 boot 为 2.1（`acb245…`），当前为 2.2（`e7dad…`）。**以后只要刷了不同的 `boot_a` 或
`dtbo_a` 镜像，必须重新计算这两个值并更新
`app/src/main/assets/switch-to-linux.sh`，再重建/安装 APK；否则 preflight 会拒绝。**

## 预检（每次显示预检和真正点击切换时都会跑）

1. `id -u == 0`（Magisk root；首次需在手机上给 Switch to Phosh 授权超级用户）
2. `ro.product.model == IN2020`
3. `ro.build.display.id == IN2020_13.1.0.190(CN01)`（只接受已在用的 ColorOS build）
4. `ro.virtual_ab.enabled == true`
5. `/proc/cmdline` 和 `ro.boot.slot_suffix` 都必须是 b 且一致
6. 电池可读取且 `capacity >= 30%`
7. `/dev/block/by-name/debian` 存在
8. `boot_a` 可读且前 22,831,104 字节 SHA-256 等于上表当前值
9. `dtbo_a` 可读且整分区 SHA-256 等于上表当前值
10. `/system/bin/update_engine_client` 存在且可执行

任一项失败都不会调用厂商接口。点击“切换并重启进入 Linux”后还会再完整预检；确认
对话框再点“切换并重启”才执行：

```sh
update_engine_client --oplus_switch_slot
# 仅 rc=0 时：
sync; sleep 1; reboot
```

不使用 `update_engine_client --switch_slot`（OTA slow switching），只用已验证的
`--oplus_switch_slot`。没有 INTERNET 权限，没有动态下载代码。

## 真机验证（2.2，2026-12-27，当前）

- 通过 fastboot `set_active b` 到 Android b；`adb install -r ...SwitchToPhosh-2.2-debug.apk`
  **Success**，`dumpsys package` 为 versionCode 4 / versionName 2.2。
- 启动后 UI dump 全 [OK]，含 `[OK] boot_a 前 22831104 字节匹配已验证 Linux boot`
  与 `PREFLIGHT_OK`；ADB 点击“切换并重启进入 Linux →”和确认“切换并重启”，约 35 秒后
  USB NCM `172.16.42.1` 回来。
- 回到 slot a 的当前 Phosh；新 boot 默认 mode3 → `using mode 1440x3168@120`，
  systemd 0 failed。2.2 真机通过。

## 历史真机验证（2.1，v5，2026-12-26/27）

已用同一 debug keystore 覆盖安装旧包（`adb install -r`，Success），启动后界面：

```text
Switch to Phosh v2.1
当前运行  Android · ColorOS 13.1.0.190(CN01) · Magisk root  SLOT B
下一次启动  Linux · Ubuntu Phosh                         SLOT A
[OK] Magisk root uid=0
[OK] 设备型号 IN2020
[OK] ColorOS 13.1.0.190(CN01)
[OK] Virtual A/B 已启用
[OK] 当前从 ColorOS slot b 启动
[OK] 电量 77% ≥ 30%
[OK] Linux/debian 分区节点存在
[OK] boot_a 可读
[OK] dtbo_a 可读
[OK] boot_a 前 22831104 字节匹配已验证 Linux boot
[OK] dtbo_a 匹配已验证 Phosh dtbo
[OK] ColorOS update_engine_client 存在且可执行
PREFLIGHT_OK
```

然后实际点开确认对话框并点“切换并重启”：

- ADB 在数秒内断开；
- 约 8 秒后 USB NCM `172.16.42.1` 重新可达；
- 进入的是当前 from-zero v5 Phosh：`systemctl is-system-running=running`、0 failed；current slot `_a`；
  qbootctl 日志 `SLOT _a: Marked boot successful`；
- v5 修复仍正常：`libspa-libcamera.so` sha `950c5c8e…` 链接 libcamera 0.8，五个
  tuning file 被使用，`flatpak search` 仍可用，sensor active；
- 因此 **Android b → Ubuntu Phosh a 的 app 按钮方案在当前 v5（以及之前的 v4）上验证成功**。

## 安装 / 重建设备前提

前提：手机当前在 **Android b 槽**，已解锁 bootloader、ColorOS build `.190`、
Magisk 已安装并授权了 USB ADB（首次装 App 后要在 Magisk 里给
`Switch to Phosh` 超级用户授权；否则 UI 显示 `Root: 不可用或未授权`）。

```powershell
adb install -r D:\Oneplus-debian-phosh\out\switch-to-linux-android\SwitchToPhosh-2.2-debug.apk
adb shell am start -n org.oneplus8pro.switchtolinux/.MainActivity
```

重建 / 单元测试（WSL root；需要 JDK、aapt2、d8、zipalign、apksigner 和 platform 35）：

```sh
bash tools/switch-to-linux-android/tests/test_switch_helper.sh
bash tools/switch-to-linux-android/build-apk.sh
# 输出 out/switch-to-linux-android/SwitchToPhosh-2.2-debug.apk
```

测试的切换/重启只在临时目录用 fake 命令，不碰真机。构建脚本手动 aapt2/javac/d8，
需要 `/usr/lib/android-sdk`（或 `ANDROID_SDK_ROOT`/`BUILD_TOOLS`/`ANDROID_JAR`）。

## 安全边界 / 恢复

- 这是 ColorOS 厂商 `update_engine_client` 写启动选择元数据，不是“零风险”。保留
  USB fastboot 恢复：出问题在 bootloader 执行 `fastboot set_active a` 或 `b` 后重启。
- 不调用 `qbootctl -s`、Android `bootctl set-active-boot-slot`，也不直接打开
  `/dev` 写 GPT/XBL。旧通用 dualboot 工具审计发现 qbootctl 0.2.2-1 会改 GPT 表项与
  UFS XBL，并把 b→a 的 Type GUID 写错；审计版已禁用，不能把这个 APK 当作双向/
  任意刷机安全证明。
- Linux → Android 的安全路径仍是外部 fastboot：在 Phosh 执行
  `systemctl --reboot-argument=bootloader reboot`（或按键进 bootloader），PC 上
  `fastboot set_active b; fastboot reboot`。见 [docs/P2-SWITCH-TOOL.md](../../docs/P2-SWITCH-TOOL.md)。
- 本应用只适用于当前布局（a=Linux、b=ColorOS `.190`），不要用于其他 build / 改过
  boot 槽后不更新 hash 的情况。
