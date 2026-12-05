# Cutefish Artix Repository

PKGBUILDs for building the Cutefish desktop on Artix Linux with dinit.
Verified on an ASUS TUF Gaming A16 (AMD Radeon 660M + NVIDIA RTX 4050)
running Artix with dinit, SDDM and KDE Plasma as fallback.

Upstream: https://github.com/cutefishos

## What this is

A set of 23 PKGBUILDs for the Cutefish desktop components, plus a build
script that builds and installs them in dependency order. Every package in
this repository built and installed cleanly on the hardware above, and the
desktop ran at native resolution on both the internal panel and an external
monitor.

## What this is not

- Not an ISO. This is a packaging repo for an existing Artix install.
- Not upstream. These PKGBUILDs pin upstream commits; they do not modify
  sources except where noted (the toolkit's libsystemd to libelogind rename).
- Not complete. See "Not included" below.

## Prerequisites

From the official Artix repositories, before building:

    sudo pacman -S --needed base-devel git cmake ninja clang libheif \
        wayland-protocols seatd esettingsd

- seatd is required by the compositor's depends=() even when elogind is the
  active seat manager.
- esettingsd provides timedate1, hostname1 and locale1 so Cutefish Settings
  can change the time zone, device name and locale. Without it, those
  Settings changes are accepted but do not apply.
- lzfse and libghostty-vt are built from this repo. lzfse is not in the
  Artix repos; libghostty-vt is required by cutefish-terminal.

Network access is needed during the build: cutefish-toolkit fetches Skia
(about 1 GB) and cutefish-framework fetches PDFium in prepare().

## Build

    git clone https://github.com/Jay-cormier99/cutefish-artix-repo
    cd cutefish-artix-repo
    ./build-all.sh

build-all.sh sets PKGDEST=$HOME/pkgs if unset, builds each package with
makepkg -sf, and installs it with pacman -U. It stops on the first failure
and prints the log path.

Build order (the order the script uses):

    lzfse
    libghostty-vt
    cutefish-toolkit
    cutefish-framework
    cutefish-core
    cutefish-compositor
    cutefish-icons
    cutefish-wallpapers
    cutefish-filemanager
    cutefish-settings
    xdg-desktop-portal-cutefish
    cutefish-terminal
    cutefish-qt-plugins
    cutefish-text-editor
    cutefish-video-player
    cutefish-calculator
    cutefish-calendar
    cutefish-clock
    cutefish-disk-utility
    cutefish-preview
    cutefish-system-monitor
    cutefish-computer-use
    cutefish-desktop

The first two are dependencies, not Cutefish components. The last is a meta
package.

## Hybrid AMD/NVIDIA laptops

On laptops where the BIOS MUX routes the internal panel to the NVIDIA GPU,
Cutefish's compositor cannot drive the panel through the AMD iGPU. The
working configuration found in testing:

1. Install the NVIDIA proprietary driver with early KMS:

       sudo pacman -S nvidia-open nvidia-utils-dinit

2. Ensure /etc/mkinitcpio.conf has:

       MODULES=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)

   and rebuild:

       sudo mkinitcpio -P

3. Add nvidia-drm.modeset=1 to the kernel command line if it is not already
   set by the nvidia-utils package.

With this configuration the compositor opens the NVIDIA card, which owns
the panel, and both the internal and external displays come up at native
resolution. No WLR_DRM_DEVICES, SEATD_SOCK, udev rule, or session-file edit
is needed.

If the panel is on the AMD iGPU instead (Hybrid MUX mode), Cutefish uses
amdgpu and the NVIDIA driver is not required for the session.

## External monitor brightness

The Cutefish Settings brightness slider controls the internal panel only.
It does not dim external monitors. For an external DDC/CI-capable monitor:

    ddcutil detect
    ddcutil setvcp 10 <value>    # 0-100

i2c-dev is loaded by /usr/lib/modules-load.d/cutefish-ddc.conf, which the
cutefish-settings package installs. ddcutil is a separate package from the
Artix repos.

## Session

The Cutefish Wayland session is installed as
/usr/share/wayland-sessions/cutefish-wayland.desktop and is selected at the
SDDM login screen. SDDM is used instead of cutefish-dm, which is not
packaged here.

If the session fails to start, the log is:

    ~/.local/state/cutefish/session.log
    ~/.local/state/cutefish/session.log.old

## Optional: SDDM theme

sddm-theme-cutefish-min is a self-contained Cutefish-style SDDM theme
(Qt6, no FishUI dependency). It is not built by build-all.sh. To install:

    cd sddm-theme-cutefish-min && makepkg -si

Then set it in /etc/sddm.conf:

    [Theme]
    Current=cutefish-min

## Not included

- cutefish-calendar: builds and runs, but requires a source patch for
  libical 4 (Artix ships 4.0.8; the calendar targets 3.x). The patch is
  written and the calendar was tested in a VM, but it has not been built on
  hardware from this repo. The patch and a full writeup are kept separately.
  It can be added as a package later.
- cutefish-dm: SDDM is used instead.
- cutefish-installer, packaging, plymouth-theme: distribution
  infrastructure, out of scope for a packaging repo.
  toolkit-based PKGBUILD pattern as calculator and could be added.
- cutefish-webkit: WebKit/WPE port. Large build, no current component in
  this repo depends on it.

## Notes on the PKGBUILDs

- Sources are pinned to upstream commits (#commit=...), and pkgver() stamps
  the commit date. This keeps builds reproducible while upstream moves.
- cutefish-toolkit applies one source change in prepare(): libsystemd to
  libelogind in CMakeLists.txt, because Artix has no systemd. elogind
  provides the sd-bus symbols the toolkit uses.
- cutefish-toolkit builds with !lto because Skia is built with its own
  toolchain settings.
- Skia and PDFium are fetched by upstream scripts in prepare(), not declared
  in source=(). They are pinned by the scripts' own revisions but are not
  checksum-verified by makepkg.

## License

The PKGBUILDs in this repository are provided as-is. Upstream components
carry their own licenses (mostly BSD-3-Clause; the terminal is MIT; the icon
theme is GPL-3.0; wallpapers are Other). See each upstream repository's
LICENSE.
