#!/usr/bin/env bash
# Install the P2 Phosh runtime/application packages and the Stevia 0.58 +
# UIM/Pinyin upgrade into a prepared Ubuntu resolute rootfs.
#
# The P2 rootfs was initially built from config/packages/phosh.list with only
# the minimal desktop. On the live device we then installed the full Phosh
# suite, GNOME apps and Nura-aligned extras via apt, and temporarily used
# Ubuntu 26.10 ("stonking") for Stevia 0.58's UIM completer (Chinese Pinyin).
# This script captures those two steps for a clean candidate rebuild.
#
# Usage (as root on the arm64-emulation host):
#   build/install-phosh-runtime-packages.sh ROOTFS_DIR
#   DRY_RUN=1 build/install-phosh-runtime-packages.sh ROOTFS_DIR
#
# ROOTFS_DIR must already contain the compiled Nura userland and custom
# unudhcpd (build/build-userland.sh + build/build-runtime-tools.sh). It must
# not be a running system. No secrets or temporary passwords are handled here.
set -euo pipefail

if [ "$#" -ne 1 ]; then
    echo "usage: $0 ROOTFS_DIR" >&2
    exit 2
fi
ROOTFS=$(realpath "$1")
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
PKG_LIST="$REPO/config/packages/phosh.list"
[ "$(id -u)" -eq 0 ] || { echo "must run as root" >&2; exit 2; }
[ -x "$ROOTFS/usr/bin/apt-get" ] || { echo "not an Ubuntu rootfs: $ROOTFS" >&2; exit 2; }
[ -f "$PKG_LIST" ] || { echo "missing $PKG_LIST" >&2; exit 2; }
[ -x "$ROOTFS/usr/bin/unudhcpd" ] || { echo "custom /usr/bin/unudhcpd missing from rootfs" >&2; exit 2; }

cleanup_mounts=()
cleanup() {
    local m
    for ((i=${#cleanup_mounts[@]}-1; i>=0; i--)); do
        umount "${cleanup_mounts[$i]}" 2>/dev/null || true
    done
}
trap cleanup EXIT
mount_if_needed() {
    local target=$1 fstype=$2 source=${3:-$2}
    if ! mountpoint -q "$target"; then
        mount -t "$fstype" "$source" "$target"
        cleanup_mounts+=("$target")
    fi
}
mkdir -p "$ROOTFS/proc" "$ROOTFS/sys" "$ROOTFS/dev/pts"
mount_if_needed "$ROOTFS/proc" proc
mount_if_needed "$ROOTFS/sys" sysfs
mount_if_needed "$ROOTFS/dev/pts" devpts

# In WSL the stub-resolv.conf symlink is not resolvable inside the chroot.
if [ -L "$ROOTFS/etc/resolv.conf" ] || [ ! -s "$ROOTFS/etc/resolv.conf" ]; then
    rm -f "$ROOTFS/etc/resolv.conf"
    cp -L /etc/resolv.conf "$ROOTFS/etc/resolv.conf"
fi

run() {
    chroot "$ROOTFS" /usr/bin/env -i \
        HOME=/root \
        PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
        TERM=dumb LANG=C.UTF-8 LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive \
        "$@"
}

echo "== rootfs=$ROOTFS"
echo "== apt update (resolute)"
run apt-get -qq update

mapfile -t want < <(awk 'NF && $1 !~ /^#/ {print $1}' "$PKG_LIST" | sort -u | grep -vx unudhcpd)
echo "== requested packages: ${#want[@]} (unudhcpd is the custom built /usr/bin/unudhcpd)"
echo "== already installed before this step:"
run dpkg-query -W -f='${Package} ${Status}\n' 2>/dev/null | \
    awk '$2=="install" && $3=="ok" && $4=="installed"{print $1}' | wc -l

apt_opts=(-y -o Dpkg::Options::=--force-confold)
if [ "${DRY_RUN:-0}" = 1 ]; then
    echo "== DRY RUN: apt-get install"
    run apt-get "${apt_opts[@]}" --simulate install "${want[@]}"
    echo "== DRY RUN: stonking policy"
    run apt-cache policy phosh-osk-stevia phosh-osk-stevia-uim uim-pinyin
    exit 0
fi

echo "== installing Phosh full suite / apps / aligned packages (resolute)"
run apt-get "${apt_opts[@]}" install "${want[@]}"

echo "== enabling Ubuntu 26.10 stonking temporarily for Stevia 0.58 + UIM"
STONKING_MIRROR=${UBUNTU_MIRROR:-http://ports.ubuntu.com/ubuntu-ports/}
STONKING_MIRROR=${STONKING_MIRROR%/}
echo "== stonking mirror: $STONKING_MIRROR"
cat > "$ROOTFS/etc/apt/sources.list.d/stonking.list" <<EOF
deb $STONKING_MIRROR stonking main universe
deb $STONKING_MIRROR stonking-updates main universe
EOF
run apt-get -qq update
echo "== apt policy before upgrade:"
run apt-cache policy phosh-osk-stevia phosh-osk-stevia-uim uim-pinyin
run apt-get -y --no-install-recommends -t stonking install \
    phosh-osk-stevia phosh-osk-stevia-uim uim uim-pinyin
rm -f "$ROOTFS/etc/apt/sources.list.d/stonking.list"
run apt-get -qq update

echo "== fixing display manager choice after apt installed gdm3/phrog"
run systemctl disable gdm3.service >/dev/null 2>&1 || true
run systemctl mask gdm3.service >/dev/null 2>&1 || true
run systemctl enable greetd.service
ln -sfn /usr/lib/systemd/system/greetd.service \
    "$ROOTFS/etc/systemd/system/display-manager.service"
run systemctl enable qbootctl.service

echo "== important package versions"
run dpkg-query -W -f='${Package}\t${Version}\n' \
    phosh phoc phosh-osk-stevia phosh-osk-stevia-uim uim-pinyin \
    phosh-full phosh-phone gnome-software gnome-terminal nautilus \
    gnome-text-editor flatpak qbootctl gdm3 phrog 2>/dev/null | sort
echo "== installed package count:"
run dpkg-query -W -f='${Status}\n' | grep -c '^install ok installed$'
echo "== configure mobian input sources (Stevia 0.58 UIM Pinyin)"
bash "$REPO/build/configure-mobian-input-sources.sh" "$ROOTFS"
echo "INSTALL_PHOSH_RUNTIME_PACKAGES_DONE"
