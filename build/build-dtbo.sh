#!/usr/bin/env bash
# Build the empty dtbo for oneplus-instantnoodlep from the applied pmaports DTS.
# Usage: build/build-dtbo.sh PMAPORTS_APPLIED_DIR OUTPUT_DTBO
set -euo pipefail
if [ "$#" -ne 2 ]; then
    echo "usage: $0 PMAPORTS_APPLIED_DIR OUTPUT_DTBO" >&2
    exit 2
fi
PMAPORTS=$(realpath "$1")
OUT=$2
DTS="$PMAPORTS/device/testing/device-oneplus-instantnoodlep/sm8250-oneplus-instantnoodlep-empty.dts"
[ -f "$DTS" ] || { echo "missing dtbo DTS: $DTS" >&2; exit 2; }
command -v dtc >/dev/null || { echo "dtc not installed" >&2; exit 2; }
mkdir -p "$(dirname "$OUT")"
dtc -I dts -O dtb -o "$OUT" "$DTS"
test -s "$OUT"
ls -l "$OUT"
sha256sum "$OUT"
echo "BUILD_DTBO_DONE out=$OUT"
