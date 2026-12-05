# Lock screen password in the island

## Intent
Type the lock password in a Dynamic Island at the top of the lock screen, with the user's picture and real name, instead of the field at the bottom (`pendentes.md` item).

## Approaches
- **A, always-present island, vertical card (chosen by the user).** Strongest morph, large picture. Takes more height.
- B, always-present island, horizontal expansion. Low and leaves the clock alone, but the picture stays small.
- C, island only while typing. Cleaner at rest, but it appears from nowhere instead of morphing.

## Design
- **Rest:** a pill at the island position: lock icon, small round picture, name (`Settings.displayName`: profile name, else the system real name, else the user name).
- **Password:** any key (or a click on the pill) morphs it into a card: large picture, name, password field with the submit arrow. The field keeps keyboard focus in both states, so the first character typed is not lost.
- **Back to rest:** Esc (clears the field), or `Appearance.lock.hideFieldMs` with an empty field.
- **Checking:** the submit icon pulses and the field is read-only.
- **Wrong password:** the island shakes, its outline turns `Colors.red`, and the message, attempt count or faillock countdown shows inside the card. A faillock lockout also shows when the card opens.
- **Accepted:** the island folds back to the pill while the surface fades out.
- **Bottom of the screen:** avatar, name and field are removed. Only the "Press any key to enter password" hint stays, shown at rest. Power buttons are unchanged.
- **Volume, brightness, alerts:** they use the same island shape and take it over from either state. Typing returns to the password card at once. A countdown or critical alert still wins until a key is pressed.
- **Notch mode:** the island follows `BarSettings.notch` through `IslandShape`, as the current lock OSD does.

## Builder's calls
- Date, clock and media card slide down while the card is open, so the card never covers them (screen height 768).
- With several monitors, every surface shows the same state, since the password is already shared.
- Sizes are new tokens in `Appearance.lock`; motion reuses the island's morph curve.

## Constraints
- PAM, `WlSessionLock` and the unlock path in `LockScreen.qml` do not change. Only shared view state may be added there.
- No IPC unlock, no paste into the field, no notification content.
- Colors, fonts and sizes come from `Colors` and `Appearance`.

## Non-goals
- Changing the bar's own island or its polkit/sudo prompt.
- Status icons on the lock.

## Verification
Test in a way that cannot lock the user out (preview of the surface in a normal window with a fake lock object). The real lock with a wrong and a correct password is checked with the user, with the TTY recovery from `design/references/lock/brief.md` at hand. Wrong passwords count toward pam_faillock (3 tries, 10 minutes).
