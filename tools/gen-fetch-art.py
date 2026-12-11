#!/usr/bin/env python3
"""Generate the animation of the fastfetch screen: the Plymouth logo plus a few stars.

Needs Pillow. Writes fastfetch/.config/fastfetch/orbit.bin, the alpha channel of
every frame, so the fetch script can paint it with the accent without Pillow:
a header "<size> <frames> <gap in ms>\\n" followed by the zlib-compressed bytes.
"""
import importlib.util
import math
import pathlib
import zlib

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "fastfetch" / ".config" / "fastfetch" / "orbit.bin"

CANVAS = 220  # about the pixel size of the 22 x 10 cells it is shown in
LOGO = 188
TURN_MS = 3000  # one ring turn and one breath, as long as a turn of the boot splash
TURNS = 2  # the stars need a longer loop than the ring
BREATH = 0.05  # the A grows and shrinks by this much
LETTER_CENTER = (256, 258)
SCALE = 4  # supersampling of the stars
RISE = CANVAS + 16  # from just under the picture to just above it

# x, starting height (0 bottom, 1 top), radius, climbs per loop.
# A radius under 3 is drawn as a dot.
STARS = (
    (16, 0.10, 6, 1),
    (28, 0.62, 2, 1),
    (46, 0.84, 4, 1),
    (14, 0.40, 2, 2),
    (88, 0.30, 2, 1),
    (140, 0.74, 2, 1),
    (178, 0.05, 4, 1),
    (196, 0.52, 7, 1),
    (210, 0.22, 2, 2),
    (206, 0.90, 4, 1),
)


def plymouth():
    spec = importlib.util.spec_from_file_location("gen_plymouth", ROOT / "tools" / "gen-plymouth.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    module.LOGO_SIZE = LOGO
    return module


def stars(t):
    """Alpha mask of the stars at time t, from 0 to 1 of the loop."""
    layer = Image.new("L", (CANVAS * SCALE, CANVAS * SCALE), 0)
    draw = ImageDraw.Draw(layer)
    for x, start, radius, climbs in STARS:
        height = (start + climbs * t) % 1
        # Fades in at the bottom and out at the top, so the jump back is unseen.
        alpha = round(255 * max(0, min(1, height / 0.2, (1 - height) / 0.35)))
        x, y = x * SCALE, (CANVAS + 8 - height * RISE) * SCALE
        r = radius * SCALE
        if radius < 3:
            draw.ellipse((x - r, y - r, x + r, y + r), fill=alpha)
        else:
            waist = r * 0.22
            draw.polygon([(x, y - r), (x + waist, y - waist), (x + r, y), (x + waist, y + waist),
                          (x, y + r), (x - waist, y + waist), (x - r, y), (x - waist, y - waist)],
                         fill=alpha)
    return layer.resize((CANVAS, CANVAS), Image.LANCZOS)


def breathing(points, scale):
    cx, cy = LETTER_CENTER
    return [(cx + (x - cx) * scale, cy + (y - cy) * scale) for x, y in points]


def logos():
    """One turn of the ring around the breathing A."""
    logo = plymouth()
    letter, hull = logo.LETTER, logo.HULL
    margin = (CANVAS - LOGO) // 2
    for index in range(logo.FRAMES):
        scale = 1 - BREATH * math.cos(2 * math.pi * index / logo.FRAMES)
        logo.LETTER, logo.HULL = breathing(letter, scale), breathing(hull, scale)
        canvas = Image.new("L", (CANVAS, CANVAS), 0)
        canvas.paste(logo.logo_frame(index).getchannel("A"), (margin, margin))
        yield canvas


def frames():
    turn = list(logos())
    count = len(turn) * TURNS
    for index in range(count):
        logo = turn[index % len(turn)]
        # The stars pass behind the logo, with a small gap around it.
        clear = logo.filter(ImageFilter.MaxFilter(7))
        yield ImageChops.lighter(logo, ImageChops.subtract(stars(index / count), clear))


def main():
    made = list(frames())
    header = f"{CANVAS} {len(made)} {round(TURN_MS * TURNS / len(made))}\n".encode()
    OUT.write_bytes(header + zlib.compress(b"".join(f.tobytes() for f in made), 9))
    print(f"{OUT}: {len(made)} frames, {OUT.stat().st_size} bytes")


if __name__ == "__main__":
    main()
