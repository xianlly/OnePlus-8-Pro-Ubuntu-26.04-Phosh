# P2 Nura 的 Phosh 软件清单与我们的对齐（2026-12-26）

## 来源

Nura 的 README “Desktop” 章节（`reference/nura/README.md` 98–106 行）给出安装命令：

```sh
apk add xdg-user-dirs
apk add postmarketos-base-ui-audio-backend-pipewire xwayland
apk add postmarketos-ui-phosh stevia-schemas
apk add doas
```

Nura 发布 rootfs 的 APK world 里是 `postmarketos-ui-console`（不是 Phosh），所以“装 Phosh 后会有什么”要从 pmaports 435205da 的软件包元数据推：

- `main/postmarketos-ui-phosh/APKBUILD` (pkgver=33)
  - `depends` = bluez, cellbroadcastd, greetd-phrog, phosh, phosh-wallpapers,
    postmarketos-base-ui-gnome, postmarketos-base-ui-gnome-mobile,
    postmarketos-base-ui-qt-tweaks, postmarketos-base-ui-qt-wayland,
    postmarketos-usb-moded, sound-theme-phosh, udiskie,
    xdg-desktop-portal-phosh, xdg-desktop-portal-wlr
  - `depends_systemd` = libcap-utils；默认 OSK 子包 = **phosh-osk-stub**
  - `_pmb_recommends` = phosh-mobile-settings, phosh-tour
- `main/postmarketos-base-ui-gnome/APKBUILD` (pkgver=14)
  - depends = gcr-ssh-agent, glycin-loaders-all, glycin-thumbnailer,
    gnome-backgrounds, gnome-bluetooth, gnome-keyring, gst-thumbnailers,
    iio-sensor-proxy, modemmanager, polkit-elogind, postmarketos-artwork-wallpapers,
    postmarketos-base-ui, postmarketos-base-ui-audio, postmarketos-base-ui-networkmanager,
    power-profiles-provider, xdg-desktop-portal-gtk, xdg-user-dirs, xdg-user-dirs-gtk,
    xwayland
  - gnome_software 子包 = gnome-software + gnome-software-plugin-apk
  - `_pmb_recommends` = **cups, decibels, firefox-esr, flatpak, fprintd, g4music,
    gnome-calculator, gnome-calendar, gnome-clocks, gnome-console, gnome-contacts,
    gnome-maps, gnome-text-editor, gnome-user-share, gnome-weather, gst-libav,
    gst-plugins-bad, gst-plugins-good, gst-plugins-rs-dav1d, gvfs-full, loupe,
    nautilus, papers, rygel, showtime, snapshot, tuned-ppd**
- `main/postmarketos-base-ui-gnome-mobile/APKBUILD` (pkgver=2)
  - `_pmb_recommends` = calls, chatty, lpa-gtk, mobile-config-firefox,
    postmarketos-tweaks-setting-definitions, ttyescape, vvmplayer

（`postmarketos-base-ui-qt-tweaks/qt-wayland` 子包在 APKBUILD 中只是放环境变量脚本，
没有额外软件依赖。）

机器可读记录在 `config/nura-phosh-alignment.json`。

## 这次实际对齐的变更

**补装 6 个 Nura 推荐、Ubuntu 有对应且之前未安装的包**（`apt-get -y ... install`，
rc=0；dpkg 行数 1645 → 1688，含依赖 +43 个包，`systemctl --failed` 空）：

| Nura 推荐 | Ubuntu 包 | 已装版本 |
|---|---|---|
| cups | cups | 2.4.16-1ubuntu1 |
| gnome-user-share | gnome-user-share | 48.2-1 |
| udiskie | udiskie | 2.6.2-1 |
| gst-thumbnailers | gst-audio-thumbnailer | 1.0.0-0ubuntu1 |
| gst-thumbnailers | gst-video-thumbnailer | 1.0.0-0ubuntu1 |
| vvmplayer | vvmplayer | 2.6-1build1 |

这 6 个包已加入 `config/packages/phosh.list`。同处还显式列出已装的等价包：
`gapless`（=g4music）、`gnome-bluetooth-sendto`、`glycin-loaders`、
`glycin-thumbnailers`、`gst-audio-thumbnailer`、`gst-video-thumbnailer`。

**已有且已对齐（Ubuntu 包名相同）**：phosh, phosh-wallpapers, phosh-mobile-settings,
phosh-tour, gnome-software, gnome-software-plugin-flatpak, flatpak, fprintd,
gnome-calculator, gnome-calendar, gnome-clocks, gnome-console, gnome-contacts,
gnome-maps, gnome-text-editor, gnome-weather, loupe, nautilus, papers, showtime,
gnome-snapshot, gnome-calls, chatty, gnome-backgrounds, gnome-keyring, gcr4,
glycin-loaders, glycin-thumbnailers, gstreamer1.0-libav, gstreamer1.0-plugins-bad,
gstreamer1.0-plugins-good, gvfs-backends, rygel, xdg-desktop-portal-gtk,
xdg-desktop-portal-wlr, xdg-desktop-portal-phosh, xdg-user-dirs, xdg-user-dirs-gtk,
cellbroadcastd, sound-theme-phosh, libcap2-bin, power-profiles-daemon, iio-sensor-proxy,
modemmanager, bluez, xwayland, pipewire/wireplumber 等。

**同物异名/拆分**：

- `g4music` → Ubuntu 包名 **gapless**（同一 upstream G4Music；desktop id 仍是
  `com.github.neithern.g4music.desktop`）
- `gnome-bluetooth` → **gnome-bluetooth-sendto**
- `gvfs-full` → **gvfs-backends**
- `glycin-loaders-all`/`glycin-thumbnailer` → **glycin-loaders** + **glycin-thumbnailers**
- `gst-thumbnailers` → **gst-audio-thumbnailer** + **gst-video-thumbnailer**
- `gnome-software-plugin-apk` → **gnome-software-plugin-flatpak**（本系统用 Flathub）
- `power-profiles-provider` → **power-profiles-daemon**
- `postmarketos-base-ui-audio-backend-pipewire` → **pipewire/pipewire-pulse/wireplumber**
- `greetd-phrog` → **greetd**（我们的 `/etc/greetd/config.toml` 自动登录 Phosh；
  phosh-core 的 phrog drop-in 已用同名覆盖回原配置）

## Ubuntu 无法直接对齐的条目（如实记录，不强行安装）

- **`phosh-osk-stub`**：Ubuntu 无包。本机用 `phosh-osk-stevia` 0.58 + UIM/Pinyin
  （用户已验证中文输入），默认 OSK 采用 Stevia，与 Nura 的 stub 不同。
- **`tuned-ppd`**：Ubuntu 有 2.25.1，但 `Conflicts: power-profiles-daemon`。已装
  `power-profiles-daemon 0.30-2` 提供同一 power-profile 角色，保留 PPD，不装 tuned-ppd。
- **`firefox-esr`**：Ubuntu 无 firefox-esr（`firefox` 是 snap 过渡包）；
  已装 `epiphany-browser`（Ubuntu phosh-core Recommends）。`mobile-config-firefox` 无包。
- **`decibels`**：Ubuntu resolute apt 无该包；Flathub 有 `org.gnome.Decibels`
  （已搜索到，未安装）。
- **`lpa-gtk`, `ttyescape`, `mobile-config-firefox`,
  `postmarketos-tweaks-setting-definitions`, `postmarketos-usb-moded`**：无 Ubuntu apt
  对应或为 Alpine 专属；`postmarketos-tweaks-setting-definitions` 由已装
  phosh-mobile-settings 承担同类角色。`postmarketos-usb-moded` 的依赖
  `usb-signaller` 已源码构建、`usb-moded-notify`（USB 模式选择弹窗）也已从上游
  f97ccef1 安装为 mobian user service（见 P2-USB-NETWORK.md）。
- **`gst-plugins-rs-dav1d`**：Ubuntu resolute apt 未找到 `gstreamer1.0-plugins-rs`；
  GStreamer libav/bad/good/ugly 已装。Qt 两个子包仅是 env 脚本（不是软件），未装
  `qtwayland` 库（这是 Nura 包本身也不带的额外库）。

## 仍然保留的“我们额外装的”软件（Nura 推荐列表未列）

`gnome-terminal`, `gnome-music`, `gnome-system-monitor`, `gnome-disk-utility`,
`gnome-logs`, `gnome-characters`, `file-roller`, `wl-clipboard`, `phosh-games`,
`phosh-plugins`, `gnome-usage`, `livi`。

其中 phosh-games/plugins、gnome-usage、livi 是 Ubuntu `phosh-full` 的 Recommends
（我们此前用 `apt-get` 默认 recommends=true 安装），其余是早先“常用 GNOME 应用”步骤
显式装的。本次是**补齐 Nura 推荐**，未擅自卸载既有功能（superset）。若要严格只保留
Nura 集合，可再评估删除这些 extras；`gnome-music` 与 `gapless`（G4Music）功能重叠。
`epiphany-browser` 是 Ubuntu phosh-core 推荐，对应 Nura 的 Firefox ESR。

## 结论

Nura 安装 `postmarketos-ui-phosh` 后推荐/带入的应用集合，在 Ubuntu 上能对应的部分
现在已经补齐（新增 6 包）。其余是发行版专属包/同名不同实现，已在
`config/nura-phosh-alignment.json` 和本文逐项记录；没有把 Alpine 包名生搬到 apt。
