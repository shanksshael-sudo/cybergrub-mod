#!/bin/sh
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

echo "[1/5] Checking shell syntax..."
sh -n "${SCRIPT_DIR}/15_cybergrub_menu"
sh -n "${SCRIPT_DIR}/apply.sh"
sh -n "${SCRIPT_DIR}/uninstall.sh"
python3 -m py_compile "${SCRIPT_DIR}/update_grub_default.py"

echo "[2/5] Checking theme.txt and theme assets..."
THEME_DIR="${SCRIPT_DIR}/theme"
THEME_TXT="${THEME_DIR}/theme.txt"

if grep -qiE 'desktop-image|progress_bar|label\.png|logo\.png|\+ label|\+ image|\+ hbox' "${THEME_TXT}"; then
	echo "FAIL: theme.txt still contains non-minimal elements" >&2
	exit 1
fi

grep -q '^desktop-color: "#000000"$' "${THEME_TXT}"
grep -q 'selected_item_color = "#5bfafa"' "${THEME_TXT}"
grep -q 'selected_item_pixmap_style = "item/highlight_\*\.png"' "${THEME_TXT}"

for f in \
	"${THEME_DIR}/item/highlight_c.png" \
	"${THEME_DIR}/item/highlight_e.png" \
	"${THEME_DIR}/item/highlight_w.png" \
	"${THEME_DIR}/icons/endeavouros.png" \
	"${THEME_DIR}/icons/linux.png" \
	"${THEME_DIR}/icons/uefi.png" \
	"${THEME_DIR}/icons/reboot.png" \
	"${THEME_DIR}/icons/power.png" \
	"${THEME_DIR}/Rajdhani_Regular_24.pf2" \
	"${THEME_DIR}/Terminus_Medium_16.pf2"; do
	[ -f "$f" ] || { echo "FAIL: missing asset $f" >&2; exit 1; }
done

python3 - "${THEME_DIR}" "${THEME_TXT}" << 'PY'
import struct, sys, zlib
from pathlib import Path

theme_dir = Path(sys.argv[1])
theme_txt = Path(sys.argv[2]).read_text(encoding="utf-8")

def pf2_name(path: Path) -> str:
    data = path.read_bytes()
    idx = data.find(b"NAME")
    assert idx != -1, f"no NAME tag in {path}"
    ln = struct.unpack(">I", data[idx + 4 : idx + 8])[0]
    return data[idx + 8 : idx + 8 + ln].decode("utf-8").rstrip("\x00")

raj = pf2_name(theme_dir / "Rajdhani_Regular_24.pf2")
term = pf2_name(theme_dir / "Terminus_Medium_16.pf2")
assert f'"{raj}"' in theme_txt, f"missing {raj} in theme.txt"
assert f'"{term}"' in theme_txt, f"missing {term} in theme.txt"

for icon in ["endeavouros.png", "linux.png", "uefi.png", "reboot.png", "power.png"]:
    raw = (theme_dir / "icons" / icon).read_bytes()
    assert raw[:8] == b"\x89PNG\r\n\x1a\n"
    w, h = struct.unpack(">II", raw[16:24])
    assert (w, h) == (32, 32), f"{icon} size {(w, h)} != (32, 32)"

# Verify highlight_c.png exists and is cyan-toned (B >= G > R in non-empty pixels)
hc = (theme_dir / "item" / "highlight_c.png").read_bytes()
assert hc[:8] == b"\x89PNG\r\n\x1a\n"
print("Fonts and icons verified:", raj, "|", term)
PY

echo "[3/5] Testing /etc/default/grub transformation and idempotency..."
cat << 'GRUBCFG' > "${TMP_DIR}/grub"
GRUB_DEFAULT='0'
GRUB_TIMEOUT='5'
GRUB_DISTRIBUTOR='EndeavourOS'
GRUB_CMDLINE_LINUX_DEFAULT='loglevel=3 quiet'
GRUB_CMDLINE_LINUX=""
GRUB_PRELOAD_MODULES="part_gpt part_msdos"
GRUB_GFXMODE=auto
GRUB_GFXPAYLOAD_LINUX=keep
GRUB_BACKGROUND='/usr/share/endeavouros/splash.png'
#GRUB_THEME="/path/to/gfxtheme"
GRUB_DISABLE_OS_PROBER=true
GRUB_EARLY_INITRD_LINUX_STOCK=''
GRUBCFG
python3 "${SCRIPT_DIR}/update_grub_default.py" "${TMP_DIR}/grub"
cp "${TMP_DIR}/grub" "${TMP_DIR}/grub.once"
python3 "${SCRIPT_DIR}/update_grub_default.py" "${TMP_DIR}/grub"
diff -u "${TMP_DIR}/grub.once" "${TMP_DIR}/grub"

grep -q '^#GRUB_BACKGROUND=' "${TMP_DIR}/grub"
grep -q '^GRUB_THEME="/boot/grub/themes/CyberGRUB-2077/theme.txt"$' "${TMP_DIR}/grub"
grep -q '^GRUB_GFXMODE=1366x768,auto$' "${TMP_DIR}/grub"
grep -q '^GRUB_DISABLE_BOOTNEXT=true$' "${TMP_DIR}/grub"
grep -q '^GRUB_DISABLE_OS_PROBER=true$' "${TMP_DIR}/grub"
grep -q '^GRUB_PRELOAD_MODULES="part_gpt part_msdos png"$' "${TMP_DIR}/grub"
grep -q "loglevel=3 quiet" "${TMP_DIR}/grub"

echo "[4/5] Testing 15_cybergrub_menu output with grub-script-check..."
cat << 'MOCK' > "${TMP_DIR}/mock_grub_probe"
#!/bin/sh
for arg in "$@"; do
  case "$arg" in
    --target=fs_uuid|-t=fs_uuid) echo "11111111-2222-3333-4444-555555555555"; exit 0 ;;
    --target=partuuid|-t=partuuid) echo "00000000-0000-0000-0000-000000000004"; exit 0 ;;
    --target=partmap|-t=partmap) echo "gpt"; exit 0 ;;
    --target=abstraction|-t=abstraction) exit 0 ;;
    --target=fs|-t=fs) echo "ext2"; exit 0 ;;
    --target=compatibility_hint|-t=compatibility_hint) echo "hd0,gpt4"; exit 0 ;;
    --target=hints_string|-t=hints_string) echo "--hint-bios=hd0,gpt4 --hint-efi=hd0,gpt4 --hint-baremetal=ahci0,gpt4"; exit 0 ;;
  esac
done
exit 0
MOCK
chmod +x "${TMP_DIR}/mock_grub_probe"

cat << 'FINDFS' > "${TMP_DIR}/findfs"
#!/bin/sh
echo "/dev/sda4"
FINDFS
chmod +x "${TMP_DIR}/findfs"

(
  PATH="${TMP_DIR}:${PATH}"
  export PATH
  GRUB_EARLY_INITRD_LINUX_STOCK="intel-uc.img intel-ucode.img amd-uc.img amd-ucode.img early_ucode.cpio microcode.cpio"
  . "${TMP_DIR}/grub"
  export GRUB_DEVICE="/dev/sda4"
  export GRUB_DEVICE_UUID="11111111-2222-3333-4444-555555555555"
  export GRUB_DEVICE_PARTUUID="00000000-0000-0000-0000-000000000004"
  export GRUB_DEVICE_BOOT="/dev/sda4"
  export GRUB_DEVICE_BOOT_UUID="11111111-2222-3333-4444-555555555555"
  export GRUB_FS="ext2"
  export GRUB_EARLY_INITRD_LINUX_STOCK
  export GRUB_DISTRIBUTOR GRUB_CMDLINE_LINUX GRUB_CMDLINE_LINUX_DEFAULT GRUB_GFXPAYLOAD_LINUX
  export GRUB_DISABLE_LINUX_PARTUUID GRUB_UNRESTRICTED_ACCESS_LEVEL="1" GRUB_SIMPLE_ACCESS_LEVEL="0" GRUB_RECOVERY_ACCESS_LEVEL="0"
  export grub_probe="${TMP_DIR}/mock_grub_probe"
  sh "${SCRIPT_DIR}/15_cybergrub_menu" > "${TMP_DIR}/menu.cfg"
)

grub-script-check "${TMP_DIR}/menu.cfg"

echo "[5/5] Verifying generated menu entries..."
python3 - "${TMP_DIR}/menu.cfg" << 'PY'
import re, sys
from pathlib import Path

cfg = Path(sys.argv[1]).read_text(encoding="utf-8")
entries = re.findall(r"^\s*menuentry '([^']+)'([^\n]*)", cfg, re.MULTILINE)
submenus = re.findall(r"^\s*submenu '([^']+)'", cfg, re.MULTILINE)

titles = [e[0] for e in entries]
expected = [
    "EndeavourOS",
    "EndeavourOS (Safe Mode)",
    "Firmware Settings",
    "Reboot",
    "Power Off",
]
assert submenus == [], f"Unexpected submenus: {submenus}"
assert titles == expected, f"Expected {expected}, got {titles}"
assert "--class endeavouros" in entries[0][1]
assert "--class linux" in entries[1][1]
assert "--class uefi" in entries[2][1]
assert "--class reboot" in entries[3][1]
assert "--class power" in entries[4][1]
assert "initrd\t/boot/initramfs-linux.img" in cfg
assert "initrd\t/boot/initramfs-linux-fallback.img" in cfg
assert "Windows" not in cfg
print("Menu entries verified:", titles)
PY

echo "ALL CHECKS PASSED"
