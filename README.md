# lil-bro

Adversarial multi-turn review debates for Claude Code. Codex reviews your
work as hostilely as it can; Claude defends it as a truth-seeking adversary
— refuting weak findings with evidence, conceding real ones — until the two
reach consensus or a turn limit. The full debate is saved to a transcript,
the consensus is reported, and nothing gets fixed until you say so.

## Requirements

- [Claude Code](https://claude.com/claude-code)
- [Codex CLI](https://github.com/openai/codex) ≥ 0.144, authenticated
  (`codex login`)

## Install

```
/plugin marketplace add GeorgeIpsum/lil-bro
/plugin install lil-bro
```

Or for local development, clone this repo and symlink the skill:

```
ln -s "$PWD/skills/lil-bro" ~/.claude/skills/lil-bro
```

## Use

```
/lil-bro src/auth/                          # debate a directory
/lil-bro src/cache.py --max-turns 6         # debate one file, shorter fuse
/lil-bro "my last commit" --focus security  # debate a described unit of work
```

A set of files with no specification is reviewed as a **design** — Codex
critiques boundaries, coupling, and failure modes instead of hunting spec
violations.

Each debate writes `.lil-bro/<timestamp>-<slug>.md` in the reviewed project:
every Codex volley and Claude rebuttal verbatim, then a `## Consensus`
section with the final ledger. Findings end `AGREED` (both sides accept),
`WITHDRAWN` (Codex retracted), or `DEADLOCKED` (you break the tie). At the
end, Claude reports the consensus and asks before acting on it.

## How it works

`SKILL.md` gives Claude the debate protocol (stance, verdict blocks,
consensus rule, endgame). `scripts/codex-turn.sh` does the plumbing: it runs
`codex exec` in a read-only sandbox for the opening review, `codex exec
resume` for every later volley — Codex keeps its own session memory — and
appends each message to the transcript as it happens, so even a crashed run
leaves a complete partial record with a resumable session id in the header.

## Development

- `tests/run-tests.sh` — script test suite (stubbed codex, no network).
- `fixtures/` — twelve debate scenarios with pass criteria in
  `fixtures/README.md`.
- `docs/dogfooding.md` — the manual test protocol.
