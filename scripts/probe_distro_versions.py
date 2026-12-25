#!/usr/bin/env python3
"""Probe arm64 package versions in the two base candidates via Debian madison.

This is a planning aid, not a build input.  It writes a JSON snapshot that is
reviewed into config/; builds must pin concrete versions separately (P1).
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import urllib.parse
from datetime import datetime, timezone
from pathlib import Path

GROUPS = {
    "desktop": [
        "phosh", "phoc", "greetd", "phosh-mobile-settings", "squeekboard",
        "phosh-osk-stub", "gnome-calls", "chatty", "gnome-contacts",
        "gnome-snapshot",
    ],
    "network": ["network-manager", "modemmanager", "libqmi", "libqrtr-glib", "libmbim"],
    "camera": ["libcamera"],
    "sensors": ["iio-sensor-proxy", "hexagonrpcd"],
    "fingerprint": ["libfprint", "fprintd"],
    "audio": ["pipewire", "wireplumber"],
    "system": ["feedbackd", "upower", "power-profiles-daemon", "qbootctl", "81voltd", "usb-signaller"],
    "p1-extra": [
        "bluez", "pipewire-pulse", "pipewire-audio", "alsa-ucm-conf", "libqmi-utils",
        "libqrtr-glib0", "xwayland", "xdg-user-dirs", "openssh-server", "alsa-utils",
        "locales", "tzdata", "ca-certificates", "sudo", "iw", "rfkill",
    ],
}
SOURCES = {
    "debian": ("https://qa.debian.org/madison.php", "trixie"),
    "ubuntu": ("https://people.canonical.com/~ubuntu-archive/madison.cgi", "resolute"),
}


def query(base: str, suite: str, package: str) -> list[str]:
    url = base + "?" + urllib.parse.urlencode({"package": package, "s": suite, "text": "on"})
    result = subprocess.run(
        ["curl", "-fsSL", "--max-time", "25", url],
        check=False, text=True, capture_output=True,
    )
    if result.returncode:
        return []
    return [line.strip() for line in result.stdout.splitlines() if line.strip()]


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output")
    args = parser.parse_args()
    out = {
        "observed_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "note": "Planning snapshot only. Source-package versions on the candidate suite; not a build dependency lock.",
        "sources": {k: {"url": v[0], "suite": v[1]} for k, v in SOURCES.items()},
        "distros": {},
    }
    for distro, (base, suite) in SOURCES.items():
        out["distros"][distro] = {}
        for group, packages in GROUPS.items():
            out["distros"][distro][group] = {}
            for pkg in packages:
                out["distros"][distro][group][pkg] = query(base, suite, pkg)
    text = json.dumps(out, indent=2, ensure_ascii=False) + "\n"
    if args.output:
        Path(args.output).write_text(text, encoding="utf-8")
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
