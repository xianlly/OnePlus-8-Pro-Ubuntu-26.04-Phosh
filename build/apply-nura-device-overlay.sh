#!/usr/bin/env bash
# Apply the Nura device integration overlay to a mounted/extracted Ubuntu rootfs.
# This is the consolidated, tracked version of the P2 integration steps
# (firmware/sensor/voice helpers, UCM, WirePlumber, SDX55/81voltd, USB and
# fingerprint drop-ins). It installs static files and creates systemd enable
# symlinks; compiled userland binaries/libraries are provided separately by the
# component build pipeline and are checked at the end.
#
# Usage (as root):
#   build/apply-nura-device-overlay.sh ROOTFS_DIR PMAPORTS_APPLIED_DIR
# Environment:
#   ENABLE_OTA_FETCH=1 (default) keeps Nura's oneplus-ota-fetch.service enabled
#     for public/GitHub builds that fetch the proprietary files from Google OTA.
#   ENABLE_OTA_FETCH=0 disables it for an owner-local build that injects its
#     own backup data with build/inject-local-proprietary-data.sh and
#     build/inject-local-sensor-data.sh.
#
# PMAPORTS_APPLIED_DIR must be the pmaports 435205da tree after applying Nura's
# reference/nura/pmaports-patches/*.patch series (100 patches), e.g. built by
# build/build-kernel.sh's preparation or the rootfs-job setup.
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "usage: $0 ROOTFS_DIR PMAPORTS_APPLIED_DIR" >&2
    exit 2
fi
ROOTFS=${1%/}
PMAPORTS=${2%/}
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
NURA="$REPO/reference/nura"
DEV="$PMAPORTS/device/testing/device-oneplus-instantnoodlep"
UCM="$PMAPORTS/device/testing/alsa-ucm-conf-oneplus-instantnoodlep"
[ "$(id -u)" -eq 0 ] || { echo "must run as root" >&2; exit 2; }
for p in "$ROOTFS/usr" "$DEV/APKBUILD" "$UCM/APKBUILD" "$NURA/firmware/dsp-firmware.sh"; do
    [ -e "$p" ] || { echo "missing expected path: $p" >&2; exit 1; }
done

echo "== firmware / sensor / voice helpers"
install -Dm755 "$NURA/firmware/dsp-firmware.sh" "$ROOTFS/usr/local/bin/dsp-firmware"
install -Dm755 "$NURA/firmware/oneplus-ota-fetch" "$ROOTFS/usr/local/bin/oneplus-ota-fetch"
install -Dm644 "$NURA/firmware/oneplus-ota-fetch.json" "$ROOTFS/usr/local/share/oneplus-ota-fetch/oneplus-ota-fetch.json"
install -Dm644 "$NURA/firmware/dsp-firmware.service" "$ROOTFS/usr/lib/systemd/system/dsp-firmware.service"
install -Dm644 "$NURA/firmware/oneplus-ota-fetch.service" "$ROOTFS/usr/lib/systemd/system/oneplus-ota-fetch.service"
install -Dm755 "$NURA/sensors/setup-sensors.sh" "$ROOTFS/usr/local/bin/setup-sensors"
install -Dm755 "$NURA/sensors/slpi-guard.sh" "$ROOTFS/usr/local/bin/slpi-guard"
install -Dm644 "$NURA/sensors/slpi-guard.service" "$ROOTFS/usr/lib/systemd/system/slpi-guard.service"
install -Dm755 "$NURA/modem/oneplus-voicecal.py" "$ROOTFS/usr/local/bin/oneplus-voicecal"

# The SDX55 python helpers must have the exact extension-less names used by the
# Nura units.
install -Dm755 "$NURA/modem/rfsd.py" "$ROOTFS/usr/local/bin/sdx55-rfsd"
install -Dm755 "$NURA/modem/efssave.py" "$ROOTFS/usr/local/bin/sdx55-efssave"
install -Dm755 "$NURA/modem/sdx55-gnss.py" "$ROOTFS/usr/local/bin/sdx55-gnss"
install -Dm755 "$NURA/modem/sdx55-sim.py" "$ROOTFS/usr/local/bin/sdx55-sim"
install -Dm755 "$NURA/modem/modemstate.py" "$ROOTFS/usr/local/bin/sdx55-modemstate"
install -Dm755 "$NURA/modem/sdx55-callaudio.py" "$ROOTFS/usr/local/bin/sdx55-callaudio"
install -Dm755 "$NURA/modem/sdx55-callaudiod.py" "$ROOTFS/usr/local/bin/sdx55-callaudiod"
# Keep the original Nura modem tree for the first-boot install.sh invocation.
rm -rf "$ROOTFS/usr/local/share/nura/modem"
mkdir -p "$ROOTFS/usr/local/share/nura/modem"
cp -a "$NURA/modem/." "$ROOTFS/usr/local/share/nura/modem/"
# The reference tree is mounted from Windows in the local build and has
# over-broad 0777 modes there; normalize modes in the image.
chmod -R u=rwX,go=rX "$ROOTFS/usr/local/share/nura"

echo "== device drop-ins / udev / modprobe"
install -Dm644 "$PMAPORTS/temp/hexagonrpcd/10-fastrpc.rules" "$ROOTFS/usr/lib/udev/rules.d/10-fastrpc.rules"
install -Dm600 "$REPO/build/device-files/mobile.nmconnection" "$ROOTFS/etc/NetworkManager/system-connections/mobile.nmconnection"
install -Dm755 "$REPO/build/device-files/oneplus-mobile-connect" \
    "$ROOTFS/usr/local/bin/oneplus-mobile-connect"
install -Dm644 "$REPO/build/device-files/oneplus-mobile-connect.service" \
    "$ROOTFS/etc/systemd/system/oneplus-mobile-connect.service"
install -Dm644 "$REPO/build/device-files/oneplus-mobile-connect.timer" \
    "$ROOTFS/etc/systemd/system/oneplus-mobile-connect.timer"
# Flathub via the SJTU mirror (official GPG key embedded; Url=SJTU in the vendored file).
install -Dm644 "$REPO/build/device-files/flathub-sjtu.flatpakrepo" \
    "$ROOTFS/usr/share/oneplus/flathub-sjtu.flatpakrepo"
install -Dm755 "$REPO/build/device-files/oneplus-flathub-sjtu" \
    "$ROOTFS/usr/local/bin/oneplus-flathub-sjtu"
install -Dm644 "$REPO/build/device-files/oneplus-flathub-sjtu.service" \
    "$ROOTFS/etc/systemd/system/oneplus-flathub-sjtu.service"
install -Dm644 "$REPO/build/device-files/oneplus-flathub-appstream.service" \
    "$ROOTFS/etc/systemd/system/oneplus-flathub-appstream.service"
install -Dm644 "$REPO/build/device-files/oneplus-flathub-appstream.timer" \
    "$ROOTFS/etc/systemd/system/oneplus-flathub-appstream.timer"
install -Dm644 "$DEV/81-libssc-oneplus-instantnoodlep.rules" "$ROOTFS/usr/lib/udev/rules.d/81-libssc-oneplus-instantnoodlep.rules"
install -Dm644 "$DEV/hexagonrpcd-sdsp.conf" "$ROOTFS/usr/lib/systemd/system/hexagonrpcd-sdsp.service.d/writable-registry.conf"
install -Dm644 "$DEV/hexagonrpcd.tmpfiles" "$ROOTFS/usr/lib/tmpfiles.d/hexagonrpcd-oneplus-instantnoodlep.conf"
install -Dm644 "$DEV/iio-sensor-proxy-restart.conf" "$ROOTFS/usr/lib/systemd/system/iio-sensor-proxy.service.d/restart.conf"
install -Dm644 "$NURA/system/ois-gyro.service" "$ROOTFS/usr/lib/systemd/system/ois-gyro.service"
install -Dm755 "$NURA/system/ois-gyro.sh" "$ROOTFS/usr/local/bin/ois-gyro"
install -Dm644 "$NURA/system/ak7375.conf" "$ROOTFS/etc/modprobe.d/ak7375.conf"
install -Dm644 "$NURA/system/qcom-camss-pdaf.conf" "$ROOTFS/etc/modprobe.d/qcom-camss-pdaf.conf"
install -Dm644 "$NURA/modem/sdx55-mhi-net.conf" "$ROOTFS/etc/modprobe.d/sdx55-mhi-net.conf"
install -Dm644 "$NURA/modem/78-mm-sdx55-qrtr.rules" "$ROOTFS/etc/udev/rules.d/78-mm-sdx55-qrtr.rules"

# mhi_pci_generic asks for qcom/sdx55m/* while Nura's modem bootstrap copies
# the files to /lib/firmware/postmarketos/qcom/sdx55m. The kernel also loads
# mhi-pci-generic from initramfs before the real rootfs is visible, so the
# first request for sbl1.mbn fails with -2; oneplus-mhi-retry rebinds the PCI
# device after the bootstrap has populated the files.
install -d -m755 "$ROOTFS/usr/lib/firmware/qcom"
ln -sfn /lib/firmware/postmarketos/qcom/sdx55m "$ROOTFS/usr/lib/firmware/qcom/sdx55m"
install -Dm755 "$REPO/build/device-files/oneplus-mhi-retry" "$ROOTFS/usr/local/sbin/oneplus-mhi-retry"
install -Dm644 "$REPO/build/device-files/oneplus-mhi-retry.service" "$ROOTFS/etc/systemd/system/oneplus-mhi-retry.service"

# The AMS678 resolution-switcher initrd also preloads qcom_q6v5_pas before the
# SLPI/CDSP/ADSP firmware copied by dsp-firmware.service is visible. Its probe
# fails with -2 and leaves SLPI (sensor DSP) offline. Retry the probe after the
# firmware copy and before udev-trigger, the same ordering used for MHI above.
# Without SLPI the gyroscope stream for the main-camera OIS never starts.
install -Dm755 "$REPO/build/device-files/oneplus-remoteproc-retry" \
    "$ROOTFS/usr/local/sbin/oneplus-remoteproc-retry"
install -Dm644 "$REPO/build/device-files/dsp-firmware-remoteproc-retry.conf" \
    "$ROOTFS/etc/systemd/system/dsp-firmware.service.d/10-remoteproc-retry.conf"

echo "== bootmac (Bluetooth controller gets no MAC from the chip)"
BOOTMAC="$REPO/vendor/bootmac-0.7.1"
install -Dm755 "$BOOTMAC/bootmac" "$ROOTFS/usr/bin/bootmac"
install -Dm644 "$BOOTMAC/systemd/bootmac@.service" "$ROOTFS/usr/lib/systemd/system/bootmac@.service"
install -Dm644 "$BOOTMAC/bootmac-bluetooth.rules" "$ROOTFS/usr/lib/udev/rules.d/90-bootmac-bluetooth.rules"

# phosh-core recommends phrog; its /usr greetd drop-in would switch to a mobile
# login screen. Use the same drop-in filename in /etc so it replaces that file
# (a differently named 90-*.conf is sorted before phrog.conf and loses) and
# keeps our mobian automatic phosh-session config.
install -Dm644 "$REPO/build/device-files/greetd-phrog.conf" "$ROOTFS/etc/systemd/system/greetd.service.d/phrog.conf"

echo "== ALSA UCM + WirePlumber monitor rules"
install -Dm644 "$UCM/OnePlus8Pro.conf" "$ROOTFS/usr/share/alsa/ucm2/conf.d/sm8250/OnePlus 8 Pro.conf"
install -Dm644 "$UCM/HiFi.conf" "$ROOTFS/usr/share/alsa/ucm2/OnePlus8Pro/HiFi.conf"
install -Dm644 "$UCM/DisplayPort.conf" "$ROOTFS/usr/share/alsa/ucm2/OnePlus8Pro/DisplayPort.conf"
# On the IN2020 test unit the Nura default VA_DEC0/1 Volume 108 (24 dB) clipped
# ordinary microphone capture into broadband noise on speech. User listening at
# 96, 84, 78 and 74 chose 74 (-10 dB) as clear with no audible distortion.
# Keep the rest of the UCM routes/gains from Nura unchanged.
sed -i -e "s/VA_DEC0 Volume' 108/VA_DEC0 Volume' 74/" \
       -e "s/VA_DEC1 Volume' 108/VA_DEC1 Volume' 74/" \
       "$ROOTFS/usr/share/alsa/ucm2/OnePlus8Pro/HiFi.conf"
install -Dm644 "$NURA/system/60-oneplus-instantnoodlep-cameras.conf" "$ROOTFS/etc/wireplumber/wireplumber.conf.d/60-oneplus-instantnoodlep-cameras.conf"
install -Dm644 "$NURA/system/61-oneplus-instantnoodlep-speaker-s16.conf" "$ROOTFS/etc/wireplumber/wireplumber.conf.d/61-oneplus-instantnoodlep-speaker-s16.conf"

echo "== SDX55 modem units"
cat > "$ROOTFS/etc/systemd/system/sdx55-rfsd.service" <<'UNIT'
[Unit]
Description=SDX55 remote file system (TFTP over QRTR, instance 3)
Before=ModemManager.service

[Service]
ExecStart=/usr/bin/python3 /usr/local/bin/sdx55-rfsd 3
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
cat > "$ROOTFS/etc/systemd/system/sdx55-gnss.service" <<'UNIT'
[Unit]
Description=SDX55 GNSS: NMEA on /dev/gnss-sdx55
After=sdx55-rfsd.service

[Service]
ExecStart=/usr/bin/python3 /usr/local/bin/sdx55-gnss
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT
# Nura's sdx55-gnss PTY is root:tty 0600; README says normal users can read
# /dev/gnss-sdx55. Give the dialout group read access after every start.
install -Dm755 "$REPO/build/device-files/sdx55-gnss-fix-permissions" \
    "$ROOTFS/usr/local/bin/sdx55-gnss-fix-permissions"
install -Dm644 "$REPO/build/device-files/sdx55-gnss-permissions.conf" \
    "$ROOTFS/etc/systemd/system/sdx55-gnss.service.d/10-nmea-permissions.conf"
# Resume workaround: ModemManager sometimes fails to re-create the qcom-soc
# QRTR modem after suspend (generic AT probe only). Restart only if mmcli has
# no modem once the system has resumed and MM had a few seconds to settle.
install -Dm755 "$REPO/build/device-files/oneplus-modem-resume-recover" \
    "$ROOTFS/usr/local/bin/oneplus-modem-resume-recover"
install -Dm644 "$REPO/build/device-files/oneplus-modem-resume-recover.service" \
    "$ROOTFS/etc/systemd/system/oneplus-modem-resume-recover.service"
cat > "$ROOTFS/etc/systemd/system/sdx55-sim.service" <<'UNIT'
[Unit]
Description=SDX55 SIM activation
After=sdx55-rfsd.service

[Service]
ExecStart=/usr/bin/python3 /usr/local/bin/sdx55-sim
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT
cat > "$ROOTFS/etc/systemd/system/sdx55-callaudio.service" <<'UNIT'
[Unit]
Description=SDX55 voice call audio path
After=ModemManager.service sound.target

[Service]
ExecStart=/usr/bin/python3 /usr/local/bin/sdx55-callaudio
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
install -Dm644 "$NURA/modem/sdx55-gnss-sleep.service" "$ROOTFS/etc/systemd/system/sdx55-gnss-sleep.service"
install -Dm644 "$NURA/modem/ModemManager-sdx55.conf" "$ROOTFS/etc/systemd/system/ModemManager.service.d/sdx55.conf"
# The SDX55 PCIe/MHI wakeups fire every ~2-4s on battery and immediately end
# s2idle; without this, GNOME's 15min auto-suspend never stays asleep and the
# phone drains ~7-8%/hour (same root cause/fix as the old trixie SLEEP.md).
install -Dm755 "$REPO/build/device-files/modem-wakeup-off" "$ROOTFS/usr/local/sbin/modem-wakeup-off"
install -Dm644 "$REPO/build/device-files/modem-wakeup-off.service" "$ROOTFS/etc/systemd/system/modem-wakeup-off.service"
mkdir -p "$ROOTFS/usr/local/share/dbus-1/services"
printf '[D-BUS Service]\nName=org.mobian_project.CallAudio\nExec=/usr/local/bin/sdx55-callaudiod\n' \
    > "$ROOTFS/usr/local/share/dbus-1/services/org.mobian_project.CallAudio.service"
cat > "$ROOTFS/etc/udev/rules.d/79-sdx55-efssave.rules" <<'RULE'
SUBSYSTEM=="devcoredump", ACTION=="add", RUN+="/usr/bin/python3 /usr/local/bin/sdx55-efssave %k"
RULE
install -d -m700 "$ROOTFS/var/lib/sdx55-rfs/efs"
cat > "$ROOTFS/etc/systemd/system/oneplus-modem-bootstrap.service" <<'UNIT'
[Unit]
Description=Import SDX55 modem firmware and EFS from phone partitions
After=local-fs.target
Before=ModemManager.service sdx55-rfsd.service sdx55-gnss.service sdx55-sim.service sdx55-callaudio.service
ConditionPathExists=/dev/disk/by-partlabel/modem_a

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh /usr/local/share/nura/modem/install.sh
TimeoutStartSec=180

[Install]
WantedBy=multi-user.target
UNIT

echo "== fingerprint / PAM"
install -Dm755 "$NURA/fingerprint/image/fingerprint-ta-install" "$ROOTFS/usr/local/bin/fingerprint-ta-install"
install -Dm644 "$NURA/fingerprint/image/fprintd-goodix-oplus.conf" "$ROOTFS/usr/lib/systemd/system/fprintd.service.d/10-goodix-oplus.conf"
install -Dm644 "$NURA/fingerprint/image/qsee-app-loader-ta-present.conf" "$ROOTFS/usr/lib/systemd/system/qsee-app-loader@.service.d/25-ta-present.conf"
install -Dm644 "$NURA/fingerprint/pam/fingerprint-auth" "$ROOTFS/etc/pam.d/fingerprint-auth"
install -Dm644 "$NURA/fingerprint/pam/postlogin" "$ROOTFS/etc/pam.d/postlogin"

echo "== USB developer mode"
mkdir -p "$ROOTFS/usr/lib/usb-signaller"
cat > "$ROOTFS/usr/lib/usb-signaller/usb-signaller.toml" <<'TOML'
[main]
default_mode = "developer_mode"
TOML

echo "== USB network (NetworkManager must manage usb0) + USB mode selector"
# Ubuntu's NM default only manages wifi/gsm/cdma; usb-signaller's developer
# mode uses nmcli on the gadget's usb0 ethernet interface.
install -Dm644 "$REPO/build/device-files/10-globally-managed-devices.conf" \
    "$ROOTFS/etc/NetworkManager/conf.d/10-globally-managed-devices.conf"
# Ubuntu's 85-nm-unmanaged.rules marks all devtype=gadget interfaces
# NM_UNMANAGED=1. Our same-named overrides excludes usb0 only.
install -Dm644 "$REPO/build/device-files/85-nm-unmanaged.rules" \
    "$ROOTFS/etc/udev/rules.d/85-nm-unmanaged.rules"
# Nura's usb-moded-notify (upstream f97ccef1, GPL-3.0-or-later): listens to
# usb-signaller's com.meego.usb_moded D-Bus signals and shows Phosh notification
# with USB mode action buttons (the Android-like mode picker).
install -Dm755 "$REPO/build/device-files/usb-moded-notify" \
    "$ROOTFS/usr/bin/usb-moded-notify"
install -Dm644 "$REPO/build/device-files/usb-moded-notify.service" \
    "$ROOTFS/usr/lib/systemd/user/usb-moded-notify.service"
install -d "$ROOTFS/home/mobian/.config/systemd/user/graphical-session.target.wants"
ln -sfn /usr/lib/systemd/user/usb-moded-notify.service \
    "$ROOTFS/home/mobian/.config/systemd/user/graphical-session.target.wants/usb-moded-notify.service"
chown --reference="$ROOTFS/home/mobian" \
    "$ROOTFS/home/mobian/.config" \
    "$ROOTFS/home/mobian/.config/systemd" \
    "$ROOTFS/home/mobian/.config/systemd/user" \
    "$ROOTFS/home/mobian/.config/systemd/user/graphical-session.target.wants"

echo "== OnePlus 8 Pro AMS678 resolution selector (Phosh)"
# The v6 kernel's panel driver already exposes four AMS678 timings, but the
# driver loads from initramfs before the root filesystem is mounted. The
# initramfs hook therefore defers its probe to local-bottom, which reads the
# plain mode file after root is mounted. This avoids the old KDE modprobe-only
# approach, which cannot affect a module embedded in this Android boot image.
RES_SWITCHER="$REPO/tools/ams678-resolution-switcher"
install -Dm755 "$RES_SWITCHER/ams678-resolution-switcher" \
    "$ROOTFS/usr/bin/ams678-resolution-switcher"
install -Dm755 "$RES_SWITCHER/ams678-mode-helper" \
    "$ROOTFS/usr/libexec/ams678-mode-helper"
install -Dm644 "$RES_SWITCHER/org.oneplus8pro.Ams678Resolution.desktop" \
    "$ROOTFS/usr/share/applications/org.oneplus8pro.Ams678Resolution.desktop"
install -Dm440 "$RES_SWITCHER/ams678-mode.sudoers" \
    "$ROOTFS/etc/sudoers.d/ams678-mode"
install -Dm755 "$RES_SWITCHER/initramfs/ams678-mode-hook" \
    "$ROOTFS/etc/initramfs-tools/hooks/ams678-mode"
install -Dm755 "$RES_SWITCHER/initramfs/ams678-mode-local-bottom" \
    "$ROOTFS/etc/initramfs-tools/scripts/local-bottom/ams678-mode"
install -Dm644 "$RES_SWITCHER/initramfs/ams678-defer.conf" \
    "$ROOTFS/usr/share/ams678-mode-switcher/ams678-defer.conf"

echo "== enable symlinks (same set as the manually validated candidate)"
link_unit() {
    local target=$1 unit=$2 source=$3
    mkdir -p "$ROOTFS/etc/systemd/system/$target.wants"
    ln -sfn "$source" "$ROOTFS/etc/systemd/system/$target.wants/$unit"
}
link_unit sysinit.target dsp-firmware.service /usr/lib/systemd/system/dsp-firmware.service
# Default: keep Nura's oneplus-ota-fetch enabled. Public/GitHub builds are
# expected to obtain the proprietary TA/sensor/voice files this way (GitHub's
# runners can reach Google). The owner's local offline candidate instead passes
# ENABLE_OTA_FETCH=0 because it injects the user's own backup data.
ota_enabled=${ENABLE_OTA_FETCH:-1}
case "$ota_enabled" in
    1)
        link_unit multi-user.target oneplus-ota-fetch.service /usr/lib/systemd/system/oneplus-ota-fetch.service
        ;;
    0)
        rm -f "$ROOTFS/etc/systemd/system/multi-user.target.wants/oneplus-ota-fetch.service"
        ;;
    *)
        echo "ENABLE_OTA_FETCH must be 0 or 1" >&2
        exit 2
        ;;
esac
link_unit multi-user.target slpi-guard.service /usr/lib/systemd/system/slpi-guard.service
link_unit multi-user.target hexagonrpcd-sdsp.service /usr/lib/systemd/system/hexagonrpcd-sdsp.service
link_unit multi-user.target hexagonrpcd-adsp-rootpd.service /usr/lib/systemd/system/hexagonrpcd-adsp-rootpd.service
link_unit multi-user.target hexagonrpcd-adsp-sensorspd.service /usr/lib/systemd/system/hexagonrpcd-adsp-sensorspd.service
link_unit multi-user.target iio-sensor-proxy.service /usr/lib/systemd/system/iio-sensor-proxy.service
link_unit multi-user.target qsee-supplicant.service /usr/lib/systemd/system/qsee-supplicant.service
link_unit multi-user.target ois-gyro.service /usr/lib/systemd/system/ois-gyro.service
link_unit multi-user.target sdx55-rfsd.service /etc/systemd/system/sdx55-rfsd.service
link_unit multi-user.target sdx55-gnss.service /etc/systemd/system/sdx55-gnss.service
link_unit multi-user.target sdx55-sim.service /etc/systemd/system/sdx55-sim.service
link_unit multi-user.target sdx55-callaudio.service /etc/systemd/system/sdx55-callaudio.service
link_unit sleep.target sdx55-gnss-sleep.service /etc/systemd/system/sdx55-gnss-sleep.service
link_unit sleep.target oneplus-modem-resume-recover.service /etc/systemd/system/oneplus-modem-resume-recover.service
link_unit multi-user.target modem-wakeup-off.service /etc/systemd/system/modem-wakeup-off.service
link_unit sleep.target modem-wakeup-off.service /etc/systemd/system/modem-wakeup-off.service
link_unit timers.target oneplus-mobile-connect.timer /etc/systemd/system/oneplus-mobile-connect.timer
link_unit timers.target oneplus-flathub-appstream.timer /etc/systemd/system/oneplus-flathub-appstream.timer
link_unit multi-user.target oneplus-flathub-sjtu.service /etc/systemd/system/oneplus-flathub-sjtu.service
link_unit multi-user.target 81voltd.service /usr/lib/systemd/system/81voltd.service
link_unit multi-user.target oneplus-modem-bootstrap.service /etc/systemd/system/oneplus-modem-bootstrap.service
link_unit multi-user.target oneplus-mhi-retry.service /etc/systemd/system/oneplus-mhi-retry.service
link_unit multi-user.target 'qsee-app-loader@gfp9608.service' /usr/lib/systemd/system/qsee-app-loader@.service
link_unit usb-gadget.target usb-signaller.service /usr/lib/systemd/system/usb-signaller.service

echo "== check compiled/runtime prerequisites (not provided by this overlay)"
missing=0
for p in /usr/local/bin/setup-sensors /usr/bin/pil-squasher /usr/bin/sscregistrygen \
         /usr/bin/dump.erofs /usr/bin/ssccli /usr/bin/unudhcpd /usr/sbin/ifconfig \
         /usr/bin/fprintd-enroll /usr/libexec/fprintd /usr/lib/aarch64-linux-gnu/libfprint-2.so.2.0.0 \
         /usr/lib/systemd/system/hexagonrpcd-sdsp.service \
         /usr/lib/systemd/system/fprintd.service /usr/lib/systemd/system/qsee-app-loader@.service \
         /usr/lib/systemd/system/iio-sensor-proxy.service; do
    if [ ! -e "$ROOTFS$p" ]; then echo "  MISSING $p"; missing=1; fi
done
if [ "$missing" -ne 0 ]; then
    echo "overlay files installed, but compiled/runtime prerequisites above are missing." >&2
    exit 1
fi
echo "NURA_DEVICE_OVERLAY_DONE"
