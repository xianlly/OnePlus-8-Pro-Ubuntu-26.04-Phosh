#!/system/bin/sh
# One-way ColorOS (slot b) -> Ubuntu Phosh (slot a) switch.
# Uses ONLY the OnePlus/ColorOS vendor update_engine slot-switch hook.
# It does not call qbootctl/bootctl and never opens a block device for writing.
set -u

MIN_BATTERY=${SWITCH_MIN_BATTERY:-30}
SYSFS=${DUALBOOTH_SYSFS_ROOT:-/sys/class/power_supply}
CMDLINE=${DUALBOOTH_CMDLINE_FILE:-/proc/cmdline}
UE_BIN=${DUALBOOTH_TEST_UPDATE_ENGINE:-/system/bin/update_engine_client}
REBOOT_BIN=${DUALBOOTH_TEST_REBOOT:-reboot}
BOOT_A=${DUALBOOTH_TEST_BOOT_A:-/dev/block/by-name/boot_a}
DTBO_A=${DUALBOOTH_TEST_DTBO_A:-/dev/block/by-name/dtbo_a}
DEBIAN_NODE=${DUALBOOTH_TEST_DEBIAN_NODE:-/dev/block/by-name/debian}
EXPECT_BOOT=${DUALBOOTH_TEST_EXPECT_BOOT_SHA256:-acb245aabd69b0d2721cd3a72bb4c86259a60cc96f58149376f65e52923eed80}
EXPECT_DTBO=${DUALBOOTH_TEST_EXPECT_DTBO_SHA256:-e227e0c866d764bdc605ff4cd4f353b48b20b390d7d50531745e1d7bdbdf4d17}
DRY_RUN=${DUALBOOTH_DRY_RUN:-0}
BOOT_A_BYTES=22831104

FAILED=0
pass() { printf '[OK] %s\n' "$*"; }
fail() { printf '[FAIL] %s\n' "$*" >&2; FAILED=1; }

normalize_slot() {
    v=$(printf '%s' "$1" | tr 'A-Z' 'a-z')
    v=${v#_}
    case "$v" in a|b) printf '%s' "$v" ;; *) return 1 ;; esac
}

read_slot() {
    from_prop=""
    pv=$(getprop ro.boot.slot_suffix 2>/dev/null | tr -d '\r\n')
    if [ -n "$pv" ]; then
        from_prop=$(normalize_slot "$pv" 2>/dev/null) || from_prop=""
    fi
    from_cmd=""
    if [ -r "$CMDLINE" ]; then
        raw=$(tr '\n' ' ' < "$CMDLINE" 2>/dev/null)
        for w in $raw; do
            case "$w" in
                androidboot.slot_suffix=*)
                    v=${w#androidboot.slot_suffix=}
                    n=$(normalize_slot "$v" 2>/dev/null) || n=""
                    if [ -n "$n" ]; then
                        [ -z "$from_cmd" ] || [ "$from_cmd" = "$n" ] || return 1
                        from_cmd=$n
                    fi ;;
            esac
        done
    fi
    if [ -n "$from_prop" ] && [ -n "$from_cmd" ] && [ "$from_prop" != "$from_cmd" ]; then
        return 1
    fi
    [ -n "$from_prop" ] && { printf '%s' "$from_prop"; return 0; }
    [ -n "$from_cmd" ] && { printf '%s' "$from_cmd"; return 0; }
    return 1
}

battery_percent() {
    best=""
    for d in "$SYSFS"/*; do
        [ -d "$d" ] || continue
        typ=$(tr 'A-Z' 'a-z' < "$d/type" 2>/dev/null | tr -d ' \r\n')
        [ "$typ" = battery ] || continue
        cap=$(tr -d ' \r\n' < "$d/capacity" 2>/dev/null)
        case "$cap" in ''|*[!0-9]*) continue ;; esac
        [ "$cap" -ge 0 ] && [ "$cap" -le 100 ] || continue
        if [ -z "$best" ] || [ "$cap" -lt "$best" ]; then best=$cap; fi
    done
    [ -n "$best" ] || return 1
    printf '%s' "$best"
}

preflight() {
    FAILED=0
    [ "$(id -u 2>/dev/null)" = 0 ] && pass "Magisk root uid=0" || fail "需要 Magisk root"

    model=$(getprop ro.product.model 2>/dev/null | tr -d '\r\n')
    [ "$model" = "IN2020" ] && pass "设备型号 IN2020" || fail "设备不是预期的 IN2020: $model"
    build=$(getprop ro.build.display.id 2>/dev/null | tr -d '\r\n')
    [ "$build" = "IN2020_13.1.0.190(CN01)" ] && pass "ColorOS 13.1.0.190(CN01)" || fail "不是已验证的 .190 系统: $build"
    va=$(getprop ro.virtual_ab.enabled 2>/dev/null | tr -d '\r\n')
    [ "$va" = "true" ] && pass "Virtual A/B 已启用" || fail "未检测到 Virtual A/B"

    cur=$(read_slot 2>/dev/null) || cur=""
    [ "$cur" = "b" ] && pass "当前从 ColorOS slot b 启动" || fail "当前不是预期的 ColorOS slot b（读到 ${cur:-unknown}）"

    bat=$(battery_percent 2>/dev/null) || bat=""
    if [ -n "$bat" ] && [ "$bat" -ge "$MIN_BATTERY" ]; then
        pass "电量 ${bat}% ≥ ${MIN_BATTERY}%"
    else
        fail "电量 ${bat:-unknown}% 低于安全阈值 ${MIN_BATTERY}% 或无法读取"
    fi

    [ -e "$DEBIAN_NODE" ] && pass "Linux/debian 分区节点存在" || fail "找不到 debian 分区节点"
    [ -r "$BOOT_A" ] && pass "boot_a 可读" || fail "找不到 boot_a"
    [ -r "$DTBO_A" ] && pass "dtbo_a 可读" || fail "找不到 dtbo_a"

    bh=$(head -c "$BOOT_A_BYTES" "$BOOT_A" 2>/dev/null | sha256sum | cut -d' ' -f1)
    [ "$bh" = "$EXPECT_BOOT" ] && pass "boot_a 前 ${BOOT_A_BYTES} 字节匹配已验证 Linux boot" || fail "boot_a 有效载荷 hash 不匹配（${bh:-unreadable}）"
    dh=$(sha256sum "$DTBO_A" 2>/dev/null | cut -d' ' -f1)
    [ "$dh" = "$EXPECT_DTBO" ] && pass "dtbo_a 匹配已验证 Phosh dtbo" || fail "dtbo_a hash 不匹配（${dh:-unreadable}）"

    if [ -x "$UE_BIN" ]; then
        pass "ColorOS update_engine_client 存在且可执行"
    else
        fail "找不到可执行的 update_engine_client: $UE_BIN"
    fi
    return "$FAILED"
}

do_switch() {
    preflight || return 1
    if [ "$DRY_RUN" = 1 ]; then
        printf '[DRY_RUN] 将通过 ColorOS 厂商接口执行: %s --oplus_switch_slot，然后重启\n' "$UE_BIN"
        return 0
    fi

    # This is the ONLY mutation: ColorOS/OnePlus's own update_engine hook.
    # It may update boot selection metadata; no qbootctl or raw /dev write here.
    out=$("$UE_BIN" --oplus_switch_slot 2>&1)
    rc=$?
    printf '%s\n' "$out"
    if [ "$rc" -ne 0 ]; then
        fail "厂商 update_engine_client --oplus_switch_slot 返回 ${rc}，不会重启"
        return 1
    fi
    printf 'switch_requested_vendor_rc=0\n'
    sync
    sleep 1
    "$REBOOT_BIN" || { fail "槽切换请求已提交，但 reboot 命令失败"; return 1; }
    return 0
}

case "${1:-preflight}" in
    preflight)
        preflight
        rc=$?
        [ "$rc" -eq 0 ] && echo PREFLIGHT_OK
        exit "$rc"
        ;;
    switch)
        do_switch
        exit $?
        ;;
    *)
        echo "usage: $0 [preflight|switch]" >&2
        exit 2
        ;;
esac
