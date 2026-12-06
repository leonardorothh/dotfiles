#!/usr/bin/env python3
"""Generate the Atol Shell logo set (A with ring) into assets/logo/.

Needs skia-pathops and fonttools. The ring gaps are real boolean path
operations, so the outputs are plain paths without masks or clip paths.
"""
import argparse
import math
import pathlib

import pathops
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "logo"
COLOR = "#ff8a5b"
LIGHT_BG_COLOR = "#b8431a"  # for light backgrounds, where the coral washes out
ICON_BACKGROUND = "#1a1614"
# The shell tints its icons itself (SvgIcon), so its copy of the mark is white.
SHELL_ICONS = ROOT / "quickshell" / ".config" / "quickshell" / "assets" / "icons"
WEIGHT = 500  # Space Grotesk Medium

LETTER = "M210 60H302L450 456H356L256 184L156 456H62Z"
# Longer legs keep a readable foot under the wide gap of the small variant.
SMALL_LETTER = "M210 60H302L466 500H372L256 184L140 500H46Z"
SMALL_VIEWBOX = "24 48 464 464"
# Convex hulls of the letters: the back of the ring never shows inside them.
LETTER_HULL = "M210 60H302L450 456H62Z"
SMALL_HULL = "M210 60H302L466 500H46Z"

CENTER = (256, 296)
TILT = -18
INNER_LIFT = 9  # the inner ellipse sits higher, which makes the front arc thicker
VARIANTS = {
    False: {"letter": LETTER, "hull": LETTER_HULL, "outer": (232, 80), "inner": (198, 50), "gap": 11},
    True: {"letter": SMALL_LETTER, "hull": SMALL_HULL, "outer": (236, 90), "inner": (203, 48), "gap": 30},
}


def path_from(d):
    path = pathops.Path()
    parse_path(d, path.getPen())
    return path


def transformed(path, matrix):
    result = pathops.Path()
    path.draw(TransformPen(result.getPen(), matrix))
    return result


def tilted(path):
    """Rotate a path drawn in the ring's local frame about the ring center."""
    cx, cy = CENTER
    cos, sin = math.cos(math.radians(TILT)), math.sin(math.radians(TILT))
    return transformed(path, (cos, sin, -sin, cos, cx - cos * cx + sin * cy, cy - sin * cx - cos * cy))


def ellipse(cx, cy, rx, ry):
    # Eight cubic segments keep the curve visually exact even at 2048 px.
    step = math.pi / 4
    k = 4 / 3 * math.tan(step / 4)

    def point(a):
        return cx + rx * math.cos(a), cy + ry * math.sin(a)

    def tangent(a):
        return -rx * math.sin(a), ry * math.cos(a)

    path = pathops.Path()
    pen = path.getPen()
    pen.moveTo(point(0))
    for i in range(8):
        a, b = i * step, (i + 1) * step
        (x0, y0), (dx0, dy0), (x1, y1), (dx1, dy1) = point(a), tangent(a), point(b), tangent(b)
        pen.curveTo((x0 + k * dx0, y0 + k * dy0), (x1 - k * dx1, y1 - k * dy1), (x1, y1))
    pen.closePath()
    return path


def op(a, b, kind):
    return pathops.op(a, b, kind)


def grown(path, distance):
    """Return the path dilated by `distance` on every side."""
    outline = pathops.Path(path)
    outline.stroke(2 * distance, pathops.LineCap.BUTT_CAP, pathops.LineJoin.MITER_JOIN, 4)
    outline.convertConicsToQuads()
    return op(path, outline, pathops.PathOp.UNION)


def symbol(small=False):
    """The A with its ring, in a 512 x 512 space."""
    shape = VARIANTS[small]
    cx, cy = CENTER
    split = cy - INNER_LIFT
    ring = tilted(op(ellipse(cx, cy, *shape["outer"]), ellipse(cx, split, *shape["inner"]),
                     pathops.PathOp.DIFFERENCE))
    front_half = tilted(path_from(f"M-200 {split}H712V900H-200Z"))
    back_half = tilted(path_from(f"M-200 -400H712V{split + 0.5}H-200Z"))
    front = op(ring, front_half, pathops.PathOp.INTERSECTION)
    back = op(ring, back_half, pathops.PathOp.INTERSECTION)

    front_gap = op(grown(ring, shape["gap"]), front_half, pathops.PathOp.INTERSECTION)
    letter = op(path_from(shape["letter"]), front_gap, pathops.PathOp.DIFFERENCE)
    back = op(back, grown(path_from(shape["hull"]), shape["gap"]), pathops.PathOp.DIFFERENCE)

    result = op(op(letter, front, pathops.PathOp.UNION), back, pathops.PathOp.UNION)
    result.convertConicsToQuads()
    return result


def path_data(path):
    pen = SVGPathPen(None, ntos=lambda v: f"{round(v, 2):g}")
    path.draw(pen)
    return pen.getCommands()


def write_svg(name, paths, viewbox, extra="", color=COLOR, out=OUT):
    """Write out/name: `extra` markup first, then the paths in currentColor."""
    out.mkdir(parents=True, exist_ok=True)
    body = "".join(f'<path fill="currentColor" d="{d}"/>' for d in paths)
    width, height = viewbox.split()[2:]
    (out / name).write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="{viewbox}" '
        f'color="{color}">{extra}{body}</svg>\n'
    )


def load_font(font_path):
    font = TTFont(font_path)
    if "fvar" in font:
        font = instantiateVariableFont(font, {"wght": WEIGHT})
    return font


def pair_adjustment(subtable, first, second):
    """Advance change from one GPOS pair subtable, or None if it does not apply."""
    if first not in subtable.Coverage.glyphs:
        return None
    if subtable.Format == 1:
        pairs = subtable.PairSet[subtable.Coverage.glyphs.index(first)].PairValueRecord
        value = next((p.Value1 for p in pairs if p.SecondGlyph == second), None)
        if value is None:
            return None
    else:
        row = subtable.Class1Record[subtable.ClassDef1.classDefs.get(first, 0)]
        value = row.Class2Record[subtable.ClassDef2.classDefs.get(second, 0)].Value1
    return getattr(value, "XAdvance", 0)


def kerning(font, left, right):
    """The font's `kern` adjustment between two characters, in font units."""
    cmap = font.getBestCmap()
    first, second = cmap[ord(left)], cmap[ord(right)]
    table = font["GPOS"].table
    lookups = sorted({i for record in table.FeatureList.FeatureRecord if record.FeatureTag == "kern"
                      for i in record.Feature.LookupListIndex})
    total = 0
    for index in lookups:
        lookup = table.LookupList.Lookup[index]
        subtables = [getattr(t, "ExtSubTable", t) for t in lookup.SubTable]
        for subtable in subtables:
            if subtable.LookupType != 2:
                continue
            value = pair_adjustment(subtable, first, second)
            if value is not None:
                total += value
                break
    return total


def wordmark(font_path, text="Atol Shell"):
    """The text as one kerned path in font units, baseline at y = 0, y pointing down."""
    font = load_font(font_path)
    glyphs, cmap = font.getGlyphSet(), font.getBestCmap()
    result = pathops.Path()
    x = 0
    for i, char in enumerate(text):
        if i:
            x += kerning(font, text[i - 1], char)
        glyph = glyphs[cmap[ord(char)]]
        glyph.draw(TransformPen(result.getPen(glyphSet=glyphs), (1, 0, 0, -1, x, 0)))
        x += glyph.width
    return result


def cap_height(font_path):
    return TTFont(font_path)["OS/2"].sCapHeight


def icon():
    mark = symbol()
    x0, y0, x1, y1 = mark.bounds
    scale = 0.72 * 512 / max(x1 - x0, y1 - y0)
    mark = transformed(mark, (scale, 0, 0, scale, 256 - scale * (x0 + x1) / 2, 256 - scale * (y0 + y1) / 2))
    background = f'<rect width="512" height="512" rx="112" fill="{ICON_BACKGROUND}"/>'
    write_svg("atol-icon.svg", [path_data(mark)], "0 0 512 512", background)


def lockup(font_path):
    mark = symbol()
    x0, y0, x1, y1 = mark.bounds
    cap = 0.45 * (y1 - y0)
    scale = cap / cap_height(font_path)
    leg_width = 450 - 356
    text = wordmark(font_path)
    text_x0, _, text_x1, _ = text.bounds
    left = x1 + leg_width - scale * text_x0
    baseline = (y0 + y1) / 2 + cap / 2
    text = transformed(text, (scale, 0, 0, scale, left, baseline))
    margin = 24
    width = left + scale * text_x1 - x0 + 2 * margin
    viewbox = " ".join(f"{v:g}" for v in (round(x0 - margin, 2), round(y0 - margin, 2),
                                           round(width, 2), round(y1 - y0 + 2 * margin, 2)))
    paths = [path_data(mark), path_data(text)]
    write_svg("atol-lockup.svg", paths, viewbox)
    write_svg("atol-lockup-light.svg", paths, viewbox, color=LIGHT_BG_COLOR)


def build(font_path):
    """Write every SVG of the logo set into OUT."""
    default = [path_data(symbol())]
    write_svg("atol-symbol.svg", default, "0 0 512 512")
    write_svg("atol-symbol-light.svg", default, "0 0 512 512", color=LIGHT_BG_COLOR)
    write_svg("atol-symbol-small.svg", [path_data(symbol(small=True))], SMALL_VIEWBOX)
    # Default avatar in the shell (components/Avatar.qml).
    write_svg("atol.svg", default, "0 0 512 512", color="#ffffff", out=SHELL_ICONS)
    icon()
    lockup(font_path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--font", required=True, help="path to the Space Grotesk TTF")
    build(parser.parse_args().font)


if __name__ == "__main__":
    main()
