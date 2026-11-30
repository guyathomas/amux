#!/usr/bin/env bash
# Runs one challenge judge and stops it when its event log goes quiet or it runs too long.
#
# Usage: run-judge.sh codex|agy REPO BRIEF OUT LOG
#
# OUT gets the final answer and is empty unless the judge exited 0. LOG gets the event
# stream as it arrives. Exit status: 124 at the overall limit, 125 when LOG went quiet,
# 126 when some of the judge's processes could not be stopped, otherwise the judge's own.
# Except for 126, returns only once the judge and every process seen below it are gone.
# Processes are listed once a second, so one that leaves the judge's group and loses its
# parent between two listings is missed; macOS has no containment that would catch it.

set -u -o pipefail

[[ $# -eq 5 ]] || { echo "usage: run-judge.sh codex|agy REPO BRIEF OUT LOG" >&2; exit 2; }
judge=$1 repo=$2 brief=$3 out=$4 log=$5
quiet=${JUDGE_QUIET:-600} max=${JUDGE_MAX:-1800} grace=${JUDGE_GRACE:-10}

run_codex() {
    set +m
    exec codex exec --skip-git-repo-check -s read-only -C "$repo" --json -o "$out" - < "$brief"
}

run_agy() {
    local prompt git_dir
    set +m
    prompt=$(cat "$brief") || exit
    cd "$repo" || exit
    git_dir=$(git rev-parse --path-format=absolute --git-common-dir) || exit
    exec agy --mode plan --sandbox \
        --settings '{"toolPermission":"proceed-in-sandbox","enableTerminalSandbox":true}' \
        --effort medium --print-timeout "$((max + 60))s" --output-format stream-json \
        --add-dir "$git_dir" -p "$prompt" < /dev/null
}

case $judge in codex|agy) ;; *) echo "unknown judge: $judge" >&2; exit 2 ;; esac

ps -eo pid=,ppid=,pgid=,stat= > /dev/null || { echo "$judge: cannot list processes with ps" >&2; exit 2; }

# Updates $tree: the judge's live processes. It must run while the judge does, because a
# child that left the judge's group can only be traced to it until its parent exits.
# Pids that are gone are dropped, so a reused pid is not mistaken for one of them.
track() {
    local list
    list=$(ps -eo pid=,ppid=,pgid=,stat=) || return 0
    tree=$(awk -v root="$pid" -v known="$tree" '
        { parent[$1] = $2; group[$1] = $3; state[$1] = $4 }
        END {
            seen[root] = 1
            n = split(known, k, " "); for (i = 1; i <= n; i++) if (k[i] in parent) seen[k[i]] = 1
            for (p in parent) if (group[p] == root) seen[p] = 1
            do { more = 0
                for (p in parent) if (!(p in seen) && (parent[p] in seen)) { seen[p] = 1; more = 1 }
            } while (more)
            for (p in parent) if ((p in seen) && state[p] !~ /^Z/) printf "%s ", p
        }' <<< "$list")
}

# Signals everything in $tree until it is empty or the grace period ends.
signal_until_gone() {
    local deadline=$((SECONDS + grace))
    track
    while [[ -n $tree ]]; do
        kill "-$1" $tree 2>/dev/null
        (( SECONDS < deadline )) || return 1
        sleep 0.2
        track
    done
}

stop() {
    signal_until_gone TERM || signal_until_gone KILL && return
    echo "$judge: could not stop processes: $tree" >&2
    return 1
}

: > "$out"; : > "$log"
set -m  # gives the judge its own process group
"run_$judge" > "$log" &
pid=$!
set +m
tree= size=0 changed=$SECONDS start=$SECONDS longest=0 rc=
trap 'rc=143; stop || rc=126; : > "$out"; exit "$rc"' TERM INT HUP
track

while kill -0 "$pid" 2>/dev/null; do
    sleep 1
    track
    now=$(( $(wc -c < "$log") ))
    gap=$((SECONDS - changed))
    (( gap > longest )) && longest=$gap
    if (( now != size )); then size=$now changed=$SECONDS gap=0; fi
    kill -0 "$pid" 2>/dev/null || break
    if (( SECONDS - start >= max )); then
        echo "$judge: stopped at the ${max}s limit" >&2; rc=124
    elif (( gap >= quiet )); then
        echo "$judge: stopped after ${quiet}s with no new output" >&2; rc=125
    fi
    [[ -z $rc ]] || break
done

if [[ -z $rc ]]; then wait "$pid"; rc=$?; fi
stop || rc=126  # after a normal exit, this is whatever the judge left running
echo "$judge: exit $rc after $((SECONDS - start))s, longest gap in the log ${longest}s" >&2

if [[ $rc -ne 0 ]]; then : > "$out"; exit "$rc"; fi
if [[ $judge == agy ]]; then
    jq -rs '[.[]|select(.event=="result")]|last|select(.result.status=="SUCCESS")|.result.response' "$log" > "$out"
fi
