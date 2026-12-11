#!/usr/bin/env bash
# Network speed test against Cloudflare's public endpoints, for
# services/SpeedTest.qml. Contacts speed.cloudflare.com only when run.
#
#   speedtest.sh
#
# Prints one JSON object per line, as events happen:
#   {"t":"colo","colo":"POA"}                  datacenter (header "colo:")
#   {"t":"ping","ms":24.1}                     x10, TCP handshake time (1 RTT)
#   {"t":"down","mbps":87.2,"bytes":1000000}   per download chunk
#   {"t":"up","mbps":20.1,"bytes":1000000}     per upload chunk
#   {"t":"done"}
# On failure: {"t":"error","text":"..."} and exit 1.
#
# Download and upload send chunks of growing size (100 kB .. 50 MB, then
# 50 MB again) until the phase took 8 s, skipping a chunk that would not
# finish in time at the measured rate.

set -u
base=https://speed.cloudflare.com
sizes=(100000 1000000 10000000 25000000 50000000)
phase_s=8
# -f: an HTTP error page is not a measurement. --speed-limit/--speed-time:
# a transfer stalled for 5 s (network gone) fails fast instead of waiting
# for --max-time.
curl_opts=(-s -f -o /dev/null --max-time 15 --connect-timeout 5 --speed-limit 1000 --speed-time 5)

tmp=$(mktemp "${XDG_RUNTIME_DIR:-/tmp}/atol-speedtest.XXXXXX") || exit 1
trap 'rm -f "$tmp"' EXIT
trap 'exit 130' INT TERM

fail() {
    printf '{"t":"error","text":"%s"}\n' "$1"
    exit 1
}

now() { echo "$EPOCHREALTIME"; }
elapsed() { awk -v a="$1" -v b="$(now)" 'BEGIN { print b - a }'; }

# Datacenter, and a first check that the server is reachable.
headers=$(curl -s -D - -o /dev/null --max-time 10 --connect-timeout 5 "$base/__down?bytes=0") ||
    fail "No connection to the speed test server"
colo=$(printf '%s\n' "$headers" | tr -d '\r' | awk -F': *' 'tolower($1) == "colo" { print $2; exit }')
printf '{"t":"colo","colo":"%s"}\n' "${colo//[^A-Za-z0-9]/}"

for _ in {1..10}; do
    t=$(curl "${curl_opts[@]}" -w '%{time_namelookup} %{time_connect}' "$base/__down?bytes=0") ||
        fail "No connection to the speed test server"
    awk -v t="$t" 'BEGIN { split(t, a, " "); printf "{\"t\":\"ping\",\"ms\":%.1f}\n", (a[2] - a[1]) * 1000 }'
done

# run_phase <down|up>
run_phase() {
    local kind=$1 start mbps=0 i=0 n out code
    start=$(now)
    while :; do
        n=${sizes[i]}
        # Stop after phase_s, or before a chunk that would not fit in 12 s.
        if ((i > 0)); then
            awk -v e="$(elapsed "$start")" -v m="$mbps" -v n="$n" -v p="$phase_s" \
                'BEGIN { exit !(e >= p || (m > 0 && n * 8 / (m * 1e6) > 12)) }' && break
        fi
        if [[ $kind == down ]]; then
            out=$(curl "${curl_opts[@]}" -w '%{speed_download} %{size_download}' "$base/__down?bytes=$n")
        else
            head -c "$n" /dev/zero >"$tmp"
            out=$(curl "${curl_opts[@]}" -w '%{speed_upload} %{size_upload}' -X POST --data-binary "@$tmp" "$base/__up")
        fi
        code=$?
        # Only a slow but moving link may end a phase early: --max-time hit
        # (28) after a good chunk with at least half of this one sent. A
        # stall, a drop or any other error fails the whole test, so a
        # partial result is never reported.
        if ((code != 0)); then
            if ((code == 28 && i > 0)) && awk -v o="$out" -v n="$n" 'BEGIN { split(o, a, " "); exit !(a[2] >= n / 2) }'; then
                break
            fi
            fail "No connection to the speed test server"
        fi
        mbps=$(awk -v o="$out" 'BEGIN { split(o, a, " "); printf "%.2f", a[1] * 8 / 1e6 }')
        printf '{"t":"%s","mbps":%s,"bytes":%s}\n' "$kind" "$mbps" "$n"
        ((i < ${#sizes[@]} - 1)) && ((i++))
        # The last size repeats: keep i there.
    done
}

run_phase down
run_phase up
echo '{"t":"done"}'
