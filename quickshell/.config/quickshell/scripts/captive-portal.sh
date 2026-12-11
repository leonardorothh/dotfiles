#!/bin/sh
# Opens the network's sign-in page in the system default browser, in its own
# floating window, and closes that window once NetworkManager reports full
# connectivity. Only the window opened here is ever closed.
# Test hooks: PORTAL_INTERVAL, PORTAL_TIMEOUT (seconds).
. "${0%/*}/i18n.sh"
. "${0%/*}/apps.sh"

# Plain HTTP on purpose: the portal redirects it to its login page.
url=http://ping.archlinux.org/nm-check.txt
host=ping.archlinux.org
interval=${PORTAL_INTERVAL:-2}
timeout=${PORTAL_TIMEOUT:-600}
run=${XDG_RUNTIME_DIR:-/tmp}
lock=$run/atol-captive-portal.lock
state=$run/atol-captive-portal.window

dispatch() { hyprctl dispatch "$1" >/dev/null 2>&1; }

# "address class" per window; fails when Hyprland cannot be asked.
windows() {
    json=$(hyprctl clients -j 2>/dev/null) || return 1
    printf '%s' "$json" | jq -r '.[] | "\(.address) \(.class)"'
}

exec 9>"$lock"
if ! flock -n 9; then
    # A watch is already running: bring its window back.
    address=$(cat "$state" 2>/dev/null)
    [ -n "$address" ] && dispatch "hl.dsp.focus({ window = \"address:$address\" })"
    exit 0
fi
rm -f "$state"

# tailscaled's own switch: it remembers the node, so the same one comes back.
exit_node() {
    curl -fsS --max-time 5 --unix-socket /var/run/tailscale/tailscaled.sock -X POST \
        "http://local-tailscaled.sock/localapi/v0/set-use-exit-node-enabled?enabled=$1" >/dev/null 2>&1
}
say() { notify-send -a Network "$@" 9>&-; }
paused=
cleanup() {
    rm -f "$state"
    [ -n "$paused" ] || return 0
    paused=
    if exit_node true; then
        say "Tailscale" "$(_t "The exit node is on again.")"
    else
        say -u critical "Tailscale" "$(_t "The exit node could not be turned back on.")"
    fi
}
trap cleanup EXIT
trap 'exit 0' HUP INT TERM

# An exit node sends the sign-in page into a tunnel the portal still blocks.
if command -v tailscale >/dev/null 2>&1 &&
    tailscale status --json 2>/dev/null | jq -e '.ExitNodeStatus != null' >/dev/null 2>&1; then
    if exit_node false; then
        paused=1
        say "Tailscale" "$(_t "Exit node paused until you are signed in.")"
    else
        say -u critical "$(_t "Tailscale is using an exit node")" "$(_t "The sign-in page may not load. To let the shell pause it: sudo tailscale set --operator=%1" "$(id -un)")"
    fi
fi

# The command of the default browser, without the desktop file field codes.
# With no system default (a clean install), the `apps.browser` setting.
desktop=$(xdg-settings get default-web-browser 2>/dev/null)
command=
IFS=:
for base in ${XDG_DATA_HOME:-$HOME/.local/share} ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do
    file=$base/applications/$desktop
    if [ -n "$desktop" ] && [ -f "$file" ]; then
        command=$(sed -n 's/^Exec=//p' "$file" | head -n1 | sed 's/ @@[a-z]*//g; s/ %[a-zA-Z]//g; s/"//g')
        break
    fi
done
unset IFS
if [ -z "$command" ]; then
    command=$(_app browser)
    desktop=$command
fi

case $desktop in
*firefox* | *librewolf* | *waterfox* | *floorp* | *zen*)
    mode=--new-window
    pattern='firefox|librewolf|waterfox|floorp|zen' ;;
*chrom* | *brave* | *vivaldi* | *edge* | *opera*)
    mode=--app
    # App windows are classed after the page's host.
    pattern=$(printf '%s' "$host" | sed 's/\./[.]/g') ;;
*)
    mode= ;;
esac

before=$(windows) || mode=
if [ -n "$mode" ] && [ -n "$command" ]; then
    # Detached and without the lock: a browser that was not running yet stays
    # in the foreground until it quits.
    if [ "$mode" = --app ]; then
        setsid -f $command "--app=$url" 9>&- >/dev/null 2>&1
    else
        setsid -f $command --new-window "$url" 9>&- >/dev/null 2>&1
    fi
else
    mode=
    setsid -f xdg-open "$url" 9>&- >/dev/null 2>&1
fi

# The new window of that browser, for up to 10 s.
address=
tries=0
while [ -n "$mode" ] && [ -z "$address" ] && [ $tries -lt 50 ]; do
    sleep 0.2
    tries=$((tries + 1))
    address=$(windows | grep -E " .*($pattern)" | while read -r a rest; do
        printf '%s\n' "$before" | grep -q "^$a " || { echo "$a"; break; }
    done)
done
if [ -n "$address" ]; then
    echo "$address" >"$state"
    w="window = \"address:$address\""
    dispatch "hl.dsp.window.float({ action = \"enable\", $w })"
    dispatch "hl.dsp.window.resize({ x = 900, y = 700, $w })"
    dispatch "hl.dsp.window.center({ $w })"
fi

started=$(date +%s)
while :; do
    # nmcli translates its answer.
    if [ "$(LC_ALL=C nmcli networking connectivity check 2>/dev/null)" = full ]; then
        [ -n "$address" ] && dispatch "hl.dsp.window.close({ window = \"address:$address\" })"
        notify-send -a Network "$(_t "Signed in")" "$(_t "The internet connection works now.")" 9>&-
        exit 0
    fi
    if [ -n "$address" ]; then
        # Closed by hand: stop watching.
        if now=$(windows) && ! printf '%s\n' "$now" | grep -q "^$address "; then
            exit 0
        fi
    elif [ $(($(date +%s) - started)) -ge "$timeout" ]; then
        exit 0
    fi
    sleep "$interval"
done
