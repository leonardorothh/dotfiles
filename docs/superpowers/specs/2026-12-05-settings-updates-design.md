# Settings > System: updates (short design, approved 2026-12-05)

## Intent
See whether any update is pending and start the update from Settings. No package names, no counts.

## Goals / non-goals
- Goal: one "Updates" card on the System page with a state line, a Check button and an Update button.
- Not wanted: package cleanup, login apps, user services, notifications, a bar icon, background or automatic updates.
- Anti-goal: reporting "up to date" when a source could not be checked.

## Constraints
- UI strings in English. Colors, fonts and spacing from `Colors` / `Appearance`, existing components.
- No sudo from the shell: the user confirms and types the password in the terminal.

## Approaches
1. Check on demand with the tools of each source. **Chosen.**
2. `pacman -Qu` only: stale without a database sync.
3. Background timer: costs network and RAM for something not asked for.

## Design
- Sources: `checkupdates` (repositories; exit 2 means none), `yay -Qua` (AUR; exit 1 with no output means none), `flatpak remote-ls --updates` (Flatpak). A missing tool means that source is skipped.
- States: "Checking…", "Updates available" (the sources listed below, e.g. "System · AUR"), "System is up to date", "Could not check". Updates found in one source win over a failure in another; a failure with no updates found is "Could not check", never "up to date".
- Checks run when the page opens, on Check, and when the update terminal closes.
- Update (enabled only when updates are available): opens kitty running a script that does `yay -Syu` then `flatpak update`, then waits for Enter.
- Remove the page footer "Coming later: updates, installed packages, startup apps and user services."

## Left to the builder
File layout, timeouts, wording of descriptions, tests of the parsing and state rules.
