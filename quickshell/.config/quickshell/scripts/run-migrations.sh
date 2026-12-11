#!/bin/sh
# Runs the pending migrations of the settings store, oldest first:
# ~/.config/atol/migrations/<unix time>-<name>.sh (stow package atol).
# Each one runs once: when it exits 0 a marker with its name is left in
# ~/.local/state/atol/migrations/. The first failure stops the run and
# leaves no marker, so that migration runs again next time.
#
# Run by the shell on start (services/Settings.qml, before the settings
# files load) and after a system update (scripts/system-update.sh).
# Migrations get ATOL_SETTINGS, ATOL_DEFAULTS and ATOL_STATE.
set -u
export LC_ALL=C
# Folders still under the old name move over first.
sh "$(dirname "$0")/rename-from-rice.sh"
cfg=$HOME/.config/atol
export ATOL_SETTINGS="$cfg/settings" ATOL_DEFAULTS="$cfg/defaults"
export ATOL_STATE="${XDG_STATE_HOME:-$HOME/.local/state}/atol"
markers=$ATOL_STATE/migrations

[ -d "$cfg/migrations" ] || exit 0
mkdir -p "$markers" || exit 1
# One run at a time (shell start and a system update may meet).
exec 9>"$ATOL_STATE/migrations.lock" && flock 9 || exit 1

for f in "$cfg/migrations"/*.sh; do
    [ -f "$f" ] || continue
    name=$(basename "$f" .sh)
    [ -e "$markers/$name" ] && continue
    if sh "$f" 9>&-; then
        : >"$markers/$name"
    else
        echo "run-migrations: $name failed (exit $?); it runs again next time" >&2
        exit 1
    fi
done
