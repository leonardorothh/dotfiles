#!/bin/sh
# Date & Time page (2026-12-06): bar.clock24h moves to datetime.clock24h. The
# old key is dropped from bar.json; the new file is made only when the user
# had set the key. A file that does not parse is left as is.
set -eu
bar="$ATOL_SETTINGS/bar.json"
[ -f "$bar" ] || exit 0
mkdir -p "$ATOL_STATE/backups"
cp -a "$bar" "$ATOL_STATE/backups/$(date +%Y%m%d-%H%M%S)-bar.json"

python3 -I - "$bar" "$ATOL_SETTINGS/datetime.json" <<'PY'
import json, os, sys

bar_path, dt_path = sys.argv[1], sys.argv[2]

def load(path):
    try:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
    except FileNotFoundError:
        return {}
    except (OSError, ValueError) as e:
        print(f"clock24h-to-datetime: {path} left as is: {e}", file=sys.stderr)
        sys.exit(0)
    if not isinstance(data, dict):
        print(f"clock24h-to-datetime: {path} left as is: not an object", file=sys.stderr)
        sys.exit(0)
    return data

def save(path, data):
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=4, ensure_ascii=False)
        f.write("\n")
    os.replace(tmp, path)

bar = load(bar_path)
if "clock24h" not in bar:
    sys.exit(0)
dt = load(dt_path)
value = bar.pop("clock24h")
# The new default is the old one (12-hour); only a changed value is kept.
if value is True and "clock24h" not in dt:
    dt["clock24h"] = True
    save(dt_path, dt)
save(bar_path, bar)
PY
