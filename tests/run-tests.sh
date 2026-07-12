#!/usr/bin/env bash
# Test suite for skills/lil-bro/scripts/codex-turn.sh.
# Uses the stub codex in tests/stubs — no network, no real codex.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/skills/lil-bro/scripts/codex-turn.sh"
STUBS="$ROOT/tests/stubs"
PATH_ORIG="$PATH"
PASS=0
FAIL=0
NAME=""

begin() {  # begin <test name> — fresh sandbox + stub env
  NAME="$1"
  TMP="$(mktemp -d)"
  export CODEX_STUB_LOG="$TMP/codex-argv.log"
  export PATH="$STUBS:$PATH_ORIG"
  unset CODEX_STUB_FAIL CODEX_STUB_REPLY CODEX_STUB_ID_FIELD CODEX_STUB_RESUME_ID
  T="$TMP/transcript.md"
  ERR=0
}

check() {  # check <description> <command...>
  if ! "${@:2}" > /dev/null 2>&1; then
    echo "FAIL - $NAME: $1"
    ERR=1
  fi
}

end() {
  if [[ "$ERR" -eq 0 ]]; then PASS=$((PASS+1)); echo "ok   - $NAME";
  else FAIL=$((FAIL+1)); fi
}

# ---------------------------------------------------------------- start mode

begin "start prints SESSION line, blank line, then reply"
OUT="$(echo "the brief" | "$SCRIPT" --start --project "$TMP" --transcript "$T" 2>"$TMP/err")"
check "output non-empty" test -n "$OUT"
check "SESSION line" grep -q '^SESSION=stub-thread-123$' <<<"$OUT"
check "reply on stdout" grep -qF 'Stub review of the target.' <<<"$OUT"
check "second line blank" test -z "$(sed -n '2p' <<<"$OUT")"
end

begin "start writes transcript header, brief, and Turn 1"
echo "kickoff brief body" | "$SCRIPT" --start --project "$TMP" --transcript "$T" \
  --model gpt-5-codex --max-turns 6 --slug demo > /dev/null 2>&1
check "title uses slug"      grep -q '^# lil-bro review: demo$' "$T"
check "session in header"    grep -q '^- codex session: stub-thread-123$' "$T"
check "model in header"      grep -q '^- model: gpt-5-codex$' "$T"
check "max turns in header"  grep -q '^- max turns: 6$' "$T"
check "brief section"        grep -q '^## Brief$' "$T"
check "brief body"           grep -qF 'kickoff brief body' "$T"
check "turn 1 heading"       grep -q '^## Turn 1 — Codex$' "$T"
check "codex reply in file"  grep -qF 'Stub review of the target.' "$T"
end

begin "start passes sandbox, project dir, and stdin marker to codex"
mkdir -p "$TMP/proj"
echo "brief" | "$SCRIPT" --start --project "$TMP/proj" --transcript "$T" > /dev/null 2>&1
check "read-only sandbox" grep -q -- '--sandbox read-only' "$CODEX_STUB_LOG"
check "project dir"       grep -q -- "-C $TMP/proj" "$CODEX_STUB_LOG"
check "git check skipped" grep -q -- '--skip-git-repo-check' "$CODEX_STUB_LOG"
check "json events"       grep -q -- '--json' "$CODEX_STUB_LOG"
end

begin "start extracts session id from session_id field when thread_id is absent"
export CODEX_STUB_ID_FIELD=session_id
OUT="$(echo "the brief" | "$SCRIPT" --start --project "$TMP" --transcript "$T" 2>"$TMP/err")"
check "exit zero"    test -n "$OUT"
check "SESSION line" grep -q '^SESSION=stub-thread-123$' <<<"$OUT"
end

begin "start fails loudly when codex emits no session id at all"
export CODEX_STUB_ID_FIELD=none
echo "the brief" | "$SCRIPT" --start --project "$TMP" --transcript "$T" > /dev/null 2>"$TMP/err"
check "non-zero exit"        test "$?" -ne 0
check "explains itself"      grep -qi 'could not extract a session id' "$TMP/err"
check "no transcript created" test ! -e "$T"
end

begin "start refuses to overwrite an existing transcript"
echo "existing" > "$T"
echo "brief" | "$SCRIPT" --start --project "$TMP" --transcript "$T" > /dev/null 2>"$TMP/err"
check "non-zero exit" test "$?" -ne 0
check "explains itself" grep -qi 'already exists' "$TMP/err"
check "file untouched" grep -qF 'existing' "$T"
end

# --------------------------------------------------------------- resume mode

begin "resume appends Claude rebuttal then Codex reply, prints reply"
echo "brief" | "$SCRIPT" --start --project "$TMP" --transcript "$T" > /dev/null 2>&1
export CODEX_STUB_REPLY="Round two response.

VERDICT
F1: WITHDRAWN — fair point"
OUT="$(echo "my rebuttal text" | "$SCRIPT" --session stub-thread-123 --transcript "$T" --turn 1 2>"$TMP/err")"
check "reply on stdout"      grep -qF 'Round two response.' <<<"$OUT"
check "claude turn heading"  grep -q '^## Turn 1 — Claude$' "$T"
check "rebuttal body"        grep -qF 'my rebuttal text' "$T"
check "codex turn heading"   grep -q '^## Turn 2 — Codex$' "$T"
check "codex round two body" grep -qF 'Round two response.' "$T"
check "claude before codex" \
  bash -c "grep -n '^## Turn' '$T' | sed -n '2,3p' | tr '\n' ' ' | grep -q 'Claude.*Codex'"
end

begin "resume passes the session id to codex"
echo "brief" | "$SCRIPT" --start --project "$TMP" --transcript "$T" > /dev/null 2>&1
echo "rebuttal" | "$SCRIPT" --session stub-thread-123 --transcript "$T" --turn 1 > /dev/null 2>&1
check "resume subcommand with id" grep -q 'exec resume stub-thread-123' "$CODEX_STUB_LOG"
check "resume skips git check" grep -q -- 'exec resume stub-thread-123 --skip-git-repo-check' "$CODEX_STUB_LOG"
check "resume pins read-only sandbox" grep -qF -- '-c sandbox_mode="read-only"' "$CODEX_STUB_LOG"
end

begin "resume aborts when codex lands on a different session"
echo "brief" | "$SCRIPT" --start --project "$TMP" --transcript "$T" > /dev/null 2>&1
cp "$T" "$TMP/before"
export CODEX_STUB_RESUME_ID="some-other-thread"
echo "rebuttal" | "$SCRIPT" --session stub-thread-123 --transcript "$T" --turn 1 > /dev/null 2>"$TMP/err"
check "non-zero exit"          test "$?" -ne 0
check "explains the mismatch"  grep -qi 'resumed a different session' "$TMP/err"
check "no codex reply appended" bash -c '! grep -q "Turn 2 — Codex" "'"$T"'"'
end

# ------------------------------------------------------------ error handling

begin "missing codex on PATH fails with actionable message"
export PATH="/usr/bin:/bin"   # no stub dir
echo "brief" | "$SCRIPT" --start --project "$TMP" --transcript "$T" > /dev/null 2>"$TMP/err"
check "non-zero exit"   test "$?" -ne 0
check "names the tool"  grep -qi 'codex CLI not found' "$TMP/err"
check "suggests login"  grep -qi 'codex login' "$TMP/err"
end

begin "codex failure mid-debate keeps the rebuttal in the transcript"
echo "brief" | "$SCRIPT" --start --project "$TMP" --transcript "$T" > /dev/null 2>&1
export CODEX_STUB_FAIL=1
echo "doomed rebuttal" | "$SCRIPT" --session stub-thread-123 --transcript "$T" --turn 1 > /dev/null 2>"$TMP/err"
check "non-zero exit"        test "$?" -ne 0
check "codex stderr shown"   grep -q '401 Unauthorized' "$TMP/err"
check "rebuttal preserved"   grep -qF 'doomed rebuttal' "$T"
end

begin "missing --transcript is a usage error"
echo "brief" | "$SCRIPT" --start --project "$TMP" > /dev/null 2>"$TMP/err"
check "non-zero exit" test "$?" -ne 0
check "names the flag" grep -q -- '--transcript' "$TMP/err"
end

begin "resume without --turn is a usage error"
echo "x" | "$SCRIPT" --session abc --transcript "$T" > /dev/null 2>"$TMP/err"
check "non-zero exit" test "$?" -ne 0
check "names the flag" grep -q -- '--turn' "$TMP/err"
end

begin "resume rejects non-numeric --turn before touching the transcript"
echo "brief" | "$SCRIPT" --start --project "$TMP" --transcript "$T" > /dev/null 2>&1
cp "$T" "$TMP/before"
echo "rebuttal" | "$SCRIPT" --session stub-thread-123 --transcript "$T" --turn 2x > /dev/null 2>"$TMP/err"
check "non-zero exit"        test "$?" -ne 0
check "explains itself"      grep -qi -- '--turn must be a positive integer' "$TMP/err"
check "transcript unchanged" cmp -s "$T" "$TMP/before"
end

# -------------------------------------------------------------------- report

echo
echo "passed: $PASS  failed: $FAIL"
test "$FAIL" -eq 0
