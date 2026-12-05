# Network block, batch 3: global DNS

Date: 2026-12-05. Status: implemented, tested on the real machine.

## Intent

Pick one DNS for every network, encrypted when possible, without breaking name resolution or Tailscale.

## Current state

`systemd-resolved` is disabled, `/etc/resolv.conf` is written by Tailscale (`100.100.100.100`), the tailnet imposes no resolvers, and the only DNS setting in the shell is per connection.

## Behaviour

- A "DNS" card in Settings > Network: Automatic (the network's own), Cloudflare, Google, Quad9, Custom (one or two server addresses, optional TLS server name).
- DNS over TLS is opportunistic (user's choice): encrypted when the server answers on port 853, plain otherwise. No selector.
- First change from the current state: enables and starts `systemd-resolved`, saves the existing `/etc/resolv.conf`, links it to the resolved stub, and makes NetworkManager and `tailscaled` pick that up. The connection drops for a few seconds; the card says so before applying.
- A preset writes `/etc/systemd/resolved.conf.d/50-rice-dns.conf` with the servers, `Domains=~.` and `DNSOverTLS=opportunistic`. Automatic removes that file and keeps `resolved`.
- While a preset is active, per-connection custom DNS is not used. The card says so, and warns that sign-in portals may need Automatic.
- "Restore original setup" removes the drop-in, puts the saved `resolv.conf` back, returns `resolved` to its earlier enabled state and restarts the same services.
- Each action is one `pkexec` prompt.

## Safety

- The root script applies the change, then resolves a test name. On failure it reverts to the state before this action, in the same run, so the revert does not depend on the shell or on a second password.
- With no network connection, nothing is changed.
- Exception (approved after review): Automatic is kept even when the test name does not resolve, as long as the network brought a DNS server, so it stays reachable behind a sign-in portal. Presets and Restore still revert.
- One change at a time (lock file); an interrupted or half-finished run is completed or reverted.
- Server addresses and TLS names are validated before the script runs and again inside it.
- Files not written by the rice are never edited; only `resolv.conf` is replaced, after being saved.

## Approaches

`systemd-resolved` (picked by the user), NetworkManager global DNS (no DNS over TLS, loses `.ts.net` names with Tailscale), writing every connection profile (no DNS over TLS, new networks do not inherit).

## Non-goals

DNSSEC settings, strict DNS over TLS, per-network presets, automatic switch to Automatic on portals.

## Verification

- Script tests against a fake root directory and stand-in `systemctl`, `resolvectl` and `nmcli`, including every failure and revert path.
- On the real machine, with the user typing the password: apply Cloudflare, check `resolvectl status`, a normal name and a `.ts.net` name, switch to Automatic, then Restore and compare with today's state.

## Left to the builder

File split, card layout, test name.
