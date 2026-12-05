#!/bin/bash
set -u
cd ~/pkgbuilds
mkdir -p ~/pkgs
grep -q '^PKGDEST=' ~/.makepkg.conf 2>/dev/null || echo 'PKGDEST=$HOME/pkgs' >> ~/.makepkg.conf
sudo -v || exit 1
( while true; do sudo -n true; sleep 60; kill -0 "$$" 2>/dev/null || exit; done ) &
if pacman -Qq blocaled >/dev/null 2>&1; then sudo pacman -R --noconfirm blocaled || exit 1; fi
for p in lzfse libghostty-vt cutefish-toolkit cutefish-framework cutefish-core cutefish-compositor cutefish-icons cutefish-wallpapers cutefish-filemanager cutefish-settings xdg-desktop-portal-cutefish cutefish-terminal cutefish-qt-plugins cutefish-text-editor cutefish-video-player cutefish-calculator cutefish-calendar cutefish-clock cutefish-disk-utility cutefish-preview cutefish-system-monitor cutefish-computer-use cutefish-desktop; do
  echo "=== $p"
  ( cd "$p" && makepkg -sf --noconfirm > ~/build-$p.log 2>&1 ) || { echo "BUILD FAILED: $p (see ~/build-$p.log)"; exit 1; }
  sudo pacman -U --noconfirm ~/pkgs/$p-[0-9]*.pkg.tar.zst || { echo "INSTALL FAILED: $p"; exit 1; }
done
echo ALL-DONE
