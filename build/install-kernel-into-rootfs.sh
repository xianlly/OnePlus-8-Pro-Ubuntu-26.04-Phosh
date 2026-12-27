#!/usr/bin/env bash
# Install the locked Nura kernel staging tree into a prepared Ubuntu rootfs and
# regenerate the Ubuntu initramfs with initramfs-tools.
#
# Usage (as root):
#   build/install-kernel-into-rootfs.sh ROOTFS_DIR KERNEL_STAGE_DIR
#
# KERNEL_STAGE_DIR is the stage-rootfs produced by build/build-kernel.sh:
#   usr/lib/modules/7.2.0/...  boot/vmlinuz  boot/linux.efi  boot/config-7.2.0
#   usr/share/kernel/postmarketos-qcom-sm8250/kernel.release
# ROOTFS_DIR must have network apt access (for initramfs-tools) and enough free
# space. It must not be mounted as a running root.
set -euo pipefail
if [ "$#" -ne 2 ]; then
    echo "usage: $0 ROOTFS_DIR KERNEL_STAGE_DIR" >&2
    exit 2
fi
[ "$(id -u)" -eq 0 ] || { echo "must run as root" >&2; exit 2; }
ROOTFS=$(realpath "$1")
STAGE=$(realpath "$2")
KREL=7.2.0
for p in "$STAGE/usr/lib/modules/$KREL/modules.dep" "$STAGE/boot/vmlinuz" \
         "$STAGE/boot/config-$KREL" "$ROOTFS/usr/bin/apt-get"; do
    [ -e "$p" ] || { echo "missing kernel install input: $p" >&2; exit 2; }
done

echo "== install kernel $KREL module tree and boot files into $ROOTFS"
mkdir -p "$ROOTFS/usr/lib/modules" "$ROOTFS/boot"
rm -rf "$ROOTFS/usr/lib/modules/$KREL"
cp -a "$STAGE/usr/lib/modules/$KREL" "$ROOTFS/usr/lib/modules/"
install -m644 "$STAGE/boot/vmlinuz" "$ROOTFS/boot/vmlinuz-$KREL"
[ -f "$STAGE/boot/linux.efi" ] && install -m644 "$STAGE/boot/linux.efi" "$ROOTFS/boot/linux.efi-$KREL"
install -m644 "$STAGE/boot/config-$KREL" "$ROOTFS/boot/config-$KREL"
[ -f "$STAGE/usr/share/kernel/postmarketos-qcom-sm8250/kernel.release" ] && \
    install -m644 "$STAGE/usr/share/kernel/postmarketos-qcom-sm8250/kernel.release" \
        "$ROOTFS/boot/kernel-release-$KREL"

mounts=()
mount_if() {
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
mount_if "$ROOTFS/proc" proc
mount_if "$ROOTFS/sys" sysfs
mkdir -p "$ROOTFS/dev/pts"
if ! mountpoint -q "$ROOTFS/dev/pts"; then mount -t devpts devpts "$ROOTFS/dev/pts"; mounts+=("$ROOTFS/dev/pts"); fi

# WSL's /etc/resolv.conf points outside the rootfs; apt inside chroot needs a
# real file. assemble-p2-rootfs-image.sh restores the target stub symlink later.
if [ -L "$ROOTFS/etc/resolv.conf" ] || [ ! -s "$ROOTFS/etc/resolv.conf" ]; then
    rm -f "$ROOTFS/etc/resolv.conf"
    cp -L /etc/resolv.conf "$ROOTFS/etc/resolv.conf"
fi

chroot "$ROOTFS" /usr/bin/env -i \
    HOME=/root PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    TERM=dumb LANG=C.UTF-8 LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive \
    /bin/bash -c '
set -e
if ! dpkg-query -W -f="\${Status}\n" initramfs-tools 2>/dev/null | grep -q "install ok installed"; then
    apt-get -qq update
    apt-get -y --no-install-recommends install initramfs-tools zstd
fi
update-initramfs -c -k 7.2.0 -v
'
test -s "$ROOTFS/boot/initrd.img-$KREL"
echo "== kernel installed; initrd:"
ls -l "$ROOTFS/boot/initrd.img-$KREL" "$ROOTFS/boot/vmlinuz-$KREL"
sha256sum "$ROOTFS/boot/initrd.img-$KREL" "$ROOTFS/boot/vmlinuz-$KREL" \
          "$ROOTFS/boot/config-$KREL"
echo "INSTALL_KERNEL_INTO_ROOTFS_DONE"
