# Settings layers, batch 2: defaults files, sparse writing, migrations

Spec: `docs/superpowers/specs/2026-12-05-settings-layers-design.md`. Branch: `feat/settings-layers`.

## Design

- `services/SettingsDomain.qml` replaces `SettingsFile.qml` + `JsonAdapter`. A domain declares its
  keys as typed properties with no values. Values come from `~/.config/rice/defaults/<domain>.json`
  (read at creation with `blockLoading`, watched) merged with the user file (watched). Assigning a
  property writes the user file with only the keys that differ from the default; user keys the
  defaults do not know are kept; a broken user file is never written.
- Nested groups (`network.proxy`) are `QtObject` properties and merge key by key. `var` values
  (lists, free maps) are compared and written whole.
- Pure rules in `services/SettingsLogic.js` (`effective`, `sparse`, `equal`), tested in qml6.
- `hyprland`, `capture` (`SparseSettingsFile`) and `input` stay as they are: already sparse.
- Defaults values leave QML: `Look` draft and `resetDefaults()` of Look/Bar/Dock read
  `Settings.defaultsOf(domain)`.
- Migrations: `rice/.config/rice/migrations/<unix time>-<name>.sh`, run by
  `scripts/run-migrations.sh` (on shell start after the legacy split, and after a system update).
  Marker per migration in `~/.local/state/rice/migrations/`; the runner stops at the first failure
  and leaves no marker for it. The first migration backs up `settings/` and prunes user values
  equal to the default.

## Tasks

1. `SettingsLogic.js` + `tests/qml/settings_logic_test.qml`.
2. `SettingsDomain.qml` + `tests/scripts/settings_domain_test.sh` (defaults, override, sparse
   write, reset to default removes the key, unknown key kept, broken file kept, live default edit).
3. Defaults files for profile, weather, idle, theme, appearance, wallpaper, power, network,
   shortcuts, notifications, bar, dock (displays exists). `Settings.qml` moves to `SettingsDomain`.
4. Look/Bar/Dock defaults from the files. Lua `with_defaults` lists the new domains it reads.
5. Migrations runner, first migration, `tests/migrations_test.sh`; hooked into `Settings.qml` and
   `system-update.sh`.
6. Verify on the machine: user files pruned (backup present), shell log clean, a setting change
   writes one key, editing a defaults file changes the running shell, `hyprctl configerrors` empty.
7. Docs: rice skill, `docs/rice-progress.md`.
