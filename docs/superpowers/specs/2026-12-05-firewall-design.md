# Firewall screen in Settings > Network

Status: approved by the user on 2026-12-05.

## Intent
Basic day-to-day protection, mainly on public Wi-Fi. One very simple screen on
top of `ufw`. Advanced users can import their own exceptions.

## Goals
- Turn the firewall on and off; it stays that way after a reboot.
- A few ready-made exceptions, all off by default.
- Import extra exceptions from a file.

## Non-goals and anti-goals
- No per-network profiles and no manual port form (the latter can be added later).
- No import of raw `ufw` rules, `user.rules` or scripts.
- The screen must never delete or rewrite rules it did not create.

## Current state (2026-12-05)
- `ufw` 0.36.2 installed, disabled; incoming DROP, outgoing ACCEPT.
- `nftables.service` is disabled and stays unused.
- `/etc/ufw/ufw.conf`, `user.rules` and `user6.rules` are world readable.
- `ufw` itself already accepts mDNS (5353/udp) and SSDP (1900/udp) multicast.

## Approaches
- A (chosen): on/off plus a few exceptions. Simple; an exception that is on
  applies on every network.
- B: A plus trusted networks. Needs a root service reacting to network changes,
  and filtering by local IP range is unreliable.
- C: A plus a port manager. More technical than the user wants.

Import format: `ufw` application profiles (chosen; ports only, easy to
validate). Rejected: a list of `ufw` rules (must parse and validate commands run
as root) and replacing `/etc/ufw` (a bad file can open or break everything).

## Design

```
Firewall                                   [ON]
Incoming connections blocked, outgoing allowed

Allow other devices to connect
Exceptions apply on every network, public ones included.
  Spotify Connect          57621/tcp, 57621/udp        [off]
  LocalSend                53317/tcp, 53317/udp        [off]
  SSH                      22/tcp                      [off]
  Dev server (imported)    5173,8000/tcp      [remove] [off]
                                               [Import…]
Other rules: 2 (managed from the terminal)
```

- A card in Settings > Network.
- State is read from the files in `/etc/ufw`, so showing it asks no password.
- Each change runs as root through `pkexec` (the island asks the password),
  with one prompt per action. Turning on also enables `ufw.service`.
- Turning on keeps the default policies as they are (today: incoming blocked,
  outgoing allowed). The screen reports the real policy; if incoming is not
  blocked, it says so as a warning.
- Rules made by the screen carry a `ufw` comment that identifies the exception.
  Every other rule is only counted under "Other rules".
- Exception switches also work while the firewall is off.
- SSH only opens the port; it does not start `sshd`.
- Without `ufw` installed the card says so and offers nothing else.

### Import
- File in `ufw` application profile format:
  ```ini
  [Dev server]
  title=Dev server
  description=Vite and local API
  ports=5173,8000/tcp
  ```
- Picked with `zenity`/`kdialog`, or a typed path, as in the wallpaper page.
- Only ports (1-65535), ranges, lists, `tcp`/`udp` and `|` are accepted. One
  invalid block rejects the whole file, with the reason.
- Imported exceptions are stored in the user's rice settings, not in `/etc`.
  They arrive switched off, and the ports are always visible before switching on.
- Removing one that is on first closes its ports.
- Importing a name that already exists replaces it, after closing it if on.
- The text of an imported file is never run through a shell.

## Added after the review (asked by the user, 2026-12-05)
- Turning off also disables `ufw.service`.
- Where only root can read the rule files (not Arch), the card asks for the
  password to show them; each change brings the new state with the same prompt.
- IPv4 and IPv6 copies are followed separately; with `IPV6=no` the IPv6 rules
  are ignored. A family that belongs to another rule is never deleted.
- A multi-rule add that fails takes back what it added.
- Rows say when another rule blocks, already allows or also opens their ports.
- A typed path may start with `~`. Names differing only by accent keep both.

## Left to the builder
File-level structure, parsing, tests, wording of errors.

## Verification
Parsing and state reading get tests with fixture files, without root. Turning
the firewall on and off and one exception are checked on the real machine, with
the user typing the password.

## Out of scope
Omarchy networking features (later, separate designs).
