#!/bin/sh
set -eu

if [ "$(id -u)" -ne 0 ]; then
	echo "Error: run this script with sudo: sudo $0" >&2
	exit 1
fi

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
THEME_DEST="/boot/grub/themes/CyberGRUB-2077"
BACKUP_ROOT="/var/backups/cybergrub-2077"
ORIG_BACKUP="${BACKUP_ROOT}/original"
STAMP_BACKUP="${BACKUP_ROOT}/$(date +%Y%m%d-%H%M%S)"

mkdir -p "${ORIG_BACKUP}" "${STAMP_BACKUP}"

backup_if_exists() {
	src="$1"
	name="$(basename "$src")"
	if [ -e "$src" ]; then
		cp -a "$src" "${STAMP_BACKUP}/${name}"
		if [ ! -e "${ORIG_BACKUP}/${name}" ]; then
			cp -a "$src" "${ORIG_BACKUP}/${name}"
		fi
	fi
}

backup_if_exists /etc/default/grub
backup_if_exists /etc/grub.d/45_eos_windows
backup_if_exists /boot/grub/grub.cfg

echo "[1/6] Installing minimal CyberGRUB-2077 theme to ${THEME_DEST}..."
rm -rf "${THEME_DEST}"
mkdir -p "${THEME_DEST}"
cp -a "${SCRIPT_DIR}/theme/." "${THEME_DEST}/"
chown -R root:root "${THEME_DEST}"
find "${THEME_DEST}" -type d -exec chmod 755 {} +
find "${THEME_DEST}" -type f -exec chmod 644 {} +

echo "[2/6] Updating /etc/default/grub..."
python3 "${SCRIPT_DIR}/update_grub_default.py" /etc/default/grub

echo "[3/6] Removing obsolete Windows GRUB entry (/etc/grub.d/45_eos_windows)..."
rm -f /etc/grub.d/45_eos_windows

echo "[4/6] Configuring /etc/grub.d scripts..."
chmod -x /etc/grub.d/10_linux /etc/grub.d/30_uefi-firmware
install -m 0755 -o root -g root "${SCRIPT_DIR}/15_cybergrub_menu" /etc/grub.d/15_cybergrub_menu

echo "[5/6] Installing pacman hook to preserve menu across grub upgrades..."
mkdir -p /etc/pacman.d/hooks
install -m 0644 -o root -g root "${SCRIPT_DIR}/99-cybergrub-menu.hook" /etc/pacman.d/hooks/99-cybergrub-menu.hook

echo "[6/6] Generating /boot/grub/grub.cfg..."
grub-mkconfig -o /boot/grub/grub.cfg
grub-script-check /boot/grub/grub.cfg

echo ""
echo "Applied! Active theme/font lines in /boot/grub/grub.cfg:"
grep -E "^(insmod png|insmod gfxmenu|loadfont |set theme=)" /boot/grub/grub.cfg || true
echo ""
echo "Active menu entries in /boot/grub/grub.cfg:"
grep -E "^[[:space:]]*(menuentry|submenu) " /boot/grub/grub.cfg
echo ""
echo "Backups saved under: ${STAMP_BACKUP}"
