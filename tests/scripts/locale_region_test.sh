#!/bin/sh
# Run: sh tests/scripts/locale_region_test.sh
# scripts/locale-region.sh with a temp locale.gen and a fake locale-gen.
set -eu
repo=$(cd "$(dirname "$0")/../.." && pwd)
script=$repo/quickshell/.config/quickshell/scripts/locale-region.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL $1"; exit 1; }
printf '#en_US.UTF-8 UTF-8\n#pt_BR.UTF-8 UTF-8\n#pt_PT.UTF-8 UTF-8\n' >"$tmp/locale.gen"
printf 'en_US.UTF-8 UTF-8\npt_BR.UTF-8 UTF-8\npt_PT.UTF-8 UTF-8\nfr_FR.UTF-8 UTF-8\n' >"$tmp/SUPPORTED"
printf '#!/bin/sh\necho run >>"%s/gen.log"\n' "$tmp" >"$tmp/gen"; chmod +x "$tmp/gen"
run() { LOCALE_GEN_FILE=$tmp/locale.gen LOCALE_SUPPORTED=$tmp/SUPPORTED LOCALE_GEN_BIN=$tmp/gen sh "$script" "$@"; }

run generate pt_BR.UTF-8 || fail "generate exit"
[ "$(grep -c '^pt_BR.UTF-8 UTF-8' "$tmp/locale.gen")" = 1 ] || fail "line uncommented"
[ "$(grep -c '^#pt_PT.UTF-8' "$tmp/locale.gen")" = 1 ] || fail "other lines untouched"
[ "$(wc -l <"$tmp/gen.log")" = 1 ] || fail "locale-gen ran once"

run generate fr_FR.UTF-8 || fail "added line exit"
grep -q '^fr_FR.UTF-8 UTF-8' "$tmp/locale.gen" || fail "missing line appended"

rc=0; run generate xx_XX.UTF-8 || rc=$?; [ "$rc" = 2 ] || fail "unknown locale: $rc"
rc=0; run generate 'pt_BR.UTF-8; rm' || rc=$?; [ "$rc" = 2 ] || fail "injection: $rc"
rc=0; run generate pt_BR || rc=$?; [ "$rc" = 2 ] || fail "no charset: $rc"
rc=0; run bogus pt_BR.UTF-8 || rc=$?; [ "$rc" = 2 ] || fail "bad command: $rc"
echo "PASS locale-region"
