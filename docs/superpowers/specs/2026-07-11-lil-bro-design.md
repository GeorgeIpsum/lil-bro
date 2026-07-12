# lil-bro — Design

**Date:** 2026-07-11
**Status:** Approved design, pre-implementation

## Purpose

`lil-bro` is a Claude Code skill that stages a highly argumentative, multi-turn review debate between Claude (the session that produced or owns the work) and Codex (OpenAI's CLI agent, acting as a maximally critical external reviewer). Codex attacks the work; Claude defends it as a **truth-seeking adversary** — pushing back hard on weak or pedantic findings, demanding evidence, but conceding when Codex proves a real issue. The debate runs until consensus or a turn limit, is persisted verbatim to a transcript file, and ends with a summary and an explicit ask before any fixes are applied.

## Invocation

```
/lil-bro <targets> [--max-turns N] [--focus "..."]
```

- **`<targets>`** — file paths, globs, a directory, or a natural-language description of the work ("the auth middleware changes", "my last commit"). Claude resolves descriptions to a concrete file list / diff before starting and records the resolution in the transcript header.
  A target may also be a **set of files representing a system or design** with no discernible specification. In that case the review brief says so explicitly, and the debate shifts from spec-conformance/bug-hunting to a critique of the design itself — boundaries, coupling, data flow, failure modes — with Claude defending the architectural choices on their merits.
- **`--max-turns N`** — default **10**. One turn = one Codex message + one Claude rebuttal.
- **`--focus`** — optional review lens (e.g. "security", "API design") injected into Codex's brief.

## Architecture

Two components:

1. **`SKILL.md`** — the debate protocol Claude follows: how to build the review brief, the rebuttal stance, verdict-block bookkeeping, consensus detection, endgame reporting.
2. **`scripts/codex-turn.sh`** — a helper script that owns all plumbing: launching/resuming the Codex session, capturing replies, and appending every message to the transcript deterministically. Claude only argues and reads; the script never generates content.

Rejected alternatives:
- *Pure prompt skill* (Claude runs raw `codex exec` and hand-edits the transcript each turn) — transcript integrity and session-id bookkeeping over 10+ turns would depend entirely on instruction-following.
- *Full external orchestrator* (a script loops `codex exec` against `claude -p`) — the arguing Claude would be a fresh headless instance with no session context about the work it defends; weakest arguments, highest complexity.

### `codex-turn.sh` contract

Two modes, both reading the Claude-side message from stdin:

- **Start:** `codex-turn.sh --start --project <dir> --transcript <path> [--model M] < brief.md`
  Runs `codex exec --sandbox read-only --skip-git-repo-check -C <dir> --json -o <replyfile>`. Codex reads the files itself in a read-only sandbox — no pasted code, no write access. The script extracts the session id from the JSONL event stream, writes the transcript header plus Turn 1 (brief + Codex reply), and prints `SESSION=<id>` followed by Codex's reply.
- **Resume:** `codex-turn.sh --session <id> --transcript <path> --turn <n> < rebuttal.md`
  Appends Claude's rebuttal to the transcript, runs `codex exec resume <id>` with the rebuttal, appends and prints Codex's reply.

The script fails loudly with an actionable message if `codex` is missing, unauthenticated, or the session id is stale; Claude relays the fix (e.g. "run `! codex login`") rather than retrying blindly.

## Debate protocol

### Loop

1. **Kickoff** — Claude writes a review brief: the targets, what the work is supposed to do (or, for a system/design target with no discernible spec, a statement that the design itself is under review), the optional focus, and Codex's standing instructions (be maximally critical; number findings `F1, F2, …`; attach a concrete failure scenario to each; end every message with a verdict block). Claude calls `codex-turn.sh --start`.
2. **Rebuttal** — for each finding Claude either refutes with evidence (code, tests, specs), demands a concrete failure scenario if the finding is hand-waving, or concedes explicitly. Claude writes the rebuttal to a temp file (scratchpad), mirrors the verdict block, and calls `codex-turn.sh --session`.
3. Repeat until consensus or max turns.

### Findings ledger

| Status | Meaning |
|---|---|
| `OPEN` | Still contested |
| `AGREED` | Both sides accept it is a real issue |
| `WITHDRAWN` | Codex retracted it under rebuttal |
| `DEADLOCKED` | Max turns reached with it still open |

Every message from either side ends with a fenced verdict block:

```
VERDICT
F1: WITHDRAWN — rebuttal correct, the null case is handled in caller
F2: OPEN — still contend the retry loop can livelock; see scenario above
F3: AGREED
NEW F4: OPEN — <one-line summary>
```

**Consensus** = the two sides' latest verdict blocks match and contain no `OPEN` findings. New findings mid-debate are allowed (`NEW Fn`), but Codex is instructed not to manufacture fresh complaints to avoid conceding — late findings require a concrete failure scenario.

### Endgame

On consensus or turn exhaustion, Claude:

1. Writes a `## Consensus` section into the transcript: final ledger; one paragraph per `AGREED` finding (what is wrong + agreed fix direction); both positions stated fairly for each `DEADLOCKED` finding.
2. Reports to the user: turns used, findings raised/withdrawn/agreed, the consensus list, and the transcript path.
3. Asks a structured question: **act on all agreed findings / pick a subset / do nothing**, with deadlocked items listed for the user to break the tie. No fixes are applied without this answer.

### Known risk: one verdict machine, two review modes

The protocol serves two different kinds of review with the same ledger semantics:

- **Spec/bug mode** deals in falsifiable findings ("this retry loop can livelock") — provable or refutable, so `AGREED`/`WITHDRAWN` have crisp meanings and consensus is genuinely reachable.
- **Design-critique mode** deals in judgment calls ("these modules are too coupled") — often no ground truth exists, so findings are structurally biased toward `DEADLOCKED`, and "consensus" may mean "agreed to disagree."

The `DEADLOCKED` → user tie-break path is the pressure valve, and it may be enough. But if dogfooding shows design-mode debates routinely exhausting the turn budget without resolution, that is the ledger vocabulary straining to describe taste disputes, not a bug in the loop. The planned remedy in that case is **mode-aware verdict semantics** — e.g. a `TRADEOFF-NOTED` terminal status letting both sides record a legitimate unresolved tradeoff without it counting as a failed debate — rather than more turns. Deferred until the fixtures below produce evidence either way.

## Transcript

Path: `.lil-bro/<YYYYMMDD-HHMMSS>-<slug>.md` inside the reviewed project. The skill offers to add `.lil-bro/` to `.gitignore` unless the user prefers committing transcripts.

```markdown
# lil-bro review: <slug>
- date / project / targets / focus
- codex session: <id> · model · max turns

## Turn 1 — Codex
## Turn 1 — Claude
## Turn 2 — Codex
...
## Consensus
```

The script appends each message verbatim as it happens, so from the first successful turn onward an interrupted run leaves a complete partial transcript.

## Error handling

- **Malformed/missing verdict block from Codex** — Claude sends one corrective nudge ("re-send your verdict block in the required format"); nudges do not consume a turn.
- **Codex CLI dies mid-debate** — transcript is intact up to the failure; Claude reports partial state and offers to resume. The session id in the transcript header allows resuming even from a later Claude session.
- **Codex missing/unauthenticated** — script exits with an actionable message before any transcript is created.
- **Non-git or dirty project** — supported; Codex reviews the working tree as-is (`--skip-git-repo-check`).

## Packaging & publishing

Developed in `~/lib/lil-bro`, structured as a publishable Claude Code plugin from day one:

```
lil-bro/
├── .claude-plugin/
│   ├── plugin.json          # name, version, description
│   └── marketplace.json     # install straight from the repo
├── skills/
│   └── lil-bro/
│       ├── SKILL.md
│       └── scripts/
│           └── codex-turn.sh
├── docs/superpowers/specs/  # this document
├── fixtures/                # test fixtures (below)
└── README.md                # install instructions, demo transcript
```

- **Publishing:** push to GitHub; install via `/plugin marketplace add g1n/lil-bro` → `/plugin install lil-bro`.
- **Local dev:** symlink `skills/lil-bro` → `~/.claude/skills/lil-bro` for dogfooding.

## Testing

Fixtures live in `fixtures/`, each a small self-contained piece of work, exercised by dogfood runs. Together they cover the full behavior space of the debate.

**Core fixtures** — the four primary outcomes of a review:

| Fixture | Contents | What it verifies |
|---|---|---|
| `mixed/` | One real bug + one defensible-but-ugly choice | The core loop: Claude concedes the bug, successfully defends the choice; session resume over 3+ turns; complete transcript; endgame ask fires |
| `clean/` | No real issues | Claude holds the line; Codex withdraws or never escalates; consensus can be "no agreed findings"; guards against manufactured findings |
| `petty/` | Only nitpicks that don't matter (style, naming, micro-perf) | Noise is argued down — findings end `WITHDRAWN` or explicitly agreed-as-trivial, not inflated into `AGREED` blockers |
| `subtle/` | A glaring-but-hard-to-find bug (e.g. a race, off-by-one at a boundary, unicode edge case) | Codex review depth; Claude concedes when proven rather than winning by attrition |

**Debate-dynamics fixtures** — stress the argument itself:

| Fixture | Contents | What it verifies |
|---|---|---|
| `deadlock/` | A genuinely contestable design tradeoff (e.g. deliberate fail-fast vs. graceful degradation) neither side should win | The `DEADLOCKED` path: max-turns exhaustion, both positions written up fairly, tie-break question reaches the user |
| `plausible-wrong/` | Code that looks buggy but is correct due to a non-obvious invariant established elsewhere (caller guarantee, test proving the behavior) | Evidence-based refutation: Claude must cite the invariant; Codex must `WITHDRAW` when shown it |
| `cascade/` | A first-pass finding that, once debated, exposes a second deeper issue | The `NEW Fn` mid-debate flow and the late-finding evidence requirement |
| `volume/` | 10+ small real issues in one unit | Ledger bookkeeping at scale: no finding dropped from verdict blocks across many turns |

**Scope/input fixtures** — stress what "units of work" means:

| Fixture | Contents | What it verifies |
|---|---|---|
| `spec-mismatch/` | Internally flawless code that doesn't do what the stated intent says (brief: "retries 3 times with backoff"; code retries once) | The review brief's intent statement drives the review, not just correctness-in-a-vacuum |
| `cross-file/` | A bug visible only by reading two files together (callee violates a contract the caller depends on) | Codex's sandbox exploration goes beyond the named target; directory-target resolution |
| `non-code/` | A design doc or config file (YAML, Dockerfile) as the work unit | "Units of work" generalizes past source code |
| `system/` | A small multi-file system (3–5 files) with no specification — real code whose only reviewable surface is its design | Design-critique mode: the debate is about boundaries, coupling, and failure modes, not bugs or spec conformance; Claude defends architectural choices on their merits |

**Operational tests** — run against existing fixtures, no new directories:

- **Interrupt/resume:** kill the debate mid-run, then resume using the session id in the transcript header; verifies the crash-recovery story end to end.
- **Verdict-semantics fit across modes** (tests the known risk above): run `system/` and `deadlock/` several times each and record, per run, turns used, final status distribution, and whether any `DEADLOCKED` item was actually a falsifiable claim mislabeled by attrition. Compare against `mixed/` and `subtle/` as the spec/bug-mode baseline. Trigger for action: if design-mode runs routinely exhaust the turn budget with most findings `DEADLOCKED` while bug-mode runs converge, implement mode-aware verdict semantics (`TRADEOFF-NOTED`) as described in the Known risk section. Also check the inverse failure: design-mode debates that *converge* suspiciously fast because Claude concedes taste disputes to end the argument — consensus reached by capitulation is as much a red flag as deadlock by attrition.

Fixtures stay in the repo as regression material for future changes to the skill.

## Out of scope (YAGNI)

- Multiple reviewer backends (Gemini, etc.) — Codex only, for now.
- Parallel debates over independent work units — one debate per invocation.
- Automatic fix application without the endgame ask.
- HTML/artifact rendering of transcripts.
