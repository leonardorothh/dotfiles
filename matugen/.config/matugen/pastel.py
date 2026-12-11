#!/usr/bin/env python3
"""Adjust the pastel_* entries of the starship palette after matugen writes it.

Matugen cannot mix two colors, so the template writes the plain terminal colors
and this script rewrites them: softer on dark themes, darker on light themes,
where a pastel would fade into the background.
"""
import re
import sys
from pathlib import Path

DARK_THEME_WHITE_MIX = 0.25
# Relative luminance ceiling on light themes: about 5:1 contrast on cream.
LIGHT_THEME_MAX_LUMINANCE = 0.11


def rgb(value):
    return [int(value[i:i + 2], 16) for i in (1, 3, 5)]


def luminance(color):
    linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
              for c in (v / 255 for v in color)]
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


def soften(color):
    return [round(c + (255 - c) * DARK_THEME_WHITE_MIX) for c in color]


def darken(color):
    while luminance(color) > LIGHT_THEME_MAX_LUMINANCE:
        color = [int(c * 0.95) for c in color]
    return color


def main(path):
    text = path.read_text()
    foreground = re.search(r'^foreground = "(#\w{6})"', text, re.M).group(1)
    # A light foreground means a dark theme.
    adjust = soften if luminance(rgb(foreground)) > 0.2 else darken

    def replace(match):
        return match.group(1) + '"#%02x%02x%02x"' % tuple(adjust(rgb(match.group(2))))

    path.write_text(re.sub(r'^(pastel_\w+ = )"(#\w{6})"', replace, text, flags=re.M))


main(Path(sys.argv[1]))
