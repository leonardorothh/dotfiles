#!/bin/bash
# Runs every automated test, one line per test. Exits 1 when any fails.
# Usage: bash tests/run-all.sh [name filter]
# Left out, because they act on the live session: tests/manual/ and
# no_orphans_test.sh (run it too with LIVE=1).
cd "$(dirname "$0")/.." || exit 1
logs=$(mktemp -d "${TMPDIR:-/tmp}/atol-tests.XXXXXX") || exit 1
export QML_XHR_ALLOW_FILE_READ=1 QT_FORCE_STDERR_LOGGING=1
passed=0
failed=0

run() { # file command...
    local file=$1 name
    shift
    name=${file##*/}
    case $name in *"$filter"*) ;; *) return ;; esac
    if timeout 120 "$@" >"$logs/$name.log" 2>&1 && ! grep -q '^qml: FAIL' "$logs/$name.log"; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
        echo "FAIL $file (log: $logs/$name.log)"
    fi
}

filter=${1:-}
for t in tests/*.sh tests/scripts/*_test.sh; do
    case $t in
    # Restarts the running shell: only with LIVE=1.
    tests/run-all.sh | tests/scripts/no_orphans_test.sh) [ "${LIVE:-}" = 1 ] && [ "$t" != tests/run-all.sh ] && run "$t" bash "$t" ;;
    *) run "$t" bash "$t" ;;
    esac
done
for t in tests/hypr/*_spec.lua; do run "$t" lua "$t"; done
for t in tests/qml/*_test.qml; do
    if grep -q 'qmltestrunner' "$t"; then
        run "$t" env QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -import tests/qml/stubs -input "$t"
    else
        run "$t" env QT_QPA_PLATFORM=offscreen qml6 -I tests/qml/stubs "$t"
    fi
done

echo "$passed passed, $failed failed"
[ "$failed" = 0 ] && rm -rf "$logs"
[ "$failed" = 0 ]
