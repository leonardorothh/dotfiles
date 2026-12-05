# Network block, batch 2: captive portal, simple version

Date: 2026-12-05. Status: implemented, pending a real portal network.

## Intent

Signing in to a network with a login page: one click opens it, and the window goes away by itself once the internet works.

## Behaviour

- "Open" on the "Sign-in required" row of Settings > Network (shown while NetworkManager reports a portal) opens `http://ping.archlinux.org/nm-check.txt` in the system default browser, always (user's choice). The portal redirects that plain HTTP request to its login page.
- It opens in its own window, floating, centered, 900x700 (fits the 768 px screen). Chromium-based browsers use app mode (`--app=`); Firefox-based ones use `--new-window`.
- While the window exists, `nmcli networking connectivity check` runs every 2 s. On `full`, the window closes and a notification says the sign-in worked.
- Closing the window by hand ends the watch.
- Only the window opened by this action is ever closed. If it cannot be identified (unknown browser, no new window within 10 s), the page stays open, nothing is closed and the watch ends when the connection is `full`, or after 10 minutes.
- A second click while a watch is running focuses the existing window.

## Approaches

- Own window in the default browser, identified as the new Hyprland client of that browser (picked: can be floated and closed safely).
- Plain `xdg-open`: works with any browser, but usually opens a tab, which cannot be floated or closed.
- A web view of our own (not picked: ignores the default browser).

## Non-goals

Tailscale exit node handling, opening automatically without a click, island or bar indicators.

## Verification

- Script tests with fake `nmcli`, `hyprctl` and browser commands.
- On the real machine: run the flow with a fake "still on the portal" check, confirm the window floats and closes. A real portal network is needed for the final confirmation, which may stay pending.

## Left to the builder

Script layout and how the browser family is detected.
