#!/bin/sh
# Restores a NetworkManager profile's IPv4/DNS settings and reactivates it.
# Run by the systemd user timer that Network.setIpv4() arms, so the revert
# happens even if the shell is gone.
# Usage: net-revert.sh <uuid> <setting> <value> [<setting> <value> ...]
export LC_ALL=C.UTF-8
uuid="$1"
shift
nmcli connection modify uuid "$uuid" "$@" && nmcli --wait 45 connection up uuid "$uuid"
