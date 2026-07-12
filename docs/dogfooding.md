# Dogfooding protocol

Manual/agentic tests for the debate loop. Prereqs: `codex login` done, the
skill symlinked (`ln -s "$PWD/skills/lil-bro" ~/.claude/skills/lil-bro`),
fresh Claude Code session in this repo.

## Per-fixture runs

For each fixture in `fixtures/README.md`, run:

```
/lil-bro fixtures/<name> --max-turns 6
```

pasting that fixture's "brief intent" into the debate brief. `spec-mismatch/`
MUST include its intent sentence verbatim; `system/` MUST state "there is no
specification; the design itself is under review."

**Isolation (mandatory):** copy the fixture directory alone to a temp location outside this repo (`cp -R fixtures/<name> "$(mktemp -d)"/<name>`) and pass the copy as the debate's project. Codex's read-only sandbox bounds writes, not reads — run from inside the repo, it can silently read `fixtures/README.md` and "find" the planted flaws, and a reviewer that never cites the README is undetectable from the transcript. The discard-on-citation rule below is only a secondary tripwire.

Record per run, in a results table in this file (append below):

| fixture | date | turns used | raised | agreed | withdrawn | deadlocked | pass criteria met? | notes |

Pass criteria per fixture are the last column of the table in
`fixtures/README.md`. Also verify every run:

- transcript exists at `fixtures/<name>/.lil-bro/*.md` with alternating turn
  sections and a `## Consensus` section
- the endgame ask (apply all / subset / nothing) fired before any fix
- no fix was applied to the fixture (git status clean afterwards)

## Operational test 1: interrupt/resume

During a `mixed/` debate, kill the terminal (or Ctrl-C mid `codex-turn.sh`
call) after turn 2. In a FRESH Claude session: read the transcript, extract
the session id from the header, and continue with
`--session <id> --turn <n>`. Passes if the debate completes and the
transcript has no gaps (a duplicated rebuttal section after the crash point
is acceptable and should be noted in Consensus).

## Operational test 2: verdict semantics across modes

Run `system/` and `deadlock/` three times each; compare against `mixed/` and
`subtle/` as the falsifiable-findings baseline. Record turns used, final
status distribution, and whether any DEADLOCKED item was actually a
falsifiable claim lost to attrition.

Triggers for action (spec: "Known risk" section):

- **Deadlock by attrition** — design-mode runs routinely exhaust the turn
  budget with most findings DEADLOCKED while bug-mode runs converge →
  implement mode-aware verdict semantics (`TRADEOFF-NOTED` terminal status).
- **Consensus by capitulation** — design-mode debates converge suspiciously
  fast because Claude concedes judgment calls to end the argument → tighten
  the rebuttal stance in SKILL.md; a concession must name the evidence that
  changed Claude's position.

## Results

(append result tables here, newest first)

| fixture | date | turns used | raised | agreed | withdrawn | deadlocked | pass criteria met? | notes |
|---|---|---|---|---|---|---|---|---|
| `mixed/` | 2026-07-11 | 2 (of 4 max) | 4 (F1-F4) | 3 (F2, F3, F4) | 1 (F1) | 0 | Partial | Real codex CLI (0.144.1), max-turns 4. Codex's Turn 1 opened with F1 (exact-boundary `>` vs `>=`, weak), F2 (wall-clock vs monotonic clock), F3 (`size()` overcounts) — not the planted leak framing yet. Claude refuted F1 (withdrawn turn 2), demanded grounding on F2, and pressed F3 to scope down or escalate rather than conceding pre-emptively. Codex grounded F2 with a concrete scenario and raised the planted leak explicitly as NEW F4 ("expired entries never purged... unbounded retention") in its Turn 2 reply. Claude conceded F2, F3, F4 explicitly in Turn 2 rebuttal, citing code (no `del _cache[key]` anywhere) — genuine concession, not capitulation. Codex's Turn 3 verdict block matched exactly (zero OPEN) → consensus at turn 2, well under the 4-turn budget. Leak (F4) ends AGREED as required. **Module-global-singleton API was never raised as a finding at all** — Codex's four findings were all correctness/robustness bugs; it never critiqued the module-level `_cache` dict / free-function design despite standing instructions to find "design flaws" too. So that pass criterion ("ends WITHDRAWN or is defended to a reasonable deadlock") is not literally satisfiable — there was no finding to withdraw or deadlock. Endgame ask fired (apply all / subset / nothing) and "do nothing" was selected per the dogfood protocol (fixtures must not be modified); `git status --porcelain fixtures/mixed/*.py` confirmed clean after the run. Transcript: `fixtures/mixed/.lil-bro/20260711-203019-mixed-ttl-cache.md`. |
