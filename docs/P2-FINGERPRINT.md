# P2 指纹：登记与验证通过，Phosh 锁屏不支持指纹解锁（2026-12-26）

## 结论

- **fprintd 登记成功**：用户在 Settings → Users → Fingerprint Login 录入
  **left-thumb**。`fprintd-list mobian` 显示 `#0: left-thumb`。
- **fprintd 识别成功**：`sudo fprintd-verify -f left-thumb mobian` 返回
  **verify-match (done)**，exit 0。第一次按得不准时为 verify-no-match，重按一次通过。
- **Phosh 0.58 锁屏不能用指纹解锁**：锁屏界面没有指纹入口/提示（用户实机确认）。
  这是 Phosh 当前能力的限制，不是 TA 登记失败。**不把“指纹解锁”标为通过。**

## 设备与 precheck

```
fprintd 1.94.5-4
libfprint-2-2 1:1.95.1+tod1-0ubuntu1 (goodixoplus 驱动)
libpam-fprintd 1.94.5-4
phosh 0.58.0-1
```

- `/dev/goodix_fp` 存在；`qsee-app-loader@gfp9608.service` active；fprintd active。
- `fprintd-list mobian` 以 mobian 通过 SSH 运行曾被 polkit 拒绝
  (`Not Authorized: net.reactivated.fprint.device.verify`, 非本地活跃 seat)；
  `sudo fprintd-list mobian` 可正常查（这是 SSH 非 seat 会话的授权问题，不是设备故障）。
- 初始 `fprintd-list` 显示 “User mobian has no fingers enrolled for Goodix optical
  under-display sensor (Oplus QSEE TA)”。

## 用户登记与验证证据

1. 用户在本地 GUI Settings → Users → Fingerprint Login 录入 left-thumb。
   GNOME Control Center 日志（fprintd 服务 13:32:57 启动）：
   `gnome-control-center[...] Device marked enroll as completed, but progress is at 0.71`
   （有该警告，但 fprintd 已保存模板）。
2. `sudo fprintd-list mobian`：
   ```
   Fingerprints for user mobian on Goodix optical under-display sensor (Oplus QSEE TA) (press):
    - #0: left-thumb
   ```
3. 第一次 `sudo fprintd-verify -f left-thumb mobian`：`Verify result: verify-no-match (done)`，
   exit 1（可能是指腹没稳按/没对准）。
4. 第二次同样命令，用户把左手拇指稳按在屏幕底部指纹区约 1 秒：

   ```
   Verify started!
   Verifying: left-thumb
   Verify result: verify-match (done)
   verify_rc=0
   ```

   即 **模板确实可用**，指纹识别通过。这里使用 sudo 只是为了避免 SSH 的 polkit 限制，
   实际登记已在 GUI 会话完成。

## Phosh 锁屏解锁测试（不能通过）

- `loginctl lock-session 1` → **Failed to issue method call: Session does not support lock screen.**
  （session 1 是 seat0 的活动 Phosh wayland session；LockedHint 一直 no）。
- 改用会话 D-Bus `org.gnome.ScreenSaver.Lock`（gdbus 返回 `()`）后手机确实进入锁屏，
  用户确认：**锁屏界面没有任何指纹入口/提示，不能按指纹解锁**。`ScreenSaver.SetActive(false)`
  随后可调用，但 LockedHint 仍未变。
- 与 Nura 文档一致：Nura `fingerprint/image/README.md` 说 only G5 gfp9608 tested；
  屏下光学蓝环/背光提示只文本控制台可见，Plasma 用 `goodix-fp-overlay`（KWin 专用）
  绘制，**Phosh 没有对应 helper**。Phosh 0.58 的锁屏 UI 本身也没有指纹提示功能。
- 可选未来路线（未做）：用第三方 daemon 监听 logind LockedHint 并在匹配后调用
  `Session.Unlock`（如社区 fingerprintd 的做法），或向 Phosh 上游增加指纹 UI/PAM 集成。
  当前不安装/不修改，以免把未验证的旁路说成可用。
- `goodix-fp-overlay` 是 Plasma/KWin 的层，不适用于 Phosh。

## 状态 / 待办

- 指纹 **登记 + fprintd 验证：通过**；**Phosh 锁屏指纹解锁：不支持（已知限制）**。
- 尚未在重启后再次 `fprintd-list`/verify 确认模板保留（TA 的 sealed storage 通常跨重启）。
- 未验证多指、不同手指、误识率/拒真率、汗湿/低温等使用条件。
- 相关代码路径：`reference/nura/fingerprint/`、`fingerprint-ta-install`、
  `qsee-app-loader@gfp9608.service`、`fprintd`/`libfprint` goodixoplus。
