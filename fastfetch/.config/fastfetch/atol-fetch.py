#!/usr/bin/env python3
"""Draw the Atol system summary: the symbol on the left, a short list on the right.

In kitty the symbol is animated: the ring orbits the A, as on the boot splash,
among a few stars. The terminal plays the frames itself, so the prompt returns at
once. Other terminals get braille art.

fastfetch supplies the data. This script only does the layout, because fastfetch
cannot right-align values beside a logo. All text uses the terminal foreground and
the accent of the logo, so it follows the active theme.
"""

import base64
import json
import os
import random
import shutil
import subprocess
import sys
import zlib
from pathlib import Path

WIDTH = 30  # columns of the list: labels at its left edge, values at its right
GAP = 4  # blank columns between the art and the list
ART_COLS, ART_ROWS = 22, 10  # about square with a 1:2.2 cell
TEXT_MARGIN = 1  # blank columns left of the braille art
TEXT_COLS = 22

PALETTE = Path.home() / ".cache/matugen/colors.json"
ANIMATION = Path(__file__).resolve().with_name("orbit.bin")
TEXT_ART = Path(__file__).resolve().with_name("logo.txt")
MODULES = "title:os:kernel:wm:cpu:gpu:packages"
ICONS = {  # Nerd Font code points; the order here is the order on screen
    "os": 0xF033D, "kernel": 0xF0493, "terminal": 0xF018D, "shell": 0xF023A,
    "wm": 0xF05B2, "cpu": 0xF0EE0, "gpu": 0xF08AE, "packages": 0xF03D6,
}
ARCH_ICON = 0xF08C7


def query():
    out = subprocess.run(
        ["fastfetch", "--format", "json", "-s", MODULES],
        capture_output=True, text=True, check=True,
    ).stdout
    return {m["type"]: m["result"] for m in json.loads(out) if "result" in m}


def short_name(name):
    """A processor or graphics name without the words that carry no information."""
    for noise in ("(R)", "(TM)", "AMD ", "Intel ", "NVIDIA ", "GeForce ", "Core ", "CPU "):
        name = name.replace(noise, "")
    return name.split(" @ ")[0].split(" with ")[0].strip()


def rows(data):
    """Return (label, value) pairs; a value fastfetch could not read is skipped."""
    getters = {
        "os": lambda: data["OS"]["prettyName"],
        "kernel": lambda: data["Kernel"]["release"].split("-")[0],
        # Asked of the environment: below this script fastfetch would report Python.
        "terminal": lambda: os.environ.get("TERM_PROGRAM")
        or os.environ["TERM"].removeprefix("xterm-"),
        "shell": lambda: Path(data["Title"]["userShell"]).name,
        "wm": lambda: data["WM"]["prettyName"],
        "cpu": lambda: short_name(data["CPU"]["cpu"]),
        "gpu": lambda: short_name(data["GPU"][0]["name"]),
        "packages": lambda: str(data["Packages"]["all"]),
    }
    result = []
    for label in ICONS:
        try:
            result.append((label, getters[label]()))
        except (KeyError, IndexError, TypeError):
            pass
    return result


def paint(code, text):
    return f"\x1b[{code}m{text}\x1b[0m"


def accent():
    """The accent of the theme as (red, green, blue), or None without a palette."""
    try:
        value = json.loads(PALETTE.read_text())["accents"]["primary"].lstrip("#")
        red, green, blue = bytes.fromhex(value)
    except (OSError, KeyError, TypeError, ValueError, AttributeError):
        return None
    return red, green, blue


def listing(pairs, distro):
    rgb = accent()
    color = "1;38;2;{};{};{}".format(*rgb) if rgb else "1"
    lines = []
    for label, value in pairs:
        icon = ARCH_ICON if label == "os" and distro == "arch" else ICONS[label]
        name = f"{chr(icon)}  {label}"
        value = value[: WIDTH - len(name) - 1]
        lines.append(paint(color, name) + value.rjust(WIDTH - len(name)))
    return lines


def graphics(control, payload=b""):
    """One kitty graphics command; a payload is sent base64 encoded, in chunks."""
    data = base64.standard_b64encode(payload).decode()
    chunks = [data[i:i + 4096] for i in range(0, len(data), 4096)] or [""]
    again = "a=f," if control.startswith("a=f") else ""  # frames repeat the action
    out = []
    for index, chunk in enumerate(chunks):
        keys = control if index == 0 else again + "q=2"
        out.append(f"\x1b_G{keys},m={int(index < len(chunks) - 1)};{chunk}\x1b\\")
    return "".join(out)


def animation(rgb):
    """Escape codes that load the frames, place the first one and loop the rest."""
    header, packed = ANIMATION.read_bytes().split(b"\n", 1)
    size, count, gap = map(int, header.split())
    alpha = zlib.decompress(packed)
    pixels = size * size
    image = random.randrange(1, 2**31)  # an old image keeps playing in the scrollback
    out = []
    for index in range(count):
        frame = bytearray(bytes((*rgb, 0)) * pixels)
        frame[3::4] = alpha[index * pixels:(index + 1) * pixels]
        keys = f"f=32,s={size},v={size},o=z,q=2,i={image}"
        if index == 0:
            keys = f"a=T,{keys},C=1,c={ART_COLS},r={ART_ROWS}"
        else:
            keys = f"a=f,{keys},z={gap}"
        out.append(graphics(keys, zlib.compress(bytes(frame), 1)))
    out.append(graphics(f"a=a,i={image},r=1,z={gap},q=2"))
    out.append(graphics(f"a=a,i={image},s=3,v=1,q=2"))
    return "".join(out)


def main():
    data = query()
    lines = listing(rows(data), data.get("OS", {}).get("id"))
    out = sys.stdout
    # The image needs the kitty graphics protocol; elsewhere use the braille art.
    image = out.isatty() and os.environ.get("TERM") == "xterm-kitty" and ANIMATION.is_file()
    if image:
        margin, art_cols, art = 0, ART_COLS, [""] * ART_ROWS
    else:
        margin, art_cols = TEXT_MARGIN, TEXT_COLS
        art = TEXT_ART.read_text().replace("$1", "").splitlines()
    indent = margin + art_cols + GAP
    if shutil.get_terminal_size().columns < indent + WIDTH:
        art, image, indent = [], False, 0  # narrow window: the list alone

    height = max(len(lines), len(art))
    art_top = (height - len(art)) // 2
    list_top = (height - len(lines)) // 2
    out.write("\n")
    if image:
        # Scroll first so the image is not clipped at the bottom of the screen.
        out.write("\n" * height + f"\x1b[{height}A")
        down = f"\x1b[{art_top}B" if art_top else ""
        rgb = accent() or (255, 138, 91)  # the official coral of the logo
        out.write(f"\x1b7{down}{animation(rgb)}\x1b8")
    for i in range(height):
        left = art[i - art_top] if 0 <= i - art_top < len(art) else ""
        line = lines[i - list_top] if 0 <= i - list_top < len(lines) else ""
        if indent:
            left = (" " * margin + left if left else "") + f"\x1b[{indent + 1}G"
        out.write(left + line + "\n")
    out.write("\n")


if __name__ == "__main__":
    main()
