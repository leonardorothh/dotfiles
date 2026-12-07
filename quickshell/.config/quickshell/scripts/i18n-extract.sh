#!/bin/sh
# Keeps i18n/*.json in step with the QML: every I18n.tr("text") must be a key
# of i18n/en.json (the key registry, value = the text), and pt/es must not
# disagree with it.
#
#   scripts/i18n-extract.sh           report only; exit 1 on a real problem
#   scripts/i18n-extract.sh --write   add the missing keys to en.json first
#   scripts/i18n-extract.sh --strict  also exit 1 while pt or es lack a key
#
# Real problems: a key used in QML but absent from en.json, a %N placeholder
# that differs between a key and its translation, a translation file that is
# not a flat object of strings. Missing translations only warn (the shell
# shows the English text), stale keys only warn.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
exec python3 -I - "$root" "$@" <<'PY'
import json, re, sys
from pathlib import Path

root = Path(sys.argv[1])
flags = set(sys.argv[2:])
i18n = root / "i18n"
langs = ["pt", "es"]

# I18n.tr("...") or I18n.tr('...'): the literal, with JS escapes.
literal = re.compile(r"""I18n\.tr\(\s*(?:"((?:[^"\\\n]|\\.)*)"|'((?:[^'\\\n]|\\.)*)')""")
call = re.compile(r"I18n\.tr\(")

def decode(raw, quote):
    if quote == "'":
        raw = raw.replace('\\\'', "'").replace('"', '\\"')
    return json.loads('"' + raw + '"')

used, dynamic = {}, []
for path in sorted(root.rglob("*.qml")):
    text = path.read_text()
    rel = path.relative_to(root)
    for line_no, line in enumerate(text.splitlines(), 1):
        found = [m.start() for m in call.finditer(line)]
        lits = {m.start(): m for m in literal.finditer(line)}
        for pos in found:
            m = lits.get(pos)
            if m is None:
                # `i18n-dynamic` in a comment on the line: keys listed elsewhere.
                if "i18n-dynamic" not in line:
                    dynamic.append(f"{rel}:{line_no}")
            else:
                key = decode(m.group(1), '"') if m.group(1) is not None else decode(m.group(2), "'")
                used.setdefault(key, f"{rel}:{line_no}")

# `keywords: ["A", "B"]` lists on one line (Settings search terms) are keys too.
kw_list = re.compile(r"keywords:\s*\[(.*)\]")
kw_item = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
for path in sorted(root.rglob("*.qml")):
    rel = path.relative_to(root)
    for line_no, line in enumerate(path.read_text().splitlines(), 1):
        m = kw_list.search(line)
        if m:
            for item in kw_item.finditer(m.group(1)):
                used.setdefault(json.loads('"' + item.group(1) + '"'), f"{rel}:{line_no}")

# Logic scripts (.js) cannot reach I18n: they take a `tr` argument and call tr("...").
js_tr = re.compile(r"""\btr\(\s*"((?:[^"\\\n]|\\.)*)\"\s*[,)]""")
for path in sorted(root.rglob("*.js")):
    rel = path.relative_to(root)
    for line_no, line in enumerate(path.read_text().splitlines(), 1):
        for m in js_tr.finditer(line):
            used.setdefault(json.loads('"' + m.group(1) + '"'), f"{rel}:{line_no}")

# Shortcut names and categories come from the Hyprland binds file
# (B.bind(id, name, category, ...) and B.group(...)); the Shortcuts list
# translates them at display time. Names built in a loop over `dir` or `i`
# are expanded here.
binds = root.parent.parent.parent / "hypr/.config/hypr/lua/config/binds.lua"
if binds.exists():
    expand = {"dir": ["left", "right", "up", "down"], "i": [str(n) for n in range(1, 11)]}
    arg = r'((?:"[^"\n]*"|\w+)(?:\s*\.\.\s*(?:"[^"\n]*"|\w+))*)'
    call_re = re.compile(r"(?:B\.(?:bind|group)|\bipc)\(\s*" + arg + r"\s*,\s*" + arg + r"\s*,\s*" + arg + r"\s*,")
    def values(expr):
        parts = [t.strip() for t in expr.split("..")]
        out = [""]
        for t in parts:
            opts = [t[1:-1]] if t.startswith('"') else expand.get(t, [t])
            out = [o + x for o in out for x in opts]
        return out
    for line_no, line in enumerate(binds.read_text().splitlines(), 1):
        m = call_re.search(line)
        if m:
            for expr in (m.group(2), m.group(3)):
                for text in values(expr):
                    if expr.startswith('"') or "." in expr:
                        used.setdefault(text, f"binds.lua:{line_no}")

# Shell scripts that send notifications: the `_t` function (scripts/i18n.sh).
# The Claude Code hook lives outside the repo, in ~/.claude/hooks.
sh_t = re.compile(r"""(?<![\w])_t\s+"((?:[^"\\\n]|\\.)*)\"""")
sh_files = [p for p in sorted((root / "scripts").glob("*.sh")) if p.name != "i18n.sh"]
sh_files += sorted((Path.home() / ".claude/hooks").glob("*.sh"))
for path in sh_files:
    for line_no, line in enumerate(path.read_text().splitlines(), 1):
        for m in sh_t.finditer(line):
            text = m.group(1).replace('\\"', '"').replace("\\$", "$")
            used.setdefault(text, f"{path.name}:{line_no}")

def load(name):
    f = i18n / f"{name}.json"
    if not f.exists():
        return None
    data = json.loads(f.read_text() or "{}")
    if not isinstance(data, dict) or not all(isinstance(v, str) for v in data.values()):
        raise SystemExit(f"FAIL {name}.json: not a flat object of strings")
    return data

en = load("en")
if en is None:
    raise SystemExit("FAIL i18n/en.json missing")

missing_en = [k for k in used if k not in en]
if missing_en and "--write" in flags:
    for k in missing_en:
        en[k] = k
    (i18n / "en.json").write_text(json.dumps(dict(sorted(en.items())), ensure_ascii=False, indent=4) + "\n")
    print(f"wrote {len(missing_en)} key(s) to en.json")
    missing_en = []

fail = False
for k in missing_en:
    print(f"FAIL not in en.json: {k!r} ({used[k]})")
    fail = True

placeholder = re.compile(r"%\d+")
for lang in langs:
    data = load(lang)
    if data is None:
        print(f"WARN {lang}.json missing")
        continue
    for k, v in data.items():
        if sorted(placeholder.findall(k)) != sorted(placeholder.findall(v)):
            print(f"FAIL {lang}: placeholders differ: {k!r} -> {v!r}")
            fail = True
        if k not in en:
            print(f"WARN {lang}: stale key {k!r}")
    todo = [k for k in en if k not in data]
    if todo:
        print(f"WARN {lang}: {len(todo)} untranslated key(s)")
        if "--strict" in flags:
            fail = True

for k in en:
    if k not in used:
        print(f"WARN en: unused key {k!r}")
for where in dynamic:
    print(f"WARN non-literal I18n.tr at {where}: cannot be extracted")

print(f"{len(used)} key(s) in QML, {len(en)} in en.json")
sys.exit(1 if fail else 0)
PY
