#!/usr/bin/env bash
# Build the complete P2 Ubuntu Phosh rootfs from a fresh P1 root tree.
#
# This is the missing rootfs-stage orchestration: finalize a newly extracted
# Ubuntu resolute Phosh tree, compile the locked runtime tools + Nura userland
# (including camera-spa for libcamera 0.8), install the runtime package set,
# apply the device overlay, optional owner-local data, install the kernel and
# regenerate the Ubuntu initramfs. It does NOT create images/boot.img; the
# from-zero driver calls assemble-p2-rootfs-image.sh and build-boot-img.sh
# after this script succeeds.
#
# Usage (as root):  build/p2-rootfs-build.sh ROOTFS_DIR
# Required env:
#   SRC_DIR             prepared source trees from fetch-userland-sources.sh
#                       and fetch-runtime-tools.sh
#   PMAPORTS_APPLIED    pmaports 435205da + 100 Nura patches
#   KERNEL_STAGE        build-kernel.sh's stage-rootfs (7.2.0 modules+boot)
# Optional env:
#   ROOTFS_STATE_DIR    per-step markers (kept outside rootfs, for retries)
#   JOBS                parallel jobs (default 4)
#   MOBIAN_PASSWORD / ROOT_PASSWORD  passed only to finalize (not committed)
#   ENABLE_OTA_FETCH    default 1 (public/GitHub). Local task passes 0 and
#                       injects user backups with the LOCAL_* vars below.
#   LOCAL_BACKUP=1      run local-only proprietary + sensor data injection
#   LOCAL_ODM_ACDB_TAR, LOCAL_PHONE_FIRMWARE_TAR,
#   LOCAL_VENDOR_SENSORS_TAR, LOCAL_ODM_SENSOR_TAR, LOCAL_DSP_SDSP_TAR
#   FLATPAK_STATE_DIR   optional locally cached var/lib/flatpak state (when
#                       reproducing the v4 Flathub cache without re-bootstrap)
#   NURA_FIRMWARE_DIR   optional firmware tree to overlay (the 483-file/272MB
#                       Nura firmware set; fresh mmdebstrap has only ~3 files,
#                       without it GPU/DSP initramfs boot fails). This is
#                       vendor firmware, supplied locally, never committed.
#   P2_FORCE=1          ignore completed stage markers
set -euo pipefail
if [ "$#" -ne 1 ]; then
    echo "usage: $0 ROOTFS_DIR" >&2
    exit 2
fi
[ "$(id -u)" -eq 0 ] || { echo "must run as root" >&2; exit 2; }
ROOTFS=$(realpath "$1")
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
: "${SRC_DIR:?set SRC_DIR to prepared source trees}"
: "${PMAPORTS_APPLIED:?set PMAPORTS_APPLIED to the applied pmaports tree}"
: "${KERNEL_STAGE:?set KERNEL_STAGE to kernel stage-rootfs}"
[ -x "$ROOTFS/usr/bin/apt-get" ] || { echo "not an extracted Ubuntu rootfs: $ROOTFS" >&2; exit 2; }
[ -d "$ROOTFS/etc" ] || { echo "invalid rootfs: $ROOTFS" >&2; exit 2; }
[ -d "$PMAPORTS_APPLIED/temp" ] || { echo "bad PMAPORTS_APPLIED: $PMAPORTS_APPLIED" >&2; exit 2; }
[ -f "$KERNEL_STAGE/usr/lib/modules/7.2.0/modules.dep" ] || { echo "kernel stage missing 7.2.0 modules" >&2; exit 2; }
JOBS=${JOBS:-4}
[[ "$JOBS" =~ ^[0-9]+$ && "$JOBS" -ge 1 ]] || { echo "bad JOBS" >&2; exit 2; }
ENABLE_OTA_FETCH=${ENABLE_OTA_FETCH:-1}
if [ "${LOCAL_BACKUP:-0}" = 1 ] && [ "$ENABLE_OTA_FETCH" != 0 ]; then
    echo "LOCAL_BACKUP=1 requires ENABLE_OTA_FETCH=0 (public builds must keep default 1)" >&2
    exit 2
fi
for d in libssc-0.4.4 iio-3.9-src libqmi-master modemmanager-src libcamera-0.8.0 \
         pipewire-1.6.12 hexagonrpc-0.5.0-src libfprint-src 81voltd-src \
         qsee-supplicant-src usb-signaller-src networkmanager-src \
         pil-squasher-src unudhcpd-0.5.0-src; do
    [ -d "$SRC_DIR/$d" ] || { echo "missing prepared source tree: $SRC_DIR/$d" >&2; exit 2; }
done

STATE=${ROOTFS_STATE_DIR:-"$ROOTFS/../.p2-rootfs-state-$(basename "$ROOTFS")"}
mkdir -p "$STATE"
step_done() { [ -f "$STATE/$1.done" ]; }
run_step() {
    local name=$1; shift
    if step_done "$name" && [ "${P2_FORCE:-0}" != 1 ]; then
        echo "== skip $name (already completed; marker $STATE/$name.done)"
        return 0
    fi
    echo "== $name"
    "$@"
    : > "$STATE/$name.done"
}

mounts=()
mount_if() { # target fstype
    local target=$1 type=$2
    if ! mountpoint -q "$target"; then
        mkdir -p "$target"
        mount -t "$type" "$type" "$target"
        mounts+=("$target")
    fi
}
cleanup() {
    for ((i=${#mounts[@]}-1; i>=0; i--)); do umount "${mounts[$i]}" 2>/dev/null || true; done
}
trap cleanup EXIT
mkdir -p "$ROOTFS/proc" "$ROOTFS/sys" "$ROOTFS/dev/pts" "$ROOTFS/mnt/from-zero-repo"
mount_if "$ROOTFS/proc" proc
mount_if "$ROOTFS/sys" sysfs
mount_if "$ROOTFS/dev/pts" devpts
if ! mountpoint -q "$ROOTFS/mnt/from-zero-repo"; then
    mount --bind "$REPO" "$ROOTFS/mnt/from-zero-repo"
    mounts+=("$ROOTFS/mnt/from-zero-repo")
fi

# apt/chroot in WSL needs a real resolv.conf; assemble restores the target symlink.
if [ -L "$ROOTFS/etc/resolv.conf" ] || [ ! -s "$ROOTFS/etc/resolv.conf" ]; then
    rm -f "$ROOTFS/etc/resolv.conf"
    cp -L /etc/resolv.conf "$ROOTFS/etc/resolv.conf"
fi

env_args=(
    HOME=/root PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
    TERM=dumb LANG=C.UTF-8 LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive
    "MOBIAN_PASSWORD=${MOBIAN_PASSWORD:-}" "ROOT_PASSWORD=${ROOT_PASSWORD:-}"
)
run_chroot() { chroot "$ROOTFS" /usr/bin/env -i "${env_args[@]}" "$@"; }

copy_src() {
    rm -rf "$ROOTFS/root/probe-src"
    mkdir -p "$ROOTFS/root/probe-src"
    cp -a "$SRC_DIR/." "$ROOTFS/root/probe-src/"
    chown -R root:root "$ROOTFS/root/probe-src"
    echo "copied source trees: $(du -sh "$ROOTFS/root/probe-src" | awk '{print $1}')"
}

do_local_injection() {
    : "${LOCAL_ODM_ACDB_TAR:?set LOCAL_ODM_ACDB_TAR}"
    : "${LOCAL_PHONE_FIRMWARE_TAR:?set LOCAL_PHONE_FIRMWARE_TAR}"
    : "${LOCAL_VENDOR_SENSORS_TAR:?set LOCAL_VENDOR_SENSORS_TAR}"
    : "${LOCAL_ODM_SENSOR_TAR:?set LOCAL_ODM_SENSOR_TAR}"
    : "${LOCAL_DSP_SDSP_TAR:?set LOCAL_DSP_SDSP_TAR}"
    bash "$REPO/build/inject-local-proprietary-data.sh" "$ROOTFS" \
        "$LOCAL_ODM_ACDB_TAR" "$LOCAL_PHONE_FIRMWARE_TAR"
    bash "$REPO/build/inject-local-sensor-data.sh" "$ROOTFS" \
        "$LOCAL_VENDOR_SENSORS_TAR" "$LOCAL_ODM_SENSOR_TAR" \
        "$LOCAL_PHONE_FIRMWARE_TAR" "$LOCAL_DSP_SDSP_TAR"
    if [ -n "${FLATPAK_STATE_DIR:-}" ]; then
        [ -d "$FLATPAK_STATE_DIR" ] || { echo "missing FLATPAK_STATE_DIR: $FLATPAK_STATE_DIR" >&2; return 2; }
        rm -rf "$ROOTFS/var/lib/flatpak"
        mkdir -p "$ROOTFS/var/lib"
        cp -a "$FLATPAK_STATE_DIR" "$ROOTFS/var/lib/flatpak"
        echo "seeded local Flatpak/AppStream state: $(du -sh "$ROOTFS/var/lib/flatpak" | awk '{print $1}')"
    fi
}

do_firmware_overlay() {
    : "${NURA_FIRMWARE_DIR:?set NURA_FIRMWARE_DIR to extracted Nura /usr/lib/firmware}"
    [ -d "$NURA_FIRMWARE_DIR" ] || { echo "missing NURA_FIRMWARE_DIR: $NURA_FIRMWARE_DIR" >&2; return 2; }
    mkdir -p "$ROOTFS/usr/lib/firmware"
    cp -a "$NURA_FIRMWARE_DIR/." "$ROOTFS/usr/lib/firmware/"
    chown -R root:root "$ROOTFS/usr/lib/firmware"
    for f in qcom/sm8250/OnePlus/instantnoodlep/a650_zap.mbn \
             qcom/a650_gmu.bin.zst qcom/a650_sqe.fw.zst \
             postmarketos/adsp.mbn postmarketos/slpi.mbn; do
        [ -e "$ROOTFS/usr/lib/firmware/$f" ] || { echo "firmware overlay missing: $f" >&2; return 2; }
    done
    echo "firmware files now: $(find "$ROOTFS/usr/lib/firmware" -type f | wc -l), $(du -sh "$ROOTFS/usr/lib/firmware" | awk '{print $1}')"
}

# A fresh P1 tar has no mobian user yet; finalize first so input-sources can run as uid 1000.
run_step 01-finalize-before-packages \
    run_chroot /bin/bash /mnt/from-zero-repo/build/finalize-ubuntu-rootfs.sh
run_step 02-copy-prepared-sources copy_src
run_step 03-runtime-tools \
    run_chroot /usr/bin/env SRC_DIR=/root/probe-src BUILD_ROOT=/tmp/from-zero-runtime-tools JOBS="$JOBS" \
        /bin/bash /mnt/from-zero-repo/build/build-runtime-tools.sh
run_step 04-runtime-packages \
    bash "$REPO/build/install-phosh-runtime-packages.sh" "$ROOTFS"
# Build the Nura forks AFTER apt installed stock libs/plugins, so camera-spa in
# particular is not overwritten by Ubuntu's libspa-0.2-libcamera package.
run_step 05-userland-build \
    run_chroot /usr/bin/env SRC_DIR=/root/probe-src BUILD_ROOT=/tmp/from-zero-userland JOBS="$JOBS" \
        /bin/bash /mnt/from-zero-repo/build/build-userland.sh
if [ -n "${NURA_FIRMWARE_DIR:-}" ]; then
    run_step 05b-firmware-overlay do_firmware_overlay
fi
run_step 06-device-overlay \
    env ENABLE_OTA_FETCH="$ENABLE_OTA_FETCH" \
        bash "$REPO/build/apply-nura-device-overlay.sh" "$ROOTFS" "$PMAPORTS_APPLIED"
run_step 07-finalize-after-overlay \
    run_chroot /bin/bash /mnt/from-zero-repo/build/finalize-ubuntu-rootfs.sh
run_step 07b-mobian-power-policy \
    bash "$REPO/build/configure-mobian-power-policy.sh" "$ROOTFS"
if [ "${LOCAL_BACKUP:-0}" = 1 ]; then
    run_step 08-local-backup-data do_local_injection
fi
run_step 09-kernel-and-initramfs \
    bash "$REPO/build/install-kernel-into-rootfs.sh" "$ROOTFS" "$KERNEL_STAGE"

echo "P2_ROOTFS_BUILD_DONE rootfs=$ROOTFS"
echo "state_dir=$STATE"
