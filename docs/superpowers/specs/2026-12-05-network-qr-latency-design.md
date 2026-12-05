# Network block, batch 1: Wi-Fi QR code and connection quality

Date: 2026-12-05. Status: implemented, user tests passed.

## The block

Five features inspired by Omarchy (`docs/omarchy-analysis.md`), chosen by the user, in four batches, each with its own design:

1. Wi-Fi QR code and latency (this document).
2. Captive portal, simple version. Always opens the system default browser (user's choice), re-checks every 2 s, closes the window once online. No Tailscale exit node handling.
3. Global DNS through `systemd-resolved` (user's choice), with presets and DNS over TLS.
4. Wi-Fi band lock with rollback on failure, tested on a network that uses one name for 2.4 and 5 GHz.

Not chosen: "restart Wi-Fi / hardware block warning".

## Intent

Share the Wi-Fi with a phone without typing the password, and see at a glance whether a slow network is the router or the internet.

## Wi-Fi QR code

- A QR button on the connected network row and on each saved network row in Settings > Network. Not shown for Enterprise profiles.
- It expands below the row (same pattern as the details view): the QR code, the network name, and the password hidden behind a "Show" button.
- Payload: `WIFI:T:<WPA|SAE|nopass>;S:<ssid>;P:<password>;H:<true if hidden>;;`, with `\ ; , : "` escaped.
- The password is read with `nmcli -s` only while the view is open and dropped when it closes. It never goes into a command line, a log or a file: the payload reaches `qrencode` on stdin and the image is not written to disk.
- The QR code is always dark on white, in every theme, so phones can read it.
- If the password cannot be read, the view says so instead of showing a code without it.

## Connection quality

- A "Connection quality" card under the Wi-Fi card, for the active Wi-Fi or wired connection.
- Shows router latency, internet latency (`1.1.1.1`), packet loss over the last 30 probes, and live download and upload rate.
- One ping per second to each target. Rates come from the interface byte counters in `/sys/class/net/`.
- Measures only while the Network page is visible; every process stops when it closes.
- No gateway or no reply shows "—" and the loss figure, never a stale value.
- Latency is colored from the theme semantic colors (green, yellow, red).

## Approaches

- QR image: `qrencode` text output drawn by QML rectangles (picked: no file holds the password, sharp at any scale) or a PNG/SVG file in the runtime directory (simpler, but writes the password to disk).
- Latency: long-running `ping` processes parsed line by line (picked: steady one-second samples) or one `ping -c 1` per tick (spawns two processes every second).

## Non-goals

Latency history graphs, configurable ping targets, sharing Enterprise networks, bar or island indicators.

## Verification

- Logic tests for payload escaping and ping output parsing.
- On the real machine: scan the code with the phone and join the network; compare latency with `ping`; confirm no `ping` process remains after closing Settings.

## Left to the builder

File split, card layout details, latency color thresholds.
