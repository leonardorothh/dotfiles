#!/bin/sh
# Folder colors per mode (2026-12-06): appearance.folderColor (one Papirus
# color, set system-wide with pkexec papirus-folders) is replaced by
# folderColorDark and folderColorLight (user icon themes, no root). The old
# key is dropped; the new defaults (grey, orange) apply until the user picks.
# The system Papirus keeps whatever papirus-folders set; the shell no longer
# uses it. A file that does not parse is left as is.
set -eu
file="$RICE_SETTINGS/appearance.json"
[ -f "$file" ] || exit 0
mkdir -p "$RICE_STATE/backups"
cp -a "$file" "$RICE_STATE/backups/$(date +%Y%m%d-%H%M%S)-appearance.json"

python3 -I - "$file" <<'PY'
import json, os, sys

path = sys.argv[1]
try:
    with open(path, encoding="utf-8") as f:
        user = json.load(f)
except (OSError, ValueError) as e:
    print(f"folder-color-per-mode: appearance.json left as is: {e}", file=sys.stderr)
    sys.exit(0)
if not isinstance(user, dict) or "folderColor" not in user:
    sys.exit(0)
del user["folderColor"]
tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(user, f, indent=4, ensure_ascii=False)
    f.write("\n")
os.replace(tmp, path)
PY
