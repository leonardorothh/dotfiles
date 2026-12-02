# Settings Sound Section Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Sound page in the settings window (devices, balance, mic meter, per-app volume).

**Architecture:** Extend `services/Audio.qml` with device/stream lists and setters from `Quickshell.Services.Pipewire`; new `SoundPage.qml` binds to it.

**Tech Stack:** Quickshell QML, PipeWire. Paths below are under `quickshell/.config/quickshell/`.

**Spec:** `docs/superpowers/specs/2026-12-02-settings-sound-design.md`

## Global Constraints
- Code, comments, commits in English; no hex literals (use `Colors`); tokens from `Appearance`.
- No test framework: verify with `qs log`, `wpctl status`, IPC and screenshots. Commit only when asked.
- Existing `Audio` API (`sink`, `volume`, `muted`, `micVolume`, `changed`, ...) must keep working (OSD, control center use it).

## Review Focus
- No source or sink at all (PipeWire down): page shows an empty state, no errors.
- A device disappears (headset off) while selected: lists update, default falls back, no stale rows.
- Stream without a clean name: fall back to its `name`.
- Mono or single-channel device: balance row disabled.
- Peak monitor must not run when the page is closed.

### Task 1: Audio service extensions
**Files:** Modify `services/Audio.qml`
**Interfaces (produces):** `sinks`, `sources`, `playbackStreams: list<PwNode>`; `setDefaultSink(node)`, `setDefaultSource(node)`; `balance: real` (-1..1), `setBalance(b: real)`; `setNodeVolume(node, v: real)`, `toggleNodeMute(node)`; `displayName(node): string`. IPC target `audio` with `info(): string` (JSON of sinks/sources/streams with name, volume, muted, isDefault) for verification.
- [ ] Add the lists filtered from `Pipewire.nodes.values` (sinks: `isSink && !isStream`; sources: `!isSink && !isStream` with audio; streams: `isSink && isStream` playback) and track them with `PwObjectTracker`.
- [ ] Implement setters; `setBalance` writes `audio.volumes` keeping the louder channel at the current volume.
- [ ] Verify: `qs ipc call audio info` matches `wpctl status`; `qs log` clean.

### Task 2: SoundPage and registration
**Files:** Create `modules/settings/SoundPage.qml`; modify `modules/settings/SettingsWindow.qml` (`sound` ready: true, `soundPage` Component, loader map entry)
**Interfaces (consumes):** Task 1 API; `PwNodePeakMonitor { node: Audio.source; enabled: <page visible> }` for the meter.
- [ ] Output card (device rows: name, default marker, mute toggle, volume slider; balance row with center button), Input card (same plus live level bar), Applications card (rows per stream: name, mute, volume; empty-state text).
- [ ] Verify by screenshots in dark and light; play audio in Spotify/Firefox and see stream rows; speak to see the meter; `qs log` clean.

### Task 3: Docs
- [ ] Add "Settings phase 2a, Sound" entry to `docs/rice-progress.md` (verified / not verified), update `## Next` to Power & battery.
