# bootmac 0.7.1 source provenance

- Upstream: <https://gitlab.postmarketos.org/postmarketOS/bootmac> (v0.7.1)
- Archive: <https://gitlab.postmarketos.org/postmarketOS/bootmac/-/archive/v0.7.1/bootmac-v0.7.1.tar.gz>
- Archive SHA-256: `679779ef447b020115776a4f4adf2170f9f1f593cf8ee1fd6bb969e2f8fedf27`
- Archive SHA-512: `1831fa7c7f1e485ee272bcc1ed800de51f368dc5a024e572b1e5d8a9085f7ac73bb05ad13f41d0691859b634625c76c810cda815eeb558f24e67884924532ad5`
  (matches `pmaports/main/bootmac/APKBUILD` at the pinned 435205da tree)
- License: GPL-3.0-or-later (see `LICENSE`)
- Vendored unmodified from the archive (13 files) so the Ubuntu build does not
  depend on network access or a pmOS `apk` transaction.

Validated on the real OnePlus 8 Pro: without bootmac the QCA6390 hci0 has only a
placeholder BD address and BlueZ ignores it; installing `bootmac`,
`bootmac@.service` and `90-bootmac-bluetooth.rules` made hci0 `UP RUNNING`
with generated address `02:00:F9:D2:68:95` and BlueZ showed the default
controller (`btmgmt info`: 1 controller). The build overlay installs the script,
the systemd template and the Bluetooth udev rule; the Wi-Fi rule is not installed
because this tree uses NetworkManager's `wlp1s0` interface name and no Wi-Fi MAC
change was validated.
