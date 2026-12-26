#!/usr/bin/env bash
# P1 rootfs feasibility builder: a clean arm64 Debian/Ubuntu rootfs, optionally
# with the candidate Phosh package set.
#
# Usage: build/p1-rootfs.sh CANDIDATE PROFILE
#   CANDIDATE: debian-trixie | ubuntu-resolute
#   PROFILE:   minbase | phosh
#
# Environment:
#   OUTDIR           output/log directory (default: <repo>/.work/p1)
#   DEBIAN_MIRROR    default http://mirrors.ustc.edu.cn/debian/
#   UBUNTU_MIRROR    default http://mirrors.ustc.edu.cn/ubuntu-ports/
#   MODE             auto (default) | root | chrootless
#
# Run as root for a real chroot build.  With MODE=auto and a non-root user,
# the script falls back to `fakeroot mmdebstrap --mode=chrootless`, which was
# verified in WSL for minbase but is weaker than a real chroot (no scripts
# run inside one).  This script never invokes sudo itself.
set -euo pipefail

REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
CANDIDATE=${1:-}
PROFILE=${2:-minbase}
OUTDIR=${OUTDIR:-"$REPO/.work/p1"}
MODE=${MODE:-auto}

usage() {
    sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'
}

case "$CANDIDATE" in
    debian-trixie)
        SUITE=trixie
        MIRROR=${DEBIAN_MIRROR:-http://mirrors.ustc.edu.cn/debian/}
        COMPONENTS=main,contrib,non-free-firmware
        KEYRING=
        ;;
    ubuntu-resolute)
        SUITE=resolute
        MIRROR=${UBUNTU_MIRROR:-http://mirrors.ustc.edu.cn/ubuntu-ports/}
        COMPONENTS=main,universe,restricted,multiverse
        KEYRING="$REPO/keys/ubuntu-archive-keyring.gpg"
        ;;
    *) usage >&2; echo "ERROR: unknown candidate '$CANDIDATE'" >&2; exit 2 ;;
esac
case "$PROFILE" in
    minbase) ;;
    phosh)
        [[ -f "$REPO/config/packages/phosh.list" ]] || { echo "missing phosh package list" >&2; exit 2; }
        ;;
    *) usage >&2; echo "ERROR: unknown profile '$PROFILE'" >&2; exit 2 ;;
esac
[[ -n "$CANDIDATE" && $# -ge 1 ]] || { usage >&2; exit 2; }
command -v mmdebstrap >/dev/null || { echo "mmdebstrap not installed" >&2; exit 2; }
mkdir -p "$OUTDIR"
OUT="$OUTDIR/$CANDIDATE-$PROFILE.tar"
LOG="$OUTDIR/$CANDIDATE-$PROFILE.log"
TMP="$OUT.part.$$"

run_mm() {
    local -a opts=(
        --arch=arm64
        --variant=minbase
        --format=tar
        --components="$COMPONENTS"
        --aptopt='Acquire::ForceIPv4 "true"'
        --aptopt='Acquire::Retries "3"'
        --aptopt='Acquire::Languages "none"'
    )
    if [[ -n "$KEYRING" ]]; then
        [[ -s "$KEYRING" ]] || { echo "missing Ubuntu archive keyring: $KEYRING" >&2; exit 2; }
        opts+=(--keyring="$KEYRING")
    fi

    local includes=
    if [[ "$PROFILE" == phosh ]]; then
        # unudhcpd is not an Ubuntu package: build/build-runtime-tools.sh builds
        # and installs it from source. Keep it in the human package manifest for
        # visibility but do not ask apt/mmdebstrap for it here.
        includes=$(awk 'NF && $1 !~ /^#/ && $1 != "unudhcpd" {printf "%s%s", sep, $1; sep=","}' "$REPO/config/packages/phosh.list")
        opts+=(--aptopt='Apt::Install-Recommends "true"')
    fi
    if [[ "$CANDIDATE" == ubuntu-resolute ]]; then
        # Needed not just for the build: apt inside the finished rootfs must
        # trust Ubuntu's signed archive after it leaves mmdebstrap's context.
        includes="${includes:+$includes,}ubuntu-keyring"
    fi
    if [[ -n "$includes" ]]; then
        opts+=(--include="$includes")
    fi

    case "$MODE" in
        root)
            mmdebstrap --mode=root "${opts[@]}" "$SUITE" "$TMP" "$MIRROR"
            ;;
        chrootless)
            command -v fakeroot >/dev/null || { echo "fakeroot not installed" >&2; exit 2; }
            fakeroot -- mmdebstrap --mode=chrootless "${opts[@]}" "$SUITE" "$TMP" "$MIRROR"
            ;;
        auto)
            if [[ "$(id -u)" -eq 0 ]]; then
                mmdebstrap --mode=root "${opts[@]}" "$SUITE" "$TMP" "$MIRROR"
            elif command -v fakeroot >/dev/null; then
                echo "NOTE: non-root fallback: fakeroot + chrootless (weaker than real chroot)" >&2
                fakeroot -- mmdebstrap --mode=chrootless "${opts[@]}" "$SUITE" "$TMP" "$MIRROR"
            else
                echo "ERROR: run as root or install fakeroot" >&2
                exit 2
            fi
            ;;
        *) echo "ERROR: unknown MODE '$MODE'" >&2; exit 2 ;;
    esac
}

on_exit() { rm -f -- "$TMP"; }
trap on_exit EXIT

{
    echo "candidate=$CANDIDATE suite=$SUITE profile=$PROFILE"
    echo "mirror=$MIRROR components=$COMPONENTS"
    echo "host_uid=$(id -u) mode=$MODE start=$(date -u +%FT%TZ)"
    echo "git_commit=$(git -C "$REPO" rev-parse --short HEAD 2>/dev/null || echo unknown)"
    echo "mmdebstrap=$(mmdebstrap --version 2>&1 | head -1)"
} | tee "$LOG"

if run_mm 2>&1 | tee -a "$LOG"; then
    mv -f -- "$TMP" "$OUT"
    {
        echo "end=$(date -u +%FT%TZ)"
        ls -l -- "$OUT"
        sha256sum -- "$OUT"
    } | tee -a "$LOG"
    sha256sum -- "$OUT" > "$OUT.sha256"
else
    rc=${PIPESTATUS[0]}
    echo "FAILED rc=$rc; last log lines:" >&2
    tail -n 25 "$LOG" >&2
    exit "$rc"
fi
