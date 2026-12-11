#!/bin/sh
# Atol defaults (2026-12-05): the hand-made `default` theme was replaced by
# `atol`. A user file that still names `default` moves to the same variant of
# `atol` (dark or light), and is then pruned if it equals the new default.
# A file that does not parse is left as is.
set -eu
file="$ATOL_SETTINGS/theme.json"
[ -f "$file" ] || exit 0
mkdir -p "$ATOL_STATE/backups"
cp -a "$file" "$ATOL_STATE/backups/$(date +%Y%m%d-%H%M%S)-theme.json"

python3 -I - "$file" "$ATOL_DEFAULTS/theme.json" <<'PY'
import json, os, sys

path, defaults_path = sys.argv[1:3]
try:
    with open(path, encoding="utf-8") as f:
        user = json.load(f)
except (OSError, ValueError) as e:
    print(f"theme-default-to-atol: theme.json left as is: {e}", file=sys.stderr)
    sys.exit(0)
if not isinstance(user, dict) or user.get("name") != "default":
    sys.exit(0)
user["name"] = "atol"
if user.get("variant") not in ("dark", "light"):
    user["variant"] = "light" if user.get("mode") == "light" else "dark"
try:
    with open(defaults_path, encoding="utf-8") as f:
        defaults = json.load(f)
except (OSError, ValueError):
    defaults = {}
user = {k: v for k, v in user.items() if defaults.get(k) != v}
tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(user, f, indent=4, ensure_ascii=False)
    f.write("\n")
os.replace(tmp, path)
PY
