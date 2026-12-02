#!/usr/bin/env python3
"""Split the old single settings file into one file per domain.

Usage: migrate-settings.py [--rename] <old settings.json> <new dir>

Writes <new dir>/<domain>.json for each top-level key of the old file
(atomic: a temporary file, then os.replace). Does nothing when the new
directory already exists or the old file is missing, so it is safe to run
on every shell start. With --rename the old file becomes
<old>.migrated once the new directory holds a file for each of its domains
(also when an earlier run made them).
"""

import json
import os
import sys


def main(argv):
    rename = False
    if argv and argv[0] == "--rename":
        rename = True
        argv = argv[1:]
    if len(argv) != 2:
        print(__doc__.strip().splitlines()[2], file=sys.stderr)
        return 2
    old, new_dir = argv

    if not os.path.isfile(old):
        return 0

    if not os.path.exists(new_dir):
        try:
            with open(old, encoding="utf-8") as f:
                data = json.load(f)
        except (OSError, ValueError) as e:
            print(f"migrate-settings: cannot read {old}: {e}", file=sys.stderr)
            return 1
        if not isinstance(data, dict):
            print(f"migrate-settings: {old} is not a JSON object", file=sys.stderr)
            return 1
        # Build in a sibling directory, then rename it into place, so a
        # crash never leaves a half-filled folder that later runs would skip.
        tmp_dir = new_dir.rstrip("/") + ".tmp"
        os.makedirs(tmp_dir, exist_ok=True)
        for domain, value in data.items():
            path = os.path.join(tmp_dir, domain + ".json")
            with open(path + ".tmp", "w", encoding="utf-8") as f:
                json.dump(value, f, indent=4, sort_keys=True, ensure_ascii=False)
                f.write("\n")
            os.replace(path + ".tmp", path)
        os.replace(tmp_dir, new_dir)

    # Rename only once every domain of the old file has its file in the new
    # folder: a split that failed (and a folder made by someone else) must
    # never park the old settings unsplit.
    if rename:
        try:
            with open(old, encoding="utf-8") as f:
                data = json.load(f)
        except (OSError, ValueError) as e:
            print(f"migrate-settings: not renaming {old}: {e}", file=sys.stderr)
            return 1
        missing = [d for d in data if not os.path.isfile(os.path.join(new_dir, d + ".json"))] if isinstance(data, dict) else ["?"]
        if missing:
            print(f"migrate-settings: not renaming {old}: no file for {', '.join(missing)} in {new_dir}", file=sys.stderr)
            return 1
        os.replace(old, old + ".migrated")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
