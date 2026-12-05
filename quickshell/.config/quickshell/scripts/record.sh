#!/bin/sh
# record.sh run <output> -- <recorder args...> | stop | pause | status | poll
# Supervises one recording, detached from the shell so that a shell reload
# does not end it (services/Capture.qml reads it back through `poll`).
#
# $XDG_RUNTIME_DIR/rice-recording/
#   state   pid, started, pausedAt, pausedTotal, output (one per line)
#   log     recorder output
#   result  exit code and output, written when the recorder ends
dir="${XDG_RUNTIME_DIR:?}/rice-recording"
recorder=${RICE_RECORDER:-gpu-screen-recorder}

load() {
    [ -r "$dir/state" ] || return 1
    { read -r pid; read -r started; read -r paused_at; read -r paused_total; IFS= read -r output; } < "$dir/state"
}

# The loaded pid runs the recorder of the loaded output.
alive() {
    [ -n "$pid" ] && tr '\0' '\n' 2>/dev/null < "/proc/$pid/cmdline" | grep -qxF -- "$output"
}

# A supervisor (`run`) holds the lock for as long as its recorder lives.
supervised() {
    ! flock -n "$dir/lock" true 2>/dev/null
}

# recording | paused | idle. A dead or reused pid with no supervisor is idle:
# the cmdline alone reads empty while the recorder is being exec'ed.
status() {
    if load; then
        if alive || supervised; then
            [ "$paused_at" -gt 0 ] && echo paused || echo recording
            return
        fi
        rm -f "$dir/state"
    fi
    echo idle
}

save() {
    printf '%s\n%s\n%s\n%s\n%s\n' "$pid" "$started" "$paused_at" "$paused_total" "$output" > "$dir/state.new"
    mv "$dir/state.new" "$dir/state"
}

case $1 in
run)
    out=$2
    shift 3
    mkdir -p "$dir" || exit 1
    exec 9>> "$dir/lock"
    # Waits out a status probe; a running recording keeps the lock.
    flock -w 1 9 || exit 2
    # A recorder that outlived its supervisor.
    load && alive && exit 2
    rm -f "$dir/result" "$dir/state"
    refuse() {
        echo "$1" > "$dir/log"
        printf '1\n%s\n' "$out" > "$dir/result"
        exit 1
    }
    command -v "$recorder" > /dev/null 2>&1 || refuse "Install the $recorder package"
    folder=$(dirname "$out")
    mkdir -p "$folder" 2>/dev/null || refuse "Cannot create the folder $folder"
    # Never over an earlier recording of the same second.
    if [ -e "$out" ]; then
        old=$out stem=${out%.*} n=2
        while [ -e "$stem-$n.${old##*.}" ]; do n=$((n + 1)); done
        out=$stem-$n.${old##*.}
        count=$#
        while [ "$count" -gt 0 ]; do
            arg=$1
            shift
            [ "$arg" = "$old" ] && arg=$out
            set -- "$@" "$arg"
            count=$((count - 1))
        done
    fi
    # The recorder stays in the foreground, with SIGINT restored: it is how
    # it is told to close the file.
    sh -c 'dir=$1 out=$2; shift 2; printf "%s\n%s\n0\n0\n%s\n" "$$" "$(date +%s)" "$out" > "$dir/state"; exec env --default-signal=INT "$@"' \
        sh "$dir" "$out" "$recorder" "$@" > "$dir/log" 2>&1 9>&-
    code=$?
    [ "$code" = 0 ] && [ ! -s "$out" ] && code=1
    printf '%s\n%s\n' "$code" "$out" > "$dir/result.new"
    rm -f "$dir/state"
    mv "$dir/result.new" "$dir/result"
    ;;
stop)
    [ "$(status)" != idle ] && load && kill -INT "$pid"
    ;;
pause)
    [ "$(status)" != idle ] && load || exit 1
    kill -USR2 "$pid" || exit 1
    now=$(date +%s)
    if [ "$paused_at" -gt 0 ]; then
        paused_total=$((paused_total + now - paused_at))
        paused_at=0
    else
        paused_at=$now
    fi
    save
    ;;
status)
    status
    ;;
poll)
    # Status; then "started pausedAt pausedTotal" while recording, or once
    # "result <code> <output>" and the last log line after it ended.
    s=$(status)
    echo "$s"
    if [ "$s" != idle ]; then
        load && echo "$started $paused_at $paused_total"
    elif mv "$dir/result" "$dir/result.read" 2>/dev/null; then
        { read -r code; IFS= read -r out; } < "$dir/result.read"
        echo "result $code $out"
        grep -v '^[[:space:]]*$' "$dir/log" 2>/dev/null | tail -n 1
        rm -f "$dir/result.read"
    fi
    ;;
*)
    echo "usage: record.sh run <output> -- <args> | stop | pause | status | poll" >&2
    exit 64
    ;;
esac
