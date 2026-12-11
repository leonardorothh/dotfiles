<picture>
  <source media="(prefers-color-scheme: light)" srcset="assets/logo/atol-lockup-light.svg">
  <img src="assets/logo/atol-lockup.svg" alt="Atol Shell" width="360">
</picture>

A desktop shell for Arch Linux built on **Hyprland** (Lua configuration) and **Quickshell**,
with colors generated from the wallpaper by **matugen**.

## What it does

- **Island bar:** media, notifications, volume and brightness, password prompts, dashboard.
- **Launcher:** apps, calculator, clipboard history, emoji, and a searchable menu of actions
  (toggles, capture, power, reminders, conversions).
- **Settings app:** network, Bluetooth, appearance, wallpaper, bar and dock, windows, displays,
  sound, keyboard and mouse, shortcuts, power, notifications, apps, user, date and time, system.
  The search takes you to the setting itself.
- **Shortcuts on screen** (`SUPER+K`): every bind in force, grouped.
- **Network:** Wi-Fi (including WPA Enterprise), wired, VPN, proxy, DNS, firewall, SSH,
  speed test, QR sharing, captive portals.
- **Screens:** a profile per set of monitors, projection popup, clamshell, workspaces 1-10 on
  each monitor.
- **Lock screen**, screensaver, screenshot and screen recording (with a webcam picture), OCR and
  QR reading from the screen.
- **Extras:** web apps, default apps, reminders, world clock, battery history, disk speed test,
  per-area restore of the defaults.
- **Updates** with a package list backup, optional Timeshift snapshot and reboot notice.
- Interface in English, Portuguese and Spanish.

## Install

Start from an Arch system that already boots, with a user in sudoers and a network connection
(what `archinstall` leaves behind). The installer has not been tested end to end on a clean
machine yet.

```sh
sudo pacman -S --needed git
git clone <this repository> ~/dotfiles
cd ~/dotfiles
sh install.sh --dry-run   # only shows what it would do
sh install.sh
```

It installs the packages in `packages/`, links the configs with stow and enables the services.
Everything else is a question: optional features, Obsidian and VS Code, the login screen, the
boot splash, the backup kernel and the changes under `/etc`. Files it would replace are moved to
`~/.local/state/atol/install-backup/`. Running it again is safe.

Members of the `docker` group have root access, and ports published by containers are not
filtered by `ufw`.

`docs/hardware.md` covers fixes for specific hardware. `packages/optional.txt` lists what each extra feature needs. `tools/system-tweaks.sh` shows
(and, with `--apply`, makes) a few optional changes under `/etc`.

## Terminal kit

`packages/cli.txt` comes with the system, along with fish, starship and btop. The tools use the
terminal's 16 colors, so they follow the wallpaper and theme.

| Area | What you get |
|---|---|
| Terminal | kitty: `Ctrl+Shift+Enter` splits, `Ctrl+Shift+T` opens a tab, `Alt+1`..`9` switches tabs |
| Shell | fish with a starship prompt, git abbreviations (`gs`, `ga`, `gc`) and `up` to update |
| Navigation | `cd` learns your folders (zoxide). `Ctrl+R` history, `Ctrl+T` files, `Alt+C` folders (fzf) |
| Files | `ls` is eza, `cat` is bat, search with `fd` and `rg` |
| Help and disk | `man` in color, short examples with `tldr`, disk usage with `dua i` |
| Sessions | tmux with prefix `Ctrl+Space` (`Ctrl+B` also works). `t` attaches to the main session |
| Git and containers | lazygit (`lg`), GitHub CLI (`gh`), Docker and lazydocker |
| Editor | Neovim, small config. Leader is `Space`; press it and wait to see the keys |

Neovim downloads its two plugins on the first start. Its language servers are optional: each one
turns on when installed (see `packages/optional.txt`).

## Layout

| Folder | Content |
|---|---|
| `quickshell/` | The shell: `services/` (state and system access), `modules/` (windows), `components/` |
| `hypr/` | Hyprland configuration in Lua |
| `atol/` | Default settings, themes, wallpapers, cursors, migrations |
| `matugen/` | Color templates |
| `tests/` | Automated tests: `bash tests/run-all.sh` |
| `docs/` | Shortcuts (`atalhos.md`), maintenance, designs |
| `omarchy-analysis/` | Comparison with Omarchy |

Your own settings are stored in `~/.config/atol/settings/`, on top of the versioned defaults.

## Your own additions

Read last, never in git: `~/.config/atol/user/hyprland.lua` and `kitty.conf`. Scripts in
`~/.config/atol/hooks/<event>` or `<event>.d/` run on `theme-set`, `wallpaper-set`,
`battery-low` and `post-update`.

## Controlling it from a script

The `atol` command covers the common things (`atol help`). Every service also answers over IPC, for example `qs ipc call network info` or
`qs ipc call screensaver start`. `qs ipc show` lists them all.
