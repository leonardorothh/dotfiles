# Settings: Date & Time page

## Intent
The user can set the time zone, automatic or manual time, the shell's clock
format and the regional formats of other apps from Settings, without a
terminal. Item from `pendentes.md` ("seção de data e hora nas configurações").

## Decisions (user, 2026-12-06)
- Own page `Date & Time` in the sidebar, next to System.
- The 12/24-hour switch moves here from Bar & Dock (with a migration).
- Scope: time zone, automatic / manual time, clock format, regional formats.
- No automatic time zone (no IP lookup).
- Region changes only other apps (`LC_*` in `~/.config/locale.conf`). The
  shell keeps `Config.locale` (`en_US`) for its own dates.
- Clock options: 12/24 h, plus a preset for the bar's short date.

## Goals
1. **Time zone**: shows the current zone and its UTC offset; a searchable list
   from `timedatectl list-timezones` (match on the name with `_` read as a
   space, case and accents ignored); choosing one runs
   `timedatectl set-timezone <zone>`.
2. **Automatic time**: switch bound to NTP (`timedatectl set-ntp true|false`),
   with "Synchronized" / "Not synchronized" from `NTPSynchronized`.
   With NTP off, date and time fields plus a Set button run
   `timedatectl set-time "YYYY-MM-DD HH:MM:SS"`; with NTP on they are hidden.
3. **Clock**: 24-hour switch; short date preset for the bar pill:
   `ddd d` (Sun 6, default), `d MMM` (6 Dec), `MMM d` (Dec 6), `dd/MM`
   (06/12), `MM/dd` (12/06). The dashboard and lock long date stay as they are.
4. **Regional formats**: one Region choice that writes `LC_TIME`,
   `LC_NUMERIC`, `LC_MONETARY`, `LC_MEASUREMENT` and `LC_PAPER` to
   `~/.config/locale.conf` (keeps any other line there; `LANG` untouched).
   A preview line shows a sample date, number and amount in that region
   (`Qt.locale(<region>)`). "Same as language" removes those keys. A region
   whose locale is not generated (`locale -a`) is generated first: one
   `pkexec` run uncomments it in `/etc/locale.gen` and runs `locale-gen`.
   Hint: "Applies to apps opened after the next login."

## Non-goals
- Shell language and translated date names (the separate "idiomas" item).
- Automatic time zone, NTP server choice, RTC in local time.
- First day of the week option (the calendar keeps its current rule).

## Anti-goals
- Polling: read `timedatectl show` when the page opens and after each change.
- Root without a prompt: every system change goes through polkit
  (`timedatectl` asks timedated; the island is the agent) or `pkexec`.

## Data
- New settings domain `datetime` (`rice/.config/rice/defaults/datetime.json`):
  `clock24h` (false), `shortDate` ("ddd d"). Typed properties in
  `Settings.qml`, no values in QML.
- Migration `<time>-clock24h-to-datetime.sh`: moves a user
  `bar.clock24h` to `datetime.clock24h` (backup first, skip a file that does
  not parse). `bar.json` defaults and `BarLogic` keys lose `clock24h`.
- Time zone, NTP and region are system or file state read live, never stored
  in the settings domain.

## Pieces
- `services/DateTime.qml`: reads `timedatectl show` (Timezone, NTP,
  NTPSynchronized), zone list (once, lazily), generated and supported locales
  (`locale -a`, `/usr/share/i18n/SUPPORTED`, UTF-8 only), the region from
  `~/.config/locale.conf`; actions setZone / setNtp / setTime / setRegion with
  `busy` and `lastError`.
- `services/DateTimeLogic.js`: pure parsing and formatting (show output, zone
  search, locale lists, locale.conf rewrite, preset list, offset text).
- `services/Time.qml`: `Time.clock24h` and `dateShort` from the new domain.
- `modules/settings/DateTimePage.qml`: cards Time zone, Date and time, Clock,
  Regional formats. Bar & Dock loses its 24-hour row.
- Sidebar entry `datetime` (icon clock, keywords: time, date, timezone, clock,
  region, format, ntp; aliases data, hora, fuso, relógio, região).

## Tests
- `tests/qml/datetime_logic_test.qml`: parsing, search, locale.conf rewrite
  (keeps unrelated lines, removes keys for "Same as language"), presets.
- `tests/migrations_test.sh`: new case for the clock24h move.
- `tests/scripts/datetime_locale_test.sh` (fake `pkexec`, temp locale.gen):
  the generate script uncomments exactly one line.

## Verify on the machine
- Settings > Date & Time opens; zone list searchable; changing the zone
  (password in the island) updates the bar clock without a shell restart
  (check: glibc re-reads `/etc/localtime`; if Qt caches the zone, restart
  the `SystemClock` or tell the user).
- NTP off, set time, NTP on again (restore real time).
- 24 h and date preset change the pill live; old `bar.clock24h` migrated.
- Region pt_BR: locale generated, `~/.config/locale.conf` written; after a
  new login `locale` shows the LC_* keys.
- `qs log` clean, tests pass.
