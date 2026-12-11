# Shared by the standalone Quickshell tests: builds a throwaway config in
# $tmp/config from real shell files plus stubs. Source it, then call
# `service <File>` / `stub <name> <QML body>` / `run_config`.
repo=$(cd "$(dirname "$0")/../.." && pwd)
shell_dir=$repo/quickshell/.config/quickshell
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/config/services" "$tmp/config/components" "$tmp/config/config" "$tmp/bin"
# Every service reads I18n: an English passthrough stands in unless a test copies the real one.
printf 'pragma Singleton\nimport QtQuick\nimport Quickshell\nSingleton {\n    readonly property string language: "en"\n    readonly property string locale: "en_US"\n    function tr(text) { return text; }\n}\n' > "$tmp/config/services/I18n.qml"

service() {
    cp "$shell_dir/services/$1" "$tmp/config/services/"
}

# stub <path under config/> ; QML on stdin.
stub() {
    cat > "$tmp/config/$1"
}

# singleton_stub <path under config/> <body lines of the Singleton>
singleton_stub() {
    printf 'pragma Singleton\nimport QtQuick\nimport Quickshell\nSingleton {\n%s\n}\n' "$2" > "$tmp/config/$1"
}

# Runs $tmp/config offscreen; the log goes to $tmp/qs.log. The copy never
# reaches the live session: with a throwaway HOME the shell services read
# empty settings and would apply them to Hyprland (blur and shadows off) or,
# over D-Bus, to the desktop settings.
run_config() {
    env -u HYPRLAND_INSTANCE_SIGNATURE DBUS_SESSION_BUS_ADDRESS="unix:path=$tmp/no-bus" \
        PATH="$tmp/bin:$PATH" QT_QPA_PLATFORM=offscreen timeout "${1:-15}" qs -p "$tmp/config" > "$tmp/qs.log" 2>&1
}

# expect <name> <text that must be in the log>
expect() {
    if grep -aqF -- "$2" "$tmp/qs.log"; then
        echo "PASS $1"
    else
        echo "FAIL $1 (no '$2')"
        grep -a "TEST\|ERROR\|WARN" "$tmp/qs.log" | tail -n 15
        exit 1
    fi
}
