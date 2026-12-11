#!/bin/sh
# Atol defaults (2026-12-05): the input defaults no longer describe the
# author's machine (layout br, an epic-mouse-v1 at -0.5); the product starts
# with us and no device. An existing install (a settings folder exists) had
# those values from the defaults, so they are written into its own
# input.json, unless it already sets them. A fresh install has no settings
# folder yet and gets the new defaults. A file that does not parse is left
# as is.
set -eu
[ -d "$ATOL_SETTINGS" ] || exit 0
file="$ATOL_SETTINGS/input.json"
if [ -f "$file" ]; then
    mkdir -p "$ATOL_STATE/backups"
    cp -a "$file" "$ATOL_STATE/backups/$(date +%Y%m%d-%H%M%S)-input.json"
fi

python3 -I - "$file" <<'PY'
import json, os, sys

path = sys.argv[1]
user = {}
if os.path.exists(path):
    try:
        with open(path, encoding="utf-8") as f:
            user = json.load(f)
    except (OSError, ValueError) as e:
        print(f"keep-old-input-defaults: input.json left as is: {e}", file=sys.stderr)
        sys.exit(0)
    if not isinstance(user, dict):
        sys.exit(0)
old = {
    "layouts": [{"layout": "br", "variant": ""}],
    "devices": [{"name": "epic-mouse-v1", "sensitivity": -0.5}],
}
changed = False
for key, value in old.items():
    if key not in user:
        user[key] = value
        changed = True
if not changed:
    sys.exit(0)
tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(user, f, indent=4, ensure_ascii=False)
    f.write("\n")
os.replace(tmp, path)
PY
