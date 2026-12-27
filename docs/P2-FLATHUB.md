# P2 Flathub on Phosh（SJTU 镜像，2026-12-26）

> **v4 历史成功（2026-12-26 21:45；v5 from-zero 已保留同一缓存/服务与验证）**：
> 已解决，timer 加超时上限。普通 `flatpak update --appstream`
> 在 WiFi 下仍会被 Flathub delta 卡住；后来复用了 **2026-12-25 Nura 上成功过的
> localhost Range 代理**，AppStream 14 秒拉取成功，缓存嵌入 v3/v4 镜像；第二次冷启动
> 的 appstream timer 自动成功拉取 `appstream2/aarch64`（GPG summary+commit）。
> `flatpak search org.gnome.Calculator` 返回 Flathub 51.1；remote 已恢复 SJTU，代理已停。
> v3 后续有一次 boot 的 timer 因 `flatpak update --appstream` 卡满 300s 而 degraded；
> **v4 将 service 改为 `timeout --kill-after=5s 60s`、TimeoutStartSec=90、dash 前缀**，
> v4 两次 boot timer 都成功（17s / 11s）且 `systemctl` running、0 failed。实际 Flathub
> 应用安装/GNOME Software 界面仍未测。详见文末“最终成功”。

## 结果

- 设备已经有：`flatpak 1.16.6-1`、`gnome-software 50.0-1`、
  `gnome-software-plugin-flatpak 50.0-1`（此前未写入构建包清单，已补进
  `config/packages/phosh.list`）。
- **system remote**：`flathub → https://mirror.sjtu.edu.cn/flathub`（启用）。
  `flatpak search org.gnome.Calculator` → `org.gnome.Calculator | flathub | 51.1`，
  `flatpak remote-info flathub org.gnome.Calculator` 正常（下载约 1.9MB，
  runtime `org.gnome.Platform/aarch64/51`）。
- GNOME Software 的 `gnome-software.service` 已重启以加载新 remote。
  **还没有实际通过 Flathub 安装/启动一个应用**（只验证 remote、AppStream、search、
  remote-info）；请用户可在 GNOME Software 里确认 Flathub 应用列表。

## 镜像选择：SJTU，而不是 USTC

实测（从手机测）：

| 源 | 结果 |
|---|---|
| 官方 `dl.flathub.org/repo/flathub.flatpakrepo` | HTTP 200，1.57s |
| `mirror.sjtu.edu.cn/flathub/flathub.flatpakrepo` | HTTP 200，0.65s |
| USTC `mirrors.ustc.edu.cn/flathub/flathub.flatpakrepo` | 404（USTC 不托管这个文件） |
| TUNA / SUSTech 同名路径 | 404 |

USTC 的 help（`https://mirrors.ustc.edu.cn/help/flathub.html`）说明其用法是**先加官方
flatpakrepo 再用 `remote-modify --url=https://mirrors.ustc.edu.cn/flathub`**，并且是
**缓存**：metadata 每小时同步，objects/deltas 动态缓存，未命中时 **302 到 Flathub 官方**。

实际尝试 USTC 后：配置成功，`flatpak remote-ls` 可列出 aarch64 应用；但
`flatpak update --appstream -y` 180s 超时。`OSTREE_DEBUG_HTTP=1` 显示 USTC 未命中
`appstream2/aarch64` 的 delta，302 到 `dl.flathub.org`；从官方下载实测仅约
**90 KB/s**（20s 1.8MB/31.4MB），还有 11MB 的另一块。同一 delta 从 SJTU 实测
**1.77 MB/s**（15s 26MB/31.4MB，经 ftp/s3.sjtu），并有缓存。用户同意“如果 SJTU
网络更好就换成 SJTU”，所以最终把 remote 设为 **SJTU**。

若以后 SJTU 的路径失效，可换回 `flatpak remote-modify --system flathub --url=...`，
常见顺序是 official → USTC/SJTU。GPG key 始终是 Flathub 官方 key。

## 持久化（仓库）

- `build/device-files/flathub-sjtu.flatpakrepo`：从官方 flatpakrepo (4040B) 仅改
  `Url=https://mirror.sjtu.edu.cn/flathub`，保留完整官方 GPGKey。sha256
  `490198b342509e6034925f2911487d28d1dc80a81fe352d450f0480489505d80`。
- `build/device-files/oneplus-flathub-sjtu` → `/usr/local/bin/oneplus-flathub-sjtu`
- `build/device-files/oneplus-flathub-sjtu.service` →
  `/etc/systemd/system/oneplus-flathub-sjtu.service`（oneshot，enable 到 multi-user.target）。
  脚本：
  ```
  flatpak remote-add --system --if-not-exists --from flathub /usr/share/oneplus/flathub-sjtu.flatpakrepo
  flatpak remote-modify --system flathub --url=https://mirror.sjtu.edu.cn/flathub
  ```
  **必须保留第二行的显式 remote-modify**：从零添加时 libostree/flatpak 日志出现
  “Added remote flathub to SJTU → Modified remote flathub to https://dl.flathub.org/repo/”
  （应用可能跟随 summary 中重定向），我们再 modify 回 SJTU；最终 remote 是 SJTU。
- `build/device-files/oneplus-flathub-appstream.service` + `.timer`：
  `OnBootSec=60s` 后执行 `flatpak update --appstream -y`（oneshot，失败忽略，
  TimeoutStartSec=300），让 clean boot 后的 GNOME Software 也有 Flathub 应用列表。
  已 enable；当前设备手动触发（启动 timer 时 OnBootSec 已过）14:29:18→14:29:23 成功，
  日志 `Pulled appstream2/aarch64 from flathub`，GPG summary+commit 验证。
- `build/apply-nura-device-overlay.sh` 安装上述文件并链接 SJTU service /
  appstream timer。`config/packages/phosh.list` 加 `flatpak`, `gnome-software`,
  `gnome-software-plugin-flatpak`。

## 测试记录

1. `flatpak remote-add --if-not-exists ... https://dl.flathub.org/repo/flathub.flatpakrepo`
   再 `remote-modify --url=USTC`：`flatpak remote-ls` 成功（aarch64 应用列表）。
2. USTC AppStream 超时 → 临时 SJTU 下载 → `flatpak search` 出现 calculator 结果；
   切回 USTC 后 AppStream 已本地化，`sudo flatpak update --appstream -y` 快速成功。
3. 用户指示优先 SJTU：`remote-modify --url=https://mirror.sjtu.edu.cn/flathub`；
   `sudo flatpak update --appstream -y` rc0，search 与 remote-info 正常。
4. 从零测试 SJTU ensure service：删除 `flathub` remote → `systemctl start
   oneplus-flathub-sjtu.service`（3s，Result=success）→ `flatpak remotes` URL 为 SJTU。
   删除 remote 也清掉了 AppStream，立即 search 无结果；随后
   `sudo flatpak update --appstream -y`（SJTU，几秒）恢复，search 正常。
   因此新增了 boot 后 60s 的 appstream timer。
5. 装好 timer 后启用即运行成功：14:29:18 service → 14:29:23 pulled
   `appstream2/aarch64`；随后重启 `gnome-software.service`；现为 active。

## 限制 / 待做

- 尚未实际 `flatpak install` 一个 Flathub 应用并启动；GNOME Software 是否已显示
  Flathub 列表/可安装仍需用户界面确认（用户可打开 Software 搜索 Calculator 等）。
- SJTU 的长期可用性/带宽未评估；其 flathub.flatpakrepo 本身仍指官方，我们使用
  vendored 文件改 URL。若 SJTU 失效或未缓存，可能回落到官方（慢）。
- 候选 raw/sparse 还没有重打包；重建后的 rootfs 必须运行这个 overlay 才会带 remote。
- 下载 app 可能依赖大量 runtime（例如 GNOME Platform ~数百 MB）；根分区现在是 80GiB
  已 grow，有 73G 可用（见 P2-ROOTFS-GROW.md）。

## clean candidate 复测（2026-12-26 18:08）：remote 成功，AppStream 未完成

新候选（sparse `774b76d5…`）上：

- `oneplus-flathub-sjtu.service` 开机成功执行，日志
  `system: Modified remote flathub to https://mirror.sjtu.edu.cn/flathub`；
  `flatpak remotes --system` 确认 `flathub https://mirror.sjtu.edu.cn/flathub`。
- 但 09:57:39 的 `oneplus-flathub-appstream.service`（timer OnBootSec=60s）在移动数据
  稳定（09:59:04）之前运行，立即失败：
  `Error updating appstream2: No such ref 'appstream2/aarch64' in remote flathub;
   Error updating appstream: No such ref 'appstream/aarch64' in remote flathub`。
  service 未设为失败（ExecStart 前有 `-`），timer active。
- 等 mobile up 后手动 `flatpak update --appstream -y`：打印 Updating，但 120s 超时；
  `flatpak search org.gnome.Calculator` 返回 `No matches found`。
- 从 Windows 查镜像：`https://mirror.sjtu.edu.cn/flathub/summary` 现在 302 →
  `https://ftp.sjtu.edu.cn/flathub/summary` 再 301 → `https://dl.flathub.org/repo/summary`
  （200，13,060,665 B）。所以问题包含外部镜像不再直接缓存 AppStream 的现状，不只是
  timer 顺序。当前没有实际 Flathub app 被安装。
- 待续：给 appstream 刷新加真实联网/成功后重试；评估其他镜像或官方源；实际装/启动
  一个 Flathub 应用并在 GNOME Software 目视。此前 live 在 WiFi 下的成功记录仍保留，
  但不能算作 clean candidate 的 AppStream 验收。

## v2 连上 WiFi 后重试：remote-ls 可用，AppStream 仍卡在 delta（19:08）

v2 刷机后通过本地保存的 NM profile 恢复 WiFi（`wlp1s0 connected Xiaomi Pad 5`，
192.168.7.146，第二次冷启动后自动 192.168.7.236）。随后：

- `oneplus-flathub-sjtu.service` 成功；final repo config 的 remote URL 仍为
  `https://mirror.sjtu.edu.cn/flathub`。
- **`flatpak remote-ls --system --app --columns=name,application flathub` 成功**
  列出应用（lm-studio、opencode、BlueBubbles、Cantara、chunker、comaps、calculator
  等等），说明 remote summary 和 WiFi 网络可用。
- `sudo systemctl start oneplus-flathub-appstream.service` 在 WiFi 下跑满
  `TimeoutStartSec=300`，结果 `timeout`；没有 appstream 文件、`flatpak search` 无结果。
- 多轮手动 `flatpak update --appstream -y --ostree-verbose`（均未完成）：
  - SJTU URL，普通，900s：下载并应用约 50MB 的 static delta、写 commit 后，
    连接停在 SJTU 端点数分钟不前进，timeout；
  - SJTU + 临时关闭 IPv6 默认路由 + `--no-static-deltas`，900s：同样在 delta 阶段停；
  - SJTU + repo config `http2=false`：下载并 execute 50MB delta、写 commit 后，卡在
    下一个 delta part；
  - 临时 remote URL 改官方 `https://dl.flathub.org/repo/` + `http2=false`：在
    `starting fetch of deltapart .../1` 时停住；
  - 清空 `repo/tmp` partial staging 和 summaries 后用 `--no-static-deltas` 重试：
    新 staging 仍拉 delta index/part，写 commit 后停下。
- 检查：WiFi 下 `curl` 到 Flathub 仅约 66–180KB/s 且不稳定；SJTU summary 现在 302 →
  ftp.sjtu.edu.cn → dl.flathub.org。但单纯带宽慢不足以解释——日志显示写 commit 后
  长时间完全无进度，多个 URL/HTTP2 设置相同。疑似 Flathub/OSTree 的 indexed delta
  上游问题，本地未能定根因。
- 试验后已恢复 live repo config 为 SJTU、移除 `http2=false`、清掉 partial staging；
  没改 tracked overlay 里的 appstream service timeout（后续若上游恢复，建议加真正重试/延长 timeout）。
- **结论：Flathub 只到 remote-ls，AppStream/search/实际安装仍未通过。**

## 最终成功（v3，19:54）：复用 2026-12-25 Nura 的 localhost Range 代理

回顾旧记录
`D:/oneplus8pro-snapshots/repo/oneplus8pro-trixie/docs/NURA-FLATPAK-2026-12-25.md`
（Nura/Alpine, Flatpak 1.18.6）：当时装 `flatpak + flatpak-systemd +
gnome-software-plugin-flatpak + flatpak-xdg-utils`；官方 flatpakrepo 加 GPG/remote 后
URL 指向 USTC；`remote-ls` 2s 返回 3175 个应用，但 `flatpak update --appstream`
卡在 USTC 302 回源的官方大对象。于是临时在手机 `127.0.0.1:8899` 跑 Python 代理：
USTC 命中内容透传，302 到 dl.flathub.org 的大对象用 **16 线程 × 512KB HTTP Range**
并行下载并拼接；临时 remote URL 指向本地代理，appstream 约 3 分钟完成；完成后恢复
USTC URL 并停止代理。没有实际安装 app。代理代码已复制为本仓库
[`build/flathub_local_proxy.py`](../build/flathub_local_proxy.py)。

本轮在 Debian v2 live 上复刻：

- 将代理代码传到手机 `/tmp/p93_flathub_local_proxy.py`；清理 partial
  staging/commitpartial；`nohup python3 ...` 起在 127.0.0.1:8899（pid 9195）。
- `sudo flatpak remote-modify --system flathub --url=http://127.0.0.1:8899/flathub`。
- 代理日志：`summary.idx PASS 200 10001 0.3s`；`delta-index FASTDONE 500 9.9s`；
  `commitmeta FAST`。`sudo flatpak update --appstream -y --ostree-verbose` **rc=0，
  约 14 秒**；生成
  `/var/lib/flatpak/appstream/flathub/aarch64/05bdb49b9f8c1090caf51b58aa9bba57ee2644ed5d527f5ca211f861f21ffbc8/appstream.xml`
  （50,267,111 B）及 `appstream.xml.gz`（11,094,417 B）。
- `flatpak search org.gnome.Calculator` 返回 Flathub 51.1；`flatpak remotes` 确认
  remote 可控。
- 恢复：`sudo flatpak remote-modify --system flathub --url=https://mirror.sjtu.edu.cn/flathub`；
  杀掉代理（`pgrep` 无结果）。缓存状态 `/var/lib/flatpak` 约 110MB。
- 取回 live `/var/lib/flatpak`（tar sha256 `c4b9a56a…`）嵌入 rootfs → 新 v3。
- v3 第一次启动：内嵌 cache 使 `flatpak search` 直接可用；首次 boot timer 在 WiFi
  恢复前失败一次（镜像不带凭据）；恢复 WiFi profile 后手动 `flatpak update --appstream -y`
  rc=0，cache 更新到 commit c27de8a9…（xml 50,275,480 B / gz 11,095,939 B）。
- **v3 第二次冷启动**：WiFi 已持久化、自动连接 192.168.7.142；timer 自动运行成功：
  `libostree pull from 'flathub' for appstream2/aarch64 complete`、
  `security: GPG: summary+commit`、`system: Pulled appstream2/aarch64 from flathub`
  （11s）；search 仍正常；无代理进程；remote 仍 SJTU。
- **v3 后续 boot 的 degraded 修复（进入 v4）**：有一次 WiFi 未就绪时
  `flatpak update --appstream` 卡满 `TimeoutStartSec=300`，systemd 报 timeout/failed。
  将 `build/device-files/oneplus-flathub-appstream.service` 改为
  `ExecStart=-/usr/bin/timeout --kill-after=5s 60s /usr/bin/flatpak update --appstream -y`
  且 `TimeoutStartSec=90`。live 测试 1.9s 返回、systemd running、search 仍正常。
- **v4 两次冷启动**：第一次 boot timer 成功 `Pulled appstream2/aarch64`（17s、11.6MB）；
  第二次 boot 成功 11s（GPG summary+commit）；`systemctl` running、0 failed；
  `flatpak search org.gnome.Calculator` → Flathub 51.1；remote SJTU、无代理。

**未做**：实际 `flatpak install` / `flatpak run` 一个 Flathub 应用，以及 GNOME
Software UI 目视。代理是一次性引导，不常驻；镜像已内嵌完成后的 AppStream cache。
`flatpak update --appstream` 的 timer 是 best-effort，v4 加了 60s 上限，避免慢网/
离线 boot 再次把 systemd 拖成 degraded；内嵌 cache 本身仍可离线搜索。
