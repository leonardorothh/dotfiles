# Network block, batch 4: Wi-Fi band lock

Date: 2026-12-05. Status: implemented, user tests passed.

## Intent

Keep the current network on the band the user wants when the system picks a worse one, without ever being left offline by that choice.

## Behaviour

- A selector under the connected network in Settings > Network: Automatic / 2.4 GHz / 5 GHz / 6 GHz. Only bands the network name answers on are offered (the current one is always included), and the selector shows only with two or more bands or an existing lock.
- The band in use is shown next to it.
- A lock is `802-11-wireless.band` on the profile (`bg`, `a`, `6GHz`, empty for Automatic). BSSIDs are not pinned.
- Changing it reconnects; the connection drops for a few seconds. No password prompt.
- A saved network that is locked but not connected offers only "back to Automatic" in its row, without reconnecting.

## Rollback (user's choice: automatic, checked)

- A script, run as a transient user service so it finishes even if the shell reloads, saves the old value, notes whether the router answered ping, applies the new one and reactivates the profile.
- Success needs: the activation completes, the interface is on the requested band, it has an IP address and, if the router answered ping before, it answers again.
- Added after review (approved): success also needs this profile to be the one on the adapter; a router that ignores ping must at least stay in the neighbour table. If the user picks another network meanwhile, only the setting is restored. Network controls are disabled during a change.
- Otherwise the old value is restored, the profile reactivated (retried, then any connection NetworkManager can bring up), and a notification says so. Interrupting the script does the same. A restore that fails is reported as such.
- One change at a time. The selector is disabled while one runs and while an IP settings revert is pending.

## Approaches

Checked automatic revert in a detached script (picked); revert only when reconnecting fails (leaves a band that connects but does not work); confirm within 20 s (needs a click on every change).

## Limits

- Power loss during the change leaves the new lock on the profile.
- A lock stays saved: if the router stops offering that band, the network will not connect until it is set back to Automatic.

## Non-goals

Pinning an access point, automatic band choice by signal, island or bar controls.

## Verification

- Script tests with stand-in `nmcli`, `ip`, `ping` and `notify-send`, covering success, every failure and interruption.
- On the real machine, on `1B83_Fibra` (2.4 and 5 GHz): lock 5 GHz, back to 2.4, Automatic, and one forced failure to watch the revert.

## Left to the builder

File split, timeouts, test names.
