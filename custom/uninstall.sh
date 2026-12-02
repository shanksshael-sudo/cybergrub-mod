#!/bin/sh
set -eu

if [ "$(id -u)" -ne 0 ]; then
	echo "Error: run this script with sudo: sudo $0" >&2
	exit 1
fi

ORIG_BACKUP="/var/backups/cybergrub-2077/original"

echo "[1/5] Restoring stock /etc/grub.d scripts..."
chmod +x /etc/grub.d/10_linux /etc/grub.d/30_uefi-firmware
rm -f /etc/grub.d/15_cybergrub_menu
if [ -f "${ORIG_BACKUP}/45_eos_windows" ]; then
	cp -a "${ORIG_BACKUP}/45_eos_windows" /etc/grub.d/45_eos_windows
fi

echo "[2/5] Removing pacman hook..."
rm -f /etc/pacman.d/hooks/99-cybergrub-menu.hook

echo "[3/5] Removing CyberGRUB-2077 theme directory..."
rm -rf /boot/grub/themes/CyberGRUB-2077

echo "[4/5] Restoring /etc/default/grub..."
if [ -f "${ORIG_BACKUP}/grub" ]; then
	cp -a "${ORIG_BACKUP}/grub" /etc/default/grub
else
	sed -i -E 's|^GRUB_THEME=|#GRUB_THEME=|; s|^GRUB_DISABLE_BOOTNEXT=.*||' /etc/default/grub
fi

echo "[5/5] Regenerating /boot/grub/grub.cfg..."
grub-mkconfig -o /boot/grub/grub.cfg
grub-script-check /boot/grub/grub.cfg

echo "Reverted to previous GRUB configuration."
