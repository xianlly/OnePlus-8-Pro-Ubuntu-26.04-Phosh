#!/usr/bin/env bash
# Build the Android boot v2 image for the OnePlus 8 Pro from the verified
# Ubuntu initramfs, Nura kernel vmlinuz and target DTB. Values mirror
# config/boot-layout.json (which is the source of truth for the header layout
# and cmdline). Usage:
#   build/build-boot-img.sh KERNEL_VMLINUZ KERNEL_DTB INITRD OUTPUT_BOOT_IMG
set -euo pipefail
if [ "$#" -ne 4 ]; then
    echo "usage: $0 KERNEL_VMLINUZ KERNEL_DTB INITRD OUTPUT_BOOT_IMG" >&2
    exit 2
fi
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
KERNEL=$(realpath "$1")
DTB=$(realpath "$2")
INITRD=$(realpath "$3")
OUT=$4
MKBOOTIMG=${MKBOOTIMG:-mkbootimg}
UNPACK_BOOTIMG=${UNPACK_BOOTIMG:-unpack_bootimg}
command -v "$MKBOOTIMG" >/dev/null || { echo "mkbootimg not installed: $MKBOOTIMG" >&2; exit 2; }
for p in "$KERNEL" "$DTB" "$INITRD"; do [ -s "$p" ] || { echo "missing input: $p" >&2; exit 2; }; done
UUID=89d1f32b-514d-465e-94a5-39ca88cde79e
CMDLINE="androidboot.slot_suffix=_a quiet clk_ignore_unused pd_ignore_unused cma=256M root=UUID=$UUID rootfstype=ext4 rootwait rw"
mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"
"$MKBOOTIMG" --header_version 2 \
    --kernel "$KERNEL" \
    --ramdisk "$INITRD" \
    --dtb "$DTB" \
    --pagesize 0x00001000 --base 0x00000000 \
    --kernel_offset 0x00008000 --ramdisk_offset 0x01000000 \
    --second_offset 0x00000000 --tags_offset 0x00000100 \
    --dtb_offset 0x0000000001f00000 --board '' \
    --cmdline "$CMDLINE" --output "$OUT"
test -s "$OUT"
echo "== boot image:"
ls -l "$OUT"
sha256sum "$OUT"
if command -v "$UNPACK_BOOTIMG" >/dev/null 2>&1; then
    check=$(mktemp -d /tmp/from-zero-boot.XXXXXX)
    trap 'rm -rf "$check"' EXIT
    "$UNPACK_BOOTIMG" --boot_img "$OUT" --out "$check" --format info > "$check/info.txt"
    grep -E 'header version:|page size:|cmdline:|kernel size:|ramdisk size:|dtb size:' "$check/info.txt" | head -16 || true
    [ "$(sha256sum "$check/kernel" | cut -d' ' -f1)" = "$(sha256sum "$KERNEL" | cut -d' ' -f1)" ]
    [ "$(sha256sum "$check/dtb" | cut -d' ' -f1)" = "$(sha256sum "$DTB" | cut -d' ' -f1)" ]
    [ "$(sha256sum "$check/ramdisk" | cut -d' ' -f1)" = "$(sha256sum "$INITRD" | cut -d' ' -f1)" ]
    echo "BOOT_IMG_PAYLOADS_VERIFIED"
fi
echo "BUILD_BOOT_IMG_DONE out=$OUT"
