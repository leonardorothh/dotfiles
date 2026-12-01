#!/usr/bin/env bash
# SUDO_ASKPASS helper: asks for the password in the Quickshell island.
#
# sudo -A runs this with the prompt as $1 and reads the password from stdout.
# The request goes to the shell over IPC (`qs ipc call askpass request`); the
# answer comes back through a private FIFO, one line:
#   +<password>   submitted
#   -             cancelled
# Falls back to a normal terminal prompt when the shell is not reachable.

prompt=${1:-Password: }
timeout=300

ask_tty() {
    local pw
    { IFS= read -rs -p "$prompt" pw; echo; } </dev/tty 2>/dev/tty || exit 1
    printf '%s\n' "$pw"
    exit 0
}

[ -n "$WAYLAND_DISPLAY" ] && command -v qs >/dev/null 2>&1 || ask_tty

dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/rice-askpass"
mkdir -p -m 700 "$dir" || ask_tty
fifo=$(mktemp -u "$dir/req.XXXXXXXX")
mkfifo -m 600 "$fifo" || ask_tty

cleanup() {
    rm -f "$fifo"
    qs ipc call askpass done -- "$fifo" >/dev/null 2>&1
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP

# Read-write open does not block and keeps the FIFO alive between writers.
exec 3<>"$fifo"

# What sudo was asked to run, for the prompt ("sudo -A -u root pacman -Syu"
# -> "pacman -Syu"): skip sudo's own options, and the value of those that take one.
mapfile -d '' -t argv <"/proc/$PPID/cmdline" 2>/dev/null
i=1
while [ "$i" -lt "${#argv[@]}" ]; do
    case ${argv[i]} in
        --) i=$((i + 1)); break ;;
        -[ugCDhprtUT] | --user | --group | --close-from | --chdir | --host | --prompt | --role | --type | --other-user | --command-timeout) i=$((i + 2)) ;;
        -*) i=$((i + 1)) ;;
        *) break ;;
    esac
done
command="${argv[*]:i}"
# Nothing left (sudo -v, sudo -s): show the whole sudo call.
[ -n "$command" ] || command="${argv[*]}"

# pam_faillock locks the account after `deny` failures within `fail_interval`
# until `unlock_time` after the last one; every password fails meanwhile.
# Tell the shell, so it can say so instead of looping on "wrong password".
conf_value() {
    local v
    v=$(sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\([0-9]*\).*/\1/p" /etc/security/faillock.conf 2>/dev/null | tail -n1)
    echo "${v:-$2}"
}
locked_until=0
if command -v faillock >/dev/null 2>&1; then
    deny=$(conf_value deny 3)
    interval=$(conf_value fail_interval 900)
    unlock=$(conf_value unlock_time 600)
    now=$(date +%s)
    count=0
    last=0
    while read -r day time _ _ valid; do
        [ "$valid" = V ] || continue
        t=$(date -d "$day $time" +%s 2>/dev/null) || continue
        [ $((now - t)) -le "$interval" ] || continue
        count=$((count + 1))
        [ "$t" -gt "$last" ] && last=$t
    done < <(faillock --user "$(id -un)" 2>/dev/null | tail -n +3)
    if [ "$deny" -gt 0 ] && [ "$count" -ge "$deny" ] && [ "$unlock" -gt 0 ] && [ $((last + unlock)) -gt "$now" ]; then
        locked_until=$((last + unlock))
    fi
fi

# `--`: the command and prompt may start with "-" (e.g. "-k true").
if ! qs ipc call askpass request -- "$fifo" "$PPID" "$command" "$prompt" "$locked_until" >/dev/null 2>&1; then
    trap - EXIT
    rm -f "$fifo"
    ask_tty
fi

IFS= read -r -t "$timeout" line <&3 || exit 1
case $line in
    +*) printf '%s\n' "${line#+}" ;;
    *) exit 1 ;;
esac
