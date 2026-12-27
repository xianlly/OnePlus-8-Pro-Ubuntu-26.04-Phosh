# glmark2 只运行第一个场景就退出：XWayland ClientMessage 问题（2026-12-27）

## 结论

用户报告在终端运行 `glmark2` 有问题。实际复现为 **glmark2 只完成第一个
`[build] use-vbo=false` 场景，约 1 秒后打印 Score 并正常退出**，没有跑完整的默认
33 个场景。这不是 GPU hang、热降频、性能太差或渲染栈崩溃。

根因是机器上装的是 **`glmark2-x11`**，它通过 Phoc 的 **XWayland/GLX** 运行；glmark2
2023.01 的 `NativeStateX11::should_quit()` 把**任意 X `ClientMessage`** 都当成
`WM_DELETE_WINDOW`。Phoc/XWayland 在窗口聚焦过程中会发送其它 ClientMessage，于是
首场景完成后 glmark2 误以为窗口被关闭，跳出循环并正常退出 0。

已安装原生 Wayland 版本 `glmark2-wayland`，并在 `/usr/local/bin/glmark2` 加 wrapper
让默认 `glmark2` 命令使用它；随后完整默认测试套件 **33 个场景全部跑完、rc=0、
Score 1126**。此修复是 live 安装的基准工具配置，不改内核、GPU 驱动、boot 或系统镜像。

## 复现

- 用户此前在 terminal 执行过 `sudo apt install glmark2`，之后执行 `glmark2`。
  `dpkg -l` 实际安装的是 `glmark2-x11 2023.01+dfsg-3` 与 `glmark2-data`；
  apt 索引中没有 `glmark2` 总包候选，另有 `glmark2-wayland` /
  `glmark2-es2-wayland` 可安装。未装 Wayland flavor。
- 通过用户 live Wayland session（`XDG_RUNTIME_DIR=/run/user/1000`、
  `WAYLAND_DISPLAY=wayland-0`、`DISPLAY=:0`）复现。原 `/usr/bin/glmark2` 输出：
  `GL_VENDOR: freedreno`、`GL_RENDERER: FD650`、
  `GL_VERSION: 4.6 (Compatibility Profile) Mesa 26.0.3-1ubuntu1`，仅
  `[build] use-vbo=false: FPS: 475` 后立即 `glmark2 Score: 474`，rc=0。
  多次运行分数在 388–474 间（约 1 秒就结束一个默认 10s 场景，显然异常）。
- `glmark2 --validate` 在 X11 下也只输出第一个场景的 `Validation: Failure`；这同样
  受提前退出影响，不能作为完整验证结果。
- 这期间内核没有 `hangcheck`、GPU lockup、adreno fault 或 SMMU fault；温度/内存
  正常（`gpu-top-thermal` 约 30°C、可用内存 7.7 GiB 左右）。FPS 数量级也正常。

## 根因证据

- Ubuntu/Debian 把 glmark2 拆成不同窗口系统 flavor：
  `/usr/bin/glmark2` 是 `glmark2-x11`（OpenGL/GLX/X11），
  `/usr/bin/glmark2-wayland` 才是原生 Wayland/EGL。Phosh 是 Wayland compositor，
  X11 程序要经过 Phoc 的 XWayland。
- glmark2 2023.01 的 `src/native-state-x11.cpp` 中：
  `else if (event.type == ClientMessage) return true;`，注释虽然写“Window Delete
  event from window manager”，但没有检查 `WM_DELETE_WINDOW` atom。主循环每帧掉头用
  `canvas_.should_quit()` 判断退出，因此其他 X ClientMessage 会让它第一场景后结束并
  打印 Score。上游 [issue #207](https://github.com/glmark2/glmark2/issues/207)
  正是此症状；修复 [PR #224](https://github.com/glmark2/glmark2/pull/224) 检查
  `event.xclient.data.l[0] == wm_delete_window_`，但 PR 关闭未合并，Ubuntu resolute
  的 2023.01 包仍带此行为。
- 对照：下载并解包 `glmark2-wayland` 到 `/tmp` 后，显式指定多个 benchmark 可依次
  跑完；不加参数也可从 `[build] use-vbo=false` 正常进入 `use-vbo=true` 并继续。
  因此问题只在 X11/XWayland flavor，不是显卡或 glmark2 场景本身。

## live 修复

1. `apt-get install -y --no-install-recommends glmark2-wayland` 安装
   `glmark2-wayland 2023.01+dfsg-3`（原 `glmark2-x11` 保留未卸载，包文件未改）。
2. 创建 `/usr/local/bin/glmark2`（0755，283 B，sha256
   `63b415547b1958ed2137fb4a894b1c4dcdf194c96b7f0ac614201988bc9d8b35`）：

   ```sh
   #!/bin/sh
   exec /usr/bin/glmark2-wayland "$@"
   ```

   用户 PATH 中 `/usr/local/bin` 在 `/usr/bin` 前，所以新 terminal 里 `glmark2`
   解析到 wrapper。**已开着的 GNOME Console 可能缓存了旧的 `/usr/bin/glmark2` 路径**；
   在那个 shell 中先运行 `hash -r` 或新开 terminal，也可直接运行
   `glmark2-wayland`。`/usr/bin/glmark2` 本体仍是有问题的 X11 flavor，不建议直接调用。

## 验证

- 新 SSH shell：`command -v glmark2` → `/usr/local/bin/glmark2`；
  `type -a glmark2` 同时可见 `/usr/local/bin/glmark2`、`/usr/bin/glmark2`。
- wrapper 短测 16 s：日志出现
  `[build] use-vbo=false: FPS: 1380` 与 `[build] use-vbo=true: FPS: 1350`，已越过
  X11 版的首场景退出点。
- **完整默认运行 19:22:02→19:27:35（约 5 分 33 秒），rc=0，`benchmark_lines=33`，
  最终 `glmark2 Score: 1126`**；最低/较高场景跨度符合负载（如 terrain 137 FPS，
  loop 1863 FPS），全程无内核 GPU fault/hangcheck。最终 `systemctl
  is-system-running` 为 `running`、failed units 0。
- `glmark2-wayland --version` = 2023.01；`/usr/bin/glmark2-wayland` 658,552 B，
  sha256 `95e80289ff924b8447f558cc6fcf4f84f795132370f99e11f927300ba766bdd5`。
- **附带观察，未处理**：原生 Wayland 的 `glmark2-wayland --validate` 能枚举全部 33
  个场景，但很多场景（纹理/着色器等）显示 `Validation: Failure`，少量 `Unknown`；
  这不是用户报告的“只跑第一个场景即退出”，本次没有改 Mesa/校验参考，也不声称
  `--validate` 全通过。普通默认 benchmark 已完整跑完。

## 仓库/持久化边界

- 这是针对已安装 glmark2 的 live 工具配置：apt 包和 `/usr/local/bin/glmark2`
  wrapper 仅在当前手机，不写入 `out/from-zero` 的 rootfs 镜像，也未加入 from-zero
  overlay（glmark2 本身不是系统交付依赖）。重刷旧 rootfs 后需重装
  `glmark2-wayland` 并重建 wrapper；记录和验证结果在
  [WORKLOG.md](WORKLOG.md)、README、STATUS 和 `config/p2-candidate.lock.json`。
- 未改 boot.img、内核、DTB、cmdline、initrd、Switch APK 或任何 GPU 驱动。
