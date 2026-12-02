#!/bin/bash
# Tests for quickshell scripts/migrate-settings.py. Run from the repo root:
#   bash tests/migrate_settings_test.sh
set -u
script="$PWD/quickshell/.config/quickshell/scripts/migrate-settings.py"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
pass=0
check() {
    if eval "$2"; then pass=$((pass + 1)); else echo "FAIL: $1"; fail=$((fail + 1)); fi
}
migrate() { python3 -I "$script" "$@"; }

cat > "$tmp/settings.json" <<'EOF'
{
    "appearance": {"blur": 6, "shadows": true},
    "idle": {"lockMinutes": 5},
    "input": {"capsLock": "normal", "touchpad": {"tapToClick": true}},
    "network": {"proxy": {"mode": "none", "ignore": ["localhost"]}},
    "shortcuts": {"overrides": [], "custom": []}
}
EOF

# Split: one file per top-level key, same content.
migrate "$tmp/settings.json" "$tmp/settings"
check "exit 0" "[ $? -eq 0 ]"
check "five domain files" "[ \$(ls '$tmp/settings' | wc -l) -eq 5 ]"
check "input equals old input" "python3 -I -c 'import json,sys; a=json.load(open(sys.argv[1])); b=json.load(open(sys.argv[2])); sys.exit(a[\"input\"]!=b)' '$tmp/settings.json' '$tmp/settings/input.json'"
check "network kept nested list" "python3 -I -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))[\"proxy\"][\"ignore\"]!=[\"localhost\"])' '$tmp/settings/network.json'"
check "no tmp files left" "[ -z \"\$(ls -A '$tmp/settings' | grep -v '\\.json\$')\" ]"
check "old file kept without --rename" "[ -f '$tmp/settings.json' ]"

# Re-run is a no-op: a changed domain file is not overwritten.
echo '{"lockMinutes": 9}' > "$tmp/settings/idle.json"
migrate "$tmp/settings.json" "$tmp/settings"
check "re-run exit 0" "[ $? -eq 0 ]"
check "re-run keeps new files" "grep -q 9 '$tmp/settings/idle.json'"

# Missing old file: exit 0, no folder.
migrate "$tmp/none.json" "$tmp/other"
check "missing old exit 0" "[ $? -eq 0 ]"
check "missing old no folder" "[ ! -e '$tmp/other' ]"

# --rename: old file becomes .migrated after the split.
rm -rf "$tmp/settings"
migrate --rename "$tmp/settings.json" "$tmp/settings"
check "rename exit 0" "[ $? -eq 0 ]"
check "renamed" "[ -f '$tmp/settings.json.migrated' ] && [ ! -e '$tmp/settings.json' ]"
check "split done before rename" "[ -f '$tmp/settings/appearance.json' ]"

# --rename with the folder already there (shell ran before): still renames.
mv "$tmp/settings.json.migrated" "$tmp/settings.json"
migrate --rename "$tmp/settings.json" "$tmp/settings"
check "rename when folder exists" "[ -f '$tmp/settings.json.migrated' ]"

# Broken old file: exit non-zero, no folder.
echo '{"a":' > "$tmp/bad.json"
migrate "$tmp/bad.json" "$tmp/bad" 2>/dev/null
check "broken old fails" "[ $? -ne 0 ]"
check "broken old no folder" "[ ! -e '$tmp/bad' ]"


# A failed split followed by the folder appearing (shell mkdir): --rename
# must not park the old file unsplit.
rm -rf "$tmp/m1" && mkdir -p "$tmp/m1/settings"
cp "$tmp/settings.json.migrated" "$tmp/m1/settings.json"
migrate --rename "$tmp/m1/settings.json" "$tmp/m1/settings"
check "no rename when the folder lacks the domains" "[ -f '$tmp/m1/settings.json' ] && [ ! -e '$tmp/m1/settings.json.migrated' ]"
echo '{"a":' > "$tmp/m1/bad.json"
migrate --rename "$tmp/m1/bad.json" "$tmp/m1/settings" 2>/dev/null
check "no rename of an unreadable old file" "[ -f '$tmp/m1/bad.json' ]"

echo "$pass passed, $fail failed"
[ $fail -eq 0 ]
