# Settings phase 6a: System (overview + live monitor)

## Intent
The user opens Settings > System to see at a glance how the machine is doing:
what it is, how busy it is, how hot, how full. Read-only, plus two shell
actions. Updates, installed packages, startup apps and user services are
deferred to a later phase (the user said "deixe pra depois").

## Goals
- Overview: distro, kernel, uptime, host model, CPU, GPU, total RAM,
  Quickshell and Hyprland versions.
- Live (1 s): CPU usage % with sparkline and CPU temperature; RAM used/total
  with a bar; network down/up rate with sparkline; GPU and NVMe temperature
  when present.
- Storage: one row per real mounted filesystem (used/total + bar).
- Shell actions: Restart Quickshell, Reload compositor.

## Non-goals
- Updates, packages, startup apps, user services (later phase).
- Per-core CPU, per-process lists, big graphs (user accepted the compact layout).
- Historical data beyond the page's open time.

## Anti-goals
- Any cost when the page is closed: no polling, no processes.
- One process per sample.

## Approaches
- **A (picked): read `/proc` and `/sys` in the shell.** Static info once from
  `fastfetch --format json` + `hyprctl version -j` + `qs --version`; live data
  from `FileView` reads of `/proc/stat`, `/proc/meminfo`, `/proc/net/dev`,
  hwmon `temp*_input`, plus `df` every 10 s for storage. Polling only while
  the page is visible. Follows the `Brightness` sysfs pattern.
- B: helper script emitting JSON lines. Extra long-lived process for little gain.
- C: `fastfetch` + `sensors -j` in a loop. Two processes per second and no
  CPU usage or network rate. Rejected.

## Design
Service `services/SystemInfo.qml` (singleton):
- `active` counter like `Network.scan(on, owner)`: `monitor(on, owner)`; the
  page calls it on visible/destroyed. Timer 1 s runs only while owners > 0.
- Static (`refreshStatic()`, once per page open): `os`, `kernel`, `host`,
  `cpu` (name, cores/threads, max GHz), `gpus` (names), `memTotal`,
  `qsVersion`, `hyprVersion`, `bootTime` (uptime computed from it, so it ticks).
- Live: `cpuUsage` (delta of the aggregate `cpu` line), `memUsed`/`memTotal`
  (MemTotal - MemAvailable), `rxRate`/`txRate` (sum of non-`lo`, non-virtual
  interfaces: skip `lo`, `docker*`, `veth*`, `br-*`, `virbr*`), `temps`
  {cpu, gpu, nvme} from hwmon by `name` (`k10temp`/`coretemp` -> cpu Tctl/
  Package, `amdgpu`/`i915`/`xe` -> gpu, `nvme` -> first sensor (Composite));
  `acpitz` fallback for cpu. Histories: last 60 samples of cpu and rx/tx.
  hwmon paths discovered once (`hwmonN` numbers change across boots).
- Storage: `df -B1 --output=source,fstype,size,used,target -x tmpfs -x devtmpfs
  -x efivarfs -x overlay -x squashfs` every 10 s while active; dedupe by source.
- IPC `system info` (JSON of static + live snapshot) for verification.

Page `modules/settings/SystemPage.qml`, cards:
1. Overview: distro + host line, then rows Kernel, Uptime, Processor, Graphics,
   Memory, Quickshell, Hyprland.
2. Live: CPU row (percent, sparkline, temp), Memory row (used/total + bar),
   Network row (down/up + sparkline of both), Temperatures row(s) for gpu/nvme
   when present. Missing sensor = row hidden, never "N/A".
3. Storage: per filesystem mount point, fstype, used/total, bar (warning color
   above 90 %).
4. Shell: Restart Quickshell (`qs -d` detached via a transient
   `systemd-run --user` or `setsid` after `pkill -x qs`, since the shell
   kills itself; confirm inline first), Reload compositor (`hyprctl reload`,
   then show `hyprctl configerrors` result inline: "Reloaded" or the error).

Section entry in `SettingsWindow.qml`: `ready: true`; keywords trimmed to what
exists (drop Updates, Installed packages, Startup apps, User services until
built, or keep them with the "soon" mark: builder's call: keep them listed
under a "Coming later" note on the page).

Components: a small `Sparkline` (Canvas or Shape, primary color, no axes)
and a `UsageBar`, reused by all rows. Colors only from `Colors`; sizes from
`Appearance`.

## Constraints
- Screen 1366x768; page scrolls inside the 900x600 window.
- Animations follow `Appearance` durations (0 when off).
- Units: binary for memory (GiB), decimal for disks (GB, like df -H and
  fastfetch), network in B/s with kB/MB steps.

## Left to the builder
- Sparkline drawing method, exact row layout, number formatting helpers.
- Whether static info refreshes when the page reopens (default: yes, cheap).
