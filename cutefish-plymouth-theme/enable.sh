#!/bin/sh
# Turn on the Cutefish GRUB theme and boot splash (Artix dinit + cutefish-dm).
# Install the cutefish-plymouth-theme package first.
set -e
[ "$(id -u)" = 0 ] || exec sudo sh "$0"

[ -f /etc/dinit.d/plymouth-quit ] || { echo "STOP: install the package first (makepkg -si)" >&2; exit 1; }
pacman -S --needed --noconfirm plymouth

[ -f /etc/mkinitcpio.conf.bak ] || cp /etc/mkinitcpio.conf /etc/mkinitcpio.conf.bak
[ -f /etc/default/grub.bak ] || cp /etc/default/grub /etc/default/grub.bak

grep -q '^HOOKS=.*plymouth' /etc/mkinitcpio.conf ||
    sed -i '/^HOOKS=/s/\bkms\b/kms plymouth/' /etc/mkinitcpio.conf
grep -q '^HOOKS=.*plymouth' /etc/mkinitcpio.conf ||
    { echo "STOP: no kms hook found in mkinitcpio.conf" >&2; exit 1; }

grep -q '^GRUB_CMDLINE_LINUX_DEFAULT=.*splash' /etc/default/grub ||
    sed -i "/^GRUB_CMDLINE_LINUX_DEFAULT=/s/=\([\"']\)/=\1splash /" /etc/default/grub
grep -q '^GRUB_CMDLINE_LINUX_DEFAULT=.*splash' /etc/default/grub ||
    { echo "STOP: could not add splash to the kernel line" >&2; exit 1; }

theme='GRUB_THEME="/usr/share/grub/themes/cutefish/theme.txt"'
if grep -q '^GRUB_THEME=' /etc/default/grub; then
    sed -i "s|^GRUB_THEME=.*|$theme|" /etc/default/grub
else
    echo "$theme" >> /etc/default/grub
fi

dinitctl enable plymouth-quit
plymouth-set-default-theme -R cutefish-logo
grub-mkconfig -o /boot/grub/grub.cfg
echo "READY: run sudo reboot"
