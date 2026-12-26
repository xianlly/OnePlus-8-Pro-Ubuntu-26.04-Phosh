#!/usr/bin/env bash
# OPTIONAL local-only sensor-data injection (no Google access required).
#
# This mirrors what Nura's setup-sensors.sh does after its two privileged
# mounts, but uses local copies of the user's own phone data:
#   VENDOR_SENSORS_TAR  vendor/etc/sensors dump (top-level sensors/)
#   ODM_SENSOR_TAR      odm/etc/sensor dump      (top-level sensor/)
#   PHONE_FIRMWARE_TAR  user's phone-firmware.tar (only proximity .fac_cal read)
#   DSP_SDSP_TAR        tar of sdsp/ from dsp_a, read from the user's phone
#
# These files are proprietary and are NOT committed to this repository. The
# resulting rootfs is for the owner's device/local validation; public builds
# should use the default oneplus-ota-fetch path followed by first boot on the
# phone (where dsp-firmware supplies dsp_a and persist).
#
# Usage (as root on the build host):
#   build/inject-local-sensor-data.sh ROOTFS VENDOR_SENSORS_TAR ODM_SENSOR_TAR \
#       PHONE_FIRMWARE_TAR DSP_SDSP_TAR
set -euo pipefail
if [ "$#" -ne 5 ]; then
    echo "usage: $0 ROOTFS VENDOR_SENSORS_TAR ODM_SENSOR_TAR PHONE_FIRMWARE_TAR DSP_SDSP_TAR" >&2
    exit 2
fi
ROOTFS=$(realpath "$1")
VENDOR_TAR=$(realpath "$2")
ODM_TAR=$(realpath "$3")
PHONE_TAR=$(realpath "$4")
DSP_TAR=$(realpath "$5")
[ "$(id -u)" -eq 0 ] || { echo "must run as root" >&2; exit 2; }
for f in "$VENDOR_TAR" "$ODM_TAR" "$PHONE_TAR" "$DSP_TAR"; do
    [ -f "$f" ] || { echo "missing local sensor input: $f" >&2; exit 2; }
done
for x in "$ROOTFS/usr/bin/sscregistrygen" "$ROOTFS/usr/bin/systemd-tmpfiles" \
         "$ROOTFS/usr/lib/systemd/system/hexagonrpcd-sdsp.service.d/writable-registry.conf"; do
    [ -x "$x" ] || [ -f "$x" ] || { echo "rootfs missing expected sensor component: ${x#$ROOTFS}" >&2; exit 2; }
done

TMP=$(mktemp -d /tmp/p2-local-sensors.XXXXXX)
proc_mounted=0
cleanup() {
    if [ "$proc_mounted" -eq 1 ]; then umount "$ROOTFS/proc" 2>/dev/null || true; fi
    rm -rf "$TMP" "$ROOTFS/tmp/p92-sensor-src"
}
trap cleanup EXIT
if ! mountpoint -q "$ROOTFS/proc"; then
    mount -t proc proc "$ROOTFS/proc"
    proc_mounted=1
fi
run() {
    chroot "$ROOTFS" /usr/bin/env -i HOME=/root \
        PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
        LANG=C.UTF-8 LC_ALL=C.UTF-8 "$@"
}

F=/usr/share/qcom/sm8250/OnePlus/instantnoodlep
FR="$ROOTFS$F"
CAL=stk2232_0_platform.ps.fac_cal
mkdir -p "$FR/dsp/sdsp" "$FR/sensors/config" "$FR/sensors/persist/registry" "$FR/socinfo"
rm -f "$FR/sensors/config"/* "$FR/sensors/persist/registry"/* "$FR/dsp/sdsp"/* "$FR/dsp/sdsp"/.from-dsp_*

echo "== extract local vendor/odm sensor config dumps"
mkdir -p "$TMP/src" "$TMP/merged/vendor" "$TMP/merged/odm"
tar -xf "$VENDOR_TAR" -C "$TMP/src"
[ -d "$TMP/src/sensors/config" ] || { echo "vendor tar has no sensors/config" >&2; exit 1; }
mv "$TMP/src/sensors" "$TMP/src/vendor"
tar -xf "$ODM_TAR" -C "$TMP/src"
[ -d "$TMP/src/sensor/config" ] || { echo "odm tar has no sensor/config" >&2; exit 1; }
mv "$TMP/src/sensor" "$TMP/src/odm"
[ -s "$TMP/src/vendor/sns_reg_config" ] || { echo "vendor sns_reg_config missing" >&2; exit 1; }
cp -a "$TMP/src/vendor/config"/* "$TMP/merged/vendor/"
cp -a "$TMP/src/odm/config"/* "$TMP/merged/odm/"

# Same edits as Nura setup-sensors.sh: ensure the software motion detector stays on.
rm -f "$TMP/merged/vendor/kona_amd_sw_disabled.json" "$TMP/merged/odm/kona_amd_sw_disabled.json"
cat > "$TMP/merged/odm/mainline_amd_sw_enabled.json" <<'JSON'
{
  "config": {
    "hw_platform": ["MTP"],
    "soc_id": ["356"]
  },
  "sns_amd": {
    "owner": "sns_amd",
    "enabled": { "ver": "0", "type": "int", "data": "1" }
  }
}
JSON
cp -a "$TMP/merged/vendor"/. "$FR/sensors/config/"
cp -a "$TMP/merged/odm"/. "$FR/sensors/config/"
cp "$TMP/src/vendor/sns_reg_config" "$FR/sensors/sns_reg.conf"

printf 'MTP\n' > "$FR/socinfo/hw_platform"
printf 'Unknown\n' > "$FR/socinfo/platform_subtype"
printf '0\n' > "$FR/socinfo/platform_subtype_id"
printf '65536\n' > "$FR/socinfo/platform_version"
printf '2.1\n' > "$FR/socinfo/revision"
printf '356\n' > "$FR/socinfo/soc_id"

echo "== generate the sensor registry with packaged sscregistrygen (qemu-user chroot)"
mkdir -p "$ROOTFS/tmp/p92-sensor-src"
cp -a "$TMP/merged/vendor" "$TMP/merged/odm" "$ROOTFS/tmp/p92-sensor-src/"
run /usr/bin/sscregistrygen -p MTP -s 356 /tmp/p92-sensor-src/vendor "$F/sensors/persist/registry"
run /usr/bin/sscregistrygen -p MTP -s 356 /tmp/p92-sensor-src/odm "$F/sensors/persist/registry"
sed -n 's/^version=//p' "$FR/sensors/sns_reg.conf" > "$FR/sensors/persist/sns_reg_version"

echo "== local DSP sdsp files from the user's own dsp_a"
mkdir -p "$TMP/dsp"
tar -xf "$DSP_TAR" -C "$TMP/dsp"
[ -d "$TMP/dsp/sdsp" ] || { echo "DSP tar has no sdsp directory" >&2; exit 1; }
cp -a "$TMP/dsp/sdsp"/. "$FR/dsp/sdsp/"
touch "$FR/dsp/sdsp/.from-dsp_a"
printf 'sdsp files: '; find "$FR/dsp/sdsp" -maxdepth 1 -type f ! -name '.from-*' | wc -l

echo "== proximity factory calibration from the user's phone backup"
mkdir -p "$TMP/cal"
tar -xf "$PHONE_TAR" -C "$TMP/cal" --wildcards "mnt/vendor/persist/sensors/registry/registry/$CAL"
cp "$TMP/cal/mnt/vendor/persist/sensors/registry/registry/$CAL" "$FR/sensors/persist/registry/$CAL"

find "$FR" -type d -exec chmod 755 {} +
find "$FR" -type f -exec chmod 644 {} +

echo "== seed writable registry via tmpfiles (same as setup-sensors.sh)"
rm -rf "$ROOTFS/var/lib/hexagonrpcd/sensors-registry"
run /usr/bin/systemd-tmpfiles --create hexagonrpcd-oneplus-instantnoodlep.conf
[ -d "$ROOTFS/var/lib/hexagonrpcd/sensors-registry/registry" ] || { echo "writable sensor registry was not created" >&2; exit 1; }
printf 'source registry files: '; find "$FR/sensors/persist/registry" -maxdepth 1 -type f | wc -l
printf 'seeded /var/lib registry files: '; find "$ROOTFS/var/lib/hexagonrpcd/sensors-registry/registry" -maxdepth 1 -type f | wc -l
printf 'config json files: '; find "$FR/sensors/config" -maxdepth 1 -type f | wc -l
ls -ld "$ROOTFS/var/lib/hexagonrpcd/sensors-registry" "$FR/sensors"
echo "INJECT_LOCAL_SENSOR_DATA_DONE"
