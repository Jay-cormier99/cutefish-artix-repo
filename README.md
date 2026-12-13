# Cutefish Artix Repository

PKGBUILDs for building the Cutefish desktop on Artix Linux with dinit. Verified on an
ASUS TUF Gaming A16 (AMD Radeon 660M + NVIDIA RTX 4050) running Artix with dinit, SDDM
and KDE Plasma as fallback.

Upstream: https://github.com/cutefishos

## Starting point

The packages were developed and tested on a base install of Artix Linux with dinit and
KDE Plasma:

https://download.artixlinux.org/iso/artix-plasma-dinit-20261104-x86_64.iso

The port follows the pin-and-patch methodology of rizitis's Slackware Cutefish port:

https://forge.slackware.nl/rizitis/Cutefish/src/commit/6cd081d5a49fa9fd75b9b9e026e61cfe6ae4bb5b/PORTING.md

That port mapped the systemd surface of each component; this repository adapts that map
to Artix with dinit and elogind.

## What this is

23 PKGBUILDs built by `build-all.sh` in dependency order, plus three optional ones built
separately (`cutefish-dm`, `sddm-theme-cutefish-min` and `cutefish-plymouth-theme`):
26 PKGBUILDs in the repo in total. The 23 built by `build-all.sh` built and installed
cleanly on the hardware above, and the desktop ran at native resolution on both the
internal panel and an external monitor.

## What this is not

- Not an ISO. This is a packaging repo for an existing Artix install.
- Not upstream code — these are downstream packaging PKGBUILDs that pin upstream
  commits (github.com/cutefishos). Sources are modified in three kinds of places,
  all in `prepare()`: the `libsystemd` → `libelogind` rename,
  `cutefish-core`'s session-log snippet, and the calendar's `calendar-libical4.patch`
  (see "Notes on the PKGBUILDs").
- Not complete. See "Not included" below.

## Prerequisites

From the official Artix repositories, before building:

    sudo pacman -S --needed base-devel git cmake ninja clang libheif \
        wayland-protocols seatd esettingsd

- `seatd` is required by the compositor's `depends=()` even when elogind is the active
  seat manager.
- `elogind` is required at runtime: the compositor and SDDM both need a seat manager.
  Install `elogind`, `libelogind` and `elogind-dinit` (system repo) and enable the
  dinit service; `/etc/dinit.d/sddm` depends on it.
- `esettingsd` provides `timedate1`, `hostname1` and `locale1` so Cutefish Settings can
  change the time zone, device name and locale. Without it, those Settings changes are
  accepted but do not apply.
- `sof-firmware` is needed for audio and the microphone on modern Intel/Realtek
  laptops (ThinkPad T490 tested). It is not needed on every system; install it
  if `aplay -l` shows no hardware or the microphone is missing.
- If `blocaled` is installed (a stand-alone localed in the `world` repo),
  `build-all.sh` removes it: two localed implementations would compete for the
  `locale1` D-Bus service that `esettingsd` provides.
- `lzfse` and `libghostty-vt` are built from this repo. `lzfse` is not in the Artix
  repos; `libghostty-vt` is required by `cutefish-terminal`.
- Libraries each PKGBUILD declares (`libical`, Qt6, and so on) are resolved
  automatically by `makepkg -s`; the list above covers build tooling and runtime
  daemons `makepkg` cannot provide.

Network access is needed during the build: `cutefish-toolkit` fetches Skia (about 1 GB)
and `cutefish-framework` fetches PDFium in `prepare()`.

## Build

    git clone https://github.com/Jay-cormier99/cutefish-artix-repo
    cd cutefish-artix-repo
    ./build-all.sh

`build-all.sh` sets `PKGDEST=$HOME/pkgs` if unset, builds each package with
`makepkg -sf`, and installs it with `pacman -U`. It stops on the first failure and
prints the log path.

Build order (the order the script uses):

1. lzfse
2. libghostty-vt
3. cutefish-toolkit
4. cutefish-framework
5. cutefish-core
6. cutefish-compositor
7. cutefish-icons
8. cutefish-wallpapers
9. cutefish-filemanager
10. cutefish-settings
11. xdg-desktop-portal-cutefish
12. cutefish-terminal
13. cutefish-qt-plugins
14. cutefish-text-editor
15. cutefish-video-player
16. cutefish-calculator
17. cutefish-calendar
18. cutefish-clock
19. cutefish-disk-utility
20. cutefish-preview
21. cutefish-system-monitor
22. cutefish-computer-use
23. cutefish-desktop

The first two are dependencies, not Cutefish components. The last is a meta package.

## Hybrid AMD/NVIDIA laptops

On laptops where the BIOS MUX routes the internal panel to the NVIDIA GPU, Cutefish's
compositor cannot drive the panel through the AMD iGPU. The working configuration found
in testing:

Install the NVIDIA proprietary driver with early KMS:

    sudo pacman -S nvidia-open nvidia-utils-dinit

Ensure `/etc/mkinitcpio.conf` has:

    MODULES=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)

and rebuild:

    sudo mkinitcpio -P

Add `nvidia-drm.modeset=1` to the kernel command line if it is not already set by the
`nvidia-utils` package.

With this configuration the compositor opens the NVIDIA card, which owns the panel, and
both the internal and external displays come up at native resolution. No
`WLR_DRM_DEVICES`, `SEATD_SOCK`, udev rule, or session-file edit is needed.

If the panel is on the AMD iGPU instead (Hybrid MUX mode), Cutefish uses `amdgpu` and
the NVIDIA driver is not required for the session.

## External monitor brightness

The Cutefish Settings brightness slider controls the internal panel only. It does not
dim external monitors. For an external DDC/CI-capable monitor:

    ddcutil detect
    ddcutil setvcp 10 <value>    # 0-100

`i2c-dev` is loaded by `/usr/lib/modules-load.d/cutefish-ddc.conf`, which the
`cutefish-settings` package installs. `ddcutil` is a separate package from the Artix
repos.

## Session

The Cutefish Wayland session is installed as
`/usr/share/wayland-sessions/cutefish-wayland.desktop` and is selected at the SDDM login
screen. SDDM is the default; `cutefish-dm` is available as an
optional alternative (see "Optional: cutefish-dm" below).
The SDDM dinit service (`/etc/dinit.d/sddm`) depends on the elogind service, so
elogind must be enabled (see Prerequisites) for the session to start.

The session is launched through `/usr/bin/cutefish-wayland-session`, a wrapper that
redirects the session tree's output to `~/.local/state/cutefish/session.log` (previous
runs in `session.log.old`), regardless of how the session is launched.

If the session fails to start, check, in order:

- `~/.local/state/cutefish/session.log` and `session.log.old`
- `/var/log/sddm.log`, which records the SDDM daemon, greeter and auth helper, and
  `sudo cat /var/lib/sddm/.local/share/sddm.log`, which it owns. On Artix with dinit
  there is no systemd journal; the dinit service (`/etc/dinit.d/sddm`) runs the daemon
  directly and SDDM writes its own log files.

## Optional: SDDM theme

`sddm-theme-cutefish-min` is a self-contained Cutefish-style SDDM theme (Qt6, no FishUI
dependency). It is not built by `build-all.sh`. To install:

    cd ~/cutefish-artix-repo/sddm-theme-cutefish-min && makepkg -si

Then set it in `/etc/sddm.conf`:

    [Theme]
    Current=cutefish-min

## Optional: cutefish-dm

`cutefish-dm` is the Cutefish display manager, packaged but not built by
build-all.sh. It is an alternative to SDDM. To install:

    cd ~/cutefish-artix-repo/cutefish-dm && makepkg -si

To switch from SDDM, from a TTY (Ctrl+Alt+F3):

    sudo dinitctl stop sddm
    sudo dinitctl start cutefish-dm

Log in at the cutefish-dm greeter. If it works:

    sudo dinitctl disable sddm
    sudo dinitctl enable cutefish-dm

The `cutefish-core` package carries a session-unique `WAYLAND_DISPLAY` fix
(`export WAYLAND_DISPLAY="cutefish-${XDG_SESSION_ID:-0}"`). Without it, two
Cutefish sessions for the same user collide on the `cutefish-0` socket. The
full baseline for a fresh VM is in `cutefish-dm/README.md`.

## Optional: boot themes

`cutefish-plymouth-theme` packages upstream's Plymouth and GRUB themes, with the Artix logo on the splash. It is not built by
`build-all.sh`, and installing it enables nothing. To install:

```
git clone https://github.com/Jay-cormier99/cutefish-artix-repo
cd cutefish-artix-repo/cutefish-plymouth-theme && makepkg -si
```

For GRUB, set `GRUB_THEME="/usr/share/grub/themes/cutefish/theme.txt"` in
`/etc/default/grub` and run `sudo grub-mkconfig -o /boot/grub/grub.cfg`.

The Plymouth splash is cosmetic and shows for about a second on a fast boot. To use it:

1. Run `sudo pacman -S --needed plymouth`, then put `plymouth` after `kms` in `HOOKS` in `/etc/mkinitcpio.conf`.
2. Add `splash` to `GRUB_CMDLINE_LINUX_DEFAULT` and run `grub-mkconfig` again.
3. Run `sudo dinitctl enable plymouth-quit`.
4. Run `sudo plymouth-set-default-theme -R cutefish-logo`.

The splash was tested in a VM with `cutefish-dm` only. If you get a black screen, edit the
kernel line at GRUB and replace `splash` with `plymouth.enable=0`.

## Not included

- `cutefish-installer`, `packaging`: distribution infrastructure, out
  of scope for a packaging repo.
- `cutefish-webkit`: WebKit/WPE port. Large build, no current component in this repo
  depends on it.

## Notes on the PKGBUILDs

- Sources are pinned to upstream commits (`#commit=...`), and `pkgver()` appends the
  pinned commit's date to the upstream version (e.g. `1.0.20261130`). This keeps
  builds reproducible while upstream moves.
- Four packages apply the same source change in `prepare()`: `libsystemd` →
  `libelogind` in their CMake files (`cutefish-toolkit`, `cutefish-core`,
  `cutefish-settings` and `xdg-desktop-portal-cutefish`), because Artix has no systemd.
  `elogind` exposes the logind session/seat API (`sd_session`, `sd_login_monitor`,
  `login1`) that these components use in place of libsystemd's.
- `cutefish-core` also inserts a log-redirect snippet into upstream's
  `session/cutefish-wayland-session` script in `prepare()`; this is what writes
  `~/.local/state/cutefish/session.log` (see "Session").
- `cutefish-toolkit` builds with `!lto` because Skia is built with its own toolchain
  settings.
- `cutefish-calendar` applies `calendar-libical4.patch` in `prepare()`: upstream targets
  libical 3.x and Artix ships 4.0.x (4.0.8 when the patch was written, 4.0.9 when last tested). The patch is in the package directory.
- `libghostty-vt` rewrites staged `/usr` paths during packaging; this does not touch
  upstream sources.
- Skia and PDFium are fetched by upstream scripts in `prepare()`, not declared in
  `source=()`. They are pinned by the scripts' own revisions but are not checksum-
  verified by `makepkg`.

## Testing the calendar

The calendar's test suite is locale-sensitive. Under `en_CA.UTF-8`, 3 of 86 tests fail
(`EditorTest.ReadsTypedTimes`, `EditorTest.EveryListedTimeReadsBack`,
`EditorTest.AnEndBeforeTheStartCannotBeSaved`) because the expected time strings do not
include the U+202F narrow no-break space that `en_CA` emits before a.m./p.m. All 86 pass
under `en_US.UTF-8`. The calendar itself is correct; the test assertions assume a
locale.

To build and run the tests:

    git clone https://github.com/cutefishos/calendar
    cd calendar
    cmake -S . -B build-test -DBUILD_TESTING=ON -DCMAKE_BUILD_TYPE=Release
    cmake --build build-test -j$(nproc)
    cd build-test
    LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 dbus-run-session -- ctest --output-on-failure

## License

The PKGBUILDs in this repository are provided as-is. Upstream components carry their own
licenses (mostly BSD-3-Clause; the terminal is MIT; the icon theme is GPL-3.0; wallpapers
are Other). See each upstream repository's LICENSE.
