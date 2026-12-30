#!/usr/bin/env bash
# Fetch the two small runtime tools used by the Nura device overlay:
#   pil-squasher (split PIL .mdt/.bNN -> .mbn) and unudhcpd (USB developer-mode DHCP).
# Run on the host; output source trees in SRC_DIR (default <repo>/.work/src).
# Env: SRC_DIR.
set -euo pipefail
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
SRC_DIR=${SRC_DIR:-"$REPO/.work/src"}
mkdir -p "$SRC_DIR"
cd "$SRC_DIR"

PIL_COMMIT=3c9f8b8756ba6e4dbf9958570fd4c9aea7a70cf4
UNUDHCPD_COMMIT=456d6cf02e7b1b5946c3be137251c48e21e6f26e
UNUDHCPD_SHA512=f7ee846f0e2bfb24832ecf45a0bfc7bae1de459596e1dd5899290c8245c78012b5e4e3eb3207dd46a42664652403b5105281cded9e09f13107052e86c1546467

# The codeload archive bytes and top-level directory name changed on 2026-12-29
# while the 6 source files stayed identical. Do not depend on archive bytes:
# fetch the pinned commit over git and verify HEAD, then checkout its tree.
git_fetch_commit() { # dir URL commit label
    local dir=$1 url=$2 want=$3 label=$4 got ok=0 attempt
    rm -rf "$dir"; mkdir -p "$dir"
    git -C "$dir" init -q
    git -C "$dir" remote add origin "$url"
    for attempt in 1 2 3 4; do
        if timeout 180 git -C "$dir" fetch -q --depth 1 origin "$want"; then
            ok=1
            break
        fi
        echo "$label git fetch attempt $attempt/4 failed" >&2
        [ "$attempt" -eq 4 ] || sleep $((attempt * 10))
    done
    [ "$ok" -eq 1 ] || { echo "$label git fetch failed after 4 attempts" >&2; exit 1; }
    git -C "$dir" checkout -q FETCH_HEAD
    got=$(git -C "$dir" rev-parse HEAD)
    [ "$got" = "$want" ] || { echo "$label HEAD mismatch: $got" >&2; exit 1; }
    echo "$label git commit OK $want"
}

echo "=== pil-squasher"
git_fetch_commit "pil-squasher-src" \
    "https://github.com/linux-msm/pil-squasher.git" "$PIL_COMMIT" pil-squasher

echo "=== unudhcpd"
if [ -f unudhcpd-0.5.0.tar.gz ]; then
    got=$(sha512sum unudhcpd-0.5.0.tar.gz | awk '{print $1}')
    [ "$got" = "$UNUDHCPD_SHA512" ] || { echo "unudhcpd tar sha512 mismatch: $got" >&2; exit 1; }
    tmp=$(mktemp -d "${TMPDIR:-/tmp}/unudhcpd-extract.XXXXXX")
    tar -xzf unudhcpd-0.5.0.tar.gz --strip-components=1 -C "$tmp"
    rm -rf unudhcpd-0.5.0-src
    mv "$tmp" unudhcpd-0.5.0-src
    echo "unudhcpd cached tar SHA512 OK (git archive of commit $UNUDHCPD_COMMIT)"
else
    # The postmarketos.org URL redirects to gitlab.nura.eco; use the final host
    # directly and bound the connect time. Fetch into a temp dir before replacing.
    tmp=$(mktemp -d "${TMPDIR:-/tmp}/unudhcpd-git.XXXXXX")
    git_fetch_commit "$tmp" "https://gitlab.nura.eco/postmarketOS/unudhcpd.git" \
        "$UNUDHCPD_COMMIT" unudhcpd
    rm -rf unudhcpd-0.5.0-src
    mv "$tmp" unudhcpd-0.5.0-src
fi
echo "FETCH_RUNTIME_TOOLS_DONE"
