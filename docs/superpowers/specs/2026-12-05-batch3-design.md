# Batch 3: small fixes

## Intent

Four items from the user's pending list: a system update that does not take
over the screen, a more readable command in the password prompt, a lighter
tray hover and a translucent (blurred) notch.

Non-goals: package lists or progress bars on the Updates card, unattended AUR
builds, automatic updates.

## 1. Background system update

Approaches considered:

- **A (chosen):** repositories and Flatpak update in the background; AUR
  updates are only announced and run in a terminal, so PKGBUILDs can be read.
- B: everything in the background, AUR included. Rejected: builds unreviewed
  PKGBUILDs.

Flow of Settings > System > Update:

1. Notification "Update started".
2. `sudo -A pacman -Syu --noconfirm`, password asked by the island through
   `scripts/askpass.sh`.
3. `flatpak update -y --noninteractive`, when Flatpak is installed.
4. `yay -Qua`, when yay is installed.
5. Final notification: success; success with "AUR updates pending" and an
   action that opens a terminal with `yay -Sua`; or failure with an action
   that opens a terminal with the current interactive flow.
6. The shell checks for updates again.

`--noconfirm` takes pacman's default answers: a package conflict aborts the
run (reported as a failure), but a package **replacement is accepted** and the
first provider is picked.

The script runs detached, so a shell restart does not kill it. A lock file in
`$XDG_RUNTIME_DIR` allows one run at a time; the card shows "Updating…" with
the button disabled while it is held. Output goes to
`~/.cache/rice/system-update.log`. A cancelled password prompt is a failure
(and counts for faillock).

Tests: extend `tests/scripts/system_update_test.sh` with stand-in tools. No
real update is run during testing.

## 2. Password prompt details

The command under "Details" uses JetBrainsMono Nerd Font Mono **bold**, at the
normal body size (one step up from small). The password dots get slightly
smaller.

## 3. Tray hover

No background on hover or press. The icon grows slightly on hover and shrinks
on press. The tinted background stays only while the item's menu is open.

## 4. Notch opacity

"Own opacity" and "Bar opacity" in Settings > Bar & Dock also work in notch
mode. Off: the notch stays opaque, as today. On: the notch uses the chosen
value (30 to 100 %), blurred by the existing `rice-bar` layer rule. This also
covers the other shapes drawn with `IslandShape` (fullscreen popups, lock
OSD).
