#!/usr/bin/env bash
# Reproduce the verified Nura kernel build (7.2.0_git20261010 + 232 patches).
#
# Usage:
#   sudo bash build/build-kernel.sh
#
# Inputs (override via env):
#   KERNEL_TAR    linux-sm8250-7.2.0_git20261010.tar.gz
#   PMAPORTS_TAR  pmaports-435205da9604633a7691d3cb9489f3aa89262c82.tar.gz
#   WORK_DIR      build tree (default <repo>/.work/kernel-ci)
#   OUT_DIR       logs/staging output (default <repo>/.work/kernel-out)
#   JOBS          parallel compile jobs (default nproc)
#   PREPARE_ONLY  1 = stop after verified input/patch preparation (fast check)
#
# The local verified run used WSL Debian 13 x86_64 with clang 19.1.7 + lld;
# GitHub Actions uses the native arm64 runner. Requires: git, python3, patch,
# make, clang, lld, llvm-* tools, flex, bison, bc, pahole, libssl-dev,
# libelf-dev, zstd/lz4/xz/cpio/kmod.
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
WORK=${WORK_DIR:-"$ROOT/.work/kernel-ci"}
OUT=${OUT_DIR:-"$ROOT/.work/kernel-out"}
JOBS=${JOBS:-$(nproc)}
KERNEL_TAR=${KERNEL_TAR:-"$ROOT/linux-sm8250-7.2.0_git20261010.tar.gz"}
PMAPORTS_TAR=${PMAPORTS_TAR:-"$ROOT/pmaports-435205da9604633a7691d3cb9489f3aa89262c82.tar.gz"}
EXPECT_KERNEL_SHA512=05df1589411d2817fecc403402f1dea2c405c5de102bf92e23089e430fc2c623702bd778fbea5b87f70ea02e9eff7f02a7de292f895d47ff40ae88dafdfbab58
EXPECT_PMAPORTS_SHA256=38bcb8f3a3b1c0ead2557c1ebfba7ba1208f863dd5427f191583ff53448bad80
EXPECT_PATCH_ORDER_SHA256=73219cce6ae13a01bbf4d621301b81310034466c8e1fb7a10df26ea1e06d8fb6
KBUILD_VERSION=114-postmarketos-qcom-sm8250

die() { echo "ERROR: $*" >&2; exit 1; }
need() { command -v "$1" >/dev/null || die "missing command: $1"; }
for c in git python3 patch make clang ld.lld pahole sha512sum sha256sum; do need "$c"; done

[ -f "$KERNEL_TAR" ] || die "kernel tarball missing: $KERNEL_TAR"
[ -f "$PMAPORTS_TAR" ] || die "pmaports tarball missing: $PMAPORTS_TAR"
echo "[1/7] verifying inputs"
got=$(sha512sum "$KERNEL_TAR" | cut -d' ' -f1)
[ "$got" = "$EXPECT_KERNEL_SHA512" ] || die "kernel tar SHA-512 mismatch: $got"
got=$(sha256sum "$PMAPORTS_TAR" | cut -d' ' -f1)
[ "$got" = "$EXPECT_PMAPORTS_SHA256" ] || die "pmaports tar SHA-256 mismatch: $got"

rm -rf "$WORK" "$OUT"
mkdir -p "$WORK/pmaports" "$WORK/linux" "$OUT/stage-rootfs/usr" "$OUT/stage-rootfs/boot"

echo "[2/7] pmaports 435205da + 100 Nura pmaports patches"
tar -xzf "$PMAPORTS_TAR" --strip-components=1 -C "$WORK/pmaports"
git -C "$WORK/pmaports" init -q
git -C "$WORK/pmaports" add -A
git -C "$WORK/pmaports" -c user.name=ci -c user.email=ci@localhost commit -qm baseline
n=0
for p in "$ROOT"/reference/nura/pmaports-patches/*.patch; do
    git -C "$WORK/pmaports" -c user.name=ci -c user.email=ci@localhost am -q "$p" >> "$OUT/pmaports-am.log" 2>&1 || die "git am failed: $p"
    n=$((n+1))
done
[ "$n" -eq 100 ] || die "expected 100 pmaports patches, applied $n"
echo "  pmaports patches applied: $n"

echo "[3/7] kernel source + 232 Nura kernel patches"
tar -xzf "$KERNEL_TAR" --strip-components=1 -C "$WORK/linux"
PKG="$WORK/pmaports/device/testing/linux-postmarketos-qcom-sm8250"
cp "$PKG/config-postmarketos-qcom-sm8250.aarch64" "$WORK/linux/.config"
cp "$WORK/linux/.config" "$OUT/config.nura-original"
python3 - "$PKG/APKBUILD" > "$OUT/kernel-patch-order.txt" <<'PY'
import re,sys
s=open(sys.argv[1],encoding='utf-8').read()
m=re.search(r'^source="(.*?)^"',s,re.M|re.S)
if not m: raise SystemExit('no source= block in APKBUILD')
names=[x.strip() for x in m.group(1).splitlines() if x.strip().endswith('.patch')]
if not names: raise SystemExit('no kernel patches parsed')
print('\n'.join(names))
PY
order_sha=$(sha256sum "$OUT/kernel-patch-order.txt" | cut -d' ' -f1)
[ "$order_sha" = "$EXPECT_PATCH_ORDER_SHA256" ] || die "kernel patch order hash mismatch: $order_sha"
cd "$WORK/linux"
n=0
while IFS= read -r name; do
    patch -p1 --forward --silent < "$PKG/$name" || die "kernel patch failed: $name"
    n=$((n+1))
done < "$OUT/kernel-patch-order.txt"
[ "$n" -eq 232 ] || die "expected 232 kernel patches, applied $n"
echo "  kernel patches applied: $n"
if [ "${PREPARE_ONLY:-0}" = "1" ]; then
    echo "PREPARE_ONLY=1: stopping before olddefconfig/build"
    echo "PREPARE_OK kernel_patches=$n pmaports_patches=100"
    exit 0
fi

# P2: user-requested USB webcam class and AR9271 monitor-mode support. The
# postmarketOS config leaves both disabled. Select them as loadable modules so
# the kernel/DTB/boot image identity is unchanged; olddefconfig resolves their
# dependencies (uvc/uvcvideo/videobuf2-vmalloc and ath9k-hw/common/ath9k_htc).
# The live verification used a matching modules-only build of this same tree;
# see docs/P2-USB-UVC-AR9271.md.
scripts/config --enable MEDIA_USB_SUPPORT
scripts/config --module USB_VIDEO_CLASS
scripts/config --module ATH9K_HTC

echo "[4/7] olddefconfig (host clang may be older than Nura's clang 23)"
make ARCH=arm64 LLVM=1 olddefconfig > "$OUT/olddefconfig.log" 2>&1 || die "olddefconfig failed"
for want in CONFIG_MEDIA_USB_SUPPORT=y CONFIG_USB_VIDEO_CLASS=m CONFIG_UVC_COMMON=m \
            CONFIG_VIDEOBUF2_VMALLOC=m CONFIG_ATH9K_HTC=m CONFIG_ATH9K_HW=m \
            CONFIG_ATH9K_COMMON=m; do
    grep -qx "$want" .config || die "requested USB/UVC/AR9271 config was not resolved: $want"
done
make ARCH=arm64 LLVM=1 -s kernelrelease > "$OUT/kernelrelease.txt"
[ "$(cat "$OUT/kernelrelease.txt")" = "7.2.0" ] || die "unexpected kernelrelease: $(cat "$OUT/kernelrelease.txt")"

echo "[5/7] compiling kernel with -j$JOBS"
echo "start=$(date -u +%FT%TZ)" > "$OUT/build.log"
if ! make ARCH=arm64 LLVM=1 -j"$JOBS" \
        KBUILD_BUILD_VERSION="$KBUILD_VERSION" \
        KBUILD_BUILD_USER=pmos KBUILD_BUILD_HOST=postmarketos >> "$OUT/build.log" 2>&1; then
    tail -80 "$OUT/build.log" >&2
    die "kernel build failed"
fi
echo "BUILD_OK end=$(date -u +%FT%TZ)" >> "$OUT/build.log"
echo "  kernel build OK"

echo "[6/7] modules_install + dtbs_install into staging"
STAGE="$OUT/stage-rootfs"
make ARCH=arm64 LLVM=1 -j"$JOBS" INSTALL_MOD_PATH="$STAGE/usr" INSTALL_MOD_STRIP=1 \
    modules_install > "$OUT/modules-install.log" 2>&1 || die "modules_install failed"
make ARCH=arm64 LLVM=1 INSTALL_DTBS_PATH="$STAGE/boot/dtbs" dtbs_install > "$OUT/dtbs-install.log" 2>&1 || die "dtbs_install failed"
install -Dm644 arch/arm64/boot/vmlinuz.efi "$STAGE/boot/linux.efi"
install -Dm644 arch/arm64/boot/vmlinuz "$STAGE/boot/vmlinuz"
install -Dm644 arch/arm64/boot/Image "$STAGE/boot/Image"
install -Dm644 System.map "$STAGE/boot/System.map-7.2.0" 2>/dev/null || true
install -Dm644 .config "$STAGE/boot/config-7.2.0"
install -Dm644 include/config/kernel.release "$STAGE/usr/share/kernel/postmarketos-qcom-sm8250/kernel.release"
# Nura removes these links too; they point into the ephemeral build tree.
rm -f "$STAGE/usr/lib/modules/7.2.0/build" "$STAGE/usr/lib/modules/7.2.0/source"

echo "[7/7] manifest"
sha256sum \
    arch/arm64/boot/Image \
    arch/arm64/boot/vmlinuz \
    arch/arm64/boot/vmlinuz.efi \
    arch/arm64/boot/dts/qcom/sm8250-oneplus-instantnoodlep.dtb \
    .config > "$OUT/kernel-artifacts.sha256"
{
    echo "kernelrelease=$(cat "$OUT/kernelrelease.txt")"
    echo "kbuild_version=$KBUILD_VERSION"
    echo "kernel_patches=$n"
    echo "kernel_tar_sha512=$EXPECT_KERNEL_SHA512"
    echo "pmaports_tar_sha256=$EXPECT_PMAPORTS_SHA256"
    echo "kernel_patch_order_sha256=$EXPECT_PATCH_ORDER_SHA256"
    echo "modules_zst=$(find "$STAGE/usr/lib/modules/7.2.0" -name '*.ko.zst' | wc -l)"
    echo "dtbs=$(find "$STAGE/boot/dtbs" -name '*.dtb' | wc -l)"
    echo "config_sha256=$(sha256sum "$WORK/linux/.config" | cut -d' ' -f1)"
} > "$OUT/build-info.txt"
cat "$OUT/build-info.txt"
echo "KERNEL_BUILD_DONE out=$OUT"
