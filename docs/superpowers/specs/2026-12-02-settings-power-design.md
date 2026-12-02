# Settings: Power & battery section (phase 2b)

## Intent
The user wants to see battery state, pick the power profile, set idle timeouts and choose what the lid and the power button do, from the settings window, applied at once and without root.

## Goals
- Battery card: charge, status, time left, health (current vs design capacity), cycle count. Hidden on machines without a battery.
- Power profile (Saver / Balanced / Performance, existing `Power.setProfile`).
- Idle timeouts: lock, screen off, suspend (`Settings.idle`, already applied by `Idle`).
- Lid close action and power button action, each: nothing, lock, screen off, suspend, power off. Lid has separate choices on battery and on AC.
- Brightness: if an ambient light sensor exists show "Automatic brightness"; otherwise show "Dim before screen off" (dim after N minutes of idle to a chosen percentage, restore on activity).

## Non-goals
- Editing `/etc/systemd/logind.conf` or anything needing root (approach B rejected).
- Charge limit (the battery has no `charge_control_end_threshold`), per-source timeouts.

## Approaches
1. **Shell takes over lid and power key with a logind inhibitor (chosen).** `systemd-inhibit --what=handle-lid-switch:handle-power-key sleep infinity` held by the shell (released automatically if it dies, so logind's defaults return). Hyprland binds `switch:on/off:Lid Switch` and `XF86PowerOff` call `qs ipc call power ...`; the shell runs the configured action.
2. `pkexec` + `logind.conf.d`. Rejected by the user: password per change, restart of logind, still no shell logic.

## Design
- `Settings.power`: `lidBattery` and `lidAc` (default `suspend`), `powerButton` (default `suspend`, a ruling: logind's default is power off on a single press), `autoBrightness` (false), `dimMinutes` (0 = off, default 0), `dimPercent` (default 20).
- `services/PowerButtons.qml`: holds the inhibitor, IPC target `power` (`lid(state: string)` with `closed|open`, `button()`), runs actions through `Session` (`lock`, `screensOff`, `suspend`, `poweroff`); lid open turns screens on.
- `services/Brightness.qml`: `hasLightSensor` (an `in_illuminance*` file under `/sys/bus/iio/devices`), auto mode polling lux and mapping it to a level, `dim(percent)` / `undim()` remembering the previous level.
- `services/Idle.qml`: a fourth `IdleMonitor` for dim, enabled when `dimMinutes > 0` and there is no light sensor in use.
- `services/Power.qml`: `health` (UPower `healthPercentage`), `cycles` (sysfs `cycle_count`).
- Hyprland Lua binds in `config/binds.lua`; `modules/settings/PowerPage.qml`; section registered ready.

## Left to the builder
Lux to brightness curve, battery card layout, timeout option labels.

## Verification
IPC `power lid closed|open` and `power button` with each action on a safe choice first (screen off), `hyprctl binds` shows the new binds and `hyprctl configerrors` is clean, `systemd-inhibit --list` shows the inhibitor, dim via IPC. Not verifiable here: a real lid close, the light sensor (none).
