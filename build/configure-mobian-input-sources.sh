#!/usr/bin/env bash
# Write mobian's GNOME input-source settings into a chrooted rootfs.
# Stevia 0.58's UIM completer resolves ('ibus','uim:cn') to its Pinyin layout;
# the live device verified Chinese candidate input with these exact values.
# Usage (as root): build/configure-mobian-input-sources.sh ROOTFS_DIR
set -euo pipefail
if [ "$#" -ne 1 ]; then echo "usage: $0 ROOTFS_DIR" >&2; exit 2; fi
ROOTFS=$(realpath "$1")
[ "$(id -u)" -eq 0 ] || { echo "must run as root" >&2; exit 2; }
[ -x "$ROOTFS/usr/bin/dbus-run-session" ] || { echo "dbus-run-session missing from rootfs" >&2; exit 2; }

added_proc=0
cleanup() {
    rm -rf "$ROOTFS/tmp/xdg-mobian-uim"
    if [ "$added_proc" -eq 1 ]; then umount "$ROOTFS/proc" 2>/dev/null || true; fi
}
trap cleanup EXIT
if ! mountpoint -q "$ROOTFS/proc"; then
    mount -t proc proc "$ROOTFS/proc"
    added_proc=1
fi
mkdir -p "$ROOTFS/run/user/1000" "$ROOTFS/tmp/xdg-mobian-uim"
chmod 700 "$ROOTFS/run/user/1000" "$ROOTFS/tmp/xdg-mobian-uim"
chown 1000:1000 "$ROOTFS/run/user/1000" "$ROOTFS/tmp/xdg-mobian-uim"

run_user() {
    chroot --userspec=1000:1000 "$ROOTFS" /usr/bin/env -i \
        HOME=/home/mobian USER=mobian LOGNAME=mobian \
        PATH=/usr/local/bin:/usr/bin:/bin LANG=C.UTF-8 \
        XDG_RUNTIME_DIR=/run/user/1000 XDG_CONFIG_HOME=/home/mobian/.config \
        GSETTINGS_BACKEND=dconf \
        /usr/bin/dbus-run-session -- "$@"
}
run_user gsettings set org.gnome.desktop.input-sources sources "[('xkb', 'us'), ('ibus', 'uim:cn')]"
run_user gsettings set org.gnome.desktop.input-sources mru-sources "[('xkb', 'us'), ('ibus', 'uim:cn')]"
run_user gsettings set org.gnome.desktop.input-sources current 1
echo "mobian input sources: $(run_user gsettings get org.gnome.desktop.input-sources sources)"
echo "mobian mru-sources: $(run_user gsettings get org.gnome.desktop.input-sources mru-sources)"
echo "MOBIAN_INPUT_SOURCES_DONE"
