# P2 Phosh 中文屏幕键盘输入（2026-12-26，实机已验证）

结论：`phosh-osk-stevia 0.58` + `phosh-osk-stevia-uim` + `uim-pinyin` 可用，
输入源 `('ibus', 'uim:cn')` 显示为 **Pinyin** 布局。用户已在真机确认可输入中文并选候选。

## 为什么最初没有中文

- 设备原有 IBus 栈：`ibus-daemon --panel disable`、`ibus-libpinyin 1.16.5` 已装，
  `org.gnome.desktop.input-sources.sources` 曾有 `('ibus', 'libpinyin')`。
- 但 Phosh 默认 OLED 键盘是 **phosh-osk-stevia**，不是普通 IBus 输入法：
  它不解码 IBus 的候选字，而是按 `('ibus', '<engine>:<language>')` 的 sources 条目
  查找内置 **completer**（0.53 的日志是
  `ibus layout 'libpinyin' has no language - ignoring`）。
- Stevia 0.53 只有 hunspell / presage / varnam（无 uim、无 libpinyin completer），
  所以必须升级到 0.54+；Ubuntu 26.04 仓库只有 0.53.0-1。

## 实际升级步骤（成功）

临时加 Ubuntu 26.10 stonking arm64 源（mirrors.ustc.edu.cn/ubuntu-ports）：

```text
deb http://mirrors.ustc.edu.cn/ubuntu-ports stonking main universe
deb http://mirrors.ustc.edu.cn/ubuntu-ports stonking-updates main universe
```

然后（用户同意了升级整套 Phosh 0.58）：

```bash
sudo apt-get -t stonking --no-install-recommends install \
  phosh-osk-stevia phosh-osk-stevia-uim uim uim-pinyin
```

结果（`-t stonking` 的 22 upgraded / 23 newly installed / 1 removed，
删除的是旧 `libgnome-desktop-3-20t64`；下载 33.6 MB、磁盘 +54.9 MB）：

- `phosh 0.58.0-1`、`phoc 0.58.0-1`、`phosh-plugins 0.58.0-1`、
  `phosh-mobile-settings 0.58.0-1`、`libphosh-0.45-0 0.58.0-1`、
  `xdg-desktop-portal-phosh 0.58.0-1`、`phosh-mobile-tweaks 0.58.0-1`
- `phosh-osk-stevia 0.58.0-1`、`phosh-osk-stevia-common 0.58.0-1`、
  `phosh-osk-stevia-uim 0.58.0-1`
- `uim 1:1.9.6-1build7`、`uim-pinyin`、`uim-anthy`、`uim-data`
- 升级后 desktop 项 108，根分区约 5.7G used / 2.1G avail
- 升级通过后已将 `/etc/apt/sources.list.d/stonking.list` 改名为
  `stonking.list.disabled` 并 `apt-get update`，避免以后无意整体升级到 26.10。
  已装的 0.58 包保留。**重建 CI 时若要重现中文输入，需要把这一步升级纳入构建流程。**

## 配置

```bash
gsettings set org.gnome.desktop.input-sources sources \
  "[('xkb', 'us'), ('ibus', 'uim:cn')]"
gsettings set org.gnome.desktop.input-sources mru-sources \
  "[('xkb', 'us'), ('ibus', 'uim:cn')]"
gsettings set org.gnome.desktop.input-sources current 1
```

重启后确认 `sources` = `[('xkb','us'), ('ibus','uim:cn')]`，Stevia 0.58 启动正常；
`journalctl` 不再出现 libpinyin 的 has-no-language 警告。
（启动时仍有一行 `uim_helper_send_message(): unhandled error: 断开的管道`，
但用户实际输入正常。）

## 真机用法（用户已验证）

1. 打开任意文本框（Text Editor / Terminal 等）唤起屏幕键盘
2. 点键盘**最底行最左边的布局菜单键**（`123` 左边，图标 `layout-menu-symbolic`）
3. 选择 **Pinyin**（Stevia 0.58 的 uim completer 的中文布局；输入源为 `uim:cn`）
4. 用 `英 / 中` 键切换英文/中文模式
5. 输入 `nihao`，候选栏出现“你好”等中文候选，点选上屏 → 用户确认成功

源码依据：Stevia 0.58 `src/pos-input-surface.c` 的 `insert_ibus_layout` 将
`('ibus','<engine>:<lang>')` 的 engine 匹配 completer；`pos-completer-uim.c`
里 `lang=cn` 的显示名 **Pinyin**，中英切换图标 `中/英`，基础布局 `us`。
0.54 才加入 uim completer；更早的版本只支持 hunspell/presage/varnam。

## 未完成

- 还没把 Phosh 0.58 升级与 uim 包写进自动构建脚本；`config/packages/phosh.list`
  仍用 resolute 源（只能装 Stevia 0.53）。重建 rootfs 时必须加入 stonking 升级步骤
  （或在仓库中提供 0.58 包/源码构建）并重算 hashes。
- 只验证了中文 Pinyin 与英文切换；日文 uim-anthy 随依赖安装但未测。
- 升级后基本服务仍 active（greetd/qbootctl/iio/hexagonrpcd/MHI retry/bluetooth/
  qsee loader），0 failed；仍需继续验收其余硬件。

## clean candidate 中的状态（2026-12-26 18:08）

- **已脚本化**：`build/install-phosh-runtime-packages.sh` 临时启用 stonking 并安装
  Stevia 0.58 + `phosh-osk-stevia-uim` + uim/uim-pinyin 后删除该 source；
  `build/configure-mobian-input-sources.sh` 写 mobian 的 dconf
  `[('xkb','us'),('ibus','uim:cn')]` 并把 current 设为 1。
- 新候选 ext4 中确认 `phosh-osk-stevia` / `phosh-osk-stevia-uim` 0.58.0-1、
  `uim-pinyin` 1:1.9.6-1build7；Phosh 用户会话里 `phosh-osk-stevia --allow-replacement`
  在运行；第一次及第二次冷启动后 gsettings sources/mru 仍为上述值。
- 用户此前在 live 上确认的“打开 layout menu → Pinyin → nihao 候选上屏”证据仍有效；
  clean candidate 上没有让用户重新打字验证中文候选，因此这一项不冒称新候选已复测。
