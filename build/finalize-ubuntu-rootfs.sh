#!/bin/bash
# Finalize an extracted Ubuntu Phosh rootfs for the OnePlus 8 Pro candidate.
# RUN INSIDE THE ROOTFS as root (e.g. chroot ROOT /bin/bash /path/to/this/script).
# This is the tracked version of the finalize step used for the P2 candidate.
#
# Optional env:
#   USER_NAME=mobian  ROOT_UUID=89d1f32b-514d-465e-94a5-39ca88cde79e
#   HOSTNAME_VALUE=oneplus8pro
#   MOBIAN_PASSWORD / ROOT_PASSWORD
# Passwords are supplied only through the environment and are never written to
# the repository. Omit them to leave password hashes unchanged.
set -euo pipefail
if [ "$(id -u)" -ne 0 ]; then echo "must run as root inside the rootfs" >&2; exit 2; fi
USER_NAME=${USER_NAME:-mobian}
ROOT_UUID=${ROOT_UUID:-89d1f32b-514d-465e-94a5-39ca88cde79e}
HOSTNAME_VALUE=${HOSTNAME_VALUE:-oneplus8pro}

if ! id "$USER_NAME" >/dev/null 2>&1; then
  useradd -m -u 1000 -s /bin/bash -c 'OnePlus Phosh user' "$USER_NAME"
fi
for g in adm dialout cdrom floppy sudo audio dip video plugdev games users input netdev render bluetooth kvm; do
  if getent group "$g" >/dev/null; then usermod -aG "$g" "$USER_NAME"; fi
done
if [ -n "${MOBIAN_PASSWORD:-}" ]; then printf '%s:%s\n' "$USER_NAME" "$MOBIAN_PASSWORD" | chpasswd; fi
if [ -n "${ROOT_PASSWORD:-}" ]; then printf 'root:%s\n' "$ROOT_PASSWORD" | chpasswd; fi

# The Nura hexagonrpcd package creates this system account in its Alpine
# pre-install hook. Our source build installs the binaries/services without
# APK's hook, so create it here (critical for sensor tmpfiles + services).
if ! getent group fastrpc >/dev/null; then
  groupadd --system fastrpc
fi
if ! id fastrpc >/dev/null 2>&1; then
  useradd --system --gid fastrpc --no-create-home \
    --home-dir /var/lib/fastrpc --shell /usr/sbin/nologin \
    --comment 'FastRPC' fastrpc
fi

echo "$HOSTNAME_VALUE" > /etc/hostname
cat > /etc/hosts <<EOF
127.0.0.1 localhost
127.0.1.1 $HOSTNAME_VALUE
::1 localhost ip6-localhost ip6-loopback
EOF

cat > /etc/fstab <<EOF
UUID=$ROOT_UUID / ext4 defaults,noatime 0 1
EOF

# Greetd: boot straight into Phosh as the regular user.
# Set the standard desktop identifiers that a display manager would normally
# take from /usr/share/wayland-sessions/phosh.desktop (DesktopNames=Phosh;GNOME).
# Without XDG_CURRENT_DESKTOP, GAppInfo.should_show() hides entries with
# OnlyShowIn=Phosh (including phosh-mobile-settings) and OnlyShowIn=GNOME.
mkdir -p /etc/greetd
cat > /etc/greetd/config.toml <<EOF
[terminal]
vt = 7

[default_session]
command = "/usr/bin/env XDG_CURRENT_DESKTOP=Phosh:GNOME XDG_SESSION_DESKTOP=phosh DESKTOP_SESSION=phosh /usr/bin/phosh-session"
user = "$USER_NAME"
EOF

ln -sf /usr/lib/systemd/system/greetd.service /etc/systemd/system/display-manager.service
ln -sf /usr/lib/systemd/system/graphical.target /etc/systemd/system/default.target
systemctl enable ssh.service >/tmp/enable-ssh.log 2>&1 || { cat /tmp/enable-ssh.log; true; }
systemctl enable systemd-timesyncd.service >/tmp/enable-timesync.log 2>&1 || true

echo "=== finalize summary"
id "$USER_NAME"
grep -E "^$USER_NAME:" /etc/passwd
ls -l /etc/systemd/system/display-manager.service /etc/systemd/system/default.target
grep -n 'phosh-session' /etc/greetd/config.toml
cat /etc/fstab
cat /etc/hosts
ls -l /etc/systemd/system/multi-user.target.wants/ssh.service /etc/systemd/system/multi-user.target.wants/NetworkManager.service 2>&1 | head
