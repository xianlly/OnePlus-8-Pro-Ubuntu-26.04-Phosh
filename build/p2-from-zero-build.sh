#!/usr/bin/env bash
# End-to-end local/from-zero driver for the Ubuntu resolute Phosh candidate.
#
# It regenerates (if missing):
#   * a fresh Ubuntu arm64 Phosh rootfs tarball with mmdebstrap (P1),
#   * a fresh Nura 7.2.0 kernel + modules/DTB staging from locked raw tarballs,
#   * prepared Nura userland source trees (or uses a validated pre-fetched cache),
# then builds a fresh rootfs from the tarball, compiles/installs all Nura
# userland including camera-spa, applies overlay, installs kernel/Ubuntu
# initramfs, creates 8GiB ext4 raw/zstd/sparse, and builds boot.img + dtbo.img.
#
# Usage (as root; typically inside the WSL Debian environment):
#   WORK_DIR=/home/.../from-zero SRC_DIR=/.../prepared-src \
#     build/p2-from-zero-build.sh
#
# Required inputs for a truly fresh run are the top-level locked kernel and
# pmaports tarballs; the script can fetch userland sources over the network if
# SRC_DIR is empty. For a cached/offline local rerun, seed SRC_DIR with
# build/fetch-userland-sources.sh + fetch-runtime-tools.sh outputs.
#
# Optional:
#   ROOTFS_DIR, OUT_DIR, P1_TAR, KERNEL_WORK_DIR, KERNEL_OUT_DIR, KERNEL_TREE,
#   KERNEL_STAGE, PMAPORTS_APPLIED, KERNEL_TAR, PMAPORTS_TAR, UBUNTU_MIRROR,
#   JOBS (default 4), ENABLE_OTA_FETCH (default 1 public), RESUME=1 to keep
#   an existing ROOTFS_DIR and its stage markers.
#   LOCAL_BACKUP=1 + LOCAL_* vars (see p2-rootfs-build.sh) for owner-local
#   proprietary/sensor data. FLATPAK_STATE_DIR optionally seeds cached
#   Flatpak/AppStream state only for local validation (not from Git).
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "must run as root" >&2; exit 2; }
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
WORK_DIR=${WORK_DIR:-"$REPO/.work/from-zero"}
OUT_DIR=${OUT_DIR:-"$REPO/out/from-zero"}
ROOTFS_DIR=${ROOTFS_DIR:-"$WORK_DIR/rootfs"}
P1_TAR=${P1_TAR:-"$WORK_DIR/p1/ubuntu-resolute-phosh.tar"}
KERNEL_WORK_DIR=${KERNEL_WORK_DIR:-"$WORK_DIR/kernel-work"}
KERNEL_OUT_DIR=${KERNEL_OUT_DIR:-"$WORK_DIR/kernel-out"}
KERNEL_TREE=${KERNEL_TREE:-"$KERNEL_WORK_DIR/linux"}
PMAPORTS_APPLIED=${PMAPORTS_APPLIED:-"$KERNEL_WORK_DIR/pmaports"}
KERNEL_STAGE=${KERNEL_STAGE:-"$KERNEL_OUT_DIR/stage-rootfs"}
KERNEL_TAR=${KERNEL_TAR:-"$REPO/linux-sm8250-7.2.0_git20261010.tar.gz"}
PMAPORTS_TAR=${PMAPORTS_TAR:-"$REPO/pmaports-435205da9604633a7691d3cb9489f3aa89262c82.tar.gz"}
SRC_DIR=${SRC_DIR:-"$WORK_DIR/userland-src"}
ROOTFS_STATE_DIR=${ROOTFS_STATE_DIR:-"$WORK_DIR/rootfs-state"}
JOBS=${JOBS:-4}
ENABLE_OTA_FETCH=${ENABLE_OTA_FETCH:-1}
RESUME=${RESUME:-0}
TMPDIR=${TMPDIR:-"$WORK_DIR/tmp"}
mkdir -p "$TMPDIR"
export TMPDIR
export JOBS ENABLE_OTA_FETCH
mkdir -p "$WORK_DIR" "$OUT_DIR"

log() { printf '[from-zero %s] %s\n' "$(date -u +%H:%M:%SZ)" "$*"; }
need() { for x in "$@"; do command -v "$x" >/dev/null || { echo "missing command: $x" >&2; exit 2; }; done; }
need mmdebstrap fakeroot curl tar sha256sum sha512sum
[ -f "$KERNEL_TAR" ] || { echo "missing KERNEL_TAR: $KERNEL_TAR" >&2; exit 2; }
[ -f "$PMAPORTS_TAR" ] || { echo "missing PMAPORTS_TAR: $PMAPORTS_TAR" >&2; exit 2; }

if [ ! -s "$P1_TAR" ]; then
    log "P1 tar missing; rebuilding a fresh Ubuntu resolute Phosh rootfs (this takes ~30 min via qemu-user)"
    p1dir=$(dirname "$P1_TAR")
    [ "$(basename "$P1_TAR")" = ubuntu-resolute-phosh.tar ] || {
        echo "P1_TAR must end in /ubuntu-resolute-phosh.tar for automatic build" >&2; exit 2; }
    mkdir -p "$p1dir"
    OUTDIR="$p1dir" JOBS="$JOBS" bash "$REPO/build/p1-rootfs.sh" ubuntu-resolute phosh
fi

if [ ! -s "$KERNEL_STAGE/usr/lib/modules/7.2.0/modules.dep" ] || [ ! -s "$KERNEL_TREE/arch/arm64/boot/vmlinuz" ]; then
    log "fresh kernel stage missing; building locked kernel (232 patches) from raw tarballs"
    WORK_DIR="$KERNEL_WORK_DIR" OUT_DIR="$KERNEL_OUT_DIR" JOBS="$JOBS" \
        KERNEL_TAR="$KERNEL_TAR" PMAPORTS_TAR="$PMAPORTS_TAR" \
        bash "$REPO/build/build-kernel.sh"
fi
[ -d "$PMAPORTS_APPLIED/temp" ] || { echo "missing applied pmaports: $PMAPORTS_APPLIED" >&2; exit 2; }

need_sources() {
    for d in libssc-0.4.4 iio-3.9-src libqmi-master modemmanager-src libcamera-0.8.0 \
             pipewire-1.6.12 hexagonrpc-0.5.0-src libfprint-src 81voltd-src \
             qsee-supplicant-src usb-signaller-src networkmanager-src; do
        [ -d "$SRC_DIR/$d" ] || return 1
    done
}
need_runtime_sources() { [ -d "$SRC_DIR/pil-squasher-src" ] && [ -d "$SRC_DIR/unudhcpd-0.5.0-src" ]; }
if ! need_sources; then
    log "preparing userland source trees (fetch verified archives/commits and apply patches)"
    SRC_DIR="$SRC_DIR" bash "$REPO/build/fetch-userland-sources.sh" "$PMAPORTS_APPLIED"
fi
if ! need_runtime_sources; then
    log "preparing pil-squasher/unudhcpd source trees"
    SRC_DIR="$SRC_DIR" bash "$REPO/build/fetch-runtime-tools.sh"
fi

if [ "$RESUME" != 1 ]; then
    case "$ROOTFS_DIR" in
        "$WORK_DIR"/*) ;;
        *) echo "refusing to remove ROOTFS_DIR outside WORK_DIR: $ROOTFS_DIR" >&2; exit 2 ;;
    esac
    log "fresh extraction: $P1_TAR -> $ROOTFS_DIR"
    rm -rf "$ROOTFS_DIR" "$ROOTFS_STATE_DIR"
    mkdir -p "$ROOTFS_DIR"
    tar -xpf "$P1_TAR" -C "$ROOTFS_DIR"
fi

log "building rootfs (finalize -> runtime tools -> Phosh runtime packages -> all userland -> overlay -> kernel/initramfs)"
SRC_DIR="$SRC_DIR" PMAPORTS_APPLIED="$PMAPORTS_APPLIED" KERNEL_STAGE="$KERNEL_STAGE" \
ROOTFS_STATE_DIR="$ROOTFS_STATE_DIR" \
    bash "$REPO/build/p2-rootfs-build.sh" "$ROOTFS_DIR"

log "building boot.img from fresh vmlinuz + target DTB + fresh Ubuntu initramfs"
KERNEL_VMLINUZ="$KERNEL_TREE/arch/arm64/boot/vmlinuz"
KERNEL_DTB="$KERNEL_TREE/arch/arm64/boot/dts/qcom/sm8250-oneplus-instantnoodlep.dtb"
INITRD="$ROOTFS_DIR/boot/initrd.img-7.2.0"
bash "$REPO/build/build-boot-img.sh" "$KERNEL_VMLINUZ" "$KERNEL_DTB" "$INITRD" "$OUT_DIR/boot.img"
bash "$REPO/build/build-dtbo.sh" "$PMAPORTS_APPLIED" "$OUT_DIR/dtbo.img"

# assemble cleans transient build state and makes the raw/zstd/sparse image set.
bash "$REPO/build/assemble-p2-rootfs-image.sh" "$ROOTFS_DIR" "$OUT_DIR"

{
    echo "date=$(date -u +%FT%TZ)"
    echo "git_commit=$(git -c safe.directory="$REPO" -C "$REPO" rev-parse HEAD 2>/dev/null || echo unknown)"
    echo "p1_tar=$P1_TAR"
    echo "p1_tar_sha256=$(sha256sum "$P1_TAR" | cut -d' ' -f1)"
    echo "kernel_tar_sha512=$(sha512sum "$KERNEL_TAR" | cut -d' ' -f1)"
    echo "pmaports_tar_sha256=$(sha256sum "$PMAPORTS_TAR" | cut -d' ' -f1)"
    echo "kernel_release=$(cat "$KERNEL_OUT_DIR/kernelrelease.txt" 2>/dev/null || echo unknown)"
    echo "src_dir=$SRC_DIR"
    echo "params_boot_a_first_22831104=$(head -c 22831104 "$OUT_DIR/boot.img" 2>/dev/null | sha256sum | cut -d' ' -f1)"
    echo "note=boot_a prefix sentinel is informational; Switch to Phosh is not included in a release and old APKs pin older maintainer boot hashes"
} > "$OUT_DIR/BUILD-INFO.txt"
cat "$OUT_DIR/BUILD-INFO.txt"
echo "P2_FROM_ZERO_BUILD_DONE out=$OUT_DIR"
