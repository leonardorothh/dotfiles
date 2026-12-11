#!/usr/bin/env python3
"""Generate the images of the Atol Plymouth theme into assets/plymouth/atol/.

Needs Pillow. The geometry is the one of tools/gen-logo.py: the first ring frame
is the logo itself. The others turn the ring plane around the vertical axis, so
it passes in front of and behind the A.
"""
import argparse
import math
import pathlib

from PIL import Image, ImageChops, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "plymouth" / "atol"

# Copied from tools/gen-logo.py (512 x 512 space), which needs libraries for the
# SVG output that this script does not.
LETTER = [(210, 60), (302, 60), (450, 456), (356, 456), (256, 184), (156, 456), (62, 456)]
HULL = [(210, 60), (302, 60), (450, 456), (62, 456)]
CENTER = (256, 296)
TILT = -18
INNER_LIFT = 9
OUTER = (232, 80)
INNER = (198, 50)
GAP = 11

FRAMES = 72
MIN_THICKNESS = 7  # keeps the ring visible when it is seen edge-on
VIEW = (16, 50, 496, 530)  # the square that holds the ring in every position
LOGO_SIZE = 220
SCALE = 4  # supersampling

MOUTHS = (42, 22, 2)  # half opening of the mouth, in degrees
EATER_SIZE = 20
DOT_SIZE = 7
SCREEN = (1366, 768)


def ring_pose(phase):
    """Semi-minor axis and tilt of the outer ellipse after turning by `phase`."""
    cos_b = OUTER[1] / OUTER[0]
    sin_b = math.sqrt(1 - cos_b**2)
    tilt = math.radians(TILT)
    # Normal of the ring plane: x right, y down, z towards the viewer.
    nx, ny, nz = sin_b * math.sin(tilt), -sin_b * math.cos(tilt), cos_b
    nx, nz = nx * math.cos(phase) + nz * math.sin(phase), -nx * math.sin(phase) + nz * math.cos(phase)
    if nz < 0:
        nx, ny, nz = -nx, -ny, -nz
    # The near half of the ring points away from the normal on screen.
    angle = math.degrees(math.atan2(nx, -ny))
    return OUTER[0] * nz, angle


def pixel(point):
    unit = LOGO_SIZE * SCALE / (VIEW[2] - VIEW[0])
    return (point[0] - VIEW[0]) * unit, (point[1] - VIEW[1]) * unit


def local(points, angle):
    """Rotate points of the ring's local frame about the ring center."""
    cos, sin = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    cx, cy = CENTER
    return [(cx + x * cos - y * sin, cy + x * sin + y * cos) for x, y in points]


def ellipse(rx, ry, lift, angle):
    steps = [2 * math.pi * i / 360 for i in range(360)]
    return local([(rx * math.cos(a), ry * math.sin(a) - lift) for a in steps], angle)


def mask(*polygons, grow=0):
    size = LOGO_SIZE * SCALE
    image = Image.new("L", (size, size), 0)
    draw = ImageDraw.Draw(image)
    unit = size / (VIEW[2] - VIEW[0])
    for polygon in polygons:
        points = [pixel(p) for p in polygon]
        draw.polygon(points, fill=255)
        if grow:
            draw.line(points + points[:2], fill=255, width=round(2 * grow * unit), joint="curve")
    return image


def logo_frame(index):
    t = index / FRAMES
    # Lingers on the logo pose and moves faster on the far side.
    phase = 2 * math.pi * t - 0.5 * math.sin(2 * math.pi * t)
    ry, angle = ring_pose(phase)
    flat = ry / OUTER[1]  # 1 in the logo pose
    outer_ry = max(ry, MIN_THICKNESS)
    inner_ry = max(min(INNER[1] * flat, outer_ry - MIN_THICKNESS), 0)
    lift = INNER_LIFT * flat

    outer = ellipse(OUTER[0], outer_ry, 0, angle)
    inner = ellipse(INNER[0], inner_ry, lift, angle)
    ring = ImageChops.subtract(mask(outer), mask(inner))
    near = mask(local([(-460, -lift), (460, -lift), (460, 600), (-460, 600)], angle))
    front = ImageChops.multiply(ring, near)
    back = ImageChops.subtract(ring, near)

    # The gap that separates the near half from the letter.
    wide = ImageChops.subtract(mask(outer, grow=GAP), mask(ellipse(
        max(INNER[0] - GAP, 0), max(inner_ry - GAP, 0), lift, angle)))
    letter = ImageChops.subtract(mask(LETTER), ImageChops.multiply(wide, near))
    back = ImageChops.subtract(back, mask(HULL, grow=GAP))

    alpha = ImageChops.lighter(ImageChops.lighter(letter, front), back)
    return white(alpha.resize((LOGO_SIZE, LOGO_SIZE), Image.LANCZOS))


def white(alpha):
    image = Image.new("RGBA", alpha.size, (255, 255, 255, 0))
    image.putalpha(alpha)
    return image


def circle(size, mouth=None):
    big = size * SCALE
    alpha = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(alpha)
    box = (0, 0, big - 1, big - 1)
    if mouth is None:
        draw.ellipse(box, fill=255)
    else:
        draw.pieslice(box, mouth, 360 - mouth, fill=255)
    return white(alpha.resize((size, size), Image.LANCZOS))


def images():
    result = {f"logo-{i}.png": logo_frame(i) for i in range(FRAMES)}
    for i, mouth in enumerate(MOUTHS):
        eater = circle(EATER_SIZE, mouth)
        result[f"eater-right-{i}.png"] = eater
        result[f"eater-left-{i}.png"] = eater.transpose(Image.FLIP_LEFT_RIGHT)
    result["dot.png"] = circle(DOT_SIZE)
    return result


def boot_splash(first_frame):
    """The picture systemd-stub shows before Plymouth: the logo, same position."""
    screen = Image.new("RGB", SCREEN, (0, 0, 0))
    box = ((SCREEN[0] - LOGO_SIZE) // 2, (SCREEN[1] - LOGO_SIZE) // 2)
    screen.paste(first_frame, box, first_frame)
    return screen.crop((box[0], box[1], box[0] + LOGO_SIZE, box[1] + LOGO_SIZE))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=pathlib.Path, default=OUT)
    out = parser.parse_args().out
    out.mkdir(parents=True, exist_ok=True)
    made = images()
    for name, image in made.items():
        image.save(out / name, optimize=True)
    boot_splash(made["logo-0.png"]).save(out / "splash.bmp")
    print(f"{len(made) + 1} files in {out}")


if __name__ == "__main__":
    main()
