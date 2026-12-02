# Settings: Sound section (phase 2a)

## Intent
The user wants to manage audio from the settings window: choose output and input devices, per-device volume and mute, balance, live microphone level, and volume per application. They will test with a Bluetooth headset, so a newly connected output must appear and be selectable.

## Goals
- Output and input device lists with the default marked, click to make default, volume slider and mute per device.
- Balance (left/right) for the default output, with a center button.
- Live microphone level meter (no recording), running only while the page is open.
- Per-application volume and mute for active playback streams (Spotify, Firefox, ...).

## Non-goals
- Recording and playing back a mic sample, EQ, routing, profile (HDMI/analog) switching, per-app output routing.
- Saving anything: audio state lives in PipeWire, not in `Settings`.

## Approaches
1. **Quickshell.Services.Pipewire only (chosen).** `Pipewire.nodes` filtered by `isSink`/`isStream`, `preferredDefaultAudioSink/Source` to set defaults, `PwNodeAudio.volumes` for balance, `PwNodePeakMonitor` for the level. No external tools; live updates when a device appears.
2. `wpctl`/`pactl` via Process. Rejected: polling, parsing, no live events.

## Design
- `services/Audio.qml` gains: `sinks`, `sources`, `playbackStreams` (lists of PwNode, from `Pipewire.nodes.values`), `setDefaultSink(node)`, `setDefaultSource(node)`, `balance` (-1..1 from the sink's channel volumes), `setBalance(b)`, `setNodeVolume(node, v)`, `toggleNodeMute(node)`, `displayName(node)` (description > nickname > name; for streams the application name). All nodes shown are bound with `PwObjectTracker`.
- `modules/settings/SoundPage.qml`: cards Output (devices, balance row), Input (devices, level meter row), Applications (stream list, empty state text). Applies at once, no save bar. Reuses `SettingsCard`, `SettingRow`, `StepSlider`, `Toggle`.
- Section registered as ready in `SettingsWindow.qml`.

## Left to the builder
Meter smoothing and visual style, device row layout, how to hide monitor/virtual nodes (e.g. skip nodes whose `name` ends in `.monitor` or `isStream`).

## Verification
`wpctl status` agrees with the page; change default and volumes through the page's backing functions via a temporary IPC; mic meter moves when speaking; stream rows follow Spotify/Firefox starting and stopping; Bluetooth headset appears as an output (needs the user to put it in pairing mode). Not verifiable here: clicks.
