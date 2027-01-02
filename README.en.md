# OnePlus 8 Pro · Ubuntu 26.04 LTS / Phosh

[简体中文](README.md) · **English**

An independent, unofficial source-build project for the OnePlus 8 Pro
(`instantnoodlep`): run **Ubuntu 26.04 LTS (resolute) + Phosh**, an adapted Linux
kernel and `boot.img` on the phone while keeping the original Android ColorOS in
the other boot slot. Most device integration comes from the unofficial Nura port.
This project is not affiliated with or supported by OnePlus or the Nura project.

> [!WARNING]
> **Experimental, high risk, no warranty.** For an `instantnoodlep` with an
> already-unlocked bootloader, a data backup and an existing dedicated `debian`
> partition only. Flashing overwrites that partition. This guide does **not**
> include verified instructions for creating the partition from stock ColorOS.
> **Do not follow Nura's upstream `fastboot flash super ...` procedure with this
> project's images** — it overwrites Android. Read the
> [scope and prerequisites](#scope-and-prerequisites) and
> [known limitations](#known-limitations-and-follow-up-work) first.

## Project status (2027-01-02)

| Area | Current status |
|---|---|
| Device validation baseline | Local from-zero **v6**. The baseline phone is a OnePlus 8 Pro **IN2020 (CN)** with ColorOS `13.1.0.190(CN01)` + Magisk on Android **slot b**, Ubuntu 26.04 LTS resolute + Phosh on **slot a**, and a Samsung **AMS678UW01** panel. |
| GitHub Actions | `build-release` run 11 ([53251298739](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/53251298739), commit `13c0dd7`, `publish=true`) **succeeded end-to-end**, and its separate `publish` job **created the public prerelease [v0.1.0-rc.1](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/releases/tag/v0.1.0-rc.1)**. Run 10 ([53244101313](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/53244101313), artifact-only) had also succeeded. Run 11 rebuilt from source on the runner; its publish job downloaded that run's artifact, rechecked SHA-256 and published four assets. **The new image has not been hardware-flashed yet.** See [docs/CI.md](docs/CI.md) for the run history. |
| Images described here | The flashing procedure, target layout and first-boot requirements below come from prior device validation. **No claim is made that a new GitHub Actions artifact has already been validated on a phone.** It is rebuilt from the current `main` and still needs an initial device acceptance run. |

Existing device evidence is in the [feature matrix](docs/FEATURE-MATRIX.md), the
[v6 closure record](docs/PROJECT-CLOSURE.md) and the
[from-zero build record](docs/P2-FROM-ZERO.md). The old local v6 image is not an
output of this workflow and was not uploaded as a repository Release. The
public `v0.1.0-rc.1` was built from source on an Actions runner.

## Downloads

Current public prerelease: **[v0.1.0-rc.1](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/releases/tag/v0.1.0-rc.1)**
(created by `github-actions[bot]` on 2027-01-02, `prerelease=true`; not a stable
release). The complete list is in [GitHub Releases](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/releases).
It was built from source by run 11 of `build-release` on the runner and published
by its publish job. You can also build a later candidate by hand using
[Build and publish from source](#build-and-publish-from-source).

The four assets in `v0.1.0-rc.1`:

| Asset | Size (bytes) | Purpose |
|---|---:|---|
| `ubuntu-resolute-phosh.sparse.img.zst` | 1,495,744,648 | **Zstd-compressed Android sparse rootfs image.** Verify, decompress, then flash it with `fastboot flash debian`. It contains Ubuntu/Phosh; it is not an Android `super` image. SHA-256 `00e00369c2cb411e4d7737687c1cefb12b0a6744000ad80826105487874532ec`. |
| `boot.img` | 41,594,880 | Ubuntu kernel, DTB and initramfs; flash it to `boot_a`. SHA-256 `a403bd6a5c49ba553aeb2eccc5a652828a18c730eca7b4c8a8551eeac6ef0df1`. |
| `SHA256SUMS` | 259 | SHA-256 checksums for the compressed rootfs, `boot.img` and `BUILD-INFO.txt`. |
| `BUILD-INFO.txt` | 1,378 | Build source (commit `13c0dd7…`), input hashes and release-boundary notes. SHA-256 `647cc691d9723fa03d25300e47b392e5d543340eb036fade35f4c68bf32f7426`. |

The Release **intentionally omits** `dtbo.img`, the Switch to Phosh APK and the
old locally built v6 image. GitHub requires each Release asset to be under 2 GiB
([official documentation](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases#storage-and-bandwidth-quotas)).
The uncompressed 8 GiB ext4 raw image and its 4+ GiB sparse image are too large to
attach directly, so the Release ships the **compressed sparse image**. The Release
body gives the exact download, verification and decompression commands for that
build.

## Partitioning guide (separate document)

The flashing procedure here **assumes an existing dedicated `debian` ext4
partition** (about 80 GiB on the validation phone, `/dev/block/by-name/debian`,
normally `/dev/sda23`). Creating that partition from stock ColorOS and backing up
the original partition table belong in a separate guide:

**Entry → [Partitioning guide (separate document, currently a placeholder)](docs/PARTITIONING.md)**

That page is explicitly **not written or verified yet**. Do not guess or run
partitioning, `dd` writes to GPT, or `sgdisk`/`parted` commands from it. If your
phone does not already have the `debian` partition, **do not start flashing now**.

## Scope and prerequisites

Device evidence is limited to the following baseline:

- **Device:** OnePlus 8 Pro, codename `instantnoodlep`, tested model **IN2020
  (CN)**. Other sales variants such as IN2023 have not been revalidated by this
  project. The panel must be the Samsung **AMS678UW01**; Nura upstream also warns
  that another panel may stay black, and this project has not tested it. Being an
  "8 Pro" alone is not a guarantee.
- **Unlocked bootloader:** unlocking wipes all data. This guide does not present
  unlocking commands as verified steps; check the device, backup and risks
  yourself. Stop if the bootloader is still locked.
- **Existing dedicated `debian` partition:** about 80 GiB of ext4 on the
  baseline. The rootfs image itself is an 8 GiB ext4 filesystem and must be grown
  online after flashing. Without this partition, read the
  [partitioning placeholder](docs/PARTITIONING.md); there is currently no
  publicly verified creation procedure to copy.
- **Dual-boot baseline:** Android ColorOS `13.1.0.190(CN01)` + Magisk on
  **slot b**, Ubuntu Phosh on **slot a**. This combination is required by the
  switching experiments and the `Switch to Phosh` preflight. The standard flow
  must not modify `super`, `boot_b`, `dtbo_a`, `dtbo_b`, `userdata`, `persist` or
  GPT.
- **PC tools:** `fastboot` from Android platform-tools and a USB data cable that
  works. For USB networking, Windows may need the *UsbNcm Host Device* driver.
  Back up personal data and keep enough battery before starting.
- **Layout warning:** Nura's own installation instructions flash `dtbo_a`,
  `boot_a` and the rootfs into `super`. **Those are not this project's
  instructions.** This project keeps `super` for Android, uses a separate
  `debian` partition, and neither publishes nor requires a `dtbo` flash.

## Flashing an existing `debian` partition

The sequence below passed on the local v6 baseline: flash `debian`, flash
`boot_a`, select slot a and reboot. For a new Actions build, still do the first
acceptance run with the [known limitations](#known-limitations-and-follow-up-work)
in mind.

1. **Verify and decompress the rootfs image.** In the download directory, using
   a shell with GNU coreutils:

   ```sh
   sha256sum -c SHA256SUMS
   zstd -d -T0 ubuntu-resolute-phosh.sparse.img.zst -o ubuntu-resolute-phosh.sparse.img
   ```

   On Windows, use `zstd.exe` and compare `Get-FileHash -Algorithm SHA256`
   against `SHA256SUMS`. The result is the **sparse** image
   `ubuntu-resolute-phosh.sparse.img` for fastboot; do not convert it to raw.

2. **Enter the bootloader.** From a running Phosh session:

   ```sh
   systemctl --reboot-argument=bootloader reboot
   ```

   From a powered-off phone, Nura's reference method is to hold **Volume up +
   Volume down + Power** for about ten seconds. On the PC, confirm that
   `fastboot devices` lists the phone; `fastboot getvar current-slot` shows the
   current slot.

3. **Write only these two locations:**

   ```sh
   fastboot -S 128M flash debian ubuntu-resolute-phosh.sparse.img
   fastboot flash boot_a boot.img
   fastboot set_active a
   fastboot reboot
   ```

   `-S 128M` is the chunk size used for the final successful v6 flash (one
   `-S 256M` attempt stalled; 128M completed). If it still stalls, change the
   cable/USB port, re-enter the bootloader and retry; do not start writing other
   partitions. The verified flow writes **only `debian` and `boot_a`**: do not
   run `fastboot flash super ...`, do not flash
   `dtbo`/`dtbo_a`/`dtbo_b`, `boot_b`, `userdata` or `persist`, and do not touch
   GPT.

## First boot, login and password change

- Phosh starts on first boot. **The Actions release workflow's initial account
  is `mobian` with initial password `1234`** (the public-default-password
  convention used by Nura's Release). This is a public password, not a secret.
  The lock screen and `sudo` use the same account password; **immediately after
  first login, open a terminal or SSH and run `passwd` to change it**.
- **USB networking / SSH:** connect USB; the phone's `usb0` is `172.16.42.1` and
  the host gets `172.16.42.2` over NCM DHCP. Try
  `ssh mobian@172.16.42.1` with password `1234`, then run `passwd`. On Windows,
  if no adapter appears, assign the *UsbNcm Host Device* driver in Device
  Manager; troubleshooting is in the [USB networking record](docs/P2-USB-NETWORK.md).
- **Grow ext4 immediately:** the flashed rootfs is only 8 GiB, while the baseline
  `debian` partition is 80 GiB. After first boot run:

  ```sh
  sudo resize2fs /dev/disk/by-partlabel/debian
  df -h /
  ```

  The root filesystem should then report about 79 GiB total. Repeat this after
  every rootfs reflash. It only grows ext4 metadata and **does not change GPT**;
  evidence is in the [rootfs grow record](docs/P2-ROOTFS-GROW.md).
- The image contains **no** WiFi passwords, APNs, SSH keys or personal data.
  Connect WiFi in Settings; enter the carrier APN for mobile data. Public builds
  keep `ENABLE_OTA_FETCH=1`: after the first network connection,
  `oneplus-ota-fetch.service` fetches some additional firmware, sensor and call
  calibration data. This public online path has not yet been verified
  end-to-end on a brand-new Actions build.
- A fresh from-zero image does not preinstall Waydroid. Historically Waydroid was
  installed separately in the live rootfs; it is not part of this release
  pipeline. For what was actually re-tested and what was not, see the
  [feature matrix](docs/FEATURE-MATRIX.md).

## Dual boot, switching and rollback

**This is not Nura's `super`-rootfs layout.** On the validation phone, boot slots
a/b and the location of the root filesystem are separate things:

| Location | Contents | Written by the standard flow? |
|---|---|---|
| slot a / `boot_a` | Ubuntu 26.04 + Phosh boot image | yes, `boot.img` |
| slot b / `boot_b` | original ColorOS Android boot image | **no** |
| separate `debian` ext4 partition | Ubuntu rootfs (`/dev/block/by-name/debian`, `/dev/sda23` on the baseline) | yes, the sparse rootfs image |
| `super` | the Android system, still used by Android | **no** |

### Linux (Phosh) → Android

This path passed on the phone and only changes the active slot; it does not
rewrite partitions:

```sh
# 1) In Phosh, from a terminal or SSH: reboot the phone to the bootloader
systemctl --reboot-argument=bootloader reboot

# 2) On the PC, once fastboot appears
fastboot set_active b
fastboot reboot
```

To return to Ubuntu, use external fastboot as well: reboot into the bootloader,
then `fastboot set_active a` and `fastboot reboot`. **Do not use
`qbootctl -s`:** old `qbootctl 0.2.2-1` has known risks of writing GPT/XBL
active GUIDs, and this project does not use it.

### Android (ColorOS b) → Ubuntu Phosh a

- `tools/switch-to-linux-android/` contains the one-way **Switch to Phosh**
  source and build script. On ColorOS it uses Magisk `su` to call ColorOS's vendor
  `update_engine_client --oplus_switch_slot`, and reboots only after success.
- It runs a strict preflight every time: baseline ColorOS/IN2020/virtual A/B/
  battery, the `debian` node, the SHA-256 of the first 22,831,104 bytes of
  `boot_a`, the full-partition SHA-256 of `dtbo_a`, and more. **If `boot_a` or
  `dtbo_a` changes, the old APK refuses by design.** The 2.2 preflight currently
  in the source tree belongs to the maintainer's older `boot.img`; it **cannot be
  used with a new boot built by this workflow**, and the release bundle does not
  include an APK.
- Before a button can be offered for a new image, read the new `boot_a` prefix
  and `dtbo_a` hash from the flashed phone, update the preflight, rebuild the APK
  and validate it on hardware. Steps and boundaries are in the
  [switch-tool document](docs/P2-SWITCH-TOOL.md) and the
  [tool directory README](tools/switch-to-linux-android/README.md). Until a
  matching APK exists, the safest way back from Android is still to reboot into
  the bootloader, then `fastboot set_active a` and `fastboot reboot`.

**About `dtbo`:** the current generator's `dtbo.img` is only 272 bytes and has
**never been flashed to the phone**. The device's actual `dtbo_a` still comes from
the old layout. It is not a release asset, and the README does not ask you to
flash it. Whether an existing `dtbo_a` from another stock firmware version works
with the new boot has not been validated. Do not overwrite it just to try: a
black screen and a broken switching preflight can result.

## Build and publish from source

Workflow file: [`.github/workflows/build-full-candidate.yml`](.github/workflows/build-full-candidate.yml)
(display name `build-release`). The repository stores no built images and does
not upload one from a local machine.

**To run it manually:** GitHub → **Actions** → **build-release** → **Run workflow**.

| Input | Meaning |
|---|---|
| `release_tag` | Required. Must start with `v` and a digit, for example `v0.1.0-test`; at most 65 characters. |
| `publish` | Default `false`: only upload a workflow artifact, create no Release. |
| `draft` | Default `true`: when `publish=true`, create a draft Release first. |
| `prerelease` | Default `true`: when `publish=true`, mark it as a prerelease first. |

**What the workflow does**

1. On an ARM64 runner, install the build tools and download the locked
   `linux-sm8250-7.2.0_git20261010.tar.gz` and
   `pmaports-435205da9604633a7691d3cb9489f3aa89262c82.tar.gz` archives.
2. Download `oneplus-instantnoodlep-install.zip` from the unofficial Nura port's
   `v2026.11.29` Release (pinned SHA-256), unpack and verify it only on the
   runner, and extract the 483 firmware files (about 273 MB) from the Nura rootfs
   `/usr/lib/firmware`. They fill in the GPU/DSP and other boot-critical firmware
   missing from a fresh mmdebstrap rootfs. They are not committed to Git or
   published as a separate asset. Extraction lives in
   [`build/fetch-nura-firmware.sh`](build/fetch-nura-firmware.sh).
3. Run [`build/p2-from-zero-build.sh`](build/p2-from-zero-build.sh) on the runner:
   regenerate the P1 rootfs, compile the pinned kernel, build and install
   userland, generate initramfs, `boot.img` and the ext4 raw/zstd/sparse images.
   The build environment sets `MOBIAN_PASSWORD=1234`, so the released image has
   the public initial password described above.
4. [`build/prepare-release-assets.sh`](build/prepare-release-assets.sh) compresses
   the sparse image, copies `boot.img` and `BUILD-INFO.txt`, writes new
   `SHA256SUMS` and the Release body, and checks that every asset is under 2 GiB.
   The uploaded artifact contains only the freshly built `out/release/` from this
   run.
5. A separate `publish` job runs only when `publish=true`. It downloads this
   run's artifact, re-checks `sha256sum -c`, then creates a Release using
   `GITHUB_TOKEN`. The build job has only `contents: read`; the publish job alone
   gets temporary `contents: write`. If the tag already exists, the workflow
   refuses to continue and does not move it. `publish=true` is allowed only when
   dispatched from `main`; other branches can only build an artifact. No PAT or
   SSH key is required.

**Runner and current status:** the default `runs-on` is `ubuntu-24.04-arm`, or the
label in the repository Variable `ARM64_RUNNER` when set. The actual log of the
first run on 2026-12-28 reports a 4-vCPU runner with about 15 GiB RAM and a
**145 GB `/dev/root` with 106 GB free at start**
([run log](https://github.com/xianlly/OnePlus-8-Pro-Ubuntu-26.04-Phosh/actions/runs/52302682952);
this differs from the 14 GB listed in GitHub's specification table at the time,
so trust the run's own report). **This failure was not due to disk space.**
First run with `publish=false`; after a successful build, download and validate
it on hardware, then use `publish=true`, `draft=true`, `prerelease=true` for a
prerelease. Detailed CI status and the pre-run checklist are in
[docs/CI.md](docs/CI.md).

**Public Release verification:** `v0.1.0-rc.1` was created by
`github-actions[bot]` at 2027-01-02T05:24:56Z with `draft=false`,
`prerelease=true`; the tag points at commit `13c0dd7…`. The workflow's publish job
re-ran `sha256sum -c` on the two image assets and successfully created the
Release. GitHub API asset digests match all three entries in the publicly
downloaded `SHA256SUMS`. I also downloaded `SHA256SUMS`, `BUILD-INFO.txt` and
`boot.img` from the public URLs: `boot.img` has SHA-256 `a403bd6a…0df1` and magic
`ANDROID!`; `BUILD-INFO.txt` records `git_commit=13c0dd7…` and the initial
`mobian/1234` account. The compressed rootfs has SHA-256 `00e00369…32ec` in both
`SHA256SUMS` and the GitHub API digest. That complete 1.50 GB asset was not
re-parsed in this README check; the run-10 artifact from the same pipeline was
fully checked with `zstd -t` and the sparse magic (see [docs/CI.md](docs/CI.md)).
**This is an experimental prerelease and none of this is a hardware flashing
test.** The old local v6 validation does not validate this Release on a phone.

## Known limitations and follow-up work

- **Actions publishing now works, but the new image is not hardware-tested:**
  run 11's `publish=true` job created the public prerelease `v0.1.0-rc.1`, and
  asset hashes were independently checked. It has not been flashed to a phone;
  the warnings and known limitations below still apply.
- **Partitioning guide is a placeholder:** [docs/PARTITIONING.md](docs/PARTITIONING.md)
  has no verified stock-ColorOS partition/backup/rollback procedure. At present
  this is only for devices that already have the `debian` partition from the
  maintainer baseline layout.
- **Switch APK is not matched:** its existing preflight is bound to the old
  `boot_a`/`dtbo_a`. A new boot requires a rebuilt and validated APK; otherwise
  switching is refused. The workflow currently does not build an APK.
- **`dtbo` unvalidated:** not published and not flashed by the normal flow;
  compatibility with a `dtbo_a` from other stock firmware remains unknown.
- **Public online path:** first-boot data fetching with `ENABLE_OTA_FETCH=1` has
  not yet been verified end-to-end on a fresh runner image. The older local
  from-zero validation used non-committed sensor/voice data backups.
- **The image is not slimmed:** the rootfs still contains roughly 1,635 build and
  runtime packages; there is no slim package split. Waydroid is not in a fresh
  image. Not every hardware item was revalidated in every new build; see the
  [feature matrix](docs/FEATURE-MATRIX.md) for item-by-item status.

If any of these uncertainties makes the next action unclear, **stop before the
bootloader stage**. Do not guess by flashing `super`, `dtbo` or by changing GPT.

## Acknowledgements and referenced files

Special thanks to **darknagel**, maintainer of the unofficial Nura reference
repository
[**darknagel/oneplus-instantnoodlep-nura-unofficial**](https://github.com/darknagel/oneplus-instantnoodlep-nura-unofficial),
and its contributors. Much of this project's device integration, Nura kernel and
postmarketOS build method, kernel/userland patches, firmware and service
configuration came from that repository. It is an independent unofficial port
and does not represent the Nura project. Thanks also to the **Nura project**, the
maintainers and contributors of its
[official OnePlus 8 Pro wiki](https://wiki.nura.eco/wiki/OnePlus_8_Pro_(oneplus-instantnoodlep))
(Kouling, Simplefluorine, denvit and others), and upstream projects including
postmarketOS/pmaports, Mobian, Ubuntu/Debian, GNOME, Phosh,
`linux-msm/hexagonrpc`, iio-sensor-proxy, libcamera and libfprint.

Files and inputs this repository actually references or uses (more provenance and
hashes in [docs/PROVENANCE.md](docs/PROVENANCE.md)):

- [`reference/nura/README.md`](reference/nura/README.md): the unofficial Nura
  port's device notes, limitations and validation claims. The byte-pinned snapshot
  also contains [`reference/nura/kernel-patches/`](reference/nura/kernel-patches/),
  [`reference/nura/pmaports-patches/`](reference/nura/pmaports-patches/) (100
  patches), [`reference/nura/libcamera-patches/`](reference/nura/libcamera-patches/),
  [`reference/nura/hexagonrpc-patches/`](reference/nura/hexagonrpc-patches/) and
  other device documentation/service scripts. Each keeps its own licence; see the
  third-party note in [LICENSE](LICENSE).
- Locked source archives `linux-sm8250-7.2.0_git20261010.tar.gz` and
  `pmaports-435205da9604633a7691d3cb9489f3aa89262c82.tar.gz`: downloaded and
  checked by the workflow. Locks are in
  [`config/kernel-build.lock.json`](config/kernel-build.lock.json) and
  [`config/inputs.lock.json`](config/inputs.lock.json). Large archives are not
  committed.
- `oneplus-instantnoodlep-install.zip` from Nura release `v2026.11.29`: the
  workflow uses it only to extract `/usr/lib/firmware` (483 files). The download
  is checked for SHA-256 `430ba359…3dfad1ce20`, and its inner rootfs for
  `4d1c718d…9ac4828`. It is neither repository source nor a release asset.
- [`build/patches/`](build/patches/) (for example USB-C/AR9271 and camera
  adaptations) and [`build/device-files/`](build/device-files/) (systemd services,
  configuration, etc.). Userland source pins are in
  [`config/userland-sources.lock.json`](config/userland-sources.lock.json) and
  the other `config/*.lock.json` files.

New scripts and documentation in this repository are released under the
[MIT License](LICENSE). `reference/nura/` and each third-party patch or firmware
retain their original licences; inclusion here does not relicense them as MIT.
