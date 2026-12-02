# cybergrub-mod (`custom/`)

Minimal black-background + cyan chamfered selector fork of [`adnksharp/CyberGRUB-2077`](https://github.com/adnksharp/CyberGRUB-2077) for UEFI EndeavourOS GRUB.

## What's Included

- **Minimal theme** (`custom/theme/`):
  - Pure `#000000` background (no wallpaper, logo, header labels, progress bar, or footer key hints).
  - Cyan chamfered selector box (`item/highlight_*.png`) and `#5bfafa` selected label (`Rajdhani Regular 24`).
  - Matching cyan icons (`endeavouros.png`, `linux.png`, `uefi.png`, `power.png`, `shutdown.png`, plus custom `reboot.png`).
- **Menu generator** (`custom/15_cybergrub_menu`):
  1. `EndeavourOS` (primary kernel)
  2. `EndeavourOS (Safe Mode)` (fallback initramfs)
  3. `Firmware Settings` (UEFI `fwsetup`)
  4. `Reboot` (`reboot`)
  5. `Power Off` (`halt`)
- **Pacman hook** (`custom/99-cybergrub-menu.hook`): keeps stock `/etc/grub.d/10_linux` and `/etc/grub.d/30_uefi-firmware` non-executable and regenerates `/boot/grub/grub.cfg` across `grub` upgrades.

## Apply / Revert

```sh
sudo ./custom/apply.sh
```

To verify locally without root:

```sh
./custom/test_verify.sh
```

To revert to stock GRUB settings:

```sh
sudo ./custom/uninstall.sh
```
