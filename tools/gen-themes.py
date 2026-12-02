"""Generate rice theme files from kitty-themes confs + a few upstream palettes.

Source of truth for every theme except `default` (hand-made, not generated).
ANSI colors come from the terminal ports (kitty-themes, or upstream palettes).
Background, foreground, surfaces, border, shadow and muted text come from each
theme's official UI palette in tools/theme-ui-tones.json (made by
tools/extract-theme-ui-tones.py); a role missing there is derived from
background/foreground and listed in the theme file's `derived` key.

Usage:
  curl -L https://github.com/kovidgoyal/kitty-themes/archive/refs/heads/master.tar.gz | tar xz -C /tmp
  curl -L https://raw.githubusercontent.com/AlexvZyl/nordic.nvim/main/platforms/kitty/nordic.conf -o /tmp/nordic.conf
  python3 -I tools/gen-themes.py /tmp/kitty-themes-master/themes rice/.config/rice/themes /tmp/nordic.conf
"""
import json
import re
import sys
from pathlib import Path

KT = Path(sys.argv[1])
OUT = Path(sys.argv[2])

# family dir, family label, [(variant file, variant label, source)]
# source: kitty-themes conf name, or a dict palette for upstream ones.
ALUCARD = {  # https://draculatheme.com/spec (Alucard Classic)
    "foreground": "#1F1F1F", "background": "#FFFBEB",
    "colors": ["#FFFBEB", "#CB3A2A", "#14710A", "#846E15", "#644AC9", "#A3144D", "#036A96", "#1F1F1F",
               "#6C664B", "#D74C3D", "#198D0C", "#9E841A", "#7862D0", "#BF185A", "#047FB4", "#2C2B31"],
    "source": "https://draculatheme.com/spec (Alucard Classic)",
}
MONOKAI_PRO = {  # loctvl842/monokai-pro.nvim palette/pro.lua; Monokai Pro terminal maps blue to orange
    "foreground": "#FCFCFA", "background": "#2D2A2E",
    "colors": ["#403E41", "#FF6188", "#A9DC76", "#FFD866", "#FC9867", "#AB9DF2", "#78DCE8", "#FCFCFA",
               "#727072", "#FF6188", "#A9DC76", "#FFD866", "#FC9867", "#AB9DF2", "#78DCE8", "#FCFCFA"],
    "source": "https://github.com/loctvl842/monokai-pro.nvim (palette/pro.lua)",
}
NORDIC = Path(sys.argv[3]) if len(sys.argv) > 3 else None  # nordic.nvim platforms/kitty/nordic.conf

FAMILIES = [
    ("catppuccin", "Catppuccin", [("mocha", "Mocha", "Catppuccin-Mocha"), ("macchiato", "Macchiato", "Catppuccin-Macchiato"),
                                  ("frappe", "Frappé", "Catppuccin-Frappe"), ("latte", "Latte", "Catppuccin-Latte")]),
    ("tokyo-night", "Tokyo Night", [("night", "Night", "tokyo_night_night"), ("storm", "Storm", "tokyo_night_storm"),
                                    ("moon", "Moon", "tokyo_night_moon"), ("day", "Day", "tokyo_night_day")]),
    ("gruvbox", "Gruvbox", [("dark", "Dark", "gruvbox-dark"), ("light", "Light", "gruvbox-light")]),
    ("nord", "Nord", [("nord", "Nord", "Nord")]),
    ("dracula", "Dracula", [("dracula", "Dracula", "Dracula"), ("alucard", "Alucard", ALUCARD)]),
    ("rose-pine", "Rosé Pine", [("main", "Main", "rose-pine"), ("moon", "Moon", "rose-pine-moon"), ("dawn", "Dawn", "rose-pine-dawn")]),
    ("everforest", "Everforest", [("dark", "Dark", "everforest_dark_medium"), ("light", "Light", "everforest_light_medium")]),
    ("kanagawa", "Kanagawa", [("wave", "Wave", "kanagawa"), ("dragon", "Dragon", "kanagawa_dragon"), ("lotus", "Lotus", "kanagawa_light")]),
    ("solarized", "Solarized", [("dark", "Dark", "Solarized_Dark"), ("light", "Light", "Solarized_Light")]),
    ("one", "One", [("dark", "Dark", "OneDark"), ("light", "Light", "AtomOneLight")]),
    ("github", "GitHub", [("dark", "Dark", "GitHub_Dark"), ("light", "Light", "GitHub_Light")]),
    ("ayu", "Ayu", [("dark", "Dark", "ayu"), ("mirage", "Mirage", "ayu_mirage"), ("light", "Light", "ayu_light")]),
    ("monokai", "Monokai", [("monokai", "Monokai", "Monokai"), ("pro", "Monokai Pro", MONOKAI_PRO)]),
    ("nightfox", "Nightfox", [("nightfox", "Nightfox", "Nightfox"), ("dayfox", "Dayfox", "Dayfox"), ("dawnfox", "Dawnfox", "Dawnfox"),
                              ("duskfox", "Duskfox", "Duskfox"), ("nordfox", "Nordfox", "Nordfox"), ("terafox", "Terafox", "Terafox"),
                              ("carbonfox", "Carbonfox", "Carbonfox")]),
    ("nordic", "Nordic", [("nordic", "Nordic", "NORDIC")]),
]

ANSI = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"]
HEX = re.compile(r"^#[0-9A-Fa-f]{6}$")


def parse_kitty(path):
    pal = {"colors": [None] * 16}
    for line in path.read_text().splitlines():
        parts = line.split()
        if len(parts) < 2 or line.lstrip().startswith("#"):
            continue
        key, val = parts[0], parts[1]
        if key in ("foreground", "background"):
            pal[key] = val
        m = re.fullmatch(r"color(\d+)", key)
        if m and int(m.group(1)) < 16:
            pal["colors"][int(m.group(1))] = val
    return pal


def rgb(h):
    return [int(h[i:i + 2], 16) for i in (1, 3, 5)]


def hexc(c):
    return "#" + "".join(f"{round(max(0, min(255, v))):02X}" for v in c)


def mix(a, b, t):
    """a moved toward b by t (0..1)."""
    return hexc([x + (y - x) * t for x, y in zip(rgb(a), rgb(b))])


def luminance(h):
    def ch(v):
        v /= 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = map(ch, rgb(h))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


UI_TONES = json.loads((Path(__file__).parent / "theme-ui-tones.json").read_text())


def build(key, family_label, label, pal, source):
    ui = UI_TONES.get(key, {})
    # Official UI palette first (background/foreground included, since some
    # terminal ports drift from the editor theme); terminal colors otherwise.
    bg = (ui.get("background") or pal["background"]).upper()
    fg = (ui.get("foreground") or pal["foreground"]).upper()
    cols = [c.upper() for c in pal["colors"]]
    mode = "light" if luminance(bg) > 0.4 else "dark"
    # Fallback when the theme has no official tone for a role: step from the
    # background toward the foreground (lighter layers on dark themes, darker
    # ones on light themes).
    fallback = {
        "surface": mix(bg, fg, 0.06),
        "surface_container": mix(bg, fg, 0.10),
        "surface_bright": mix(bg, fg, 0.15),
        "border_inactive": mix(bg, fg, 0.22),
        "shadow": mix(bg, "#000000", 0.5) if mode == "dark" else mix(fg, bg, 0.25),
        "foreground_muted": mix(fg, bg, 0.35),
    }
    derived = [k for k in fallback if not ui.get(k)]
    tone = {k: (ui.get(k) or fallback[k]).upper() for k in fallback}
    surfaces = {"background": bg, **{k: tone[k] for k in ("surface", "surface_container", "surface_bright", "border_inactive", "shadow")}}
    if ui:
        source = {"terminal": source, "ui": ui["source"]}
    theme = {
        "name": label if label.startswith(family_label) else f"{family_label} {label}",
        "family": family_label,
        "variant": label,
        "mode": mode,
        "source": source,
        "surfaces": surfaces,
        "text": {
            "foreground": fg,
            "foreground_muted": tone["foreground_muted"],
            # Wallpaper accents are light in dark mode and dark in light mode,
            # so the background always reads on top of them.
            "on_accent": bg,
        },
        # Fallback only: matugen replaces these with wallpaper accents.
        "accents": {"primary": cols[4], "secondary": cols[5], "tertiary": cols[6]},
        "semantic_ansi": {},
        # Roles with no official tone, computed from background/foreground.
        "derived": derived,
    }
    for i, n in enumerate(ANSI):
        theme["semantic_ansi"][n] = cols[i]
        theme["semantic_ansi"]["bright_" + n] = cols[i + 8]
    return theme


def check(theme, where):
    for group in ("surfaces", "text", "accents", "semantic_ansi"):
        for k, v in theme[group].items():
            assert v and HEX.match(v), f"{where}: {group}.{k} = {v!r}"


for fam_dir, fam_label, variants in FAMILIES:
    made = []
    for file, label, src in variants:
        if isinstance(src, dict):
            pal, source = src, src["source"]
        elif src == "NORDIC":
            pal, source = parse_kitty(NORDIC), "https://github.com/AlexvZyl/nordic.nvim (platforms/kitty/nordic.conf)"
        else:
            pal = parse_kitty(KT / f"{src}.conf")
            source = f"https://github.com/kovidgoyal/kitty-themes (themes/{src}.conf)"
        theme = build(f"{fam_dir}/{file}", fam_label, label, pal, source)
        check(theme, f"{fam_dir}/{file}")
        made.append((file, theme))
    # toggleMode target: first variant of the other mode, in listed order.
    for file, theme in made:
        other = next((f for f, t in made if t["mode"] != theme["mode"]), "")
        theme["pair"] = other
        d = OUT / fam_dir
        d.mkdir(parents=True, exist_ok=True)
        ordered = {k: theme[k] for k in ("name", "family", "variant", "mode", "pair", "source", "derived", "surfaces", "text", "accents", "semantic_ansi")}
        (d / f"{file}.json").write_text(json.dumps(ordered, indent=2, ensure_ascii=False) + "\n")
        print(f"{fam_dir}/{file}.json  {theme['mode']:5}  bg {theme['surfaces']['background']}  pair {theme['pair'] or '-'}")
