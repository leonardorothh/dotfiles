#!/bin/sh
# Settings layers (2026-12-05): user files hold only what differs from
# ~/.config/rice/defaults. Backs up the settings folder to
# $RICE_STATE/backups/, then drops from each user file the values equal to
# their default. Objects with defaults of their own are pruned key by key;
# lists and free maps (default {}) only when equal as a whole. A file that
# does not parse, or has no defaults file, is left as is.
set -eu
[ -d "$RICE_SETTINGS" ] || exit 0
mkdir -p "$RICE_STATE/backups"
backup="$RICE_STATE/backups/$(date +%Y%m%d-%H%M%S)-settings"
cp -a "$RICE_SETTINGS" "$backup"

python3 -I - "$RICE_SETTINGS" "$RICE_DEFAULTS" <<'PY'
import json, os, sys

user_dir, defaults_dir = sys.argv[1:3]


def equal(a, b):
    if isinstance(a, bool) or isinstance(b, bool):
        return isinstance(a, bool) and isinstance(b, bool) and a == b
    if isinstance(a, dict) and isinstance(b, dict):
        return a.keys() == b.keys() and all(equal(a[k], b[k]) for k in a)
    if isinstance(a, list) and isinstance(b, list):
        return len(a) == len(b) and all(equal(x, y) for x, y in zip(a, b))
    if isinstance(a, (int, float)) and isinstance(b, (int, float)):
        return a == b
    return type(a) is type(b) and a == b


def prune(user, defaults):
    out = {}
    for k, v in user.items():
        if k in defaults:
            d = defaults[k]
            if equal(v, d):
                continue
            if isinstance(v, dict) and isinstance(d, dict) and d:
                sub = prune(v, d)
                if sub:
                    out[k] = sub
                continue
        out[k] = v
    return out


for name in sorted(os.listdir(user_dir)):
    if not name.endswith(".json"):
        continue
    user_path = os.path.join(user_dir, name)
    defaults_path = os.path.join(defaults_dir, name)
    if not os.path.isfile(user_path) or not os.path.isfile(defaults_path):
        continue
    try:
        with open(user_path, encoding="utf-8") as f:
            user = json.load(f)
        with open(defaults_path, encoding="utf-8") as f:
            defaults = json.load(f)
    except (OSError, ValueError) as e:
        print(f"prune-defaults: {name} left as is: {e}", file=sys.stderr)
        continue
    if not isinstance(user, dict) or not isinstance(defaults, dict):
        continue
    pruned = prune(user, defaults)
    if pruned == user:
        continue
    tmp = user_path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(pruned, f, indent=4, ensure_ascii=False)
        f.write("\n")
    os.replace(tmp, user_path)
PY
