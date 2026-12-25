#!/bin/sh
# Update postmarketOS on the OnePlus 8 Pro to v2026.11.29. As root on the phone:
#   wget -qO- https://github.com/darknagel/oneplus-instantnoodlep-nura-unofficial/releases/latest/download/update.sh | sh
set -e
[ "$(id -u)" = 0 ] || { echo "Run this as root."; exit 1; }
URL=https://github.com/darknagel/oneplus-instantnoodlep-nura-unofficial/releases/download/v2026.11.29/oneplus-instantnoodlep-update.tar
T=$(mktemp -d)
if [ -n "$1" ]; then
	# local test: sh update.sh /path/to/oneplus-instantnoodlep-update.tar
	cp "$1" "$T/u.tar"
	cd "$T"
else
	cd "$T"
	echo "Downloading v2026.11.29 ..."
	wget -q -O u.tar "$URL"
fi
echo "6167f0e5d1f9cbaccc81e911eec746e33c4ceb32d82c1e601fa599d5cc3774ac  u.tar" | sha256sum -c -s || { echo "Download damaged, nothing changed. Try again."; exit 1; }
tar xf u.tar
cd oneplus-instantnoodlep-update
sha256sum -c -s SHA256SUMS
# update only what is installed: optional packages (usb-signaller, the
# fingerprint overlay for Plasma Mobile) stay out unless you added them
P=""
for f in *.apk; do
	n=$(echo "$f" | sed -E 's/-[0-9][^-]*-r[0-9]+\.apk$//')
	apk info -e "$n" >/dev/null 2>&1 && P="$P $f"
done
[ -n "$P" ] || { echo "No installed package to update."; exit 1; }
echo "Installing ..."
# stdin from /dev/null: pmOS has /etc/apk/interactive, and with
# "wget ... | sh" apk would read the rest of this script as its answer
apk add -q --allow-untrusted $P </dev/null
# helper scripts outside the packages (modem, call audio, OTA fetch)
install -D -m 755 files/sdx55-gnss /usr/local/bin/sdx55-gnss
install -D -m 755 files/sdx55-callaudio /usr/local/bin/sdx55-callaudio
install -D -m 755 files/sdx55-callaudiod /usr/local/bin/sdx55-callaudiod
install -D -m 755 files/oneplus-voicecal /usr/local/bin/oneplus-voicecal
install -D -m 755 files/oneplus-ota-fetch /usr/local/bin/oneplus-ota-fetch
install -D -m 644 files/oneplus-ota-fetch.json /usr/local/share/oneplus-ota-fetch/oneplus-ota-fetch.json
install -D -m 644 files/oneplus-ota-fetch.service /etc/systemd/system/oneplus-ota-fetch.service
install -D -m 644 files/qcom-camss-pdaf.conf /etc/modprobe.d/qcom-camss-pdaf.conf
systemctl daemon-reload
cd /
rm -r -- "$T"
echo "Updated to v2026.11.29. Rebooting in 10 seconds (Ctrl+C to reboot later yourself)."
sleep 10
reboot
