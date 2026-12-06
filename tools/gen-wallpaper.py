#!/usr/bin/env python3
"""Generate the Atol default wallpapers (dark and light) from the Atol theme.

Two styles:
- atoll: an atoll seen from above, a tilted coral ring like the ring of the
  logo around a glowing lagoon, on the theme's background.
- logo: the Atol mark, sharp and centered, over blurred patches of coral,
  lagoon and sand.
 Colors come from
rice/.config/rice/themes/atol/<variant>.json, so the wallpapers follow the
brand palette. Shapes are drawn with pycairo; ImageMagick blurs the layers,
adds a fine grain (no banding in the gradients) and writes the JPEG.

    tools/gen-wallpaper.py [--style atoll|logo|all] [--out DIR] [--width W --height H]
"""
import argparse
import json
import math
import pathlib
import subprocess
import tempfile

import cairo

ROOT = pathlib.Path(__file__).resolve().parent.parent
LOGO = ROOT / "assets" / "logo"
THEMES = ROOT / "rice" / ".config" / "rice" / "themes" / "atol"
OUT = ROOT / "rice" / ".config" / "rice" / "wallpapers"

TILT = -18  # degrees, same as the logo ring
# Geometry in units of the image height, so any aspect ratio keeps the shape.
CENTER = (1.02, 0.60)
OUTER = (0.66, 0.205)
INNER = (0.62, 0.165)
INNER_LIFT = 0.016  # the inner ellipse sits higher: the front arc is thicker
# A faint outer reef line around the atoll, for depth.
REEF = (0.80, 0.27)
REEF_DROP = 0.02
REEF_WIDTH = 0.0035

# Per-variant look. "palette": the theme whose accents color the atoll. The
# light wallpaper keeps the brand coral of Atol Dark: the light theme's
# accents are darkened for text contrast, which a wallpaper does not need.
# "back": alpha of the ring's far (top) arc relative to the near one.
LOOK = {
    "dark": {"palette": "dark", "halo": 0.45, "lagoon": 0.40, "ring": 1.0, "back": 0.30,
             "reef": 0.22, "grain": 0.035, "vignette": 0.45},
    "light": {"palette": "dark", "halo": 0.30, "lagoon": 0.45, "ring": 1.0, "back": 0.35,
              "reef": 0.35, "grain": 0.022, "vignette": 0.08},
}


def rgb(hex_color):
    h = hex_color.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def surface(w, h):
    return cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)


def ellipse(ctx, cx, cy, rx, ry):
    ctx.save()
    ctx.translate(cx, cy)
    ctx.rotate(math.radians(TILT))
    ctx.scale(rx, ry)
    ctx.arc(0, 0, 1, 0, 2 * math.pi)
    ctx.restore()


def ring_path(ctx, h):
    s = h
    cx, cy = CENTER[0] * s, CENTER[1] * s
    ellipse(ctx, cx, cy, OUTER[0] * s, OUTER[1] * s)
    ctx.new_sub_path()
    ellipse(ctx, cx, cy - INNER_LIFT * s, INNER[0] * s, INNER[1] * s)
    ctx.set_fill_rule(cairo.FILL_RULE_EVEN_ODD)


def ring_gradient(h, background, accents):
    """Coral, warming to sand on the right where the ring catches the light."""
    s = h
    cx = CENTER[0] * s
    g = cairo.LinearGradient(cx - OUTER[0] * s, 0, cx + OUTER[0] * s, 0)
    coral = rgb(accents["primary"])
    sand = rgb(accents["tertiary"])
    g.add_color_stop_rgb(0.0, *mix(coral, background, 0.20))
    g.add_color_stop_rgb(0.45, *coral)
    g.add_color_stop_rgb(0.80, *mix(coral, sand, 0.65))
    g.add_color_stop_rgb(1.0, *coral)
    return g


def depth_mask(h, alpha, back):
    """Vertical alpha: the far (top) arc fades into the distance."""
    s = h
    top = (CENTER[1] - OUTER[0] * 0.45) * s
    bottom = (CENTER[1] + OUTER[1] * 1.3) * s
    m = cairo.LinearGradient(0, top, 0, bottom)
    m.add_color_stop_rgba(0.0, 0, 0, 0, alpha * back)
    m.add_color_stop_rgba(1.0, 0, 0, 0, alpha)
    return m


def layer_background(w, h, theme, look):
    sf = surface(w, h)
    ctx = cairo.Context(sf)
    g = cairo.LinearGradient(0, 0, 0, h)
    g.add_color_stop_rgb(0, *rgb(theme["surfaces"]["surface"]))
    g.add_color_stop_rgb(1, *rgb(theme["surfaces"]["background"]))
    ctx.set_source(g)
    ctx.paint()
    # Vignette toward the shadow color around the atoll.
    shadow = rgb(theme["surfaces"]["shadow"])
    cx, cy = CENTER[0] * h, CENTER[1] * h
    v = cairo.RadialGradient(cx, cy, h * 0.25, cx, cy, w * 0.85)
    v.add_color_stop_rgba(0, *shadow, 0)
    v.add_color_stop_rgba(1, *shadow, look["vignette"])
    ctx.set_source(v)
    ctx.paint()
    return sf


def layer_lagoon(w, h, accents, look):
    """Turquoise water inside the ring; blurred later into a soft glow."""
    sf = surface(w, h)
    ctx = cairo.Context(sf)
    s = h
    ellipse(ctx, CENTER[0] * s, CENTER[1] * s - INNER_LIFT * s, INNER[0] * s * 0.92, INNER[1] * s * 0.85)
    ctx.set_source_rgba(*rgb(accents["secondary"]), look["lagoon"])
    ctx.fill()
    return sf


def layer_ring(w, h, background, accents, alpha, back):
    sf = surface(w, h)
    ctx = cairo.Context(sf)
    ring_path(ctx, h)
    ctx.clip()
    ctx.set_source(ring_gradient(h, background, accents))
    ctx.mask(depth_mask(h, alpha, back))
    return sf


def layer_reef(w, h, accents, look):
    """A thin sand line around the atoll, fading toward the back like the ring."""
    s = h
    line = surface(w, h)
    ctx = cairo.Context(line)
    ellipse(ctx, CENTER[0] * s, (CENTER[1] + REEF_DROP) * s, REEF[0] * s, REEF[1] * s)
    ctx.set_line_width(REEF_WIDTH * s)
    ctx.set_source_rgb(*rgb(accents["tertiary"]))
    ctx.stroke()
    sf = surface(w, h)
    out = cairo.Context(sf)
    out.set_source_surface(line)
    out.mask(depth_mask(h, look["reef"], 0.15))
    return sf


def render(variant, out_dir, w, h):
    theme = json.loads((THEMES / f"{variant}.json").read_text())
    look = LOOK[variant]
    accents = json.loads((THEMES / f"{look['palette']}.json").read_text())["accents"]
    background = rgb(theme["surfaces"]["background"])
    out_dir.mkdir(parents=True, exist_ok=True)
    target = out_dir / f"atol-{variant}.jpg"
    k = h / 2160  # blur radii are tuned at 2160 px high
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        layer_background(w, h, theme, look).write_to_png(str(tmp / "bg.png"))
        layer_reef(w, h, accents, look).write_to_png(str(tmp / "reef.png"))
        layer_lagoon(w, h, accents, look).write_to_png(str(tmp / "lagoon.png"))
        layer_ring(w, h, background, accents, look["halo"], look["back"]).write_to_png(str(tmp / "halo.png"))
        layer_ring(w, h, background, accents, look["ring"], look["back"]).write_to_png(str(tmp / "ring.png"))
        glow = "screen" if theme["mode"] == "dark" else "multiply"
        subprocess.run([
            "magick", str(tmp / "bg.png"),
            "(", str(tmp / "reef.png"), "-channel", "RGBA", "-blur", f"0x{3 * k:.1f}", ")",
            "-compose", "over", "-composite",
            "(", str(tmp / "lagoon.png"), "-channel", "RGBA", "-blur", f"0x{150 * k:.1f}", ")",
            "-compose", "over", "-composite",
            "(", str(tmp / "halo.png"), "-channel", "RGBA", "-blur", f"0x{120 * k:.1f}", ")",
            "-compose", glow, "-composite",
            "(", str(tmp / "ring.png"), "-channel", "RGBA", "-blur", f"0x{2.5 * k:.1f}", ")",
            "-compose", "over", "-composite",
            "-attenuate", str(look["grain"]), "+noise", "Gaussian",
            "-alpha", "off", "-quality", "92", "-sampling-factor", "4:4:4",
            str(target),
        ], check=True)
    return target


# Logo style: blurred color patches (center x, center y, radius, accent,
# alpha), in units of the image height; x is measured from the image center.
PATCHES = [
    (-0.72, 0.78, 0.42, "primary", 0.85),
    (0.70, 0.18, 0.46, "secondary", 0.70),
    (0.55, 0.92, 0.26, "tertiary", 0.55),
    (-0.45, 0.10, 0.22, "secondary", 0.35),
]
LOGO_HEIGHT = 0.30  # mark height, in units of the image height
LOGO_LOOK = {
    "dark": {"mark": "atol-symbol.svg", "patches": 1.0, "glow": 0.35, "shadow": 0.0},
    "light": {"mark": "atol-symbol-light.svg", "patches": 0.75, "glow": 0.0, "shadow": 0.25},
}


def render_logo(variant, out_dir, w, h):
    theme = json.loads((THEMES / f"{variant}.json").read_text())
    accents = json.loads((THEMES / "dark.json").read_text())["accents"]
    look = LOGO_LOOK[variant]
    out_dir.mkdir(parents=True, exist_ok=True)
    target = out_dir / f"atol-logo-{variant}.jpg"
    # The background blur is huge: draw and blur it at a quarter size, then
    # scale up (a blurred image loses nothing).
    q = 4
    bw, bh = w // q, h // q
    bg = surface(bw, bh)
    ctx = cairo.Context(bg)
    g = cairo.LinearGradient(0, 0, 0, bh)
    g.add_color_stop_rgb(0, *rgb(theme["surfaces"]["surface"]))
    g.add_color_stop_rgb(1, *rgb(theme["surfaces"]["background"]))
    ctx.set_source(g)
    ctx.paint()
    for x, y, r, accent, alpha in PATCHES:
        ctx.arc(bw / 2 + x * bh, y * bh, r * bh, 0, 2 * math.pi)
        ctx.set_source_rgba(*rgb(accents[accent]), alpha * look["patches"])
        ctx.fill()
    size = round(LOGO_HEIGHT * h)
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        bg.write_to_png(str(tmp / "bg.png"))
        subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), "-o", str(tmp / "mark.png"),
                        str(LOGO / look["mark"])], check=True)
        k = h / 2160
        cmd = [
            "magick",
            "(", str(tmp / "bg.png"), "-blur", f"0x{90 / q * q * k:.1f}", "-resize", f"{w}x{h}!", ")",
        ]
        if look["shadow"]:
            cmd += ["(", str(tmp / "mark.png"), "-background", "black", "-shadow", f"{look['shadow'] * 100:.0f}x{40 * k:.1f}+0+{12 * k:.0f}", ")",
                    "-gravity", "center", "-compose", "over", "-composite"]
        if look["glow"]:
            # The margin keeps the blur from being cut at the mark's edges.
            cmd += ["(", str(tmp / "mark.png"), "-bordercolor", "none", "-border", f"{size // 2}",
                    "-channel", "A", "-evaluate", "multiply", str(look["glow"]), "+channel",
                    "-channel", "RGBA", "-blur", f"0x{60 * k:.1f}", ")",
                    "-gravity", "center", "-compose", "screen", "-composite"]
        cmd += [str(tmp / "mark.png"), "-gravity", "center", "-compose", "over", "-composite",
                "-attenuate", "0.03", "+noise", "Gaussian",
                "-alpha", "off", "-quality", "92", "-sampling-factor", "4:4:4", str(target)]
        subprocess.run(cmd, check=True)
    return target


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--style", choices=["atoll", "logo", "all"], default="all")
    parser.add_argument("--out", type=pathlib.Path, default=OUT)
    parser.add_argument("--width", type=int, default=3840)
    parser.add_argument("--height", type=int, default=2160)
    args = parser.parse_args()
    for variant in ("dark", "light"):
        if args.style in ("atoll", "all"):
            print(render(variant, args.out, args.width, args.height))
        if args.style in ("logo", "all"):
            print(render_logo(variant, args.out, args.width, args.height))


if __name__ == "__main__":
    main()
