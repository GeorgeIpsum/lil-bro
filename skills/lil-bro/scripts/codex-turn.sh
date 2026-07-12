#!/usr/bin/env bash
# codex-turn.sh — plumbing for the lil-bro debate loop. Claude argues; this
# script launches/resumes the Codex session and persists the transcript.
#
# Start a debate (brief on stdin):
#   codex-turn.sh --start --project DIR --transcript FILE \
#                 [--model M] [--max-turns N] [--slug S] < brief.md
#   -> prints "SESSION=<id>", a blank line, then Codex's opening review.
#
# Continue a debate (rebuttal on stdin):
#   codex-turn.sh --session ID --transcript FILE --turn N < rebuttal.md
#   -> appends "## Turn N — Claude" + rebuttal, then "## Turn N+1 — Codex"
#      + reply; prints the reply.
set -euo pipefail

die() { echo "ERROR: $*" >&2; exit 1; }

MODE="" PROJECT="" TRANSCRIPT="" MODEL="" SESSION="" TURN="" MAX_TURNS="10" SLUG=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --start)      MODE="start"; shift ;;
    --session)    MODE="resume"; SESSION="$2"; shift 2 ;;
    --project)    PROJECT="$2"; shift 2 ;;
    --transcript) TRANSCRIPT="$2"; shift 2 ;;
    --model)      MODEL="$2"; shift 2 ;;
    --turn)       TURN="$2"; shift 2 ;;
    --max-turns)  MAX_TURNS="$2"; shift 2 ;;
    --slug)       SLUG="$2"; shift 2 ;;
    *) die "unknown argument: $1" ;;
  esac
done

[[ -n "$MODE" ]] || die "one of --start or --session <id> is required"
[[ -n "$TRANSCRIPT" ]] || die "--transcript is required"
command -v codex > /dev/null 2>&1 || die "codex CLI not found on PATH. \
Install it (e.g. 'npm i -g @openai/codex' or 'brew install codex'), then authenticate with 'codex login'."

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
INPUT="$WORK/input.md"
REPLY="$WORK/reply.md"
EVENTS="$WORK/events.jsonl"
cat > "$INPUT"

append() {  # append <heading> <file>
  { printf '\n## %s\n\n' "$1"; cat "$2"; } >> "$TRANSCRIPT"
}

run_codex() {
  if ! "$@" < "$INPUT" > "$EVENTS" 2> "$WORK/stderr"; then
    echo "ERROR: codex exited non-zero. Its stderr follows — if it mentions auth, run 'codex login'." >&2
    cat "$WORK/stderr" >&2
    exit 1
  fi
  [[ -s "$REPLY" ]] || die "codex produced no reply message"
}

case "$MODE" in
  start)
    [[ -n "$PROJECT" ]] || die "--start requires --project"
    [[ -e "$TRANSCRIPT" ]] && die "transcript already exists: $TRANSCRIPT (use --session to continue that debate)"
    mkdir -p "$(dirname "$TRANSCRIPT")"

    CMD=(codex exec --sandbox read-only --skip-git-repo-check -C "$PROJECT" --json -o "$REPLY")
    [[ -n "$MODEL" ]] && CMD+=(-m "$MODEL")
    CMD+=(-)
    run_codex "${CMD[@]}"

    SESSION="$(grep -o '"thread_id":"[^"]*"' "$EVENTS" | head -1 | cut -d'"' -f4 || true)"
    if [[ -z "$SESSION" ]]; then
      SESSION="$(grep -o '"session_id":"[^"]*"' "$EVENTS" | head -1 | cut -d'"' -f4 || true)"
    fi
    [[ -n "$SESSION" ]] || die "could not extract a session id from codex --json events"

    [[ -n "$SLUG" ]] || SLUG="$(basename "$TRANSCRIPT" .md)"
    {
      printf '# lil-bro review: %s\n\n' "$SLUG"
      printf -- '- date: %s\n' "$(date '+%Y-%m-%d %H:%M:%S')"
      printf -- '- project: %s\n' "$PROJECT"
      printf -- '- codex session: %s\n' "$SESSION"
      printf -- '- model: %s\n' "${MODEL:-default}"
      printf -- '- max turns: %s\n' "$MAX_TURNS"
    } > "$TRANSCRIPT"
    append "Brief" "$INPUT"
    append "Turn 1 — Codex" "$REPLY"

    echo "SESSION=$SESSION"
    echo
    cat "$REPLY"
    ;;
  resume)
    [[ -n "$TURN" ]] || die "--session requires --turn <n>"
    [[ "$TURN" =~ ^[1-9][0-9]*$ ]] || die "--turn must be a positive integer (got: $TURN)"
    [[ -f "$TRANSCRIPT" ]] || die "transcript not found: $TRANSCRIPT"

    # Rebuttal goes in BEFORE codex runs so a crash still leaves a complete
    # partial transcript (spec: crash recovery).
    append "Turn $TURN — Claude" "$INPUT"

    # Pin the read-only sandbox on resume too. `codex exec resume` has no
    # --sandbox flag (unlike `codex exec`), so without this it inherits the
    # user's config default — possibly workspace-write or danger-full-access,
    # letting turn 2+ mutate the reviewed tree before the endgame approval.
    CMD=(codex exec resume "$SESSION" --skip-git-repo-check -c 'sandbox_mode="read-only"' --json -o "$REPLY")
    [[ -n "$MODEL" ]] && CMD+=(-m "$MODEL")
    CMD+=(-)
    run_codex "${CMD[@]}"

    # Guard against a resume that silently lands on a different session (a new
    # thread.started id) rather than failing — that would splice a fresh,
    # findings-less Codex conversation into the debate and corrupt consensus.
    GOT="$(grep -o '"thread_id":"[^"]*"' "$EVENTS" | head -1 | cut -d'"' -f4 || true)"
    [[ -z "$GOT" || "$GOT" == "$SESSION" ]] || \
      die "codex resumed a different session (asked for $SESSION, got $GOT); aborting to avoid mixing debates"

    append "Turn $((TURN + 1)) — Codex" "$REPLY"
    cat "$REPLY"
    ;;
esac
