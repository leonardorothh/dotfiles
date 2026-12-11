#!/bin/bash
# Smoke test for the nvim package: a first start without network, in temporary
# XDG directories. Plugins cannot install, and the editor must still work.
cd "$(dirname "$0")/.." || exit 1
command -v nvim >/dev/null || { echo "SKIP nvim is not installed"; exit 0; }
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/config" && cp -r nvim/.config/nvim "$tmp/config/" || exit 1

# Any clone fails: https is rewritten to a path that does not exist
out=$(env XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data" \
    XDG_STATE_HOME="$tmp/state" XDG_CACHE_HOME="$tmp/cache" \
    GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=url.file:///nonexistent/.insteadOf GIT_CONFIG_VALUE_0=https:// \
    nvim --headless -c 'lua io.stdout:write(("\nRESULT %s %s [%s] [%s]\n"):format(vim.g.colors_name, tostring(vim.o.termguicolors), vim.fn.maparg(" w", "n"), vim.v.errmsg))' \
    -c 'qa!' 2>&1)

failed=0
check() { # name pattern
    if grep -qF -- "$2" <<<"$out"; then echo "PASS $1"; else echo "FAIL $1"; failed=1; fi
}
check "colorscheme, ANSI colors, keymaps, no error" 'RESULT atol false [<Cmd>write<CR>] []'
[ "$failed" = 0 ] || echo "$out"
exit "$failed"
