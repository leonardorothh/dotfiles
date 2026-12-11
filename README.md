<picture>
  <source media="(prefers-color-scheme: light)" srcset="assets/logo/atol-lockup-light.svg">
  <img src="assets/logo/atol-lockup.svg" alt="Atol Shell" width="360">
</picture>

A desktop shell for Arch Linux built on **Hyprland** (Lua configuration) and **Quickshell**,
with colors generated from the wallpaper by **matugen**.

## What it does

- **Island bar:** media, notifications, volume and brightness, password prompts, dashboard.
- **Launcher:** apps, calculator, clipboard history, emoji.
- **Settings app:** appearance, windows, bar and dock, wallpaper, displays, sound, power,
  keyboard and mouse, network, Bluetooth, notifications, date and time, user, system.
- **Network:** Wi-Fi (including WPA Enterprise), wired, VPN, proxy, DNS, firewall, SSH,
  speed test, QR sharing, captive portals.
- **Screens:** a profile per set of monitors, projection popup, clamshell.
- **Lock screen**, screensaver, screenshot and screen recording tools.
- **Updates** with a package list backup, optional Timeshift snapshot and reboot notice.
- Interface in English, Portuguese and Spanish.

## Install

There is no installer yet, and a clean install has not been tested end to end.

```sh
git clone <this repository> ~/dotfiles
cd ~/dotfiles
sudo pacman -S --needed $(grep -vh '^#' packages/core.txt packages/cli.txt)
stow bat btop cava fastfetch fd fish fontconfig fzf gtk hypr kitty matugen qt quickshell rice ripgrep tealdeer git lazygit tmux nvim
# Docker starts on first use
sudo systemctl enable --now docker.socket
```

To run `docker` without `sudo`, add your user to the `docker` group and log in again:
`sudo usermod -aG docker $USER`. Members of that group have root access. Ports published by
containers are not filtered by `ufw`.

`packages/optional.txt` lists what each extra feature needs. `tools/system-tweaks.sh` shows
(and, with `--apply`, makes) a few optional changes under `/etc`.

## Layout

| Folder | Content |
|---|---|
| `quickshell/` | The shell: `services/` (state and system access), `modules/` (windows), `components/` |
| `hypr/` | Hyprland configuration in Lua |
| `rice/` | Default settings, themes, wallpapers, cursors, migrations |
| `matugen/` | Color templates |
| `tests/` | Automated tests: `bash tests/run-all.sh` |
| `docs/` | Shortcuts (`atalhos.md`), maintenance, designs |
| `omarchy-analysis/` | Comparison with Omarchy |

Your own settings are stored in `~/.config/rice/settings/`, on top of the versioned defaults.

## Controlling it from a script

Every service answers over IPC, for example `qs ipc call network info` or
`qs ipc call screensaver start`. `qs ipc show` lists them all.
