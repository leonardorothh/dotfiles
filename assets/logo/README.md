# Atol Shell logo

| File | Use |
|---|---|
| `atol-symbol.svg` | Default mark, from 48 px up, on dark backgrounds. |
| `atol-symbol-light.svg` | Default mark on light backgrounds. |
| `atol-symbol-small.svg` | 16 to 47 px: bar, favicon, tray. |
| `atol-icon.svg` | App icon and avatar, on a dark rounded square. |
| `atol-lockup.svg` | Mark and name on dark backgrounds. |
| `atol-lockup-light.svg` | Mark and name on light backgrounds. |
| `png/` | Raster exports for places that do not take SVG. |

## Color

| Background | Color |
|---|---|
| Dark (official) | `#ff8a5b` |
| Light | `#b8431a` |

Every mark is drawn in `currentColor`; only the icon background (`#1a1614`) is fixed.
The root `color` attribute sets the default, which an inline SVG can override with CSS.

A GitHub README can follow the reader's theme:

```html
<picture>
  <source media="(prefers-color-scheme: light)" srcset="assets/logo/atol-lockup-light.svg">
  <img src="assets/logo/atol-lockup.svg" alt="Atol Shell" width="420">
</picture>
```

### In QML

An `Image` keeps the color stored in the file. To paint the mark with the matugen accent,
draw the path data with `QtQuick.Shapes`, copying the `d` attribute of the SVG:

```qml
Shape {
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        fillColor: Colors.primary
        strokeWidth: -1
        fillRule: ShapePath.WindingFill
        PathSvg { path: "<d attribute of atol-symbol.svg>" }
    }
}
```

The path uses the 512 x 512 coordinates of the file, so scale the `Shape` to the size you
need.

## Wordmark

Space Grotesk Medium (SIL Open Font License 1.1), kerned and converted to paths. The font
is not stored in this repository; download it from `ofl/spacegrotesk` in the
`google/fonts` repository.

## Regenerating

Do not edit the SVG files by hand. Change `tools/gen-logo.py`, then run the following from
the repository root:

```sh
python -m venv /tmp/logo-venv
/tmp/logo-venv/bin/pip install skia-pathops fonttools
export ATOL_FONT='/path/to/SpaceGrotesk[wght].ttf'
/tmp/logo-venv/bin/python tools/gen-logo.py --font "$ATOL_FONT"
/tmp/logo-venv/bin/python tools/test-gen-logo.py
```

Without `ATOL_FONT`, the tests that need the font are skipped.

Then export the PNG files:

```sh
cd assets/logo
for w in 1024 512; do
  rsvg-convert -w $w atol-symbol.svg -o png/atol-symbol-$w.png
  rsvg-convert -w $w atol-icon.svg -o png/atol-icon-$w.png
done
for w in 32 20 16; do
  rsvg-convert -w $w atol-symbol-small.svg -o png/atol-symbol-small-$w.png
done
rsvg-convert -w 2048 atol-lockup.svg -o png/atol-lockup-2048.png
rsvg-convert -w 2048 atol-lockup-light.svg -o png/atol-lockup-light-2048.png
rsvg-convert -w 1024 atol-symbol-light.svg -o png/atol-symbol-light-1024.png
```
