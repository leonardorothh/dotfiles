# Default apps for the shell scripts (POSIX sh).
#   . "${0%/*}/apps.sh"
#   _app terminal      prints the app command: terminal, fileManager or browser
# Same rule as the settings store: the user's settings/apps.json over the
# versioned defaults/apps.json; "$2" is used when neither can be read.
_app() {
    _app_cfg="${XDG_CONFIG_HOME:-$HOME/.config}/atol"
    _app_out=
    for _app_file in "$_app_cfg/settings/apps.json" "$_app_cfg/defaults/apps.json"; do
        [ -r "$_app_file" ] || continue
        _app_out=$(jq -r --arg k "$1" '.[$k] // empty' "$_app_file" 2> /dev/null) || _app_out=
        [ -n "$_app_out" ] && break
    done
    printf '%s\n' "${_app_out:-${2:-}}"
}
