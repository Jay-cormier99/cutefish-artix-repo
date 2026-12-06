#!/bin/bash
set -u
# Resolve the repo root from the script location so it works from any clone path
cd "$(dirname "$(readlink -f "$0")")"
mkdir -p ~/pkgs
grep -q '^PKGDEST=' ~/.makepkg.conf 2>/dev/null || echo 'PKGDEST=$HOME/pkgs' >> ~/.makepkg.conf
sudo -v || exit 1
( while true; do sudo -n true; sleep 60; kill -0 "$$" 2>/dev/null || exit; done ) &
# blocaled is a stand-alone localed that would compete with esettingsd's locale1
# service (used by Cutefish Settings); remove it before building.
if pacman -Qq blocaled >/dev/null 2>&1; then sudo pacman -R --noconfirm blocaled || exit 1; fi
for p in lzfse libghostty-vt cutefish-toolkit cutefish-framework cutefish-core cutefish-compositor cutefish-icons cutefish-wallpapers cutefish-filemanager cutefish-settings xdg-desktop-portal-cutefish cutefish-terminal cutefish-qt-plugins cutefish-text-editor cutefish-video-player cutefish-calculator cutefish-calendar cutefish-clock cutefish-disk-utility cutefish-preview cutefish-system-monitor cutefish-computer-use cutefish-desktop; do
  echo "=== $p"
  ( cd "$p" && makepkg -sf --noconfirm > ~/build-$p.log 2>&1 ) || { echo "BUILD FAILED: $p (see ~/build-$p.log)"; exit 1; }
  pkgfile=$(cd "$p" && makepkg --packagelist 2>/dev/null | tail -1)
  [ -n "$pkgfile" ] || { echo "PKG FILE NOT FOUND for $p"; exit 1; }
  sudo pacman -U --noconfirm "$pkgfile" || { echo "INSTALL FAILED: $p"; exit 1; }
done
echo ALL-DONE
