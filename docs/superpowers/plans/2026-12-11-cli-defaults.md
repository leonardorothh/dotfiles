# Default terminal environment

Goal: define the CLI tools Atol Shell ships by default and configure them one at a time.

## Rules for every step

1. Propose the settings, get approval, apply, test, then commit when asked.
2. Prefer the terminal's ANSI colors. Kitty is already themed by matugen, so tools that use ANSI follow the palette without a new template.
3. New packages go in `packages/cli.txt` (the default terminal kit). Both `core.txt` and `cli.txt` come with the system; fish, starship and btop are in `core.txt`.
4. Each configured tool gets its own stow package.
5. Package installs need sudo, so the user runs them.

## Steps

| # | Step | Work |
|---|------|------|
| 1 | kitty | Keybindings for tabs and splits, tab bar, shell integration, scrollback size. Theme and font already done. |
| 2 | fish | Split `config.fish` into `conf.d/`, review aliases and abbreviations, `PAGER` and `MANPAGER`, decide fnm versus mise. |
| 3 | starship | The `format` string shows only OS, directory and time, so git and language modules never appear. Add git branch and status, command duration and languages. Replace the hardcoded "Arch" with `$name`. |
| 4 | Search and navigation | fzf, zoxide (`--cmd cd` instead of the alias), fd, ripgrep, eza, bat. |
| 5 | Reading | less, man-db, tealdeer. |
| 6 | Monitoring and disk | btop (review only, already themed), dua-cli instead of dust. |
| 7 | Git and containers | lazygit, github-cli, lazydocker. |
| 8 | tmux | Config, bindings consistent with kitty. |
| 9 | cliamp | Dropped: not shipped, to avoid bloat. |
| 10 | Neovim | Done: see `2026-12-11-neovim.md`. |
| 11 | Close | Package lists, README, test on a clean environment. |
| 12 | Open questions (later) | Review every recommendation below with the user: skipped tools, tobi-try, mise, github-cli, AI agents, docker, development toolchain, script utilities. |

## Progress (2026-12-11)

- Steps 1 to 8 and 10: done and committed. Step 9: dropped.
- Step 11, package lists and README: done. `playerctl` and the default viewers
  (`loupe`, `papers`, `mousepad`, `mpv`) are now in `core.txt`, `unzip` in `cli.txt`.
- Step 11, clean environment test: pending. Plan: an Arch Docker container, install `core.txt`
  and `cli.txt`, stow as a new user, open fish, Neovim and tmux. Graphical parts are not covered.
- Step 12: pending.
- Open: the default browser (`brave-origin-bin`, AUR) is not installed by `core.txt`; only
  Firefox is. Leave it to the future installer.

## Recommendations (pending approval, step 12)

| Item | Recommendation | Reason |
|------|----------------|--------|
| bash-completion | skip | The login shell is fish. |
| plocate | skip | fzf and fd cover the need; plocate adds a background index. |
| bluetui, impala, wiremix | skip | The shell panels already cover Bluetooth, Wi-Fi and audio. |
| tobi-try | skip by default | Manager for dated throwaway project folders. Personal taste. |
| mise | optional | Worth it with several language runtimes; it would replace fnm. |
| github-cli | default | Small and useful on its own. Not an alternative to an AI agent. |
| claude-code, opencode | optional | A public shell should not force an AI vendor. |
| docker, compose, buildx | optional "dev" group | Runs a daemon, and the `docker` group is equivalent to root. |
| tree-sitter-cli, luarocks | skip | The Neovim setup does not use them. |
| usage, clang, llvm, ruby | skip | Omarchy's own development needs. |
| rust | skip | Already handled by rustup on this machine. |
| jq, imagemagick, grim, slurp, wl-clipboard, brightnessctl | done | Already in `core.txt`. |
| playerctl | done | Added to `core.txt` in step 11. |
| pamixer | skip | The shell uses wpctl. |
| gum, socat, expac, inxi, xmlstarlet | skip | No Atol script uses them. |
| unzip, whois, inetutils | unzip done, others skip | unzip is in `cli.txt`. |
