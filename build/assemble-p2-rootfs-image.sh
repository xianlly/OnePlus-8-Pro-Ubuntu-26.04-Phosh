#!/usr/bin/env bash
# Clean up a prepared P2 Ubuntu rootfs directory and assemble the 8 GiB ext4
# raw image, zstd copy, and Android sparse image for fastboot.
#
# This is the last, deterministic-by-input stage. It does not install packages,
# build userland, or run the overlay; see P2-REPRODUCIBILITY.md for the full
# sequence that prepared ROOTFS_DIR. It never touches a phone.
#
# Usage (as root):
#   build/assemble-p2-rootfs-image.sh ROOTFS_DIR OUTPUT_DIR
# Optional env: RAW_SIZE=8G (the size used by the validated candidate).
set -euo pipefail
if [ "$#" -ne 2 ]; then echo "usage: $0 ROOTFS_DIR OUTPUT_DIR" >&2; exit 2; fi
ROOTFS=$(realpath "$1")
OUTDIR=$(realpath -m "$2")
RAW_SIZE=${RAW_SIZE:-8G}
ROOT_UUID=89d1f32b-514d-465e-94a5-39ca88cde79e

[ "$(id -u)" -eq 0 ] || { echo "must run as root" >&2; exit 2; }
for c in mke2fs e2fsck dumpe2fs debugfs img2simg zstd sha256sum; do
    command -v "$c" >/dev/null || { echo "missing host tool: $c" >&2; exit 2; }
done
[ -x "$ROOTFS/usr/bin/usb-signaller" ] || { echo "rootfs is not a prepared P2 tree" >&2; exit 2; }
[ -s "$ROOTFS/usr/bin/unudhcpd" ] || { echo "custom unudhcpd missing from rootfs" >&2; exit 2; }
[ -s "$ROOTFS/usr/lib/systemd/user/usb-moded-notify.service" ] || { echo "usb-moded-notify missing" >&2; exit 2; }
if findmnt -rn -o TARGET | awk -v r="$ROOTFS" '$0==r || index($0,r"/")==1 {found=1} END{exit !found}'; then
    echo "ROOTFS still has mounted submounts; unmount them first" >&2
    exit 2
fi

echo "== cleanup transient build state"
rm -rf "$ROOTFS/tmp"/* "$ROOTFS/tmp"/.[!.]* 2>/dev/null || true
rm -rf "$ROOTFS/var/cache/apt"/*.bin "$ROOTFS/var/cache/apt/archives"/*.deb 2>/dev/null || true
rm -rf "$ROOTFS/var/lib/apt/lists"/* 2>/dev/null || true
rm -rf "$ROOTFS/root/.cargo" "$ROOTFS/root/.cache" "$ROOTFS/root/probe-src" 2>/dev/null || true
rm -rf "$ROOTFS/usr/src"/* 2>/dev/null || true
rm -rf "$ROOTFS/run/user" 2>/dev/null || true
chmod -R u=rwX,go=rX "$ROOTFS/usr/local/share/nura" 2>/dev/null || true
rm -f "$ROOTFS/etc/resolv.conf" "$ROOTFS/etc/machine-id"
ln -s ../run/systemd/resolve/stub-resolv.conf "$ROOTFS/etc/resolv.conf"
: > "$ROOTFS/etc/machine-id"

# Belt-and-braces assertions on the pieces that matter for first boot.
[ -L "$ROOTFS/etc/systemd/system/display-manager.service" ] || { echo "display-manager not a symlink" >&2; exit 1; }
[ "$(readlink -f "$ROOTFS/etc/systemd/system/display-manager.service")" = /usr/lib/systemd/system/greetd.service ] || { echo "display-manager is not greetd" >&2; exit 1; }
[ "$(readlink "$ROOTFS/etc/systemd/system/gdm3.service" || true)" = /dev/null ] || { echo "gdm3 not masked" >&2; exit 1; }
[ "$(readlink -f "$ROOTFS/etc/systemd/system/default.target")" = /usr/lib/systemd/system/graphical.target ] || { echo "default target not graphical" >&2; exit 1; }
grep -q 'XDG_CURRENT_DESKTOP=Phosh:GNOME' "$ROOTFS/etc/greetd/config.toml" || { echo "greetd env missing" >&2; exit 1; }
grep -q 'VA_DEC0 Volume.*74' "$ROOTFS/usr/share/alsa/ucm2/OnePlus8Pro/HiFi.conf" || { echo "mic gain patch missing" >&2; exit 1; }
[ -s "$ROOTFS/home/mobian/.config/dconf/user" ] || { echo "mobian gsettings not written" >&2; exit 1; }
if [ -e "$ROOTFS/etc/systemd/system/multi-user.target.wants/oneplus-ota-fetch.service" ]; then
    echo "== oneplus-ota-fetch.service: ENABLED (default public/OTA path)"
else
    echo "== oneplus-ota-fetch.service: disabled (local backup path)"
fi

mkdir -p "$OUTDIR"
RAW="$OUTDIR/ubuntu-resolute-phosh.img"
ZST="$OUTDIR/ubuntu-resolute-phosh.img.zst"
SPARSE="$OUTDIR/ubuntu-resolute-phosh.sparse.img"
echo "== rootfs size after cleanup: $(du -sk "$ROOTFS" | awk '{print $1}') KiB"
echo "== create $RAW_SIZE ext4 (fixed UUID $ROOT_UUID); this can take several minutes"
rm -f "$RAW" "$ZST" "$SPARSE"
truncate -s "$RAW_SIZE" "$RAW"
mke2fs -q -t ext4 -F -U "$ROOT_UUID" -L oneplus-phosh -m 1 -d "$ROOTFS" "$RAW"
echo "== fsck"
e2fsck -fn "$RAW" > "$OUTDIR/e2fsck.log" 2>&1
tail -8 "$OUTDIR/e2fsck.log"
dumpe2fs -h "$RAW" 2>/dev/null | grep -E 'Filesystem UUID|Filesystem volume name|Block count|Free blocks|Block size|Filesystem state|Inode count' | head -12

echo "== Android sparse for fastboot"
img2simg "$RAW" "$SPARSE"
echo "== zstd copy"
zstd -q -T0 -3 --long=27 -f "$RAW" -o "$ZST"

echo "== hashes"
sha256sum "$RAW" "$ZST" "$SPARSE" | tee "$OUTDIR/SHA256SUMS"
ls -l "$RAW" "$ZST" "$SPARSE"
echo "ASSEMBLE_P2_ROOTFS_IMAGE_DONE"
