#!/usr/bin/env bash
# Tests for skills/challenge/run-judge.sh, with fake codex and agy commands.
set -uo pipefail
cd "$(dirname "$0")/.."
script="$PWD/skills/challenge/run-judge.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin" "$tmp/repo"
git -C "$tmp/repo" init -q
echo "the brief" > "$tmp/brief"

cat > "$tmp/bin/codex" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$FAKE_DIR/args"
echo $$ > "$FAKE_DIR/judge"
cat > "$FAKE_DIR/stdin"
out=; while [[ $# -gt 0 ]]; do [[ $1 == -o ]] && out=$2; shift; done
case $FAKE_MODE in
    ok)      echo '{"type":"turn.started"}'; echo "VERDICT: APPROVE" > "$out" ;;
    fail)    echo "VERDICT: APPROVE" > "$out"; exit 42 ;;
    orphan)  perl -MPOSIX -e 'POSIX::setsid(); exec "sleep", "60"' & echo $! > "$FAKE_DIR/child"
             sleep 3; echo "VERDICT: APPROVE" > "$out" ;;
    quiet)   echo "VERDICT: APPROVE" > "$out"; sleep 60 & echo $! > "$FAKE_DIR/child"; wait ;;
    escaped) perl -MPOSIX -e 'POSIX::setsid(); exec "sleep", "60"' & echo $! > "$FAKE_DIR/child"; wait ;;
    busy)    while :; do echo '{"type":"item.started"}'; sleep 0.5; done ;;
    slow)    for _ in 1 2 3 4 5 6; do echo '{"type":"item.started"}'; sleep 1; done
             echo "VERDICT: APPROVE" > "$out" ;;
    stubborn) trap '' TERM; while :; do sleep 1; done ;;
esac
FAKE
cat > "$tmp/bin/agy" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$FAKE_DIR/args"
pwd -P > "$FAKE_DIR/pwd"
case $FAKE_MODE in
    ok)   echo '{"event":"result","result":{"status":"SUCCESS","response":"VERDICT: APPROVE"}}' ;;
    fail) echo '{"event":"result","result":{"status":"SUCCESS","response":"VERDICT: APPROVE"}}'; exit 42 ;;
    error) echo '{"event":"result","result":{"status":"ERROR","response":"VERDICT: APPROVE"}}' ;;
esac
FAKE
# Real ps, plus one extra child of the judge in state $FAKE_PS that no signal can remove.
cat > "$tmp/bin/ps" <<'FAKE'
#!/usr/bin/env bash
/bin/ps "$@" || exit
[[ -n ${FAKE_PS:-} && -s $FAKE_DIR/judge ]] && echo "99999999 $(cat "$FAKE_DIR/judge") 99999999 $FAKE_PS"
exit 0
FAKE
chmod +x "$tmp/bin/codex" "$tmp/bin/agy" "$tmp/bin/ps"

fail=0
# check <name> <mode> <judge> <quiet> <max> <expected rc> <expected answer>
check() {
    local name=$1 mode=$2 judge=$3 quiet=$4 max=$5 want_rc=$6 want_out=$7 rc got
    rm -f "$tmp"/{out,log,args,child,stdin,pwd,judge}
    FAKE_MODE=$mode FAKE_DIR=$tmp PATH="$tmp/bin:$PATH" JUDGE_QUIET=$quiet JUDGE_MAX=$max JUDGE_GRACE=1 \
        "${TEST_BASH:-bash}" "$script" "$judge" "$tmp/repo" "$tmp/brief" "$tmp/out" "$tmp/log" 2> "$tmp/err"
    rc=$?
    got=$(cat "$tmp/out" 2>/dev/null)
    if [[ $rc == "$want_rc" && $got == "$want_out" ]]; then echo "ok:   $name"
    else echo "FAIL: $name (rc $rc, want $want_rc; answer '$got', want '$want_out')" >&2; cat "$tmp/err" >&2; fail=1; fi
}
assert() { if eval "$2"; then echo "ok:   $1"; else echo "FAIL: $1" >&2; fail=1; fi; }

check "codex answers" ok codex 5 20 0 "VERDICT: APPROVE"
assert "codex gets the brief on stdin" '[[ $(cat "$tmp/stdin") == "the brief" ]]'
assert "codex is read-only" 'grep -qx read-only "$tmp/args"'
check "codex failure keeps its exit code" fail codex 5 20 42 ""
check "a quiet judge is stopped" quiet codex 2 20 125 ""
assert "its child processes are stopped too" '[[ -s "$tmp/child" ]] && ! kill -0 "$(cat "$tmp/child")" 2>/dev/null'
check "a quiet judge with a child in its own session is stopped" escaped codex 2 20 125 ""
assert "that child is stopped too" '[[ -s "$tmp/child" ]] && ! kill -0 "$(cat "$tmp/child")" 2>/dev/null'
assert "the reason is printed" 'grep -q "no new output" "$tmp/err"'
check "a busy judge is stopped at the overall limit" busy codex 3 5 124 ""
check "a slow judge that keeps writing is not quiet" slow codex 3 20 0 "VERDICT: APPROVE"
check "a judge that ignores TERM is killed" stubborn codex 2 20 125 ""

check "a judge that exits normally keeps its answer" orphan codex 5 20 0 "VERDICT: APPROVE"
assert "but not a detached child" '[[ -s "$tmp/child" ]] && ! kill -0 "$(cat "$tmp/child")" 2>/dev/null'
export FAKE_PS=Z
check "a zombie does not block cleanup" ok codex 5 20 0 "VERDICT: APPROVE"
export FAKE_PS=S
check "a process that cannot be stopped is reported" quiet codex 2 20 126 ""
assert "its pid is printed" 'grep -q 99999999 "$tmp/err"'
unset FAKE_PS

check "agy answers" ok agy 5 20 0 "VERDICT: APPROVE"
assert "agy prints no shell errors" '! grep -q setpgid "$tmp/err"'
assert "agy's own timer ends after the launcher's" 'grep -qx -- 80s "$tmp/args"'
assert "agy runs from the repo" '[[ $(cat "$tmp/pwd") == "$(cd "$tmp/repo" && pwd -P)" ]]'
assert "agy is in plan mode and sandboxed" 'grep -qx plan "$tmp/args" && grep -qx -- --sandbox "$tmp/args"'
assert "agy can read the git directory" 'grep -qx "$(git -C "$tmp/repo" rev-parse --path-format=absolute --git-common-dir)" "$tmp/args"'
check "agy failure after a SUCCESS event has no answer" fail agy 5 20 42 ""
check "agy without a SUCCESS result has no answer" error agy 5 20 0 ""

# Stopping the launcher stops the judge.
rm -f "$tmp"/{child,judge}
FAKE_MODE=quiet FAKE_DIR=$tmp PATH="$tmp/bin:$PATH" JUDGE_GRACE=1 \
    "${TEST_BASH:-bash}" "$script" codex "$tmp/repo" "$tmp/brief" "$tmp/out" "$tmp/log" 2>/dev/null &
launcher=$!
for _ in $(seq 1 50); do [[ -s "$tmp/child" ]] && break; sleep 0.1; done
kill -TERM "$launcher"; wait "$launcher" 2>/dev/null
assert "stopping the launcher stops the judge" '[[ -s "$tmp/child" ]] && ! kill -0 "$(cat "$tmp/child")" 2>/dev/null'

# If it cannot, that must not look like an ordinary interruption.
rm -f "$tmp"/{child,judge}
FAKE_PS=S FAKE_MODE=quiet FAKE_DIR=$tmp PATH="$tmp/bin:$PATH" JUDGE_GRACE=1 \
    "${TEST_BASH:-bash}" "$script" codex "$tmp/repo" "$tmp/brief" "$tmp/out" "$tmp/log" 2>/dev/null &
launcher=$!
for _ in $(seq 1 50); do [[ -s "$tmp/child" ]] && break; sleep 0.1; done
kill -TERM "$launcher"; wait "$launcher" 2>/dev/null; rc=$?
assert "a stopped launcher reports processes it could not stop" '[[ $rc -eq 126 && ! -s "$tmp/out" ]]'

if [[ $fail -ne 0 ]]; then echo "run-judge tests FAILED" >&2; exit 1; fi
echo "run-judge tests passed"
