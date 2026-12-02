"""Extract official UI tones from downloaded upstream palettes -> theme-ui-tones.json.

Usage: python3 -I tools/extract-theme-ui-tones.py <sources dir> tools/theme-ui-tones.json
The sources dir holds the upstream files named as below (catppuccin.json,
tokyonight_<style>.lua, gruvbox.lua, nord.vim, rosepine.lua, everforest.vim,
kanagawa_colors.lua, kanagawa_themes.lua, solarized.md, onedark.lua,
gh_dark.lua, gh_light.lua, ayu.lua, monokai-vsc.json, nf_<name>.lua) and a
sibling `up/` dir with mp.lua (Monokai Pro) and nordic.lua; each entry's
`source` names the upstream repo and file.

Keys per variant: background, foreground, foreground_muted, surface,
surface_container, surface_bright, border_inactive, shadow (+ source, roles).
A null value means "no official tone": the generator derives it.
"""
import json
import re
import sys
from pathlib import Path

D = Path(sys.argv[1])
OUT = Path(sys.argv[2])
R = "https://github.com"


def lua_hex(path):
    return {k: v.upper() for k, v in re.findall(r'(\w+)\s*=\s*["\'](#[0-9a-fA-F]{6})["\']', Path(path).read_text())}


def entry(source, roles, pal, **keys):
    """keys: our role -> palette key name (or None)."""
    out = {"source": source, "roles": {}}
    for role, key in keys.items():
        if key is None:
            out[role] = None
            continue
        out[role] = pal[key].upper()
        out["roles"][role] = key
    return out


T = {}

# Catppuccin: catppuccin/palette palette.json
cat = json.loads((D / "catppuccin.json").read_text())
for v in ("mocha", "macchiato", "frappe", "latte"):
    p = {k: c["hex"] for k, c in cat[v]["colors"].items()}
    light = v == "latte"
    T[f"catppuccin/{v}"] = entry(f"{R}/catppuccin/palette (palette.json)", None, p,
                                background="base", foreground="text", foreground_muted="subtext0",
                                surface="surface0", surface_container="surface1", surface_bright="surface2",
                                border_inactive="overlay0", shadow="text" if light else "crust")

# Tokyo Night: folke/tokyonight.nvim extras/lua/tokyonight_<style>.lua (resolved palette)
for v in ("night", "storm", "moon", "day"):
    p = {}
    for k, val in re.findall(r'^\s*(\w+) = "(#[0-9a-fA-F]{6})"', (D / f"tokyonight_{v}.lua").read_text(), re.M):
        p.setdefault(k, val)
    T[f"tokyo-night/{v}"] = entry(f"{R}/folke/tokyonight.nvim (extras/lua/tokyonight_{v}.lua)", None, p,
                                 background="bg", foreground="fg", foreground_muted="fg_dark",
                                 surface="bg_highlight", surface_container="fg_gutter", surface_bright="terminal_black",
                                 border_inactive="dark3", shadow="fg" if v == "day" else "bg_dark1")

# Gruvbox: ellisonleao/gruvbox.nvim palette
g = lua_hex(D / "gruvbox.lua")
src = f"{R}/ellisonleao/gruvbox.nvim (lua/gruvbox.lua palette)"
T["gruvbox/dark"] = entry(src, None, g, background="dark0", foreground="light1", foreground_muted="light4",
                          surface="dark1", surface_container="dark2", surface_bright="dark3",
                          border_inactive="dark4", shadow="dark0_hard")
T["gruvbox/light"] = entry(src, None, g, background="light0", foreground="dark1", foreground_muted="dark4",
                           surface="light1", surface_container="light2", surface_bright="light3",
                           border_inactive="light4", shadow="dark1")

# Nord: nordtheme/vim
n = {k: v for k, v in re.findall(r'let s:(nord\w+)_gui = "(#[0-9A-Fa-f]{6})"', (D / "nord.vim").read_text())}
T["nord/nord"] = entry(f"{R}/nordtheme/vim (colors/nord.vim)", None, n,
                       background="nord0", foreground="nord4", foreground_muted=None,
                       surface="nord1", surface_container="nord2", surface_bright="nord3",
                       border_inactive="nord3_gui_bright" if "nord3_gui_bright" in n else "nord3", shadow="nord0")
if "nord3_gui_bright" not in n:
    n2 = dict(re.findall(r'let s:(nord3_gui_bright) = "(#[0-9A-Fa-f]{6})"', (D / "nord.vim").read_text()))
    T["nord/nord"]["border_inactive"] = n2["nord3_gui_bright"].upper()
    T["nord/nord"]["roles"]["border_inactive"] = "nord3_bright"

# Dracula / Alucard: draculatheme.com/spec (UI Color Palette)
dsrc = "https://draculatheme.com/spec (UI Color Palette)"
dra = {"bg": "#282A36", "fg": "#F8F8F2", "comment": "#6272A4", "selection": "#44475A",
       "bg_light": "#343746", "bg_lighter": "#424450", "bg_dark": "#21222C", "bg_darker": "#191A21"}
T["dracula/dracula"] = entry(dsrc, None, dra, background="bg", foreground="fg", foreground_muted="comment",
                             surface="bg_light", surface_container="bg_lighter", surface_bright="selection",
                             border_inactive="selection", shadow="bg_darker")
alu = {"bg": "#FFFBEB", "fg": "#1F1F1F", "comment": "#6C664B", "floating": "#EFEDDC",
       "bg_lighter": "#ECE9DF", "bg_light": "#DEDCCF", "bg_dark": "#CECCC0", "bg_darker": "#BCBAB3"}
T["dracula/alucard"] = entry(dsrc, None, alu, background="bg", foreground="fg", foreground_muted="comment",
                             surface="bg_lighter", surface_container="bg_light", surface_bright="bg_dark",
                             border_inactive="bg_darker", shadow="fg")

# Rose Pine: rose-pine/neovim palette.lua (variants main, moon, dawn in order)
txt = (D / "rosepine.lua").read_text()
blocks = re.findall(r'(\w+)\s*=\s*\{([^{}]*base\s*=[^{}]*)\}', txt)
for name, body in blocks:
    p = {k: v for k, v in re.findall(r'(\w+)\s*=\s*"(#[0-9a-fA-F]{6})"', body)}
    v = {"main": "main", "moon": "moon", "dawn": "dawn"}.get(name)
    if not v:
        continue
    T[f"rose-pine/{v}"] = entry(f"{R}/rose-pine/neovim (lua/rose-pine/palette.lua)", None, p,
                               background="base", foreground="text", foreground_muted="subtle",
                               surface="surface", surface_container="overlay", surface_bright="highlight_med",
                               border_inactive="highlight_high", shadow="text" if v == "dawn" else "base")

# Everforest (medium): sainnhe/everforest autoload/everforest.vim
ev = (D / "everforest.vim").read_text().splitlines()


def ev_block(start, end):
    return {k: v for line in ev[start:end] for k, v in re.findall(r"'(\w+)':\s*\['(#[0-9a-fA-F]{6})'", line)}


ed = {**ev_block(76, 92), **ev_block(140, 160)}   # medium dark bg + dark fg
el = {**ev_block(92, 108), **ev_block(160, 180)}  # medium light bg + light fg
esrc = f"{R}/sainnhe/everforest (autoload/everforest.vim, medium)"
T["everforest/dark"] = entry(esrc, None, ed, background="bg0", foreground="fg", foreground_muted="grey2",
                             surface="bg1", surface_container="bg2", surface_bright="bg3",
                             border_inactive="bg4", shadow="bg_dim")
T["everforest/light"] = entry(esrc, None, el, background="bg0", foreground="fg", foreground_muted="grey2",
                              surface="bg1", surface_container="bg2", surface_bright="bg3",
                              border_inactive="bg5", shadow="fg")

# Kanagawa: rebelot/kanagawa.nvim themes.lua ui roles resolved through colors.lua
kp = dict(re.findall(r'(\w+)\s*=\s*"(#[0-9a-fA-F]{6})"', (D / "kanagawa_colors.lua").read_text()))
kt = (D / "kanagawa_themes.lua").read_text()
for th, v in (("wave", "wave"), ("dragon", "dragon"), ("lotus", "lotus")):
    i = kt.find(f"    {th} = function")
    j = kt.find("= function", i + 20)
    blk = kt[i:j if j > 0 else None]
    ui = blk[blk.find("ui = {"):blk.find("pmenu")]
    p = {k: kp[val] for k, val in re.findall(r'(\w+)\s*=\s*palette\.(\w+)', ui) if val in kp}
    T[f"kanagawa/{v}"] = entry(f"{R}/rebelot/kanagawa.nvim (lua/kanagawa/themes.lua ui)", None, p,
                              background="bg", foreground="fg", foreground_muted="fg_dim",
                              surface="bg_p1", surface_container="bg_p2", surface_bright="nontext",
                              border_inactive="nontext", shadow="fg" if v == "lotus" else "bg_m3")

# Solarized: altercation/solarized README
s = {k: v for k, v in re.findall(r'\$(base\d+):\s*(#[0-9a-fA-F]{6})', (D / "solarized.md").read_text())}
ssrc = f"{R}/altercation/solarized (README.md)"
T["solarized/dark"] = entry(ssrc, None, s, background="base03", foreground="base0", foreground_muted="base01",
                            surface="base02", surface_container="base02", surface_bright="base01",
                            border_inactive="base01", shadow="base03")
T["solarized/light"] = entry(ssrc, None, s, background="base3", foreground="base00", foreground_muted="base1",
                             surface="base2", surface_container="base2", surface_bright="base1",
                             border_inactive="base1", shadow="base03")

# One: navarasu/onedark.nvim palette.lua (dark + light styles)
ot = (D / "onedark.lua").read_text()


def od_style(name):
    i = ot.find(f"\t{name} = {{")
    body = ot[i:ot.find("}", i)]
    return dict(re.findall(r'(\w+)\s*=\s*"(#[0-9a-fA-F]{6})"', body))


osrc = f"{R}/navarasu/onedark.nvim (lua/onedark/palette.lua)"
T["one/dark"] = entry(osrc, None, od_style("dark"), background="bg0", foreground="fg", foreground_muted="light_grey",
                      surface="bg1", surface_container="bg2", surface_bright="bg3", border_inactive="grey", shadow="black")
T["one/light"] = entry(osrc, None, od_style("light"), background="bg0", foreground="fg", foreground_muted="light_grey",
                       surface="bg1", surface_container="bg2", surface_bright="bg3", border_inactive="bg_d", shadow="fg")

# GitHub: Primer primitives via projekt0n/github-nvim-theme
for v, f in (("dark", "gh_dark.lua"), ("light", "gh_light.lua")):
    t = (D / f).read_text()
    d, _ = json.JSONDecoder().raw_decode(t[t.find("{"):])
    gray = d["scale"]["gray"]
    p = {"canvas.default": d["canvas"]["default"], "canvas.subtle": d["canvas"]["subtle"], "canvas.inset": d["canvas"]["inset"],
         "fg.default": d["fg"]["default"], "fg.muted": d["fg"]["muted"], "border.default": d["border"]["default"]}
    if v == "dark":
        p |= {"scale.gray.7": gray[7], "scale.gray.6": gray[6]}
        keys = dict(surface="canvas.subtle", surface_container="scale.gray.7", surface_bright="scale.gray.6", shadow="canvas.inset")
    else:
        p |= {"scale.gray.1": gray[1], "scale.gray.2": gray[2]}
        keys = dict(surface="canvas.subtle", surface_container="scale.gray.1", surface_bright="scale.gray.2", shadow="fg.default")
    T[f"github/{v}"] = entry(f"{R}/projekt0n/github-nvim-theme (palette/primitives/{v}.lua, Primer)", None, p,
                            background="canvas.default", foreground="fg.default", foreground_muted="fg.muted",
                            border_inactive="border.default", **keys)

# Ayu: Shatur/neovim-ayu lua/ayu/colors.lua (dark / mirage / light branches)
at = (D / "ayu.lua").read_text()
i_m, i_d, i_l = at.find("if mirage"), at.find("    else", at.find("if mirage")), at.find("\n  else")
for v, body in (("mirage", at[i_m:i_d]), ("dark", at[i_d:i_l]), ("light", at[i_l:])):
    p = dict(re.findall(r"colors\.(\w+)\s*=\s*'(#[0-9A-Fa-f]{6})'", body))
    T[f"ayu/{v}"] = entry(f"{R}/Shatur/neovim-ayu (lua/ayu/colors.lua)", None, p,
                         background="bg", foreground="fg", foreground_muted="ui",
                         surface="panel_bg", surface_container="guide_normal", surface_bright="guide_active",
                         border_inactive="gutter_normal", shadow="fg" if v == "light" else "panel_shadow")

# Monokai: microsoft/vscode built-in Monokai theme
mt = (D / "monokai-vsc.json").read_text()
m = {k: v for k, v in re.findall(r'"([\w.]+)":\s*"(#[0-9a-fA-F]{6})"', mt)}
T["monokai/monokai"] = entry(f"{R}/microsoft/vscode (extensions/theme-monokai/themes/monokai-color-theme.json)", None, m,
                             background="editor.background", foreground="editor.foreground",
                             foreground_muted="editorLineNumber.foreground", surface="tab.inactiveBackground",
                             surface_container="editor.lineHighlightBackground", surface_bright="input.background",
                             border_inactive="panel.border", shadow="sideBar.background")

# Monokai Pro: loctvl842/monokai-pro.nvim palette/pro.lua
mp = lua_hex(D.parent / "up" / "mp.lua")
T["monokai/pro"] = entry(f"{R}/loctvl842/monokai-pro.nvim (lua/monokai-pro/palette/pro.lua)", None, mp,
                         background="background", foreground="text", foreground_muted="dimmed2",
                         surface="dimmed5", surface_container="dimmed5", surface_bright="dimmed4",
                         border_inactive="dimmed4", shadow="dark2")

# Nightfox family: EdenEast/nightfox.nvim lua/nightfox/palette/<name>.lua
# Carbonfox computes its tones with Color:brighten (HSV value +v, lib/color.lua).
def nf_brighten(h, amount):
    import colorsys
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))
    hh, ss, vv = colorsys.rgb_to_hsv(r, g, b)
    vv = min(max(vv * 100 + amount, 0), 100) / 100
    return "#" + "".join(f"{int(c * 255 + 0.5):02x}" for c in colorsys.hsv_to_rgb(hh, ss, vv))


def nf_computed(text):
    base = dict(re.findall(r'local (bg|fg) = C\("(#[0-9a-fA-F]{6})"\)', text))
    out = {}
    for k, var, amt in re.findall(r'^\s*(\w+)\s*=\s*(bg|fg):brighten\((-?\d+)\)', text, re.M):
        out[k] = nf_brighten(base[var], int(amt))
    for k, var in re.findall(r'^\s*(\w+)\s*=\s*(bg|fg):to_css\(\)', text, re.M):
        out[k] = base[var]
    return out


for v in ("nightfox", "dayfox", "dawnfox", "duskfox", "nordfox", "terafox", "carbonfox"):
    text = (D / f"nf_{v}.lua").read_text()
    p = nf_computed(text)
    for k, val in re.findall(r'^\s*(\w+)\s*=\s*"(#[0-9a-fA-F]{6})"', text, re.M):
        p.setdefault(k, val)
    light = v in ("dayfox", "dawnfox")
    T[f"nightfox/{v}"] = entry(f"{R}/EdenEast/nightfox.nvim (lua/nightfox/palette/{v}.lua)", None, p,
                              background="bg1", foreground="fg1", foreground_muted="fg2",
                              surface="bg2", surface_container="bg3", surface_bright="bg4",
                              border_inactive="bg4", shadow="fg1" if light else "bg0")

# Nordic: AlexvZyl/nordic.nvim lua/nordic/colors/nordic.lua
nd = lua_hex(D.parent / "up" / "nordic.lua")
T["nordic/nordic"] = entry(f"{R}/AlexvZyl/nordic.nvim (lua/nordic/colors/nordic.lua)", None, nd,
                           background="gray0", foreground="white0_reduce_blue", foreground_muted="gray5",
                           surface="gray1", surface_container="gray2", surface_bright="gray3",
                           border_inactive="gray4", shadow="black0")

OUT.write_text(json.dumps(T, indent=2) + "\n")
for k, e in T.items():
    vals = [e[r] or "-" for r in ("background", "surface", "surface_container", "surface_bright", "border_inactive", "shadow", "foreground", "foreground_muted")]
    print(f"{k:20} " + " ".join(f"{x:7}" for x in vals))
