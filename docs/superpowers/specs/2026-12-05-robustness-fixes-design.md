# Robustness fixes (design)

Source: `docs/omarchy-analysis.md`, section 6. Status: approved and implemented (2026-12-05).

## Intent
Fix small failures that make the shell unreliable, found by comparing it with Omarchy v4.6.0. None of them depends on the still undecided system defaults.

## Goals and changes

1. **Bluetooth off survives a reboot.** The toggle moves the rfkill soft block, which `systemd-rfkill` restores at boot. Off: block only the `hci*` switches (blocking the platform switch, `ideapad_bluetooth` here, can remove the adapter). On: unblock all Bluetooth switches, then power the adapter if it did not come up. No sudo (`/dev/rfkill` is writable by the session user).
2. **A stranded session lock is taken back.** When the shell starts unlocked, it asks `hyprctl -j monitors` whether `solitaryBlockedBy` contains `LOCK`. If so, and no other locker (hyprlock or another shell instance) is alive, it locks again so the password field returns. If the answer cannot be read yet (no workspace on the monitor), retry for a short time.
3. **Auto-repeat cannot type a password.** The lock password field ignores auto-repeated key events, except Backspace and Delete.
4. **`nmcli` output is not translated.** Every call the shell or its scripts parse runs with `LC_ALL=C.UTF-8` (not plain `C`, so non-ASCII network names stay intact). This includes `nmcli monitor`.
5. **Locking returns to the first keyboard layout.**

## Non-goals
- Faillock limits stay as they are (3 attempts, 10 minutes). Decided by the user.
- No supervisor that restarts a dead shell. Fix 2 acts only when the shell starts again, by itself or by hand (`qs -d` from a TTY).
- Nothing from the config separation work.

## Approaches
- Bluetooth: rfkill soft block (chosen: persisted by the system, no state of our own) or saving the state in our settings and reapplying it at shell start (the adapter would be on between boot and login, and other tools would disagree with our file).

## Verification
- Pure logic (rfkill list parsing, lock state parsing) in `*Logic.js` with tests, following the repo pattern.
- Live: shell log clean; toggle Bluetooth and read `rfkill list`; connect and list networks with a Portuguese `LANG`, including a non-ASCII name if one is available; switch layout, lock, unlock.
- By the user: reboot with Bluetooth off; hold a key while the locked screen wakes; kill the shell while locked, only with a TTY ready (`Ctrl+Alt+F3`), then start it again.

## Left to the builder
Script or inline command for rfkill, where the stranded-lock check lives, retry timing.
