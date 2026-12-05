# Settings System Page Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Settings > System shows machine info, a 1 s live monitor (CPU, RAM, network, temperatures), storage, and Restart Quickshell / Reload compositor.

**Architecture:** Pure parsers in a `.pragma library` JS file (testable offscreen with `qml6`); singleton `SystemInfo` polls `/proc` + hwmon through `FileView` only while a page owner is registered; `SystemPage.qml` renders cards with two small new components (`Sparkline`, `UsageBar`).

**Tech Stack:** Quickshell 0.3.2 QML, `Quickshell.Io` (`FileView`, `Process`, `IpcHandler`), fastfetch JSON, hyprctl.

**Spec:** `docs/superpowers/specs/2026-12-02-settings-system-design.md`

## Global Constraints
- Nothing polls and no process runs while no page owner is registered.
- No process per 1 s sample; `df` at most every 10 s.
- Colors only from `Colors`, sizes/durations from `Appearance`; no hex literals.
- Units: memory binary (`GiB`/`MiB`), disks decimal (`GB`), network `B/s`, `kB/s`, `MB/s` (decimal).
- A missing sensor hides its row; never print "N/A".
- Code, comments, UI strings in English.

## Review Focus
- First sample after opening: no previous `/proc/stat` / `/proc/net/dev` sample -> rates must be 0, not huge (test in Task 1).
- Counter going backwards (interface removed / renamed, counter reset) -> rate clamps to 0 (test in Task 1).
- hwmon without the expected driver (Intel `coretemp`, no `nvme`) -> cpu falls back to `acpitz`, missing ones null (test in Task 1).
- `df` listing the same device twice (bind mounts, btrfs subvolumes) -> one row (test in Task 1).
- Page closed and reopened quickly / two owners -> polling keeps running until the last owner leaves (verify in Task 2 via IPC).

---

### Task 1: Parsers

**Files:**
- Create: `quickshell/.config/quickshell/services/SystemParse.js` (`.pragma library`)
- Test: `tests/qml/system_parse_test.qml`

**Interfaces:**
- Produces (all pure):
  - `parseCpuStat(text) -> {total: number, idle: number}` (aggregate `cpu ` line; idle = idle + iowait)
  - `cpuUsage(prev, cur) -> number` 0..100; `prev` null or delta total <= 0 -> 0
  - `parseMeminfo(text) -> {total, available, used}` bytes (kB * 1024; used = total - available)
  - `parseNetDev(text) -> {rx, tx}` bytes summed over interfaces except `lo`, `docker*`, `veth*`, `br-*`, `virbr*`
  - `rate(prevBytes, curBytes, seconds) -> number` B/s; null prev, negative delta or seconds <= 0 -> 0
  - `pickTemps(sensors) -> {cpu, gpu, nvme}` where `sensors` = `[{name, label, value}]` (value in °C); cpu: `k10temp` label `Tctl` else first k10temp, else `coretemp` label `Package id 0` else first, else `acpitz`; gpu: `amdgpu`|`i915`|`xe` first; nvme: `nvme` label `Composite` else first; missing -> null
  - `parseDf(text) -> [{source, fstype, size, used, target}]` from `df -B1 --output=source,fstype,size,used,target` (header skipped), deduped by `source` keeping the shortest `target`
  - `formatBytes(n, binary) -> string` ("6.1 GiB" / "128 GB", one decimal under 100, none above)
  - `formatRate(bps) -> string` ("0 B/s", "80 kB/s", "1.2 MB/s")
  - `formatUptime(seconds) -> string` ("3h 12m", "2d 4h", "12m")

- [ ] **Step 1: Write the failing test** `tests/qml/system_parse_test.qml`: an `Item` that imports `"../../quickshell/.config/quickshell/services/SystemParse.js" as P`, runs `check(name, got, want)` (JSON compare, prints `PASS`/`FAIL name: got ... want ...`, counts failures) in `Component.onCompleted`, then `Qt.exit(failures ? 1 : 0)`. Cases:
  - `cpuUsage(null, {total:100, idle:50})` = 0; `cpuUsage({total:100,idle:50},{total:200,idle:125})` = 25; same totals = 0.
  - `parseCpuStat("cpu  10 0 10 70 10 0 0 0 0 0\ncpu0 1 2 3 4 5")` = `{total:100, idle:80}`.
  - `parseMeminfo("MemTotal: 1000 kB\nMemFree: 10 kB\nMemAvailable: 400 kB\n")` = `{total:1024000, available:409600, used:614400}`.
  - `parseNetDev` on a two-header sample with `lo` (rx 999), `wlan0` (rx 100 tx 50), `veth1` (rx 7) -> `{rx:100, tx:50}`.
  - `rate(null, 100, 1)` = 0; `rate(200, 100, 1)` = 0; `rate(100, 1100, 2)` = 500.
  - `pickTemps([{name:"k10temp",label:"Tctl",value:52},{name:"amdgpu",label:"edge",value:45},{name:"nvme",label:"Sensor 1",value:30},{name:"nvme",label:"Composite",value:33}])` = `{cpu:52,gpu:45,nvme:33}`; `pickTemps([{name:"acpitz",label:"",value:40}])` = `{cpu:40,gpu:null,nvme:null}`; `pickTemps([{name:"coretemp",label:"Core 0",value:50},{name:"coretemp",label:"Package id 0",value:55}]).cpu` = 55.
  - `parseDf` with `/dev/nvme0n1p2 ext4 500 100 /` and `/dev/nvme0n1p2 ext4 500 100 /var/lib/docker` -> one row target `/`.
  - `formatBytes(6549825126, true)` = "6.1 GiB"; `formatBytes(128000000000, false)` = "128 GB"; `formatRate(0)` = "0 B/s"; `formatRate(80000)` = "80 kB/s"; `formatRate(1234567)` = "1.2 MB/s"; `formatUptime(11520)` = "3h 12m"; `formatUptime(187200)` = "2d 4h"; `formatUptime(720)` = "12m".

- [ ] **Step 2: Run it, expect failure** — `QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/system_parse_test.qml; echo $?` -> error loading the missing JS, non-zero.
- [ ] **Step 3: Implement `SystemParse.js`** with the signatures above.
- [ ] **Step 4: Run it, expect all PASS and exit 0.**
- [ ] **Step 5: Commit** `feat(quickshell): add system info parsers`.

### Task 2: SystemInfo service

**Files:**
- Create: `quickshell/.config/quickshell/services/SystemInfo.qml` (`pragma Singleton`)

**Interfaces:**
- Consumes: Task 1 functions.
- Produces:
  - `monitor(on: bool, owner: QtObject)` — same owner-list pattern as `Network.scan` (`services/Network.qml:84-90`); `readonly property bool active`.
  - Static (filled by `refreshStatic()`, called when `active` turns true): `os` (prettyName), `host` (Host family, else name), `kernel` (release), `cpuName`, `cpuCores`, `cpuThreads`, `cpuMaxGhz`, `gpus: [string]`, `memTotal`, `bootTime: Date`, `qsVersion` ("0.3.2" from `qs --version`), `hyprVersion` (`hyprctl version -j` `.version`), `staticReady: bool`.
  - Live: `cpuUsage`, `memUsed`, `memTotal`, `rxRate`, `txRate`, `temps {cpu, gpu, nvme}`, `cpuHistory: [number]`, `rxHistory`, `txHistory` (60 samples max), `disks` (Task 1 `parseDf` rows), `uptime` (seconds, from `bootTime`).
  - IPC target `system`: `info(): string` (JSON of static + live), `monitor(on: string)` (IPC owner, for testing).

- [ ] **Step 1: Implement.** fastfetch argv `["fastfetch","--format","json","-s","os:host:kernel:uptime:cpu:gpu:memory"]`. hwmon discovered once per activation with one `Process` (`sh -c` over `/sys/class/hwmon/hwmon*/temp*_input`, printing `name\tlabel\tpath`), then each path read by a `FileView` per sensor (`Instantiator` or a `Repeater`-less `Variants` over the list) on each tick; value / 1000. `/proc` files via `FileView` with `reload()` per tick (`blockLoading: true` is acceptable for /proc). Timer 1000 ms `running: active`; df `Process` every 10th tick and on activation.
- [ ] **Step 2: Verify activation/deactivation via IPC.** `qs ipc call system monitor true; sleep 3; qs ipc call system info` -> cpuUsage > 0, memUsed > 0, temps.cpu number, disks has `/`, cpuHistory length >= 2. `qs ipc call system monitor false; sleep 2; pgrep -fa fastfetch` empty and two `info` calls 2 s apart show identical cpuHistory length.
- [ ] **Step 3: Cross-check** memTotal vs `free -b`, disk `/` vs `df -B1 /`, temps.cpu vs `sensors k10temp-*` (within 3 °C).
- [ ] **Step 4: `qs log` clean. Commit** `feat(quickshell): add SystemInfo service`.

### Task 3: Components

**Files:**
- Create: `quickshell/.config/quickshell/components/Sparkline.qml`, `components/UsageBar.qml`

**Interfaces:**
- `Sparkline { property var values; property var values2 /* optional second series */; property real max /* 0 = auto */; property color color; property color color2 }` — Canvas, line + soft fill, repaint on change, implicit 80x20.
- `UsageBar { property real fraction /* 0..1 */; property real warnAt: 0.9 }` — rounded track `Colors.alpha(Colors.foreground, 0.08)`, fill `Colors.primary`, `Colors.red` when `fraction >= warnAt`, width animates with `Appearance` duration; implicit height 6.

- [ ] **Step 1: Implement both.** - [ ] **Step 2:** verified visually in Task 4. Commit with Task 4.

### Task 4: SystemPage + window wiring

**Files:**
- Create: `quickshell/.config/quickshell/modules/settings/SystemPage.qml`
- Modify: `modules/settings/SettingsWindow.qml` (section `system` `ready: true`; add `system: systemPage` to the sourceComponent map and a `Component { id: systemPage; SystemPage {} }`)

**Interfaces:** Consumes `SystemInfo`, `Sparkline`, `UsageBar`, `SettingsCard`, `SettingRow`, `PillButton`.

- [ ] **Step 1: Page.** `Component.onCompleted`/`onVisibleChanged` -> `SystemInfo.monitor(visible, root)`; `Component.onDestruction` -> `monitor(false, root)`. Cards in order: Overview (header line `os · host`, rows Kernel, Uptime, Processor `name · Nc/Tt · max GHz`, Graphics (one row per GPU), Memory total, Quickshell, Hyprland); Live (CPU: `NN %` + Sparkline + temp; Memory: `used / total` + UsageBar; Network: `↓ rate  ↑ rate` + Sparkline two series; Graphics temp row and Storage temp row only when non-null); Storage (per disk: target, fstype small muted, `used / size`, UsageBar); Shell (Restart Quickshell with inline confirm "Restart now? / Cancel", Reload compositor); then a muted "Coming later: updates, installed packages, startup apps, user services" line.
- [ ] **Step 2: Actions.** Restart: `Quickshell.execDetached(["sh","-c","sleep 0.3; qs -d"])` then `Qt.quit()` (verify `Quickshell.execDetached` exists in 0.3.2 docs/types first; fallback `systemd-run --user --collect sh -c 'pkill -x qs; sleep 0.5; qs -d'`). Reload: `Process` `hyprctl reload`, then `hyprctl configerrors`; result text under the row: "Reloaded" or the first error line, cleared after 5 s.
- [ ] **Step 3: Verify.** `stow -R quickshell`; `qs ipc call settings open system`; screenshot with `grim` (check active workspace first); `qs log` clean; scroll screenshot via `qs ipc call settingsView scroll 400`; restart action via the same command line run by hand (`qs` comes back, one instance: `pgrep -cx qs` = 1); reload action via its argv.
- [ ] **Step 4: Update `docs/rice-progress.md`** (Done entry + gotchas found) and brief phase 6 line; commit `feat(quickshell): add System settings page`.
