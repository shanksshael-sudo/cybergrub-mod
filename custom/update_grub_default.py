#!/usr/bin/env python3
"""Update /etc/default/grub idempotently for the minimal CyberGRUB-2077 theme."""

import re
import sys
from pathlib import Path

THEME_PATH = "/boot/grub/themes/CyberGRUB-2077/theme.txt"


def set_or_append(lines: list[str], key: str, line_value: str) -> list[str]:
    """Replace an active or commented key= line, or append if absent."""
    pattern = re.compile(rf"^\s*#?\s*{re.escape(key)}=")
    active_pattern = re.compile(rf"^\s*{re.escape(key)}=")
    active_idx = None
    first_idx = None
    for idx, line in enumerate(lines):
        if active_pattern.match(line) and active_idx is None:
            active_idx = idx
        elif pattern.match(line) and first_idx is None:
            first_idx = idx

    target_idx = active_idx if active_idx is not None else first_idx
    if target_idx is not None:
        lines[target_idx] = line_value
        return lines

    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    lines.append(line_value)
    return lines


def comment_out(lines: list[str], key: str) -> list[str]:
    """Comment out any active key= lines."""
    pattern = re.compile(rf"^(\s*)({re.escape(key)}=.*)$")
    return [pattern.sub(r"\1#\2", line) for line in lines]


def ensure_preload_png(lines: list[str]) -> list[str]:
    """Ensure GRUB_PRELOAD_MODULES includes png while preserving existing modules."""
    pattern = re.compile(r'^\s*#?\s*GRUB_PRELOAD_MODULES=(["\']?)(.*?)\1\s*$')
    for idx, line in enumerate(lines):
        m = pattern.match(line)
        if m:
            modules = m.group(2).split()
            if "png" not in modules:
                modules.append("png")
            lines[idx] = f'GRUB_PRELOAD_MODULES="{" ".join(modules)}"\n'
            return lines
    lines.append('GRUB_PRELOAD_MODULES="part_gpt part_msdos png"\n')
    return lines


def transform(text: str) -> str:
    """Return updated /etc/default/grub content."""
    lines = text.splitlines(keepends=True)
    lines = comment_out(lines, "GRUB_BACKGROUND")
    lines = comment_out(lines, "GRUB_TERMINAL_OUTPUT")
    lines = set_or_append(lines, "GRUB_THEME", f'GRUB_THEME="{THEME_PATH}"\n')
    lines = set_or_append(lines, "GRUB_GFXMODE", "GRUB_GFXMODE=1366x768,auto\n")
    lines = set_or_append(lines, "GRUB_GFXPAYLOAD_LINUX", "GRUB_GFXPAYLOAD_LINUX=keep\n")
    lines = set_or_append(lines, "GRUB_DISABLE_OS_PROBER", "GRUB_DISABLE_OS_PROBER=true\n")
    lines = set_or_append(lines, "GRUB_DISABLE_BOOTNEXT", "GRUB_DISABLE_BOOTNEXT=true\n")
    lines = ensure_preload_png(lines)
    return "".join(lines)


def main() -> int:
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <path-to-etc-default-grub>", file=sys.stderr)
        return 2
    path = Path(sys.argv[1])
    updated = transform(path.read_text(encoding="utf-8"))
    path.write_text(updated, encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
