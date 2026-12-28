# 分区教程 / Partitioning guide

**简体中文** · **English**

> [!CAUTION]
> **状态：尚未编写、尚未验证。这不是可执行教程。**
> **Status: not written and not validated. This is not an executable guide.**
> 请不要按猜测执行分区、`dd` 写 GPT、`sgdisk` 或 `parted` 命令。
> Do not guess or run partitioning, `dd` writes to GPT, `sgdisk` or `parted`
> commands from this page.

## 简体中文

本页是**独立分区教程**的占位入口，不与主刷机教程混写。主 README 的刷机流程以手机
**已经存在**一个专用的 `debian` ext4 分区为前提（验证机约 80 GiB、节点
`/dev/block/by-name/debian`，通常为 `/dev/sda23`）。如何从原厂 ColorOS 创建它，目前没有
经过验证、可以公开照抄的步骤。

现在能确认的边界：

- 本页暂时不提供从原厂 ColorOS 创建、扩容、备份或恢复分区的操作步骤，也不提供危险的
  半成品命令。
- 主 README 的刷写流程只写 `debian` 分区和 `boot_a`；不会写入 `super`，也不应该动 GPT、
  `dtbo`、`boot_b`、`userdata` 或 `persist`。这和 Nura 上游把 Linux rootfs 写进 `super`
  的布局不同。
- 还没有 `debian` 分区的手机**不要开始刷入**。如果以后决定编写本篇教程，需要先把备份、
  分区表改动、恢复/回滚路径和独立真机验证证据补齐，再公开具体步骤。

返回主 README：[简体中文](../README.md) · [English](../README.en.md)

## English

This page is the separate placeholder for the **partitioning guide**; it is kept
out of the main flashing tutorial on purpose. The main README's flashing procedure
assumes the phone **already has** a dedicated `debian` ext4 partition (about
80 GiB on the validation phone; `/dev/block/by-name/debian`, normally
`/dev/sda23`). There are currently no verified, publicly copyable steps for
creating it from stock ColorOS.

The boundaries that hold today:

- This page provides no stock-ColorOS partition creation, resize, backup or
  restore procedure yet, and deliberately contains no risky half-finished
  commands.
- The main flashing flow writes only the `debian` partition and `boot_a`; it does
  not write `super`, and it should not touch GPT, `dtbo`, `boot_b`, `userdata` or
  `persist`. This differs from Nura upstream's layout, which writes the Linux
  rootfs into `super`.
- **Do not start flashing if you do not already have the `debian` partition.**
  Before this guide is written, backup, partition-table changes, recovery and
  rollback, and independent on-device validation evidence all need to be in place
  before any concrete steps are published.

Back to the main README: [简体中文](../README.md) · [English](../README.en.md)
