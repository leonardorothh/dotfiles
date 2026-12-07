#!/bin/sh
# Generate one UTF-8 locale for Settings > Date & Time > Regional formats.
#   generate <locale>   e.g. pt_BR.UTF-8: uncomment its line in
#                       /etc/locale.gen and run locale-gen
# Run through pkexec. Exit: 0 ok, 2 invalid or unknown locale, 3 locale-gen
# failed. Test hooks: LOCALE_GEN_FILE, LOCALE_SUPPORTED, LOCALE_GEN_BIN
# (pkexec drops the environment).

[ "${1:-}" = generate ] && [ -n "${2:-}" ] || exit 2
name=$2
case $name in
*[!A-Za-z0-9_.-]*) exit 2 ;;
esac
printf '%s\n' "$name" | grep -Eq '^[a-z]{2,3}_[A-Z]{2}\.UTF-8$' || exit 2

file=${LOCALE_GEN_FILE:-/etc/locale.gen}
supported=${LOCALE_SUPPORTED:-/usr/share/i18n/SUPPORTED}
gen=${LOCALE_GEN_BIN:-locale-gen}

# Only locales glibc ships.
grep -Fxq "$name UTF-8" "$supported" || exit 2

# Already on: nothing to edit. Else uncomment the commented line, or add one.
if ! grep -Eq "^$name UTF-8" "$file"; then
    if grep -Eq "^#[[:space:]]*$name UTF-8" "$file"; then
        sed -i -E "s/^#[[:space:]]*($name UTF-8)/\1/" "$file" || exit 3
    else
        printf '%s UTF-8\n' "$name" >>"$file" || exit 3
    fi
fi
"$gen" >/dev/null 2>&1 || exit 3
