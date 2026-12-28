#!/usr/bin/env bash
# Fetch the pinned unofficial Nura release and extract ONLY its firmware tree
# into NURA_FIRMWARE_DIR for the source build. Nothing is written to a phone.
#
# Usage:
#   build/fetch-nura-firmware.sh [OUTPUT_DIR]
#
# Default OUTPUT_DIR: ${WORK_DIR:-<repo>/.work/from-zero}/nura-firmware/firmware
# Local testing may set NURA_ZIP=/path/to/oneplus-instantnoodlep-install.zip to
# reuse an existing download. Both the archive and its rootfs payload are still
# checked against the pinned SHA-256 values below.
#
# Peak temporary space is roughly 3.2 GiB (zip -> sparse -> raw -> ext4
# partition), and the final firmware tree is 483 files / about 273 MiB.
# Run on a build host/runner only. This script never uses fastboot.
set -euo pipefail

REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
DEFAULT_OUT="${WORK_DIR:-$REPO/.work/from-zero}/nura-firmware/firmware"
OUT=$(realpath -m -- "${1:-$DEFAULT_OUT}")

NURA_RELEASE_TAG=v2026.11.29
NURA_ARCHIVE_NAME=oneplus-instantnoodlep-install.zip
NURA_ARCHIVE_URL="https://github.com/darknagel/oneplus-instantnoodlep-nura-unofficial/releases/download/$NURA_RELEASE_TAG/$NURA_ARCHIVE_NAME"
NURA_ARCHIVE_SHA256=430ba359d48bde5e1ebc1d899a8b104064f4cc995be04d5a8993307fbad1ce20
NURA_ROOTFS_NAME=oneplus-instantnoodlep-rootfs.img
NURA_ROOTFS_SHA256=4d1c718d612e52a46c76f106eec02369487716c097d7707521f72bab69ac4828

case "$OUT" in
    ""|"/"|"$HOME"|"$REPO")
        echo "refusing unsafe firmware output directory: $OUT" >&2
        exit 2
        ;;
esac
for c in curl unzip simg2img python3 dd debugfs sha256sum find; do
    command -v "$c" >/dev/null || { echo "missing host tool: $c" >&2; exit 2; }
done

mkdir -p "$(dirname -- "$OUT")"
tmp=$(mktemp -d "$(dirname -- "$OUT")/.nura-firmware-download.XXXXXX")
trap 'rm -rf -- "${tmp:-}"' EXIT

check_sha256() {
    local expected=$1 path=$2
    printf '%s  %s\n' "$expected" "$path" | sha256sum -c -
}

archive="$tmp/$NURA_ARCHIVE_NAME"
if [ -n "${NURA_ZIP:-}" ]; then
    archive=$(realpath -- "$NURA_ZIP")
    echo "== using existing Nura archive: $archive"
else
    echo "== downloading pinned Nura $NURA_RELEASE_TAG archive (about 607 MB)"
    curl -fL --retry 3 --retry-delay 5 --output "$archive" "$NURA_ARCHIVE_URL"
fi
check_sha256 "$NURA_ARCHIVE_SHA256" "$archive"

echo "== extract Nura rootfs sparse image"
unzip -q -j "$archive" "*/$NURA_ROOTFS_NAME" -d "$tmp"
sparse="$tmp/$NURA_ROOTFS_NAME"
[ -s "$sparse" ] || { echo "Nura rootfs image missing from archive" >&2; exit 1; }
check_sha256 "$NURA_ROOTFS_SHA256" "$sparse"
if [ -z "${NURA_ZIP:-}" ]; then
    rm -f -- "$archive"
fi

echo "== convert sparse image and locate its ext4 root partition"
simg2img "$sparse" "$tmp/nura-rootfs.raw"
rm -f -- "$sparse"
python3 - "$tmp/nura-rootfs.raw" "$tmp/nura-partition.env" <<'PY'
import struct
import sys

image, env_out = sys.argv[1:3]
candidates = []
with open(image, "rb") as f:
    # The pinned Nura image has a 4K-sector GPT. Probe both usual sector sizes
    # so the check still works if a future pinned image uses 512-byte sectors.
    for sector_size in (512, 4096):
        f.seek(sector_size)
        header = f.read(92)
        if header[:8] != b"EFI PART":
            continue
        entry_lba, count, entry_size = struct.unpack_from("<QII", header, 72)
        if not (0 < count <= 1024 and 128 <= entry_size <= 4096):
            continue
        f.seek(entry_lba * sector_size)
        entries = f.read(count * entry_size)
        for i in range(count):
            entry = entries[i * entry_size : (i + 1) * entry_size]
            if entry[:16] == b"\0" * 16:
                continue
            first_lba, last_lba = struct.unpack_from("<QQ", entry, 32)
            offset = first_lba * sector_size
            size = (last_lba - first_lba + 1) * sector_size
            f.seek(offset + 1024)
            superblock = f.read(64)
            if len(superblock) == 64 and superblock[56:58] == b"\x53\xef":
                candidates.append((size, sector_size, offset, i))

if not candidates:
    raise SystemExit("no ext4 partition found in the pinned Nura GPT image")
# The pinned image has two ext4 partitions (the smaller one is not the
# rootfs). Choose the largest ext4 candidate, not merely the first one.
size, sector_size, offset, partno = max(candidates)
with open(env_out, "w", encoding="ascii") as f:
    print(f"NURA_PART_SECTOR_SIZE={sector_size}", file=f)
    print(f"NURA_PART_OFFSET={offset}", file=f)
    print(f"NURA_PART_BYTES={size}", file=f)
print(
    f"found ext4 GPT partition {partno}: sector={sector_size} "
    f"offset={offset} bytes={size}"
)
PY
# shellcheck disable=SC1091
. "$tmp/nura-partition.env"
case "${NURA_PART_OFFSET:-}" in
    ''|*[!0-9]*|0) echo "invalid ext4 partition offset" >&2; exit 1 ;;
esac
case "${NURA_PART_BYTES:-}" in
    ''|*[!0-9]*|0) echo "invalid ext4 partition size" >&2; exit 1 ;;
esac

dd if="$tmp/nura-rootfs.raw" of="$tmp/nura-root.ext4" \
    bs=4M iflag=skip_bytes,count_bytes \
    skip="$NURA_PART_OFFSET" count="$NURA_PART_BYTES" status=none
rm -f -- "$tmp/nura-rootfs.raw"

echo "== extract /usr/lib/firmware (read-only debugfs; non-root chown warnings are harmless)"
mkdir -p "$tmp/dumped"
if ! debugfs -R "rdump /usr/lib/firmware $tmp/dumped" "$tmp/nura-root.ext4" \
        >"$tmp/debugfs.log" 2>&1; then
    tail -60 "$tmp/debugfs.log" >&2
    exit 1
fi
rm -f -- "$tmp/nura-root.ext4"
src="$tmp/dumped/firmware"
[ -d "$src" ] || { echo "debugfs did not produce the firmware tree" >&2; exit 1; }

count=$(find "$src" -type f | wc -l | tr -d ' ')
if [ "$count" -ne 483 ]; then
    echo "unexpected firmware file count: $count (expected 483)" >&2
    exit 1
fi
for f in \
    qcom/sm8250/OnePlus/instantnoodlep/a650_zap.mbn \
    qcom/a650_gmu.bin.zst \
    qcom/a650_sqe.fw.zst \
    postmarketos/adsp.mbn \
    postmarketos/slpi.mbn; do
    [ -s "$src/$f" ] || { echo "firmware tree is missing: $f" >&2; exit 1; }
done

rm -rf -- "$OUT"
mv -- "$src" "$OUT"
echo "NURA_FIRMWARE_FETCH_DONE dir=$OUT files=$count source=$NURA_RELEASE_TAG"
