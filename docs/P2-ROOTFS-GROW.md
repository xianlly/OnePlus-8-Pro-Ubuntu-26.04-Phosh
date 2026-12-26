# P2 根分区 ext4 在线扩展到 80 GiB（2026-12-26）

## 问题

用户提醒“分区时给 Linux 分了 80GB，为何根分区显示 7.8G”。检查结果：

- GPT 中 `sda23`（PARTLABEL `debian`，文件系统 ext4）：
  `/sys/class/block/sda23/size` = **167,772,160** 个 512B 扇区
  = **85,899,345,920 B = 80.00 GiB**（`lsblk` / `parted -s /dev/sda unit MiB print` 一致：
  16148→98068MiB，81920MiB 的 debian 分区）。
- 但 ext4 superblock 的 `Block count` 是 **2,097,152**，Block size 4096
  = **8,589,934,592 B = 8 GiB**。`df -h /` → `/dev/sda23 7.8G 5.8G 2.0G 75%`。
- 结论：**刷写的是 8GiB rootfs 镜像，flash 到 80GiB 分区后 ext4 没有 grow 到分区末尾**。
  分区没丢，GPT 也无问题；只是文件系统大小仍是初始镜像大小。
- fstab 的 root 由 `UUID=89d1f32b-514d-465e-94a5-39ca88cde79e / ext4 defaults,noatime 0 1`
  挂载，没有变更。

## 修复（只改 ext4 元数据，不动 GPT）

在已挂载 `/` 的 ext4 上在线执行（1.47.2）：

```text
$ sudo resize2fs /dev/sda23
resize2fs 1.47.2 (1-Jan-2025)
/dev/sda23 上的文件系统已被挂载于 /；需要进行在线调整大小
old_desc_blocks = 1, new_desc_blocks = 10
/dev/sda23 上的文件系统大小已经调整为 20971520 个块（每块 4k）。
```

结果：

- Block count **20,971,520** × 4096 = 85,899,345,920 B = **80 GiB**。
- `df -h /`：`/dev/sda23  79G  5.8G  73G  8%`（之前 7.8G，2.0G avail，75%）。
- `dumpe2fs -h /dev/sda23`：Filesystem state clean（操作前），Block size 4096，
  Free blocks 19,115,583。分区仍为 80.00GiB。
- **没有改 GPT**（未用 parted/sgdisk 写）、没有改 super、没有改 boot 槽，
  只对 `sda23` 的 ext4 文件系统执行了 `resize2fs`。

## 注意

- 现有候选 raw 仍是 **8GiB 的 rootfs 镜像**（`config/p2-candidate.lock.json`
  的 rootfs.raw_size_bytes 8589934592），这是正常的可 flash 镜像大小；flash 到 80GiB
  debian 分区后需要执行 `resize2fs /dev/sda23` 才能用到全部空间。以后重打包时可在文档/
  first-boot 步骤中保留这步（未把自动 grow 服务写进 rootfs）。
- 现有 rootfs 镜像 hashes 不因本次 resize 改变（只改 sda23 上的在线文件系统元数据）。
- 之后安装 Flatpak/Flathub 等下载空间充足：`df` 73G avail。

## clean candidate 再次扩容（2026-12-26 18:08）

- 新候选 sparse `774b76d5…f60117a` 经 `fastboot -S 256M flash debian` 写入后，ext4
  再次只有 8GiB（2097152 blocks，df `/dev/sda23 7.8G 4.1G used 3.7G avail`）。
- 通过新候选的 USB NCM SSH 执行在线 `sudo resize2fs /dev/sda23`：输出
  `old_desc_blocks=1, new_desc_blocks=10`，文件系统变为 **20971520 (4k) blocks**；
  UUID 仍 `89d1f32b-514d-465e-94a5-39ca88cde79e`、state clean。
- 之后 `df -h /`: `/dev/sda23 79G 4.1G 75G 6% /`。仍然**没有改 GPT**、没有改 boot/super。
- 8GiB raw/zstd/sparse 镜像本身 hash 不受在线 resize 影响。
- **v2（sensor-local，sparse `e7e3001a…`）** 刷机后再次只得到 8GiB ext4，已再次在线
  `resize2fs /dev/sda23` 到 20971520 块：`df -h /` → `/dev/sda23 79G 4.1G 75G 6% /`，
  UUID 仍正确，仍未改 GPT 或任何分区表。
