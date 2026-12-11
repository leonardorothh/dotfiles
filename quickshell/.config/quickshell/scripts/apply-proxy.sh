#!/usr/bin/env bash
# Applies the system proxy chosen in the shell's Settings window.
#
#   apply-proxy.sh <none|manual|auto> <http> <https> <socks> <ignore> <pacUrl>
#
# http/https/socks are "host:port" or "" (unset); ignore is a comma list.
# - gsettings org.gnome.system.proxy (GTK apps, Firefox, GIO).
# - Manual: ~/.config/environment.d/90-atol-proxy.conf with http_proxy,
#   https_proxy, all_proxy, no_proxy (+ upper case), and the same variables
#   in the systemd user manager and the D-Bus activation environment, so
#   newly started services and apps see them. none/auto remove the file and
#   unset the variables in the systemd user manager.
# Hyprland sets the same variables at start (hypr lua/lib/settings.lua).
# Apps already running keep their old environment.

set -u
mode=${1-} http=${2-} https=${3-} socks=${4-} ignore=${5-} pac=${6-}

fail() { echo "apply-proxy: $*" >&2; exit 1; }

case $mode in none | manual | auto) ;; *) fail "mode must be none, manual or auto" ;; esac

# Only manual mode uses the hosts: other modes clear them, so leftover
# junk in a field never blocks switching the proxy off.
if [[ $mode != manual ]]; then
    http="" https="" socks="" ignore=""
fi
hostport_re='^[^[:space:]\\'"'"'"]+:[0-9]+$'
for v in "$http" "$https" "$socks"; do
    [[ -z $v || $v =~ $hostport_re ]] || fail "not host:port: $v"
done
# Values go into GVariant and Lua strings below: no quotes or backslashes.
[[ $ignore != *[\'\"\\]* ]] || fail "quotes or backslashes in the ignored hosts"
[[ $pac != *[\'\"\\]* ]] || fail "quotes or backslashes in the PAC URL"

gs() { gsettings set "$@" || fail "gsettings set $*"; }

# set_hostport <schema> <host:port|"">
set_hostport() {
    if [[ -n $2 ]]; then
        gs "$1" host "${2%:*}"
        gs "$1" port "${2##*:}"
    else
        gs "$1" host ""
        gs "$1" port 0
    fi
}

# ignore-hosts as a GVariant string array.
items=()
IFS=',' read -ra hosts <<<"$ignore"
for h in "${hosts[@]}"; do
    h=${h//[[:space:]]/}
    [[ -n $h ]] && items+=("'$h'")
done
list="[$(IFS=','; echo "${items[*]}")]"

gs org.gnome.system.proxy autoconfig-url "$([[ $mode == auto ]] && echo "$pac")"
gs org.gnome.system.proxy ignore-hosts "$list"
gs org.gnome.system.proxy use-same-proxy false
set_hostport org.gnome.system.proxy.http "$http"
set_hostport org.gnome.system.proxy.https "$https"
set_hostport org.gnome.system.proxy.socks "$socks"
# Mode last: a failure above leaves the previous mode in force.
gs org.gnome.system.proxy mode "$mode"

envfile=${XDG_CONFIG_HOME:-$HOME/.config}/environment.d/90-atol-proxy.conf
# The file's name until 2026-12-11.
old_envfile=${envfile%/*}/90-rice-proxy.conf
[[ ! -f $old_envfile ]] || mv -f "$old_envfile" "$envfile"
names=(http_proxy https_proxy all_proxy no_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY NO_PROXY)

pairs=()
if [[ $mode == manual ]]; then
    [[ -n $http ]] && pairs+=("http_proxy=http://$http" "HTTP_PROXY=http://$http")
    [[ -n $https ]] && pairs+=("https_proxy=http://$https" "HTTPS_PROXY=http://$https")
    [[ -n $socks ]] && pairs+=("all_proxy=socks5://$socks" "ALL_PROXY=socks5://$socks")
    no=${ignore//[[:space:]]/}
    [[ -n $no ]] && pairs+=("no_proxy=$no" "NO_PROXY=$no")

    mkdir -p "${envfile%/*}" || fail "cannot create ${envfile%/*}"
    {
        echo "# Written by the Atol shell (Settings > Network > Proxy). Do not edit."
        printf '%s\n' "${pairs[@]}"
    } >"$envfile" || fail "cannot write $envfile"

    # dbus-broker (Arch default) takes its activation environment from the
    # systemd user manager, so systemctl covers both; a name left out of
    # the config is unset rather than set to "" (which apps would read as
    # "proxy configured, empty").
    if ((${#pairs[@]})); then
        systemctl --user set-environment "${pairs[@]}" || fail "systemctl set-environment"
        dbus-update-activation-environment "${pairs[@]}" || fail "dbus-update-activation-environment"
    fi
    unset_names=()
    for n in "${names[@]}"; do
        [[ " ${pairs[*]} " == *" $n="* ]] || unset_names+=("$n")
    done
    if ((${#unset_names[@]})); then
        systemctl --user unset-environment "${unset_names[@]}" || fail "systemctl unset-environment"
    fi
else
    rm -f "$envfile" || fail "cannot remove $envfile"
    systemctl --user unset-environment "${names[@]}" || fail "systemctl unset-environment"
fi

# Hyprland's own environment, inherited by apps it starts (keybinds, the
# shell's launcher): set the configured names, empty the others. hypr
# lua/lib/settings.lua does the same at start.
if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE-} ]] && command -v hyprctl >/dev/null; then
    lua=""
    for n in "${names[@]}"; do
        v=""
        for p in "${pairs[@]}"; do
            [[ $p == "$n="* ]] && v=${p#*=}
        done
        lua+="hl.env('$n', '$v') "
    done
    out=$(hyprctl eval "$lua") && [[ $out == ok* ]] || fail "hyprctl eval: $out"
fi
