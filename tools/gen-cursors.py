#!/usr/bin/env python3
"""Generate the Atol cursor themes (Atol-Dark and Atol-Light).

Every cursor is an SVG drawn on a 32-unit grid: soft rounded shapes, a body
in the theme's fill with a contrasting outline, a thin outer rim and a light
drop shadow, and
coral details (the busy ring, badges). The busy cursor is the logo's tilted
ring with a coral arc running around it.

Output, one folder per theme in rice/.local/share/icons/ (stowed to
~/.local/share/icons/):
- cursors/       Xcursor files (written here, no xcursorgen) and alias links
- hyprcursors/   hyprcursor shapes (SVG, sharp at any scale), compiled with
                 hyprcursor-util
- manifest.hl, index.theme

Needs rsvg-convert, pycairo and hyprcursor-util.

    tools/gen-cursors.py [--out DIR] [--preview FILE] [--html FILE]
"""
import argparse
import math
import os
import pathlib
import shutil
import struct
import subprocess
import tempfile

import cairo

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "rice" / ".local" / "share" / "icons"

GRID = 32
# Every step of the cursor size slider (16-48), plus 64 for scaled screens. An
# XCursor client (XWayland) falls back to the nearest size it finds, so a gap
# here shows up as the cursor changing size over those windows.
XCURSOR_SIZES = (16, 20, 24, 28, 32, 36, 40, 44, 48, 64)
FRAMES = 24
FRAME_MS = 42  # one turn of the busy ring per second

THEMES = {
    "Atol-Dark": {
        "title": "Atol Dark",
        "fill": "#1A1614", "line": "#F2ECE8", "accent": "#FF8A5B", "on_accent": "#2A140A",
        "glass": "#F2ECE8",
    },
    "Atol-Light": {
        "title": "Atol Light",
        "fill": "#FBF7F4", "line": "#1A1614", "accent": "#B8431A", "on_accent": "#FBF7F4",
        "glass": "#FBF7F4",
    },
}

OUTLINE = 3.0  # outline stroke width; half of it shows outside the body
RIM = 1.2  # outer rim, outside the outline

# Canonical shapes (the cursor-shape-v1 names) and the names that alias them.
ALIASES = {
    "default": ["arrow", "left_ptr", "top_left_arrow"],
    "pointer": ["hand", "hand1", "hand2", "pointing_hand",
                "9d800788f1b08800ae810202380a0822", "e29285e634086352946a0e7090d73106"],
    "text": ["xterm", "ibeam"],
    "vertical-text": [],
    "crosshair": ["cross", "tcross", "cross_reverse", "diamond_cross", "color-picker"],
    "cell": ["plus"],
    "move": ["fleur", "size_all", "all-scroll",
             "4498f0e0c1937ffe01fd06f973665830", "9081237383d90e509aa00f00170e968f"],
    "grab": ["openhand", "5aca4d189052212118709018842178c0"],
    "grabbing": ["closedhand", "dnd-move", "dnd-none",
                 "fcf21c00b30f7e3f83fe0dfd12e71cff", "208530c400c041818281048008011002"],
    "not-allowed": ["crossed_circle", "forbidden", "circle", "X_cursor", "pirate",
                    "03b6e0fcb3499374a867c041f52298f0"],
    "no-drop": ["dnd-no-drop"],
    "help": ["question_arrow", "whats_this", "left_ptr_help",
             "d9ce0ab605698f320427677b458ad60b", "5c6cd98b3f3ebcb1f9c7f1c204630408"],
    "copy": ["dnd-copy", "1081e37283d90000800003c07f3ef6bf", "6407b0e94181790501fd1e167b474872",
             "b66166c04f8c3109214a4fbd64a50fc8"],
    "alias": ["link", "dnd-link", "640fb0e74195791501fd1ed57b41487f",
              "3085a0e285430894940527032f8b26df", "a2a266d0498c3104214a47bd64ab0fc8"],
    "context-menu": ["dnd-ask"],
    "progress": ["left_ptr_watch", "half-busy", "3ecb610c1bf2410f44200f48c40d3599",
                 "08e8e1c95fe2fc01f976f1e063a24ccd", "00000000000000020006000e7e9ffc3f"],
    "wait": ["watch"],
    "ew-resize": ["e-resize", "w-resize", "col-resize", "sb_h_double_arrow", "h_double_arrow",
                  "size_hor", "left_side", "right_side", "split_h",
                  "028006030e0e7ebffc7f7070c0600140", "14fef782d02440884392942c11205230"],
    "ns-resize": ["n-resize", "s-resize", "row-resize", "sb_v_double_arrow", "v_double_arrow",
                  "size_ver", "top_side", "bottom_side", "split_v", "double_arrow",
                  "00008160000006810000408080010102", "2870a09082c103050810ffdffffe0204"],
    "nwse-resize": ["nw-resize", "se-resize", "size_fdiag", "bd_double_arrow", "top_left_corner",
                    "bottom_right_corner", "c7088f0f3e6c8088236ef8e1e3e70000"],
    "nesw-resize": ["ne-resize", "sw-resize", "size_bdiag", "fd_double_arrow", "top_right_corner",
                    "bottom_left_corner", "fcf1c3c7cd4491d801f1e1c78f100000"],
    "zoom-in": [],
    "zoom-out": [],
}

# --- drawing helpers (SVG fragments on the 32 grid) ---------------------------

ARROW = "M6 3.5L6 25.5L11.2 20.9L14.9 28.7L18.6 27L15.1 19.4L22.1 19.4Z"
DOUBLE_ARROW = "M4 16L10 10.4V14H22V10.4L28 16L22 21.6V18H10V21.6Z"
# Four-way arrow: slimmer heads than DOUBLE_ARROW so the four read apart.
MOVE = ("M16 4L20.4 8.6H17.5V14.5H23.4V11.6L28 16L23.4 20.4V17.5H17.5V23.4H20.4L16 28"
        "L11.6 23.4H14.5V17.5H8.6V20.4L4 16L8.6 11.6V14.5H14.5V8.6H11.6Z")


def body(t, elements):
    """Shapes as one silhouette: outlines first, then the fills on top, so the
    outline only shows on the outer edge."""
    joined = "".join(elements)
    return (f'<g stroke="{t["line"]}" stroke-width="{OUTLINE}" stroke-linejoin="round" '
            f'stroke-linecap="round" fill="{t["line"]}">{joined}</g>'
            f'<g fill="{t["fill"]}" stroke="none">{joined}</g>')


def stroked(t, d, width, color=None):
    """An open path drawn as a stroke, with the outline around it."""
    color = color or t["fill"]
    return (f'<path d="{d}" fill="none" stroke="{t["line"]}" stroke-width="{width + OUTLINE}" '
            f'stroke-linecap="round" stroke-linejoin="round"/>'
            f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}" '
            f'stroke-linecap="round" stroke-linejoin="round"/>')


def badge(t, glyph):
    """Coral circle at the bottom right of the arrow, with a glyph (drawn
    around 24.4, 24.4 and moved onto the circle)."""
    return (f'<circle cx="25" cy="25" r="5.4" fill="{t["accent"]}" stroke="{t["line"]}" '
            f'stroke-width="1.3"/>'
            f'<g fill="none" stroke="{t["on_accent"]}" stroke-width="1.6" stroke-linecap="round" '
            f'stroke-linejoin="round" transform="translate(0.6 0.6)">{glyph}</g>')


def ellipse_perimeter(rx, ry):
    h = ((rx - ry) / (rx + ry)) ** 2
    return math.pi * (rx + ry) * (1 + 3 * h / (10 + math.sqrt(4 - 3 * h)))


def ring(t, frame, cx=16, cy=16, scale=1.0):
    """The logo's tilted ring with a coral arc; `frame` turns the arc."""
    rx, ry = 10.5 * scale, 6.4 * scale
    width = 3.0 * scale if scale >= 1 else 2.2
    arc = 2.0 * scale if scale >= 1 else 1.5
    outline = OUTLINE if scale >= 1 else 1.4
    p = ellipse_perimeter(rx, ry)
    dash = p * 0.3
    offset = -p * frame / FRAMES
    e = f'cx="{cx}" cy="{cy}" rx="{rx:.2f}" ry="{ry:.2f}" transform="rotate(-18 {cx} {cy})" fill="none"'
    return (f'<ellipse {e} stroke="{t["line"]}" stroke-width="{width + outline:.2f}"/>'
            f'<ellipse {e} stroke="{t["fill"]}" stroke-width="{width:.2f}"/>'
            f'<ellipse {e} stroke="{t["accent"]}" stroke-width="{arc:.2f}" stroke-linecap="round" '
            f'stroke-dasharray="{dash:.2f} {p - dash:.2f}" stroke-dashoffset="{offset:.2f}"/>')


def hand_pointer(t):
    return body(t, [
        '<rect x="11.6" y="3.4" width="4.8" height="15" rx="2.4"/>',
        '<rect x="15.8" y="11.2" width="4.4" height="7.4" rx="2.2"/>',
        '<rect x="19.6" y="12.6" width="4.2" height="7" rx="2.1"/>',
        '<rect x="5.4" y="14.6" width="4.6" height="9.4" rx="2.3" transform="rotate(-38 7.7 19.3)"/>',
        '<rect x="8.6" y="14.2" width="15.2" height="13.4" rx="4.6"/>',
    ]) + (f'<g stroke="{t["line"]}" stroke-opacity="0.45" stroke-width="0.9" stroke-linecap="round">'
          '<path d="M16 15.2V18.4M19.8 16V19"/></g>')


def hand_open(t):
    return body(t, [
        '<rect x="8.9" y="7" width="3.8" height="11" rx="1.9"/>',
        '<rect x="12.7" y="4.8" width="3.8" height="12.5" rx="1.9"/>',
        '<rect x="16.5" y="5.6" width="3.8" height="12" rx="1.9"/>',
        '<rect x="20.2" y="8.2" width="3.5" height="10" rx="1.75"/>',
        '<rect x="4.2" y="13.6" width="4" height="9" rx="2" transform="rotate(-40 6.2 18.1)"/>',
        '<rect x="8.4" y="14" width="15.3" height="13.4" rx="4.6"/>',
    ])


def hand_closed(t):
    return body(t, [
        '<rect x="8.9" y="10.2" width="3.8" height="6" rx="1.9"/>',
        '<rect x="12.7" y="9.4" width="3.8" height="6.5" rx="1.9"/>',
        '<rect x="16.5" y="9.6" width="3.8" height="6.5" rx="1.9"/>',
        '<rect x="20.2" y="10.6" width="3.5" height="6" rx="1.75"/>',
        '<rect x="5.2" y="13.6" width="4" height="7.5" rx="2" transform="rotate(-50 7.2 17.3)"/>',
        '<rect x="8.4" y="12.6" width="15.3" height="14" rx="4.6"/>',
    ]) + (f'<g stroke="{t["line"]}" stroke-opacity="0.45" stroke-width="0.9" stroke-linecap="round">'
          '<path d="M12.7 12.8V15.2M16.5 12.6V15.2M20.2 12.9V15.2"/></g>')


def magnifier(t, minus):
    """A lens ring like the other strokes (outline only 1.5 units each side)
    with light glass inside the inner outline, so it reads on dark and light
    backgrounds and the accent glyph stays visible."""
    glyph = "M12 14H16" if minus else "M12 14H16M14 12V16"
    lens = 'cx="14" cy="14" r="6.6" fill="none"'
    return (stroked(t, "M19.2 19.2L26 26", 3.4)
            + f'<circle {lens} stroke="{t["line"]}" stroke-width="{2.6 + OUTLINE}"/>'
            + f'<circle cx="14" cy="14" r="3.9" fill="{t["glass"]}"/>'
            + f'<circle {lens} stroke="{t["fill"]}" stroke-width="2.6"/>'
            + f'<path d="{glyph}" stroke="{t["accent"]}" stroke-width="1.9" stroke-linecap="round" fill="none"/>')


I_BEAM = "M12.5 6Q16 6 16 8.6Q16 6 19.5 6M16 8.6V23.4M12.5 26Q16 26 16 23.4Q16 26 19.5 26"

# name: (svg fragment builder(theme, frame), hotspot x, y, animated)
SHAPES = {
    "default": (lambda t, f: body(t, [f'<path d="{ARROW}"/>']), 6, 3.5, False),
    "pointer": (lambda t, f: hand_pointer(t), 14, 3.6, False),
    "text": (lambda t, f: stroked(t, I_BEAM, 1.9), 16, 16, False),
    "vertical-text": (lambda t, f: f'<g transform="rotate(90 16 16)">{stroked(t, I_BEAM, 1.9)}</g>', 16, 16, False),
    "crosshair": (lambda t, f: stroked(t, "M16 5V12.6M16 19.4V27M5 16H12.6M19.4 16H27", 1.9)
                  + f'<circle cx="16" cy="16" r="1.5" fill="{t["accent"]}"/>', 16, 16, False),
    "cell": (lambda t, f: stroked(t, "M16 8V24M8 16H24", 4), 16, 16, False),
    "move": (lambda t, f: body(t, [f'<path d="{MOVE}"/>'])
             + f'<circle cx="16" cy="16" r="1.6" fill="{t["accent"]}"/>', 16, 16, False),
    "grab": (lambda t, f: hand_open(t), 16, 15, False),
    "grabbing": (lambda t, f: hand_closed(t), 16, 15, False),
    "not-allowed": (lambda t, f: stroked(t, "M16 7.4A8.6 8.6 0 1 1 15.99 7.4ZM10 10L22 22", 3, t["accent"]),
                    16, 16, False),
    "no-drop": (lambda t, f: body(t, [f'<path d="{ARROW}"/>'])
                + badge(t, '<circle cx="24.4" cy="24.4" r="2.6"/><path d="M22.6 22.6L26.2 26.2"/>'), 6, 3.5, False),
    "help": (lambda t, f: body(t, [f'<path d="{ARROW}"/>'])
             + badge(t, '<path d="M22.6 23Q22.6 21.2 24.4 21.2Q26.2 21.2 26.2 22.8Q26.2 24 24.4 24.6V25.3"/>'
                        '<circle cx="24.4" cy="27.2" r="0.35"/>'), 6, 3.5, False),
    "copy": (lambda t, f: body(t, [f'<path d="{ARROW}"/>'])
             + badge(t, '<path d="M24.4 21.8V27M21.8 24.4H27"/>'), 6, 3.5, False),
    "alias": (lambda t, f: body(t, [f'<path d="{ARROW}"/>'])
              + badge(t, '<path d="M22.2 26.6Q22.2 22.4 26.4 22.4M24.4 20.8L26.6 22.4L24.4 24.2"/>'), 6, 3.5, False),
    "context-menu": (lambda t, f: body(t, [f'<path d="{ARROW}"/>'])
                     + badge(t, '<path d="M22.2 22.6H26.6M22.2 24.4H26.6M22.2 26.2H26.6"/>'), 6, 3.5, False),
    "progress": (lambda t, f: body(t, [f'<path d="{ARROW}"/>']) + ring(t, f, 24.4, 25.4, 0.5), 6, 3.5, True),
    "wait": (lambda t, f: ring(t, f), 16, 16, True),
    "ew-resize": (lambda t, f: body(t, [f'<path d="{DOUBLE_ARROW}"/>']), 16, 16, False),
    "ns-resize": (lambda t, f: body(t, [f'<path d="{DOUBLE_ARROW}" transform="rotate(90 16 16)"/>']), 16, 16, False),
    "nwse-resize": (lambda t, f: body(t, [f'<path d="{DOUBLE_ARROW}" transform="rotate(45 16 16)"/>']), 16, 16, False),
    "nesw-resize": (lambda t, f: body(t, [f'<path d="{DOUBLE_ARROW}" transform="rotate(-45 16 16)"/>']), 16, 16, False),
    "zoom-in": (lambda t, f: magnifier(t, False), 14, 14, False),
    "zoom-out": (lambda t, f: magnifier(t, True), 14, 14, False),
}


def svg(fragment, rim):
    """The finished cursor. Around the whole silhouette goes a thin rim in
    the fill color: without it the outline disappears on a background of its
    own color and the cursor looks smaller there."""
    key = rim.lstrip("#")  # ids are shared by every SVG on the HTML page
    copies = "".join(
        f'<g transform="translate({RIM * math.cos(a):.2f} {RIM * math.sin(a):.2f})">'
        f'<g filter="url(#r{key})">{fragment}</g></g>'
        for a in (math.tau * i / 12 for i in range(12)))
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{GRID}" height="{GRID}" viewBox="0 0 {GRID} {GRID}">'
            '<defs><filter id="s" x="-30%" y="-30%" width="160%" height="160%">'
            '<feDropShadow dx="0" dy="0.8" stdDeviation="0.8" flood-color="#000" flood-opacity="0.35"/>'
            f'</filter><filter id="r{key}" x="-30%" y="-30%" width="160%" height="160%">'
            f'<feFlood flood-color="{rim}"/><feComposite in2="SourceAlpha" operator="in"/>'
            f'</filter></defs><g filter="url(#s)">{copies}{fragment}</g></svg>\n')


# --- Xcursor -------------------------------------------------------------------

def rasterize(svg_file, size, tmp):
    png = tmp / f"r{size}.png"
    subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), "-o", str(png), str(svg_file)], check=True)
    sf = cairo.ImageSurface.create_from_png(str(png))
    if sf.get_format() != cairo.FORMAT_ARGB32:
        conv = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
        ctx = cairo.Context(conv)
        ctx.set_source_surface(sf)
        ctx.paint()
        sf = conv
    sf.flush()
    data = bytes(sf.get_data())
    stride = sf.get_stride()
    # Cairo ARGB32 is premultiplied native-endian ARGB, as Xcursor wants.
    return b"".join(data[y * stride:y * stride + size * 4] for y in range(size))


def write_xcursor(path, images):
    """images: [(nominal size, hot x, hot y, delay ms, ARGB bytes)]"""
    header = 16
    toc = 12 * len(images)
    pos = header + toc
    out = [struct.pack("<4sIII", b"Xcur", header, 0x10000, len(images))]
    chunks = []
    for size, hx, hy, delay, pixels in images:
        out.append(struct.pack("<III", 0xFFFD0002, size, pos))
        chunk = struct.pack("<IIIIIIIII", 36, 0xFFFD0002, size, 1, size, size, hx, hy, delay) + pixels
        chunks.append(chunk)
        pos += len(chunk)
    path.write_bytes(b"".join(out + chunks))


# --- build ---------------------------------------------------------------------

def build_theme(name, theme, out_root):
    target = out_root / name
    if target.exists():
        shutil.rmtree(target)
    (target / "cursors").mkdir(parents=True)
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        work = tmp / "work"
        (work / "hyprcursors").mkdir(parents=True)
        (work / "manifest.hl").write_text(
            f"name = {name}\ndescription = {theme['title']} cursors for Atol Shell\n"
            "version = 1.0\ncursors_directory = hyprcursors\n")
        for shape, (draw, hx, hy, animated) in SHAPES.items():
            frames = range(FRAMES) if animated else [0]
            shape_dir = work / "hyprcursors" / shape
            shape_dir.mkdir()
            meta = ["resize_algorithm = bilinear", f"hotspot_x = {hx / GRID:.4f}", f"hotspot_y = {hy / GRID:.4f}"]
            meta += [f"define_override = {alias}" for alias in ALIASES[shape]]
            images = []
            for f in frames:
                file = shape_dir / (f"{shape}-{f:02d}.svg" if animated else f"{shape}.svg")
                file.write_text(svg(draw(theme, f), theme["fill"]))
                meta.append(f"define_size = 0, {file.name}" + (f", {FRAME_MS}" if animated else ""))
                for size in XCURSOR_SIZES:
                    k = size / GRID
                    # Halves round up, as Hyprland does with the hyprcursor hotspot:
                    # round() would move it a pixel over XWayland windows.
                    images.append((size, int(hx * k + 0.5), int(hy * k + 0.5), FRAME_MS if animated else 0,
                                   rasterize(file, size, tmp)))
            (shape_dir / "meta.hl").write_text("\n".join(meta) + "\n")
            images.sort(key=lambda i: i[0])  # frames of one size stay together, in order
            write_xcursor(target / "cursors" / shape, images)
            for alias in ALIASES[shape]:
                os.symlink(shape, target / "cursors" / alias)
        subprocess.run(["hyprcursor-util", "--create", str(work), "--output", str(tmp)], check=True,
                       stdout=subprocess.DEVNULL)
        built = tmp / f"theme_{name}"
        shutil.copy(built / "manifest.hl", target / "manifest.hl")
        shutil.copytree(built / "hyprcursors", target / "hyprcursors")
        # Kept for the preview sheet.
        shutil.copytree(work / "hyprcursors", tmp / "keep", dirs_exist_ok=True)
    (target / "index.theme").write_text(
        f"[Icon Theme]\nName={theme['title']}\nComment={theme['title']} cursors for Atol Shell\nInherits=Adwaita\n")
    return target


def preview(out_file):
    """Contact sheet of every shape in both themes, at 64 px."""
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        rows = []
        for name, theme in THEMES.items():
            bg = "#3A3330" if name == "Atol-Dark" else "#E2DAD4"
            files = []
            for shape, (draw, hx, hy, animated) in SHAPES.items():
                s = tmp / f"{name}-{shape}.svg"
                s.write_text(svg(draw(theme, 3), theme["fill"]))
                p = tmp / f"{name}-{shape}.png"
                subprocess.run(["rsvg-convert", "-w", "64", "-h", "64", "-o", str(p), str(s)], check=True)
                files.append(str(p))
            row = tmp / f"{name}.png"
            subprocess.run(["magick", "montage", *files, "-tile", "x1", "-geometry", "64x64+10+10",
                            "-background", bg, str(row)], check=True)
            rows.append(str(row))
        subprocess.run(["magick", *rows, "-append", str(out_file)], check=True)


# Every value of the CSS `cursor` property, to test the installed theme live.
CSS_CURSORS = {
    "default", "pointer", "text", "vertical-text", "crosshair", "cell", "move", "all-scroll", "grab",
    "grabbing", "not-allowed", "no-drop", "help", "copy", "alias", "context-menu", "progress", "wait",
    "ew-resize", "ns-resize", "nwse-resize", "nesw-resize", "col-resize", "row-resize", "e-resize",
    "w-resize", "n-resize", "s-resize", "ne-resize", "nw-resize", "se-resize", "sw-resize", "zoom-in",
    "zoom-out",
}


def animated_svg(fragment, rim):
    """The busy ring's arc turning with SMIL, for the HTML page."""
    import re

    def turn(m):
        dash, gap, offset = float(m.group(1)), float(m.group(2)), float(m.group(3))
        return (f'stroke-dasharray="{dash} {gap}" stroke-dashoffset="{offset}">'
                f'<animate attributeName="stroke-dashoffset" from="{offset}" to="{offset - dash - gap:.2f}" '
                f'dur="{FRAMES * FRAME_MS / 1000:.2f}s" repeatCount="indefinite"/></ellipse>')
    return re.sub(r'stroke-dasharray="([\d.]+) ([\d.]+)" stroke-dashoffset="([-\d.]+)"/>', turn, svg(fragment, rim))


def html(out_file):
    """A page with every shape in both themes, hotspots marked, and hover
    areas that use the installed theme through CSS."""
    import html as h
    cards = []
    for shape, (draw, hx, hy, animated) in SHAPES.items():
        tiles = []
        for name, theme in THEMES.items():
            for bg in ("dark", "light"):
                art = (animated_svg if animated else svg)(draw(theme, 0), theme["fill"])
                tiles.append(f'<div class="tile {bg}" title="{name} on {bg}">{art}'
                             f'<i class="hot" style="left:{hx / GRID * 100:.2f}%;top:{hy / GRID * 100:.2f}%"></i></div>')
        names = [shape] + ALIASES[shape]
        chips = "".join(
            f'<span class="chip{" css" if n in CSS_CURSORS else ""}"'
            + (f' style="cursor:{n}"' if n in CSS_CURSORS else "") + f'>{h.escape(n)}</span>'
            for n in names)
        cards.append(f'<section class="card" style="cursor:{shape}"><header><h2>{shape}</h2>'
                     f'<span class="meta">hotspot {hx:g}, {hy:g}{" · animated" if animated else ""}</span></header>'
                     f'<div class="tiles">{"".join(tiles)}</div><div class="chips">{chips}</div></section>')
    out_file.write_text(f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>Atol cursors</title>
<style>
:root {{ --bg:#121010; --surface:#1A1614; --container:#221D1B; --border:#3A3330; --text:#F2ECE8;
  --muted:#A89F9A; --coral:#FF8A5B; --lagoon:#6CCFC0; }}
* {{ box-sizing:border-box }}
body {{ margin:0; background:var(--bg); color:var(--text); font:15px/1.5 Inter,"SF Pro Text",system-ui,sans-serif; }}
main {{ max-width:1280px; margin:0 auto; padding:40px 24px 64px }}
h1 {{ font-size:28px; margin:0 0 4px }} h1 b {{ color:var(--coral) }}
.lead {{ color:var(--muted); margin:0 0 20px; max-width:760px }}
.bar {{ display:flex; gap:20px; flex-wrap:wrap; align-items:center; margin-bottom:24px; color:var(--muted); font-size:13px }}
.bar label {{ display:flex; gap:6px; align-items:center; cursor:pointer }}
.legend {{ display:flex; gap:14px }} .legend span::before {{ content:""; display:inline-block; width:10px; height:10px;
  border-radius:3px; margin-right:6px; vertical-align:-1px; background:var(--c) }}
.grid {{ display:grid; grid-template-columns:repeat(auto-fill,minmax(290px,1fr)); gap:14px }}
.card {{ background:var(--surface); border:1px solid var(--border); border-radius:14px; padding:14px }}
.card:hover {{ border-color:var(--coral) }}
header {{ display:flex; justify-content:space-between; align-items:baseline; margin-bottom:10px }}
h2 {{ font-size:15px; margin:0; font-weight:600 }} .meta {{ color:var(--muted); font-size:12px }}
.tiles {{ display:grid; grid-template-columns:repeat(4,1fr); gap:6px }}
.tile {{ position:relative; aspect-ratio:1; border-radius:10px; display:grid; place-items:center }}
.tile.dark {{ background:#2C2624 }} .tile.light {{ background:#FFFFFF }}
.tile svg {{ width:var(--size,64px); height:var(--size,64px) }}
.hot {{ position:absolute; display:none; width:6px; height:6px; margin:-3px 0 0 -3px; border-radius:50%;
  background:var(--lagoon); box-shadow:0 0 0 1.5px #000; pointer-events:none }}
.tile .hot {{ left:0; top:0 }}
.show-hot .hot {{ display:block }}
.tile-inner {{ position:relative }}
.chips {{ display:flex; flex-wrap:wrap; gap:4px; margin-top:10px }}
.chip {{ font:11px/1.6 "JetBrainsMono Nerd Font Mono",ui-monospace,monospace; padding:1px 7px; border-radius:6px;
  background:var(--container); color:var(--muted) }}
.chip.css {{ color:var(--text); border:1px solid var(--border) }} .chip.css:hover {{ border-color:var(--lagoon) }}
.sizes {{ margin:36px 0 12px; font-size:18px }}
.scale {{ display:flex; gap:28px; align-items:flex-end; flex-wrap:wrap; background:var(--surface);
  border:1px solid var(--border); border-radius:14px; padding:20px }}
.scale figure {{ margin:0; text-align:center; color:var(--muted); font-size:12px }}
</style></head><body><main>
<h1><b>Atol</b> cursors</h1>
<p class="lead">Every shape of Atol-Dark and Atol-Light on dark and white backgrounds. Hover a card to see the
installed cursor for that shape; chips with a border are CSS cursor names you can hover too. Other names are X11
and hash aliases (symlinks in <code>cursors/</code>, overrides in hyprcursor).</p>
<div class="bar">
  <label><input type="checkbox" id="hot"> show hotspots</label>
  <label>size <input type="range" id="size" min="24" max="96" step="8" value="64"> <output id="sv">64 px</output></label>
  <div class="legend"><span style="--c:#2C2624">dark bg</span><span style="--c:#fff">white bg</span></div>
  <span>tiles: Atol-Dark (dark, white) · Atol-Light (dark, white)</span>
</div>
<div class="grid" id="grid">{"".join(cards)}</div>
<h2 class="sizes">Xcursor sizes (default arrow and busy ring)</h2>
<div class="scale">{"".join(
        f'<figure><div class="tile {bg}" style="width:{sz + 24}px;--size:{sz}px">{(svg if sh == "default" else animated_svg)(SHAPES[sh][0](THEMES[t], 0), THEMES[t]["fill"])}</div>{t} {sz}px</figure>'
        for t in THEMES for sh in ("default", "wait") for sz in XCURSOR_SIZES for bg in (("dark",) if t == "Atol-Dark" else ("light",)))}</div>
</main>
<script>
const hot = document.getElementById('hot'), size = document.getElementById('size'), sv = document.getElementById('sv');
hot.onchange = () => document.body.classList.toggle('show-hot', hot.checked);
size.oninput = () => {{ document.getElementById('grid').style.setProperty('--size', size.value + 'px'); sv.textContent = size.value + ' px'; }};
// Hotspot dots sit on the drawn SVG, not on the tile: place them inside the SVG box.
for (const t of document.querySelectorAll('.grid .tile')) {{
  const dot = t.querySelector('.hot'), l = dot.style.left, tp = dot.style.top;
  const box = document.createElement('div'); box.className = 'tile-inner';
  box.style.width = 'var(--size,64px)'; box.style.height = 'var(--size,64px)';
  const art = t.querySelector('svg'); t.insertBefore(box, art); box.append(art, dot);
  dot.style.left = l; dot.style.top = tp;
}}
</script></body></html>
""")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--out", type=pathlib.Path, default=OUT)
    parser.add_argument("--preview", type=pathlib.Path, help="only write a contact sheet PNG")
    parser.add_argument("--html", type=pathlib.Path, help="only write the showcase HTML page")
    args = parser.parse_args()
    if args.html:
        html(args.html)
        return
    if args.preview:
        preview(args.preview)
        return
    for name, theme in THEMES.items():
        print(build_theme(name, theme, args.out))


if __name__ == "__main__":
    main()
