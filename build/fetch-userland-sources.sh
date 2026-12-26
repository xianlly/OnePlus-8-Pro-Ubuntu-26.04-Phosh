#!/usr/bin/env bash
# Fetch, verify and patch the source trees consumed by build/build-userland.sh.
# Runs on the host (not inside the rootfs); output is the prepared source trees
# in SRC_DIR (default: <repo>/.work/src), with the same names used by the probes.
#
# Usage: build/fetch-userland-sources.sh PMAPORTS_APPLIED_DIR
# Env: SRC_DIR (default <repo>/.work/src), GITHUB_GATEWAY (optional; when the
#      local WSL resolves codeload.github.com to localhost, set the WSL default
#      gateway to use curl --resolve, as earlier probe fetchers did).
# Downloads only missing archives; existing archives are re-hashed. Trees are
# recreated from the archive and the Nura patches from the applied pmaports tree
# are applied in the validated order. Git-based libssc/libqmi are fetched at
# their verified commits.
set -euo pipefail

if [ "$#" -ne 1 ]; then echo "usage: $0 PMAPORTS_APPLIED_DIR" >&2; exit 2; fi
PMAPORTS=${1%/}
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
SRC_DIR=${SRC_DIR:-"$REPO/.work/src"}
mkdir -p "$SRC_DIR"
cd "$SRC_DIR"

die() { echo "ERROR: $*" >&2; exit 1; }
need_dir() { [ -d "$1" ] || die "missing directory: $1"; }
need_dir "$PMAPORTS/temp"

fetch_archive() { # filename URL sha512
    local file=$1 url=$2 want=$3 got
    if [ ! -f "$file" ]; then
        echo "download $file"
        if [[ "$url" == *codeload.github.com* && -n "${GITHUB_GATEWAY:-}" ]]; then
            curl -fL --retry 2 --max-time 300 -k --resolve "codeload.github.com:443:$GITHUB_GATEWAY" \
                "$url" -o "$file"
        else
            curl -fL --retry 2 --max-time 300 "$url" -o "$file"
        fi
    fi
    got=$(sha512sum "$file" | awk '{print $1}')
    [ "$got" = "$want" ] || die "sha512 mismatch for $file: got $got want $want"
    echo "sha512 OK $file"
}

unpack_into() { # archive destdir
    rm -rf "$2"; mkdir -p "$2"
    tar -xzf "$1" --strip-components=1 -C "$2"
}

copy_patch_dir() { # pmaports subdir SRC patchdir
    rm -rf "$3"; mkdir -p "$3"
    cp -a "$1/." "$3/"
}

apply_glob_patches() { # tree patchdir expected-count
    local tree=$1 pdir=$2 expect=$3 n=0 p
    for p in "$pdir"/*.patch; do
        [ -f "$p" ] || die "no .patch in $pdir"
        echo "  apply $(basename "$p")"
        patch -d "$tree" -p1 --forward --silent < "$p"
        n=$((n+1))
    done
    [ "$n" -eq "$expect" ] || die "expected $expect patches in $pdir, applied $n"
}

# ---------------------------------------------------------------- libssc (git)
git_fetch_commit() { # dir URL commit
    local dir=$1 url=$2 want=$3 got
    rm -rf "$dir"; mkdir -p "$dir"
    git -C "$dir" init -q
    git -C "$dir" remote add origin "$url"
    git -C "$dir" fetch -q --depth 1 origin "$want"
    git -C "$dir" checkout -q FETCH_HEAD
    got=$(git -C "$dir" rev-parse HEAD)
    [ "$got" = "$want" ] || die "$dir HEAD $got != $want"
    echo "git commit OK $dir $want"
}
echo "=== libssc 0.4.4"
git_fetch_commit "libssc-0.4.4" "https://codeberg.org/DylanVanAssche/libssc.git" \
    "0cf77b93b55752da34dca2dcecc06fca8665184b"
echo "=== libqmi main"
git_fetch_commit "libqmi-master" "https://gitlab.freedesktop.org/mobile-broadband/libqmi.git" \
    "1cad48593c8335b9b18992f97bf5320b110a112a"

# --------------------------------------------------------------- iio-sensor-proxy
echo "=== iio-sensor-proxy 3.9"
fetch_archive iio-sensor-proxy-3.9.tar.gz \
    "https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/archive/3.9/iio-sensor-proxy-3.9.tar.gz" \
    a89c842f8db2a1a36c1c7c990434bb57fd905224459170cba2ec56e79f1272acc4cac4221937704d5e9247f957d86fde716d25e2d1ccb80d88fa643b47edfda6
unpack_into iio-sensor-proxy-3.9.tar.gz iio-3.9-src
copy_patch_dir "$PMAPORTS/temp/iio-sensor-proxy" . iio-patches
apply_glob_patches iio-3.9-src iio-patches 1

# ------------------------------------------------------------------- libcamera
echo "=== libcamera 0.8.0"
fetch_archive libcamera-v0.8.0.tar.gz \
    "https://gitlab.freedesktop.org/camera/libcamera/-/archive/v0.8.0/libcamera-v0.8.0.tar.gz" \
    21ada092a1944c3476e0a254fe82d2775d2eb833d931dd051bd551a9f12ae596b3cd57f3792335d4ad86479e2247d23056d30e2631aa620897d067002c88e060
unpack_into libcamera-v0.8.0.tar.gz libcamera-0.8.0
copy_patch_dir "$PMAPORTS/temp/libcamera" . libcamera-patches
apply_glob_patches libcamera-0.8.0 libcamera-patches 19

# ------------------------------------------------- pipewire libspa-libcamera
# Ubuntu resolute's libspa-0.2-libcamera is built against libcamera 0.7 and
# ignores Nura's libcamera 0.8 tuning. Build PipeWire 1.6.12's camera spa
# plugin (matching Nura's PipeWire version) against the local libcamera 0.8.
echo "=== pipewire 1.6.12 camera spa plugin source"
fetch_archive pipewire-1.6.12.tar.gz \
    "https://github.com/PipeWire/pipewire/archive/refs/tags/1.6.12.tar.gz" \
    4dc757e8d7538f5d7845f85ba2267943c849f4acec4af049127f2f690b0a97b6c81802277782d548b9143511b4b24732e61bcdd867d0fc10fe7196b8eb999533
unpack_into pipewire-1.6.12.tar.gz pipewire-1.6.12

# ----------------------------------------------------------------- ModemManager
echo "=== ModemManager 1.25.95_git20261117"
fetch_archive ModemManager-2c0ecd73fc024f3f906a38b4490f31bee65b437e.tar.gz \
    "https://gitlab.freedesktop.org/mobile-broadband/ModemManager/-/archive/2c0ecd73fc024f3f906a38b4490f31bee65b437e/ModemManager-2c0ecd73fc024f3f906a38b4490f31bee65b437e.tar.gz" \
    46cda33561b3283d88170a5536d2fe0664a21847a1aa0f8a266a5cb9cadf29ebc911ab0ac697abafd034d8a0694a1a66b1c449ee1144e582935d4c719642bee8
unpack_into ModemManager-2c0ecd73fc024f3f906a38b4490f31bee65b437e.tar.gz modemmanager-src
copy_patch_dir "$PMAPORTS/temp/modemmanager" . modemmanager-patches
apply_glob_patches modemmanager-src modemmanager-patches 7

# ----------------------------------------------------------------- hexagonrpc
echo "=== hexagonrpc 0.5.0"
fetch_archive hexagonrpc-0.5.0.tar.gz \
    "https://codeload.github.com/linux-msm/hexagonrpc/tar.gz/refs/tags/v0.5.0" \
    919146c9018e4b0cc271237c7200af0b7abcd4500227e0140e1e44fd2b412d29c1519ffe29ed06a5119b3a0218a3ef016af21a5be3c5898b0f0d35b44ac78b1b
unpack_into hexagonrpc-0.5.0.tar.gz hexagonrpc-0.5.0-src
copy_patch_dir "$PMAPORTS/temp/hexagonrpcd" . hexagonrpc-patches
n=0
for p in \
    hexagonrpc-patches/serve-sns-reg-version.patch \
    hexagonrpc-patches/0001-hexagonrpcd-listener-fetch-input-buffers-larger-than.patch \
    hexagonrpc-patches/0002-hexagonrpcd-listener-dispatch-method-IDs-above-30.patch \
    hexagonrpc-patches/0003-hexagonfs-add-writable-mapped-directories.patch \
    hexagonrpc-patches/0004-hexagonrpcd-support-writing-files-in-a-writable-pers.patch; do
    echo "  apply $(basename "$p")"
    patch -d hexagonrpc-0.5.0-src -p1 --forward --silent < "$p"
    n=$((n+1))
done
[ "$n" -eq 5 ] || die "hexagonrpc expected 5 patches"

# -------------------------------------------------------------------- libfprint
echo "=== libfprint goodixoplus fork"
fetch_archive libfprint-430e24e538ba137b6edcfe2e1b3b8cc29c66fa6a.tar.gz \
    "https://codeload.github.com/wrobelda/libfprint/tar.gz/430e24e538ba137b6edcfe2e1b3b8cc29c66fa6a" \
    173ac668d5e8e53e6b38cc083bf4a8256237fdd9ab9a4f8852b96e37be2f831ab04945718bd038b298c362c60f85c6333ed952f14bce6c521ce9b10e4079b1e2
unpack_into libfprint-430e24e538ba137b6edcfe2e1b3b8cc29c66fa6a.tar.gz libfprint-src
copy_patch_dir "$PMAPORTS/temp/libfprint" . libfprint-patches
apply_glob_patches libfprint-src libfprint-patches 3

# --------------------------------------------------------------------- 81voltd
echo "=== 81voltd 1.2.0"
fetch_archive 81voltd-v1.2.0.tar.gz \
    "https://gitlab.nura.eco/modem/81voltd/-/archive/v1.2.0/81voltd-v1.2.0.tar.gz" \
    23927aae6a0e4585a7f31589fe033a0fbe2dc65f820206d3e9427ee5d5b0cc7e8dea7d1240c50a1f3b6fe8b78da58a28dace779293c31cea613e5cf1499377fe
unpack_into 81voltd-v1.2.0.tar.gz 81voltd-src
copy_patch_dir "$PMAPORTS/temp/81voltd" . 81voltd-patches
apply_glob_patches 81voltd-src 81voltd-patches 3

# -------------------------------------------------------------- qsee-supplicant
echo "=== qsee-supplicant"
fetch_archive qsee-supplicant-36e06680cf7f690fccbdcd07abc2a64c4bb061d8.tar.gz \
    "https://codeload.github.com/wrobelda/qsee-supplicant/tar.gz/36e06680cf7f690fccbdcd07abc2a64c4bb061d8" \
    c2cc66029081a336ebb550d7841c5514a260ca3ce21c62fa52a7f5e7fb7ad2e713c290f5c3056e4a4ed8aae0f465ef09591a84cc86c4dacfe6517c6b2bf87b45
unpack_into qsee-supplicant-36e06680cf7f690fccbdcd07abc2a64c4bb061d8.tar.gz qsee-supplicant-src
copy_patch_dir "$PMAPORTS/temp/qsee-supplicant" . qsee-supplicant-patches
apply_glob_patches qsee-supplicant-src qsee-supplicant-patches 2

# --------------------------------------------------------------- usb-signaller
echo "=== usb-signaller 0.4.3"
fetch_archive usb-signaller-0.4.3.tar.gz \
    "https://codeberg.org/DylanVanAssche/usb-signaller/archive/v0.4.3.tar.gz" \
    10be75cccb2fa02bb818c2d02e57067b4bb9405041b0989537e0ecc53b9917e7bdc5ada4666a1cff3fa8e3f3c4593535ecf5470db86c6822b9b049d871f539dd
unpack_into usb-signaller-0.4.3.tar.gz usb-signaller-src
copy_patch_dir "$PMAPORTS/temp/usb-signaller" . usb-signaller-patches
cp "$REPO/build/patches/usb-signaller/0002-ncm-microsoft-os-descriptor.patch" usb-signaller-patches/
apply_glob_patches usb-signaller-src usb-signaller-patches 2

# -------------------------------------------------------------- NetworkManager
echo "=== NetworkManager 1.58.0"
fetch_archive networkmanager-1.58.0.tar.gz \
    "https://codeload.github.com/NetworkManager/NetworkManager/tar.gz/refs/tags/1.58.0" \
    0fef52aa7d911ddac016f86773e029ff767ba3b2a95e92750c2bebb04b2f35bdbd46263f83dbabe384780ea18da2431246cafc1e87d66cbb6cb20956d397a40e
unpack_into networkmanager-1.58.0.tar.gz networkmanager-src
nm_patches="$PMAPORTS/extra-repos/systemd/networkmanager"
copy_patch_dir "$nm_patches" . networkmanager-patches
n=0
for name in 2469.patch 0002-manager-keep-modem-connections-over-system-sleep.patch 0003-manager-keep-Wi-Fi-with-Wake-on-WLAN-connected-over-.patch; do
    echo "  apply $name"
    patch -d networkmanager-src -p1 --forward --silent < "networkmanager-patches/$name"
    n=$((n+1))
done
[ "$n" -eq 3 ] || die "NetworkManager expected 3 patches"
install -Dm644 "$nm_patches/networkmanager.conf" networkmanager-patches/networkmanager.conf
install -Dm644 "$nm_patches/networkmanager.rules" networkmanager-patches/networkmanager.rules

echo "FETCH_USERLAND_SOURCES_DONE"
echo "SRC_DIR=$SRC_DIR"
