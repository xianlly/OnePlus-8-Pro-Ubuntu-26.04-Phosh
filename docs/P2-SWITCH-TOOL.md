# 双系统切换：Android → Ubuntu Phosh 一键应用（v5 from-zero 实测）

日期：2026-12-27。当前手机：v5 from-zero candidate，slot a = Ubuntu Phosh，slot b =
ColorOS 13.1.0.190(CN01) + Magisk。本文记录当前 repo 里的 Android 侧切换工具、为什么
只做一个方向、真机验证结果和 Linux → Android 的安全操作。

![Switch to Phosh confirm dialog](P2-SWITCH-TOOL-ANDROID.png)

## 结论 / 产物

**可做，并且 Android b → Phosh a 已在 v4/v5 上实测成功。** 使用从旧仓库
`oneplus8pro-trixie/dualboot-switch/switch-to-linux-android` 适配的 **Switch to Phosh**
APK；旧应用此前已由用户亲眼确认在 trixie 上切换有效。v4 首次适配；v5 from-zero
换了新 boot.img 后，把 preflight hash 更新为 `acb245…` 并重新构建 2.1，再次真实
走通整条链路。

| 项 | 值 |
|---|---|
| 源码 | [`tools/switch-to-linux-android/`](../tools/switch-to-linux-android/) |
| APK（忽略目录 `out/`，非 Git） | `D:\Oneplus-debian-phosh\out\switch-to-linux-android\SwitchToPhosh-2.1-debug.apk` |
| 大小 / SHA-256 | 20,978 B / `7f68a59019147e4cd7185d128154df2f48b2ceaa20366342a8ec4a95de6640b2` |
| package / label | `org.oneplus8pro.switchtolinux` / **Switch to Phosh** |
| version | versionCode 3 / versionName 2.1；minSdk 26，targetSdk 35 |
| 签名 | debug keystore（与旧安装包同一把，可用于 `adb install -r` 覆盖更新） |
| 权限 | 无 INTERNET；通过 Magisk `su` 执行自身 helper |

应用 **只实现 Android b → Ubuntu Phosh a**。它不调用 `qbootctl`/`bootctl`，不直接写
`/dev` 块设备；唯一的状态改动是 ColorOS 厂商
`/system/bin/update_engine_client --oplus_switch_slot`，返回 0 后才 `sync; sleep 1; reboot`。
不存在的 `update_engine_client --switch_slot` (OTA slow switching) 不使用。

## 为什么不做成机内双向/不用 qbootctl -s

旧仓库的通用 `dualboot-switch` 审计（`D:/oneplus8pro-snapshots/repo/oneplus8pro-trixie/
dualboot-switch/docs/SECURITY-AUDIT-2026-12-20.md`）已经指出：`qbootctl 0.2.2-1`
的 `-s` 不只标志位，会写 GPT 主/备表项、Type GUID、属性、CRC 和 UFS XBL 启动 LUN。
0.2.2 的 `set_active_boot_slot` 对 active GUID 分配有 bug（上游 PR #7/#10 在
2026-11 仍未合并）；旧设备已经历过 GPT 事故。**因此当前工具继续禁用机内通用切槽，
Linux → Android 仍用 fastboot `set_active b`；不把 qbootctl -s 作为日常方案。**

v4 的 boot hash 是 `6669623c…`；v5 from-zero 刷了新 boot.img 后是 **`acb245…`**。
`dtbo_a` 仍 `e227e0c8…`（本轮没有刷 dtbo）。所以每次换 boot.img 都必须重建 APK；
2.0 在新 boot 上会正确拒绝，2.1 已适配并验证。详情见
[tools/switch-to-linux-android/README.md](../tools/switch-to-linux-android/README.md)。

## 真机预检（v5 from-zero，Android b）

通过 ADB 装到原 package 上（`adb install -r` Success），启动 `Switch to Phosh`。
首次需要用户在 Magisk 里允许该 App 的 su 请求；授权后按“重新运行只读预检”，界面显示：

```text
Switch to Phosh · Linux · Ubuntu Phosh · SLOT A
当前运行 Android · ColorOS 13.1.0.190(CN01) · Magisk root · SLOT B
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

（`ro.boot.slot_suffix=_b`，`ro.product.model=IN2020`，ColorOS build `.190`，
`ro.virtual_ab.enabled=true`；`su -c id` = uid=0/magisk。截图见上方 P2-SWITCH-TOOL-ANDROID.png。）

## 真机实际切换（2026-12-26）

1. 先按 **安全的 fastboot 路径**进入 Android b：在 Phosh 通过 USB SSH
   `systemctl --reboot-argument=bootloader reboot` → 等 fastboot → PC
   `fastboot set_active b` → `fastboot reboot` → ADB/Android。没有用 `qbootctl -s`。
2. 安装并确认 `PREFLIGHT_OK`。点“切换并重启进入 Linux →”，确认对话框显示
   “将调用 ColorOS 厂商 update_engine_client --oplus_switch_slot … 从 slot a 的 Ubuntu
   Phosh 启动 …”；实际点击“切换并重启”。
3. ADB 数秒内断开；约 10 秒后 USB NCM 恢复，`172.16.42.1` 可 ping。随后 `systemctl
   is-system-running=running`、`--failed` 空、mobile stable，**回到 v5 from-zero Phosh**。
4. 切换后的验证：current slot `_a`；qbootctl 日志 `SLOT _a: Marked boot successful`；
   camera plugin sha `950c5c8e…` 仍链接 libcamera0.8，日志五个 tuning file 加载；
   sensor active；Flathub search 正常、timer 成功（v5 第二 boot 已自动成功；切换后
   又手动验证拉取）。即切换没有破坏 v5 的
   camera/sensor/Flathub 状态。

**结果：Android b → Phosh a 的按钮方案在 v4 与 v5 真机通过。** 不能由此推断
`qbootctl -s`、`bootctl` 或 vendor 接口在任意设备/任意修改的 GPT 上安全；只验证了
当前布局与 build，且保留了 fastboot 恢复路径。

## Linux → Android 仍然怎么做

安全、已验证过的路径（外部 PC + USB fastboot，不依赖机内写 GPT）：

```sh
# 在 Phosh（可以 SSH 或在终端）：
systemctl --reboot-argument=bootloader reboot
# PC 等 fastboot 出现后：
fastboot set_active b
fastboot reboot
```

Android 启动后如 USB ADB 消失，请解锁并打开“USB 调试”。回到 Linux 用本 APK 的
“切换并重启”。如果 Android 不能启动，bootloader 仍可 `fastboot set_active a` 回
Phosh（本机 fastboot 已验证；不要动 super/GPT/persist/EDL）。

**没有做**：Linux Phosh 上的一个点击直接设置 active b（因为 qbootctl 0.2.2 的已知
GPT/XBL 风险，**没有启用**）。若用户以后想要完整机内双向，需要先备份/对比所有受影响
GPT、确认恢复路径，再用修好的上游/独立工具在专门设备上逐步验证；不是当前交付范围。

## 重建 / 测试

```sh
cd D:/Oneplus-debian-phosh
bash tools/switch-to-linux-android/tests/test_switch_helper.sh
# 在这个 WSL 环境（JDK + /usr/lib/android-sdk platform 35/build-tools 35）：
wsl.exe -d Debian -u root -- bash /mnt/d/Oneplus-debian-phosh/tools/switch-to-linux-android/build-apk.sh
```

本次 helper 测试输出 `SWITCH HELPER TESTS PASS`（覆盖 preflight OK、dry-run 不调用
vendor/reboot、vendor 失败不重启、错误 slot/低电量拒绝）；APK 用 aapt2/javac/d8/
zipalign/apksigner 手工构建并验证 v2 签名。**debug 签名仅本机测试，不是发布签名。**

**维护 warning**：以后若刷了不同 `boot_a` 或 `dtbo_a`，preflight 会正确拒绝，必须重新
从 Android root 读值并更新 `switch-to-linux.sh` 里 `EXPECT_BOOT`/`EXPECT_DTBO` 再重编；
不要为了“让它能点”而绕过 hash 检查。
