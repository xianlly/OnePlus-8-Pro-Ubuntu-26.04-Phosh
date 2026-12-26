#!/bin/bash
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
SCRIPT="$HERE/../app/src/main/assets/switch-to-linux.sh"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail(){ echo "FAIL: $*" >&2; exit 1; }

mkdir -p "$T/bin" "$T/sys/battery"
echo Battery > "$T/sys/battery/type"
echo 80 > "$T/sys/battery/capacity"
printf 'androidboot.slot_suffix=_b foo\n' > "$T/cmdline"
printf 'boot-content-for-test\n' > "$T/boot_a"
printf 'dtbo-content-for-test\n' > "$T/dtbo_a"
touch "$T/debian"
BOOT_HASH=$(sha256sum "$T/boot_a" | cut -d' ' -f1)
DTBO_HASH=$(sha256sum "$T/dtbo_a" | cut -d' ' -f1)
cat > "$T/bin/getprop" <<'EOF'
#!/bin/sh
case "$1" in
 ro.boot.slot_suffix) printf '%s\n' "${FAKE_SLOT:-_b}" ;;
 ro.product.model) printf '%s\n' "${FAKE_MODEL:-IN2020}" ;;
 ro.build.display.id) printf '%s\n' "${FAKE_BUILD:-IN2020_13.1.0.190(CN01)}" ;;
 ro.virtual_ab.enabled) printf '%s\n' "${FAKE_VAB:-true}" ;;
 *) printf '\n' ;;
esac
EOF
cat > "$T/update_engine_client" <<'EOF'
#!/bin/sh
echo "ue $*" >> "$FAKE_LOG"
if [ "${FAKE_UE_FAIL:-0}" = 1 ]; then echo "vendor failure" >&2; exit 9; fi
echo "vendor accepted --oplus_switch_slot"
EOF
cat > "$T/reboot" <<'EOF'
#!/bin/sh
echo reboot >> "$FAKE_LOG"
EOF
chmod +x "$T/bin/getprop" "$T/update_engine_client" "$T/reboot"

run_preflight() {
    env PATH="$T/bin:$PATH" FAKE_LOG="$T/ops" FAKE_SLOT="${FAKE_SLOT:-_b}" \
        FAKE_MODEL="${FAKE_MODEL:-IN2020}" FAKE_BUILD="${FAKE_BUILD:-IN2020_13.1.0.190(CN01)}" \
        FAKE_VAB="${FAKE_VAB:-true}" FAKE_UE_FAIL="${FAKE_UE_FAIL:-0}" \
        DUALBOOTH_SYSFS_ROOT="$T/sys" DUALBOOTH_CMDLINE_FILE="$T/cmdline" \
        DUALBOOTH_TEST_UPDATE_ENGINE="$T/update_engine_client" DUALBOOTH_TEST_REBOOT="$T/reboot" \
        DUALBOOTH_TEST_BOOT_A="$T/boot_a" DUALBOOTH_TEST_DTBO_A="$T/dtbo_a" \
        DUALBOOTH_TEST_DEBIAN_NODE="$T/debian" \
        DUALBOOTH_TEST_EXPECT_BOOT_SHA256="$BOOT_HASH" DUALBOOTH_TEST_EXPECT_DTBO_SHA256="$DTBO_HASH" \
        sh "$SCRIPT" "$@"
}
reset(){ : > "$T/ops"; echo 80 > "$T/sys/battery/capacity"; printf 'androidboot.slot_suffix=_b foo\n' > "$T/cmdline"; }

echo '== preflight OK =='
reset
out=$(run_preflight preflight) || { printf '%s\n' "$out"; fail "preflight failed"; }
echo "$out" | grep -q PREFLIGHT_OK || fail "missing PREFLIGHT_OK"
! grep -q '^ue ' "$T/ops" 2>/dev/null || fail "preflight called update_engine"

echo '== dry-run does not invoke vendor or reboot =='
reset
out=$(DUALBOOTH_DRY_RUN=1 run_preflight switch) || fail "dry run failed"
echo "$out" | grep -q 'DRY_RUN' || fail "missing dry-run marker"
! grep -q '^ue ' "$T/ops" 2>/dev/null || fail "dry run called update_engine"
! grep -q '^reboot$' "$T/ops" 2>/dev/null || fail "dry run rebooted"

echo '== successful switch calls only vendor hook then reboot =='
reset
out=$(run_preflight switch) || { printf '%s\n' "$out"; fail "switch failed"; }
grep -qx 'ue --oplus_switch_slot' "$T/ops" || fail "vendor command wrong"
[ "$(tail -1 "$T/ops")" = reboot ] || fail "did not reboot after vendor success"

echo '== vendor failure does not reboot =='
reset
if out=$(FAKE_UE_FAIL=1 run_preflight switch 2>&1); then fail "vendor failure reported success"; fi
grep -qx 'ue --oplus_switch_slot' "$T/ops" || fail "vendor command missing"
! grep -q '^reboot$' "$T/ops" || fail "rebooted after vendor failure"

echo '== wrong slot / low battery fail before vendor =='
reset; out=$(FAKE_SLOT=_a run_preflight switch 2>&1) && fail "slot a was allowed"
! grep -q '^ue ' "$T/ops" || fail "vendor called on slot a"
reset; echo 20 > "$T/sys/battery/capacity"
out=$(run_preflight switch 2>&1) && fail "low battery allowed"
! grep -q '^ue ' "$T/ops" || fail "vendor called on low battery"

echo 'SWITCH HELPER TESTS PASS'
