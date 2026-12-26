#!/usr/bin/env bash
# Fetch the two small runtime tools used by the Nura device overlay:
#   pil-squasher (split PIL .mdt/.bNN -> .mbn) and unudhcpd (USB developer-mode DHCP).
# Run on the host; output source trees in SRC_DIR (default <repo>/.work/src).
# Env: SRC_DIR, GITHUB_GATEWAY (same meaning as fetch-userland-sources.sh).
set -euo pipefail
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
SRC_DIR=${SRC_DIR:-"$REPO/.work/src"}
mkdir -p "$SRC_DIR"
cd "$SRC_DIR"

PIL_COMMIT=3c9f8b8756ba6e4dbf9958570fd4c9aea7a70cf4
PIL_SHA512=bfa517d2e35346bfd1b3743f42e9efe6b83edd63e9f068e89f870d24c3fa7bcb6a40a1a4e3e837c6a8d66fd6390e9c946a6037dda4dc5a1ac3b13a661c86cb53
UNUDHCPD_COMMIT=456d6cf02e7b1b5946c3be137251c48e21e6f26e
UNUDHCPD_SHA512=f7ee846f0e2bfb24832ecf45a0bfc7bae1de459596e1dd5899290c8245c78012b5e4e3eb3207dd46a42664652403b5105281cded9e09f13107052e86c1546467

if [ ! -f pil-squasher.tar.gz ]; then
    url="https://codeload.github.com/linux-msm/pil-squasher/tar.gz/$PIL_COMMIT"
    if [ -n "${GITHUB_GATEWAY:-}" ]; then
        curl -fL -k --resolve "codeload.github.com:443:$GITHUB_GATEWAY" --max-time 180 "$url" -o pil-squasher.tar.gz
    else
        curl -fL --max-time 180 "$url" -o pil-squasher.tar.gz
    fi
fi
got=$(sha512sum pil-squasher.tar.gz | awk '{print $1}')
[ "$got" = "$PIL_SHA512" ] || { echo "pil-squasher sha512 mismatch: $got" >&2; exit 1; }
rm -rf pil-squasher-src; mkdir pil-squasher-src
tar -xzf pil-squasher.tar.gz --strip-components=1 -C pil-squasher-src
echo "pil-squasher SHA512 OK commit=$PIL_COMMIT"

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
    git -C "$tmp" init -q
    git -C "$tmp" remote add origin https://gitlab.nura.eco/postmarketOS/unudhcpd.git
    timeout 180 git -C "$tmp" fetch -q --depth 1 origin "$UNUDHCPD_COMMIT"
    git -C "$tmp" checkout -q FETCH_HEAD
    got=$(git -C "$tmp" rev-parse HEAD)
    [ "$got" = "$UNUDHCPD_COMMIT" ] || { echo "unudhcpd HEAD mismatch: $got" >&2; exit 1; }
    rm -rf unudhcpd-0.5.0-src
    mv "$tmp" unudhcpd-0.5.0-src
    echo "unudhcpd git commit OK $UNUDHCPD_COMMIT"
fi
echo "FETCH_RUNTIME_TOOLS_DONE"
