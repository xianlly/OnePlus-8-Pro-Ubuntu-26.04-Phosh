#!/usr/bin/env bash
# Set the Phosh/GNOME power policy for mobian in a chrooted Ubuntu rootfs.
# Battery: idle 15 min -> normal suspend (s2idle). AC: no auto-suspend, because
# the charger driver returns EBUSY while charging and a suspend attempt only
# makes desktop services tear down the modem without sleeping.
# Usage (root on host): build/configure-mobian-power-policy.sh ROOTFS_DIR
set -euo pipefail
if [ "$#" -ne 1 ]; then echo "usage: $0 ROOTFS_DIR" >&2; exit 2; fi
ROOTFS=$(realpath "$1")
[ "$(id -u)" -eq 0 ] || { echo "must run as root" >&2; exit 2; }
[ -x "$ROOTFS/usr/bin/dbus-run-session" ] || { echo "dbus-run-session missing from rootfs" >&2; exit 2; }
added_proc=0
cleanup() {
    rm -rf "$ROOTFS/tmp/xdg-mobian-power"
    if [ "$added_proc" -eq 1 ]; then umount "$ROOTFS/proc" 2>/dev/null || true; fi
}
trap cleanup EXIT
if ! mountpoint -q "$ROOTFS/proc"; then mount -t proc proc "$ROOTFS/proc"; added_proc=1; fi
mkdir -p "$ROOTFS/run/user/1000" "$ROOTFS/tmp/xdg-mobian-power"
chmod 700 "$ROOTFS/run/user/1000" "$ROOTFS/tmp/xdg-mobian-power"
chown 1000:1000 "$ROOTFS/run/user/1000" "$ROOTFS/tmp/xdg-mobian-power"

run_user() {
    chroot --userspec=1000:1000 "$ROOTFS" /usr/bin/env -i \
        HOME=/home/mobian USER=mobian LOGNAME=mobian \
        PATH=/usr/local/bin:/usr/bin:/bin LANG=C.UTF-8 \
        XDG_RUNTIME_DIR=/run/user/1000 XDG_CONFIG_HOME=/home/mobian/.config \
        GSETTINGS_BACKEND=dconf \
        /usr/bin/dbus-run-session -- "$@"
}
run_user gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-battery-timeout 900
run_user gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-battery-type suspend
run_user gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-ac-timeout 0
run_user gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type suspend
echo "battery timeout: $(run_user gsettings get org.gnome.settings-daemon.plugins.power sleep-inactive-battery-timeout)"
echo "battery type: $(run_user gsettings get org.gnome.settings-daemon.plugins.power sleep-inactive-battery-type)"
echo "AC timeout: $(run_user gsettings get org.gnome.settings-daemon.plugins.power sleep-inactive-ac-timeout)"
echo "AC type: $(run_user gsettings get org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type)"
echo "MOBIAN_POWER_POLICY_DONE"
