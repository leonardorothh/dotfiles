#!/bin/bash
# Web apps: a website with its own launcher entry and window.
#
#   webapp.sh add <name> <url> [icon url or file]
#   webapp.sh remove <name>
#   webapp.sh list          JSON: [{"name": "...", "url": "..."}]
#   webapp.sh open <url>    what the launcher entry runs
#
# Adapted from Omarchy (bin/omarchy-webapp-install, MIT license). Only the
# entries this script wrote (X-Atol-WebApp) are listed or removed. Exit: 0 ok,
# 1 failed, 2 usage or a bad name/address.
. "${0%/*}/apps.sh"

data=${XDG_DATA_HOME:-$HOME/.local/share}
apps=$data/applications
icons=$data/icons/hicolor/256x256/apps

fail() {
    echo "$1" >&2
    exit "${2:-1}"
}
slug() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed 's/[^[:alnum:]]\+/-/g; s/^-//; s/-$//'; }
file_of() { printf '%s/atol-webapp-%s.desktop' "$apps" "$(slug "$1")"; }
ours() { [[ -f $1 ]] && grep -qx 'X-Atol-WebApp=true' "$1"; }

download() { # url file
    curl -fsSL --max-time 8 --max-filesize 2000000 -o "$2" "$1" 2>/dev/null &&
        [[ -s $2 && $(file -b --mime-type "$2") == image/* ]]
}

# The site's own icon; nothing is asked of third parties.
fetch_icon() { # url file
    local origin page href
    origin=$(sed -E 's|^(https?://[^/]+).*|\1|' <<<"$1")
    page=$(curl -fsSL --max-time 6 "$1" 2>/dev/null | head -c 100000 | tr '\n' ' ')
    href=$(grep -oiE "<link[^>]*rel=[\"'][^\"']*apple-touch-icon[^\"']*[\"'][^>]*>" <<<"$page" |
        grep -oiE "href=[\"'][^\"']+" | head -1 | sed -E "s/^href=[\"']//I")
    case $href in
    '') ;;
    http://* | https://*) ;;
    //*) href=https:$href ;;
    /*) href=$origin$href ;;
    *) href=$origin/$href ;;
    esac
    { [[ -n $href ]] && download "$href" "$2"; } ||
        download "$origin/apple-touch-icon.png" "$2" ||
        download "$origin/favicon.ico" "$2"
}

# One value of the entry's Exec line: quoted for the Exec key, then escaped as
# a desktop entry string.
exec_arg() {
    local v=$1
    v=${v//\\/\\\\}
    v=${v//\"/\\\"}
    v=${v//\`/\\\`}
    v=${v//\$/\\\$}
    v=${v//%/%%}
    v=${v//\\/\\\\}
    printf '"%s"' "$v"
}

case ${1:-} in
open)
    url=${2:-}
    [[ ${url,,} =~ ^https?:// ]] || fail "not a web address: $url" 2
    browser=$(_app browser)
    case $browser in
    *firefox* | *librewolf* | *waterfox* | *floorp* | *zen*) exec $browser --new-window "$url" ;;
    *chrom* | *brave* | *vivaldi* | *edge* | *opera* | *thorium*) exec $browser "--app=$url" ;;
    *) exec xdg-open "$url" ;;
    esac
    ;;
add)
    name=${2:-} url=${3:-} icon=${4:-}
    [[ -n $name && $name != */* && $name != *$'\n'* && $name != *\\* && -n $(slug "$name") ]] || fail "bad name" 2
    [[ $url =~ ^[a-zA-Z][a-zA-Z0-9+.-]*: ]] || url=https://$url
    # http(s) only: --app runs javascript: and data: as documents.
    [[ ${url,,} =~ ^https?://[^[:space:]/]+[^[:space:]]*$ ]] || fail "bad address" 2
    mkdir -p "$apps" "$icons" || fail "cannot write to $apps"
    file=$(file_of "$name")
    [[ ! -e $file ]] || ours "$file" || fail "an entry of that name exists"
    target=$icons/atol-webapp-$(slug "$name").png
    icon_name=web-browser
    if [[ -f $icon ]]; then
        cp -- "$icon" "$target" && icon_name=$target
    elif [[ -n $icon ]]; then
        download "$icon" "$target" && icon_name=$target
    else
        fetch_icon "$url" "$target" && icon_name=$target
    fi
    cat >"$file" <<DESKTOP
[Desktop Entry]
Version=1.0
Type=Application
Name=$name
Comment=$name
Exec=$(exec_arg "$(realpath -- "$0")") open $(exec_arg "$url")
Icon=$icon_name
Terminal=false
StartupNotify=true
X-Atol-WebApp=true
X-Atol-URL=$url
DESKTOP
    echo "added $name"
    ;;
remove)
    file=$(file_of "${2:-}")
    ours "$file" || fail "no such web app: ${2:-}"
    unlink -- "$file"
    icon=$icons/atol-webapp-$(slug "$2").png
    [[ ! -f $icon ]] || unlink -- "$icon"
    echo "removed $2"
    ;;
list)
    for file in "$apps"/atol-webapp-*.desktop; do
        ours "$file" || continue
        jq -cn --arg name "$(sed -n 's/^Name=//p' "$file" | head -1)" \
            --arg url "$(sed -n 's/^X-Atol-URL=//p' "$file" | head -1)" '{name: $name, url: $url}'
    done | jq -cs 'sort_by(.name | ascii_downcase)'
    ;;
*) fail "usage: webapp.sh add <name> <url> [icon] | remove <name> | list | open <url>" 2 ;;
esac
