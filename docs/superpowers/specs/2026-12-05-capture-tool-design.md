# Capture tool: screenshots and screen recording

From `pendentes.md`: a simple screenshot and screen recording tool of our own.
Size: project.

## Intent

Quick screenshots and quick recordings from one place that looks like the rest
of the shell. Recording must adapt to the monitor and hardware of whatever
computer the rice runs on.

## Goals

- One overlay for screenshots and recordings: region, window or whole screen,
  on a frozen picture of the screen.
- Recording with system sound and microphone, each switched on or off.
- Nothing specific to this machine: output, resolution, refresh rate and
  encoder are detected at run time.
- While recording, the island shows the elapsed time and can stop it.

Non-goals: replay buffer, our own annotation editor (satty stays), OCR, color
picker, GIF export, webcam, per-application audio, a Settings page.

Anti-goals: a recording the user does not know is running; a recording lost or
corrupted by a shell reload; the microphone recorded without being switched on;
a heavy CPU load while recording on hardware that has an encoder.

## Constraints

- Quickshell for the UI, Hyprland Lua for binds, tunables in the settings store.
- `grim` takes pictures, `gpu-screen-recorder` records (installed, 6.2.1),
  `satty` edits.
- On this machine (checked): AMD Radeon 610M, H.264 and HEVC in hardware,
  `gsr-kms-server` has `cap_sys_admin`, output eDP-1 1366x768 at 60 Hz.
- Must fit in 768 px of height.

## Approaches

- **A. Own overlay in Quickshell (chosen by the user).** Matches the shell and
  puts both jobs in one place. Selection, window highlight and scaling are ours
  to get right.
- B. Panel in the island, selection by `slurp`. Much less code, but two visual
  styles and no frozen screen.
- C. Keybinds only. Fastest, but not really a tool, and sound is awkward to switch.

Backend: **`gpu-screen-recorder`** over `wf-recorder`. It encodes on the GPU,
picks a codec by itself, can fall back to the CPU and can pause. `wf-recorder`
would need our own hardware detection.

## Design

### Overlay

```
+------------- frozen screen ---------------+
|        + - - - - - - - - +                |
|        |  selection      |  640 x 360     |
|        + - - - - - - - - +                |
|  [Shot|Record]  Region Window Screen      |
|                 System sound   Microphone |
+-------------------------------------------+
```

- One overlay per monitor, dimmed outside the selection, size label next to it.
- Region: drag. Window: hover highlights, click picks (visible windows only).
  Screen: click on the monitor.
- Screenshot is taken as soon as the selection is released or clicked.
  Recording starts the same way.
- Sound toggles show only in Record. Their state is remembered. First use:
  system sound on, microphone off.
- Keys: Esc cancels, Tab switches Shot/Record, 1/2/3 pick the mode, Enter takes
  the whole focused screen.
- The saved screenshot is the frozen picture, without the cursor and without
  any part of the overlay.

### Keys

| Keys | Action |
|------|--------|
| Print | overlay, Shot, Region |
| Shift + Print | overlay, Shot, Region, opens in satty |
| Super + Print | overlay, Shot, Window |
| Ctrl + Print | whole focused screen at once, no overlay |
| Super + Shift + R | overlay in Record; while recording, stops |

All go through `lib/binds.lua`, so they can be changed in Settings. The three
existing screenshot ids are kept. Ctrl + Print and Super + Shift + R are not
used by `config/binds.lua`.

### Screenshots

Saved to `~/Pictures/Screenshots/%Y-%m-%d_%H-%M-%S.png` and copied to the
clipboard. A notification shows a thumbnail with an **Edit** action (satty).

### Recording

- Saved to `~/Videos/Recordings/%Y-%m-%d_%H-%M-%S.mp4`.
- Frame rate follows the monitor refresh, capped at 60. Codec H.264 for
  compatibility, hardware first, CPU fallback. Cursor included.
- Sound: default output and/or default input, mixed into one track. Both off
  records no audio. The choice is fixed once recording starts.
- Window mode records the rectangle the window occupies at the start; it does
  not follow the window if it moves.
- Quality, chosen in the overlay and remembered: Normal (recorder defaults),
  High (`ultra`, full color range; the default) and Max (constant bitrate that
  follows size and frame rate). Added after the first version.
- One recording at a time. The recorder outlives a shell reload, and the shell
  picks it up again (state in `$XDG_RUNTIME_DIR`).
- Stopping sends SIGINT so the file is closed properly. Locking the session or
  suspending stops the recording.
- When it ends, a notification offers **Open** and **Show folder**. If the
  recorder fails, the notification says why.

### Island indicator

A segment in the pill: red dot and elapsed time. Left click stops, right click
pauses and resumes (the dot turns grey and the timer holds). Always shown while
recording, whatever Settings > Bar & Dock hides.

### Settings

`rice/.config/rice/defaults/capture.json`: both folders, maximum frame rate,
the two sound toggles, the recording quality. User changes go to the usual sparse file.

### Dependencies

`gpu-screen-recorder`, `grim`, `satty`, `wl-clipboard`. A missing one produces
a notification naming the package. `hyprshot` and `slurp` are no longer used;
they are not uninstalled.

## Testing

Logic (selection geometry, scale conversion, recorder arguments, timer) in a
`.js` file with `qml6` tests. On the real machine: each mode for both jobs, each
sound combination checked with `ffprobe`, stop, pause, reload during a
recording, lock during a recording. Multiple monitors and fractional scale
cannot be verified properly with one screen; report that.

## Left to the builder

File layout (`modules/capture/`, `services/Capture.qml`), how the freeze is
made, cropping method, animation details within `Appearance`.
