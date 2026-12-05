#!/usr/bin/env python3
"""Checks for the Atol Shell logo generator and its outputs."""
import importlib.util
import os
import pathlib
import re
import tempfile
import unittest

from fontTools.pens.recordingPen import RecordingPen

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "logo"
FONT = os.environ.get("ATOL_FONT")
NEEDS_FONT = unittest.skipUnless(FONT, "set ATOL_FONT to the Space Grotesk TTF")


def load():
    spec = importlib.util.spec_from_file_location("gen_logo", ROOT / "tools" / "gen-logo.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class Symbol(unittest.TestCase):
    def test_no_masks_or_text(self):
        files = sorted(OUT.glob("*.svg"))
        self.assertTrue(files)
        for file in files:
            svg = file.read_text()
            self.assertNotRegex(svg, r"<(mask|clipPath|text)\b", file.name)
            self.assertIn('fill="currentColor"', svg, file.name)
            color = "#b8431a" if file.stem.endswith("-light") else "#ff8a5b"
            self.assertIn(f'color="{color}"', svg, file.name)

    def test_every_svg_has_a_natural_size(self):
        for file in OUT.glob("*.svg"):
            svg = file.read_text()
            w, h = viewbox_size(svg)
            self.assertIn(f' width="{w:g}" height="{h:g}" viewBox=', svg, file.name)

    def test_no_tiny_straight_jags(self):
        gen = load()
        for small in (False, True):
            pen = RecordingPen()
            gen.symbol(small).draw(pen)
            last, jags = None, []
            for command, points in pen.value:
                if command == "lineTo":
                    length = ((points[0][0] - last[0]) ** 2 + (points[0][1] - last[1]) ** 2) ** 0.5
                    if 0.05 < length < 10:
                        jags.append((tuple(map(round, last)), round(length, 1)))
                if points:
                    last = points[-1]
            self.assertEqual(jags, [], f"small={small}")

    def test_counter_has_no_ring_fragment(self):
        gen = load()
        for small in (False, True):
            shape = gen.symbol(small)
            filled = [y for y in range(190, 331, 2) if shape.contains((256, y))]
            self.assertEqual(filled, [], f"small={small}")

    def test_fits_viewbox(self):
        gen = load()
        for small in (False, True):
            x0, y0, x1, y1 = gen.symbol(small).bounds
            self.assertTrue(x0 >= 0 and y0 >= 0 and x1 <= 512 and y1 <= 512)

    def test_no_slivers(self):
        gen = load()
        for small in (False, True):
            areas = [abs(c.area) for c in gen.symbol(small).contours]
            self.assertTrue(all(a > 150 for a in areas), f"small={small}: {areas}")


class SmallSizes(unittest.TestCase):
    def test_left_foot_separates_from_ring_at_16px(self):
        shape = load().symbol(small=True)
        side, _ = viewbox_size((OUT / "atol-symbol-small.svg").read_text())
        pixel = side / 16
        # Walk down the middle of the left foot: ring, then a gap, then the foot.
        for x in (100, 110, 120):
            runs, previous = [], None
            for y in range(300, 513):
                filled = shape.contains((x, y))
                if filled != previous:
                    runs.append([filled, 0])
                    previous = filled
                runs[-1][1] += 1
            if not runs[-1][0]:
                runs.pop()
            foot, gap = runs[-1], runs[-2]
            self.assertGreaterEqual(gap[1], pixel, f"x={x}: gap {gap[1]} < {pixel}")
            self.assertGreaterEqual(foot[1], 1.5 * pixel, f"x={x}: foot {foot[1]}")


def viewbox_size(svg):
    _, _, w, h = map(float, re.search(r'viewBox="([^"]+)"', svg).group(1).split())
    return w, h


class IconAndLockup(unittest.TestCase):
    def test_icon_background(self):
        icon = (OUT / "atol-icon.svg").read_text()
        self.assertIn('rx="112"', icon)
        self.assertIn('fill="#1a1614"', icon)

    def test_lockup_is_paths_and_wide(self):
        lockup = (OUT / "atol-lockup.svg").read_text()
        w, h = viewbox_size(lockup)
        self.assertGreater(w / h, 3)
        self.assertNotRegex(lockup, r"<(mask|clipPath|text)\b")
        self.assertIn('fill="currentColor"', lockup)


@NEEDS_FONT
class Wordmark(unittest.TestCase):
    def test_applies_the_font_kerning(self):
        gen = load()
        font = gen.load_font(FONT)
        self.assertEqual(gen.kerning(font, "A", "t"), -23)
        self.assertEqual(gen.kerning(font, "t", "o"), -18)

    def test_committed_svgs_are_up_to_date(self):
        gen = load()
        committed = {f.name: f.read_text() for f in OUT.glob("*.svg")}
        with tempfile.TemporaryDirectory() as directory:
            gen.OUT = pathlib.Path(directory)
            gen.build(FONT)
            fresh = {f.name: f.read_text() for f in gen.OUT.glob("*.svg")}
        self.assertEqual(sorted(fresh), sorted(committed))
        for name in fresh:
            self.assertTrue(fresh[name] == committed[name], f"{name} is stale")


if __name__ == "__main__":
    unittest.main()
