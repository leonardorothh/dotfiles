# Wired network in the island and in Settings

Approved by the user on 2026-12-05 (option A).

## Intent
With a cable (tested with iPhone USB tethering, needs `usbmuxd`) the shell must
show that the machine is online through it.

## Observed before the change
- Island tile with Wi-Fi on and a cable shows the SSID, although traffic uses the cable.
- Island tile with Wi-Fi off and a cable shows "Wi-Fi / Off".
- Settings > Network > Ethernet shows the interface name, no IP, DNS or details,
  and sits below the Wi-Fi lists.

## Approaches
- A (chosen): the Wi-Fi tile adapts. No new space needed on a 768 px screen.
- B: a separate Ethernet tile. Clearer, but adds a seventh tile and a row.
- C: only change the status text. Smallest, but keeps the Wi-Fi-off icon.

## Design
- Island tile, when a wired connection is the route in use: Ethernet icon, title
  "Ethernet", status "Connected", or "Connected · Wi-Fi off" when Wi-Fi is off;
  " · VPN" is kept. Click still toggles Wi-Fi and the highlight still means
  "Wi-Fi on". Without a wired connection the tile is unchanged.
- Settings: the Ethernet card moves to the top while a wired device is connected.
  One row per wired device, with the connection name (not the interface name) and
  the IP address. A details button opens the existing IP/DNS view and editor,
  with the same automatic revert as Wi-Fi.
- With several wired devices the connected one wins.

## Constraints
- UI strings in English, colors from `Colors`, no font files.
- Testing runs over mobile data: no speed tests.

## Left to the builder
How the route in use is detected, and file-level structure.

## Out of scope
Firewall and the Omarchy networking features (next blocks, separate designs).
