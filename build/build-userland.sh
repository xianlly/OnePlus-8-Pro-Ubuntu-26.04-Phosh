#!/usr/bin/env bash
# Build/install the verified Nura userland forks on the Ubuntu arm64 rootfs.
# RUN INSIDE THE ROOTFS as root (chroot), after the source trees have been
# fetched and patched.  Every command below mirrors the P1/P2 probe scripts that
# actually built these components; the sources are expected at SRC_DIR with the
# same directory names as .work/src:
#   libssc-0.4.4, iio-3.9-src, libqmi-master, modemmanager-src,
#   libcamera-0.8.0, pipewire-1.6.12, hexagonrpc-0.5.0-src, libfprint-src, 81voltd-src,
#   qsee-supplicant-src, usb-signaller-src, networkmanager-src
# plus the small patch/tuning directories used below.
#
# Usage: build/build-userland.sh [component ...]
#        build/build-userland.sh --list
# Components (default: all, in this order):
#   libssc iio libqmi modemmanager libcamera camera-spa hexagonrpc libfprint
#   81voltd qsee usb-signaller networkmanager
#
# Env: SRC_DIR (default /root/probe-src), BUILD_ROOT (default /tmp/oneplus-userland-build),
#      JOBS (default nproc), SKIP_DEPS=1 to skip apt-get installs.
# Does NOT fetch sources, apply patches, modify the rootfs boot config, or run
# any hardware service. Network access is needed for apt-get / cargo deps.
set -euo pipefail

ALL_COMPONENTS="libssc iio libqmi modemmanager libcamera camera-spa hexagonrpc libfprint 81voltd qsee usb-signaller networkmanager"
if [ "${1:-}" = "--list" ]; then echo "$ALL_COMPONENTS"; exit 0; fi
if [ "$(id -u)" -ne 0 ]; then echo "must run as root inside the rootfs" >&2; exit 2; fi
SRC_DIR=${SRC_DIR:-/root/probe-src}
BUILD_ROOT=${BUILD_ROOT:-/tmp/oneplus-userland-build}
JOBS=${JOBS:-$(nproc)}
export DEBIAN_FRONTEND=noninteractive
if [ "$#" -gt 0 ]; then COMPONENTS=$*; else COMPONENTS=$ALL_COMPONENTS; fi
mkdir -p "$BUILD_ROOT"

install_deps() {
    apt-get update -qq
    apt-get install -y --no-install-recommends \
        build-essential meson ninja-build pkg-config ca-certificates python3 python3-dev \
        python3-jinja2 python3-ply python3-yaml \
        libglib2.0-dev libprotobuf-c-dev protobuf-c-compiler protobuf-compiler \
        gobject-introspection libgirepository1.0-dev libgirepository-2.0-dev \
        libgudev-1.0-dev libpolkit-gobject-1-dev libsystemd-dev libudev-dev gettext \
        libqmi-glib-dev libmbim-glib-dev \
        libyaml-dev libgnutls28-dev libjson-c-dev libgusb-dev libssl-dev \
        libpixman-1-dev libqrtr-dev qrtr-tools \
        libdbus-1-dev valac bash-completion xsltproc docbook-xsl docbook-xml \
        libjansson-dev libndp-dev libnewt-dev libpsl-dev libcurl4-openssl-dev \
        libnss3-dev libreadline-dev libnvme-dev ppp-dev libbpf-dev bpftool clang \
        ppp iptables nftables dnsmasq-base cargo rustc cargo-auditable \
        fprintd libpam-fprintd erofs-utils net-tools
    dpkg-query -W -f='${Package} ${Version}\n' meson clang cargo libqmi-glib-dev \
        libmbim-glib-dev libqrtr-dev libpam-fprintd >/dev/null
}

meson_phase() { # name source; remaining args become meson setup options
    local name=$1 source=$2; shift 2
    local b="$BUILD_ROOT/$name"
    echo "===== $name: meson setup ====="
    rm -rf "$b"
    meson setup "$b" "$source" --prefix=/usr --buildtype=release "$@"
    echo "===== $name: meson compile ====="
    meson compile -C "$b" -j"$JOBS"
    echo "===== $name: meson install ====="
    meson install --no-rebuild -C "$b"
    ldconfig
}

build_libssc() {
    meson_phase libssc "$SRC_DIR/libssc-0.4.4"
    pkg-config --modversion libssc
}
build_iio() {
    local pcdir=/usr/lib/aarch64-linux-gnu/pkgconfig
    if [ ! -e "$pcdir/udev.pc" ]; then ln -s libudev.pc "$pcdir/udev.pc"; fi
    meson_phase iio "$SRC_DIR/iio-3.9-src" -Db_lto=true -Dssc-support=enabled \
        -Dsystemdsystemunitdir=/usr/lib/systemd/system -Dudevrulesdir=/usr/lib/udev/rules.d
    pkg-config --modversion libssc
}
build_libqmi() {
    meson_phase libqmi "$SRC_DIR/libqmi-master" -Dman=false -Dbash_completion=false \
        -Dintrospection=false -Dgtk_doc=false -Dfirmware_update=false -Dudev=false
    grep -n 'QMI_WDS_PDP_TYPE_NON_IP' /usr/include/libqmi-glib/qmi-enums-wds.h | sed -n '1,3p'
}
build_modemmanager() {
    meson_phase modemmanager "$SRC_DIR/modemmanager-src" -Db_lto=true \
        -Dsystemdsystemunitdir=/usr/lib/systemd/system \
        -Ddbus_policy_dir=/usr/share/dbus-1/system.d -Dgtk_doc=false -Dpolkit=permissive \
        -Dsystemd_journal=false -Dsystemd_suspend_resume=true -Dvapi=true \
        -Dman=false -Dtests=false -Dudevdir=/usr/lib/udev \
        -Dplugin_mtk=disabled -Dplugin_mtk_legacy=disabled -Dplugin_rolling=disabled
}
build_libcamera() {
    meson_phase libcamera "$SRC_DIR/libcamera-0.8.0" -Dpipelines=simple,uvcvideo -Dipas=softisp \
        -Dgstreamer=disabled -Dqcam=disabled -Dcam=disabled -Dlc-compliance=disabled \
        -Dpycamera=disabled -Dtest=false -Ddocumentation=disabled -Dtracing=disabled \
        -Dlibdw=disabled -Dlibunwind=disabled -Dv4l2=true -Dwerror=false -Dudev=enabled \
        -Dandroid=disabled -Dapps-output-dng=disabled
    install -d /usr/share/libcamera/ipa/softisp
    install -Dm644 "$SRC_DIR/libcamera-patches"/*.yaml -t /usr/share/libcamera/ipa/softisp
    ls /usr/share/libcamera/ipa/softisp/*.yaml | wc -l
}
build_camera_spa() {
    # Ubuntu's libspa-0.2-libcamera links libcamera 0.7; Nura's camera tuning
    # (IPA softisp YAML from libcamera 0.8) is only used by the PipeWire 1.6.12
    # camera spa plugin. Build and install *only* that plugin. Do not let the
    # auto-features build pull in unsupported components/session managers.
    local b="$BUILD_ROOT/pipewire-libcamera"
    local so=/usr/lib/aarch64-linux-gnu/spa-0.2/libcamera/libspa-libcamera.so
    rm -rf "$b"
    meson setup "$b" "$SRC_DIR/pipewire-1.6.12" --prefix=/usr \
        --libdir=lib/aarch64-linux-gnu --buildtype=release \
        -Dauto_features=disabled -Dlibcamera=enabled \
        -Dexamples=disabled -Dtests=disabled -Dsession-managers=
    ninja -C "$b" -j"$JOBS" spa/plugins/libcamera/libspa-libcamera.so
    # Ubuntu's libspa-0.2-libcamera package rewrites this file on apt upgrade
    # (observed again after the 2026-12-27 19:57 dist-upgrade, which replaced
    # our libcamera-0.8 plugin with the packaged libcamera-0.7 one). Register a
    # local file diversion so future package writes go to *.distrib and do not
    # overwrite the tuned plugin installed below.
    if ! dpkg-divert --list "$so" 2>/dev/null | grep -F -e "$so" >/dev/null; then
        dpkg-divert --local --rename --add "$so"
    fi
    install -Dm755 "$b/spa/plugins/libcamera/libspa-libcamera.so" "$so"
    # Do not pipe into `grep -q`: with pipefail, an early grep exit can give
    # the upstream command SIGPIPE (141) and abort an otherwise good build.
    ldd "$so" > "$b/ldd.txt"
    grep -q 'libcamera\.so\.0\.8' "$b/ldd.txt"
    echo "camera spa plugin linked to libcamera 0.8"
}
build_hexagonrpc() {
    meson_phase hexagonrpc "$SRC_DIR/hexagonrpc-0.5.0-src"
    install -Dm755 "$BUILD_ROOT/hexagonrpc/tools/sscregistrygen" /usr/bin/sscregistrygen
    # Meson on Ubuntu installs these under the multiarch libdir; the device
    # overlay and systemd need them in /usr/lib/systemd/system.
    for u in hexagonrpcd-sdsp.service hexagonrpcd-adsp-rootpd.service hexagonrpcd-adsp-sensorspd.service; do
        install -Dm644 "/usr/lib/aarch64-linux-gnu/systemd/system/$u" "/usr/lib/systemd/system/$u"
    done
    ls -l /usr/bin/sscregistrygen
}
build_libfprint() {
    local b="$BUILD_ROOT/libfprint"
    meson_phase libfprint "$SRC_DIR/libfprint-src" -Ddrivers=goodixoplus -Dgtk-examples=false \
        -Ddoc=false -Dudev_hwdb=disabled -Dudev_rules=disabled -Dinstalled-tests=false
    strings /usr/lib/aarch64-linux-gnu/libfprint-2.so.2.0.0 > "$b/strings.txt"
    grep -q goodixoplus "$b/strings.txt"
    echo "goodixoplus driver present"
}
build_81voltd() {
    meson_phase 81voltd "$SRC_DIR/81voltd-src"
    ls -l /usr/bin/81voltd /usr/lib/systemd/system/81voltd.service
}
build_qsee() {
    cd "$SRC_DIR/qsee-supplicant-src"
    make clean >/dev/null 2>&1 || true
    make -j"$JOBS"
    make DESTDIR=/ install-bin install-systemd install-doc
    # qsee's Makefile installs the helper binaries under /usr/sbin (the
    # supplied systemd units also use /usr/sbin). The old /usr/bin check was
    # wrong and aborted an otherwise successful build under `set -e`.
    ls -l /usr/sbin/qsee-supplicant /usr/sbin/qsee-app-loader
}
build_usb_signaller() {
    cd "$SRC_DIR/usb-signaller-src"
    # A clean rootfs has no cargo registry cache yet. Fetch exactly the locked
    # dependency set first; the auditable release build below stays offline
    # (--frozen) and uses Cargo.lock for repeatability.
    cargo fetch --locked
    cargo auditable build --release --frozen -j"$JOBS"
    install -Dm755 target/release/usb-signaller /usr/bin/usb-signaller
    for f in *.service distro/systemd/*.service; do
        [ -f "$f" ] && install -Dm644 "$f" "/usr/lib/systemd/system/$(basename "$f")"
    done
    for f in distro/scripts/*.sh; do
        [ -f "$f" ] && install -Dm755 "$f" "/usr/bin/$(basename "$f" .sh)"
    done
    install -Dm644 com.meego.usb_moded.conf /usr/share/dbus-1/system.d/com.meego.usb_moded.conf
    ls -l /usr/bin/usb-signaller
}
build_networkmanager() {
    meson_phase networkmanager "$SRC_DIR/networkmanager-src" -Db_lto=true \
        -Dconfig_dhcp_default=internal -Dconfig_plugins_default=ifupdown \
        -Dcrypto=nss -Ddbus_conf_dir=/usr/share/dbus-1/system.d \
        -Ddnsmasq=/usr/sbin/dnsmasq -Ddocs=false -Difupdown=true \
        -Diptables=/usr/sbin/iptables -Dlibaudit=no -Dnft=/usr/sbin/nft \
        -Dpolkit=true -Dpppd=/usr/sbin/pppd -Dpppd_plugin_dir=/usr/lib/pppd/2.5.2 \
        -Dqt=false -Dselinux=true \
        -Dsystemdsystemunitdir=/usr/lib/systemd/system \
        -Dsystemdsystemgeneratordir=/usr/lib/systemd/system-generators \
        -Dudev_dir=/usr/lib/udev -Dvapi=true -Dsession_tracking=systemd \
        -Dsuspend_resume=systemd -Dsystemd_journal=true -Dtests=no -Diwd=true -Dofono=true
    install -Dm644 "$SRC_DIR/networkmanager-patches/networkmanager.conf" /etc/NetworkManager/NetworkManager.conf
    install -Dm644 "$SRC_DIR/networkmanager-patches/networkmanager.rules" /usr/share/polkit-1/rules.d/01-org.freedesktop.NetworkManager.settings.modify.system.rules
    ldconfig
    # Ubuntu's multiarch meson installs the modem plugin under
    # /usr/lib/aarch64-linux-gnu/NetworkManager (not /usr/lib/NetworkManager).
    ls -l /usr/sbin/NetworkManager \
        /usr/lib/aarch64-linux-gnu/NetworkManager/1.58.0/libnm-device-plugin-wwan.so
}

if [ "${SKIP_DEPS:-0}" != "1" ]; then install_deps; fi
for c in $COMPONENTS; do
    case "$c" in
        libssc) build_libssc ;;
        iio) build_iio ;;
        libqmi) build_libqmi ;;
        modemmanager) build_modemmanager ;;
        libcamera) build_libcamera ;;
        camera-spa) build_camera_spa ;;
        hexagonrpc) build_hexagonrpc ;;
        libfprint) build_libfprint ;;
        81voltd) build_81voltd ;;
        qsee) build_qsee ;;
        usb-signaller) build_usb_signaller ;;
        networkmanager) build_networkmanager ;;
        *) echo "unknown component: $c" >&2; exit 2 ;;
    esac
    echo "== built: $c"
done
echo "USERLAND_BUILD_DONE components=$COMPONENTS"
