#!/usr/bin/env bash
# OPTIONAL local-only step: restore the two OnePlus-owned pieces for which the
# user's own backup is available and that can be reconstructed without a
# running phone: the Goodix TA (from phone-firmware.tar) and the voice-call
# calibration ACDB files (from the dumped odm acdbdata tar).
#
# These are NOT redistributable and are NOT committed to this repository.
# A candidate built without them still boots; fingerprint/call calibration
# then simply remain unavailable. Sensor configuration additionally requires
# the SDSP files from the phone's dsp partition and is not handled here.
#
# Usage (as root on the host):
#   build/inject-local-proprietary-data.sh ROOTFS_DIR ACDB_ODM_TAR PHONE_FIRMWARE_TAR [EXPECTED_TA_SHA256]
set -euo pipefail
if [ "$#" -lt 3 ] || [ "$#" -gt 4 ]; then
    echo "usage: $0 ROOTFS_DIR ACDB_ODM_TAR PHONE_FIRMWARE_TAR [EXPECTED_TA_SHA256]" >&2
    exit 2
fi
ROOTFS=$(realpath "$1")
ACDB_TAR=$(realpath "$2")
PHONE_TAR=$(realpath "$3")
EXPECTED_TA=${4:-5467fdbecb76a912693c855a72974b909d5caa51993ce53318208e4294bc838b}
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
TMP=$(mktemp -d /tmp/p2-local-proprietary.XXXXXX)
trap 'rm -rf "$TMP"' EXIT
[ "$(id -u)" -eq 0 ] || { echo "must run as root" >&2; exit 2; }
[ -f "$ACDB_TAR" ] || { echo "missing $ACDB_TAR" >&2; exit 2; }
[ -f "$PHONE_TAR" ] || { echo "missing $PHONE_TAR" >&2; exit 2; }
[ -s "$ROOTFS/usr/local/bin/oneplus-voicecal" ] || { echo "voicecal helper missing from rootfs" >&2; exit 2; }

echo "== voice calibration from the user's own odm ACDB dump"
mkdir -p "$TMP/acdb"
tar -xf "$ACDB_TAR" -C "$TMP/acdb"
python3 "$REPO/reference/nura/modem/oneplus-voicecal.py" \
    "$TMP/acdb/acdbdata" "$ROOTFS/usr/lib/firmware/oneplus-instantnoodlep/voice"
find "$ROOTFS/usr/lib/firmware/oneplus-instantnoodlep/voice" -maxdepth 1 -type f -printf '%f %s\n' | sort
voice_count=$(find "$ROOTFS/usr/lib/firmware/oneplus-instantnoodlep/voice" -maxdepth 1 -type f | wc -l)
[ "$voice_count" -eq 13 ] || { echo "expected 13 voicecal files, got $voice_count" >&2; exit 1; }

echo "== join the Goodix TA split firmware from the phone backup"
mkdir -p "$TMP/ta"
tar -xf "$PHONE_TAR" -C "$TMP/ta" --strip-components=3 --wildcards 'odm/vendor/firmware/gfp9608.*'
TA="$ROOTFS/usr/lib/firmware/gfp9608.mbn"
python3 - "$REPO/reference/nura/fingerprint/image/fingerprint-ta-install" "$TMP/ta/gfp9608.mdt" "$TA" <<'PY'
import importlib.util, os, sys
from importlib.machinery import SourceFileLoader
script, mdt, out = sys.argv[1:4]
loader = SourceFileLoader("fpinstall", script)
spec = importlib.util.spec_from_loader("fpinstall", loader)
mod = importlib.util.module_from_spec(spec)
loader.exec_module(mod)
mod.squash(mdt, out)
os.chmod(out, 0o644)
print("wrote", out, os.path.getsize(out))
PY
got=$(sha256sum "$TA" | awk '{print $1}')
echo "gfp9608.mbn sha256=$got"
if [ "$got" != "$EXPECTED_TA" ]; then
    echo "fingerprint TA hash mismatch: expected $EXPECTED_TA" >&2
    exit 1
fi
echo "INJECT_LOCAL_PROPRIETARY_DATA_DONE"
