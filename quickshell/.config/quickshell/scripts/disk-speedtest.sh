#!/bin/bash
# Live disk read and write speed (Settings > System > Disk speed).
# Adapted from Omarchy (bin/omarchy-disk-speedtest, MIT license, (c) David
# Heinemeier Hansson).
#
#   disk-speedtest.sh [folder]      default: $XDG_CACHE_HOME or ~/.cache
#
# Prints "disk <model>", then "read <MB/s>" and "write <MB/s>" once a second
# and once more with each phase's average. Reads go through O_DIRECT and the
# rate is taken from the kernel's I/O counters of the disk behind the folder.
# The scratch files are unlinked as soon as they are open: nothing is left
# behind, not even after a kill.
# Exit: 2 bad folder, 3 no disk behind it, 4 not enough space, 5 no direct
# I/O there, 1 a phase failed.
# Test hooks: DISK_PHASE (seconds per phase), DISK_FILE_MB, DISK_JOBS.
set -e
export LC_ALL=C

target=${1:-${XDG_CACHE_HOME:-$HOME/.cache}}
phase_seconds=${DISK_PHASE:-8}
parallel=${DISK_JOBS:-4}
chunk_mb=4
file_mb=${DISK_FILE_MB:-256}

mkdir -p "$target" 2>/dev/null || true
[[ -d $target ]] || { echo "not a folder: $target" >&2; exit 2; }

workers=()
sleeper=
pending=
chunk_fd=
fds=()

stop_workers() {
    local pid
    for pid in "${workers[@]}"; do
        pkill -TERM -P "$pid" 2>/dev/null || true
        kill "$pid" 2>/dev/null || true
        pkill -TERM -P "$pid" 2>/dev/null || true
    done
    for pid in "${workers[@]}"; do
        wait "$pid" 2>/dev/null || true
    done
    workers=()
}

alive() {
    local pid count=0
    for pid in "${workers[@]}"; do
        kill -0 "$pid" 2>/dev/null && count=$((count + 1))
    done
    echo "$count"
}

cleanup() {
    trap '' TERM INT
    [[ -z $pending ]] || rm -f "$pending"
    if [[ -n $sleeper ]]; then
        kill "$sleeper" 2>/dev/null || true
        wait "$sleeper" 2>/dev/null || true
    fi
    stop_workers
}
trap cleanup EXIT
trap 'exit 143' TERM INT HUP

rate() {
    awk -v v="$1" 'BEGIN { if (v <= 0) print "0.0"; else if (v < 10) printf "%.1f\n", v; else printf "%.0f\n", v }'
}

source_dev=$(findmnt -no SOURCE --target "$target" 2>/dev/null)
source_dev=${source_dev%%\[*} # btrfs subvolume: /dev/sda2[/@home]
[[ $source_dev == /dev/* ]] || { echo "no disk behind $target" >&2; exit 3; }
dev=$(readlink -f "$source_dev")
dev=${dev##*/}
[[ -r /sys/class/block/$dev/stat ]] || { echo "no I/O statistics for $dev" >&2; exit 3; }

free_mb=$(df --output=avail -m "$target" | tail -1 | tr -d ' ')
((free_mb >= parallel * file_mb * 2)) || { echo "need $((parallel * file_mb * 2)) MB free on $target" >&2; exit 4; }

# The physical disk, through dm-crypt/LVM and the partition table.
disk=$dev
while slave=$(ls "/sys/class/block/$disk/slaves" 2>/dev/null | head -1); [[ -n $slave ]]; do
    disk=$slave
done
if [[ -f /sys/class/block/$disk/partition ]]; then
    parent=$(readlink -f "/sys/class/block/$disk")
    parent=${parent%/*}
    disk=${parent##*/}
fi
model=$(lsblk -dno MODEL "/dev/$disk" 2>/dev/null | sed 's/^ *//; s/ *$//')
echo "disk ${model:-$disk}"

# Incompressible data, staged in RAM so that reading it costs nothing.
pending=$(mktemp /dev/shm/atol-disk-speed-XXXXXX)
exec {chunk_fd}<>"$pending"
rm -f "$pending"
pending=

for ((i = 0; i < parallel; i++)); do
    pending=$(mktemp "$target/disk-speed-XXXXXX.dat")
    chattr +C "$pending" 2>/dev/null || true # btrfs: no copy on write
    exec {fd}<>"$pending"
    rm -f "$pending"
    pending=
    fds+=("$fd")
done

dd if=/dev/urandom of="/proc/$$/fd/$chunk_fd" bs=${chunk_mb}M count=$((file_mb / chunk_mb)) iflag=fullblock conv=notrunc status=none &
workers+=("$!")
wait "${workers[0]}"
workers=()

# Workers loop only while this script lives.
write_worker() {
    while kill -0 $$ 2>/dev/null; do
        dd if="/proc/$$/fd/$chunk_fd" of="/proc/$$/fd/$1" bs=${chunk_mb}M oflag=direct conv=notrunc status=none 2>/dev/null || return
    done
}
read_worker() {
    while kill -0 $$ 2>/dev/null; do
        dd if="/proc/$$/fd/$1" of=/dev/null bs=${chunk_mb}M iflag=direct status=none 2>/dev/null || return
    done
}

sectors() {
    local -a stats
    read -r -a stats <"/sys/class/block/$dev/stat"
    if [[ $1 == read ]]; then echo "${stats[2]}"; else echo "${stats[6]}"; fi
}

per_second() { # before after start end
    awk -v b="$1" -v a="$2" -v s="$3" -v e="$4" 'BEGIN { t = e - s; if (t <= 0 || a < b) print 0; else print (a - b) * 512 / 1000000 / t }'
}

run_phase() {
    local phase=$1 fd before after now last deadline samples=0 first_sectors first_time
    for fd in "${fds[@]}"; do
        "${phase}_worker" "$fd" 2>/dev/null &
        workers+=("$!")
    done
    before=$(sectors "$phase")
    last=$EPOCHREALTIME
    deadline=$((SECONDS + phase_seconds))
    while ((SECONDS < deadline && $(alive) > 0)); do
        sleep 1 &
        sleeper=$!
        wait "$sleeper" || true
        sleeper=
        after=$(sectors "$phase")
        now=$EPOCHREALTIME
        echo "$phase $(rate "$(per_second "$before" "$after" "$last" "$now")")"
        samples=$((samples + 1))
        # The first second is warm-up: the average starts after it.
        if ((samples == 1)); then
            first_sectors=$after
            first_time=$now
        fi
        before=$after
        last=$now
    done
    # A worker gone before the deadline means dd failed (full disk, error).
    local running
    running=$(alive)
    stop_workers
    ((running == parallel)) || { echo "disk $phase test failed" >&2; exit 1; }
    if ((samples > 1)); then
        echo "$phase $(rate "$(per_second "$first_sectors" "$after" "$first_time" "$last")")"
    fi
}

# Reading goes first, so its data is written before anything is measured.
for fd in "${fds[@]}"; do
    dd if="/proc/$$/fd/$chunk_fd" of="/proc/$$/fd/$fd" bs=${chunk_mb}M oflag=direct conv=notrunc status=none 2>/dev/null &
    workers+=("$!")
done
staged=1
for pid in "${workers[@]}"; do
    wait "$pid" || staged=0
done
workers=()
((staged)) && [[ -s /proc/$$/fd/${fds[0]} ]] || { echo "no direct I/O on $target" >&2; exit 5; }

run_phase read
run_phase write
