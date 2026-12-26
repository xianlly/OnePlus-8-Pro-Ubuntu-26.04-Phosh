#!/usr/bin/env bash
# Build/install the two small runtime dependencies on Ubuntu arm64 rootfs:
#   pil-squasher: from pil-squasher-src (commit 3c9f8b87...)
#   unudhcpd:     from unudhcpd-0.5.0-src (commit 456d6cf0...)
# RUN INSIDE THE ROOTFS as root. Sources are prepared by
# build/fetch-runtime-tools.sh (or copy the two trees into SRC_DIR).
# Env: SRC_DIR (default /root/probe-src), BUILD_ROOT (default /tmp/oneplus-runtime-tools-build),
#      SKIP_DEPS=1 to skip apt-get (build-essential/meson/ninja-build already needed by build-userland.sh)
set -euo pipefail
if [ "$(id -u)" -ne 0 ]; then echo "must run as root inside the rootfs" >&2; exit 2; fi
SRC_DIR=${SRC_DIR:-/root/probe-src}
BUILD_ROOT=${BUILD_ROOT:-/tmp/oneplus-runtime-tools-build}
export DEBIAN_FRONTEND=noninteractive
mkdir -p "$BUILD_ROOT"

if [ "${SKIP_DEPS:-0}" != "1" ]; then
    apt-get update -qq
    apt-get install -y --no-install-recommends build-essential meson ninja-build pkg-config ca-certificates
fi

echo "=== pil-squasher"
cd "$SRC_DIR/pil-squasher-src"
make clean >/dev/null 2>&1 || true
make CC=gcc
make prefix=/usr install
ls -l /usr/bin/pil-squasher /usr/bin/pil-splitter

echo "=== unudhcpd 0.5.0"
cd "$SRC_DIR/unudhcpd-0.5.0-src"
rm -rf "$BUILD_ROOT/unudhcpd"
meson setup "$BUILD_ROOT/unudhcpd" --prefix=/usr --buildtype=release . 
meson compile -C "$BUILD_ROOT/unudhcpd" -j"$(nproc)"
meson install -C "$BUILD_ROOT/unudhcpd"
ls -l /usr/bin/unudhcpd /usr/lib/systemd/system/unudhcpd@.service
/usr/bin/unudhcpd -v 2>&1 | head -2 || true
echo "RUNTIME_TOOLS_BUILD_DONE"
