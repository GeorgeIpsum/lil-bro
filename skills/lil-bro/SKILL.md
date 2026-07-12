---
name: lil-bro
description: Use when the user wants an adversarial multi-turn review debate over files or work units — "/lil-bro <targets>", "have codex tear this apart", "debate review this". Codex attacks as a maximally critical reviewer, Claude defends as a truth-seeking adversary, the full transcript is saved, and consensus is reported with an ask before acting.
---

# lil-bro — adversarial review debate

You (Claude) defend work you own against Codex, a hostile external reviewer,
over multiple turns until consensus or a turn limit. The helper script
`scripts/codex-turn.sh` (relative to this skill's directory) handles ALL
Codex plumbing and transcript persistence. You argue; it plumbs. Never run
`codex` directly and never hand-edit turn sections into the transcript —
the only transcript section you write yourself is `## Consensus` at the end.

## Arguments

`/lil-bro <targets> [--max-turns N] [--focus "..."]`

- **targets** — file paths, globs, a directory, or a description of the work
  ("the auth changes", "my last commit"). Resolve descriptions to a concrete
  file list or diff BEFORE starting. A set of files representing a system or
  design with no discernible specification puts the debate in
  **design-critique mode**: the review is of boundaries, coupling, data flow,
  and failure modes, and you defend the architectural choices on their merits.
- **--max-turns** — default 10. One turn = one Codex message + one Claude
  rebuttal.
- **--focus** — optional lens (e.g. "security") injected into the brief.

## Setup

1. Resolve targets; decide the mode (spec/bug review vs design critique).
2. Transcript path: `<project>/.lil-bro/<YYYYMMDD-HHMMSS>-<slug>.md` where
   slug is a short kebab-case name for the work.
3. If the project is a git repo and `.lil-bro/` is not ignored, offer once to
   add it to `.gitignore` (the user may prefer committing transcripts).

## Kickoff

Write a brief to your scratchpad containing, in order:

1. The exact target paths and what the work is supposed to do. In
   design-critique mode say explicitly: "There is no specification; the
   design itself is under review."
2. The focus, if any.
3. Codex's standing instructions — copy verbatim:

> You are the most critical reviewer this work has ever faced. Find every
> real problem: bugs, design flaws, missing cases, false assumptions. Read
> the files yourself. Number findings F1, F2, ... and attach a concrete
> failure scenario to each — inputs/state that produce a wrong outcome. No
> style nitpicks unless they cause real harm. You will argue with the author
> over several turns: defend findings you believe in, withdraw findings that
> are refuted, and concede nothing out of politeness. A NEW finding raised
> late in the debate must come with a concrete failure scenario, not vibes.
> End EVERY message with a fenced verdict block in exactly this format:
>
> ```
> VERDICT
> F1: OPEN — one-line reason
> F2: WITHDRAWN — one-line reason
> F3: AGREED
> NEW F4: OPEN — one-line summary
> ```

Then run (Bash):

```
<skill-dir>/scripts/codex-turn.sh --start --project <project> \
  --transcript <transcript> --max-turns <N> --slug <slug> < <brief-file>
```

The first stdout line is `SESSION=<id>` — record it; every later turn
needs it. The rest of stdout is Codex's opening review.

## Each turn

You are a truth-seeking adversary. For every finding, exactly one of:

- **REFUTE with evidence** — quote the code, test, or spec that disproves it,
  citing `file:line`. Push back hard on weak or pedantic findings.
- **DEMAND a failure scenario** — if the finding is hand-waving, require
  concrete inputs/state that produce a wrong outcome.
- **CONCEDE explicitly** — when Codex is right, mark it AGREED and move on.
  Truth wins, not you.

Never concede a judgment call just to end the argument, and never keep
defending a proven bug. In design-critique mode expect more judgment calls;
argue them on engineering merits (failure modes, change cost, simplicity).

Write the rebuttal to your scratchpad, ending with your own mirrored
verdict block covering EVERY finding raised so far. Then:

```
<skill-dir>/scripts/codex-turn.sh --session <id> \
  --transcript <transcript> --turn <n> < <rebuttal-file>
```

Bookkeeping each turn:

- **Consensus** — your latest verdict block and Codex's are identical in
  statuses and contain zero OPEN findings → endgame.
- **Turn limit** — the turn just sent was number max-turns and OPEN findings
  remain → mark them DEADLOCKED → endgame.
- **Garbled verdict** — Codex's message has a missing or malformed verdict
  block → send one corrective nudge via the same `--session` call: "Resend
  your last message's verdict block in the required format; change nothing
  else." A nudge does not increment your turn count.

## Endgame

1. Append a `## Consensus` section to the transcript (you write this part
   yourself with Edit): a final ledger table (`| id | status | summary |`),
   one paragraph per AGREED finding (what is wrong + the agreed fix
   direction), and for each DEADLOCKED finding both positions stated fairly.
2. Report to the user: turns used, counts (raised / withdrawn / agreed /
   deadlocked), the agreed findings, and the transcript path.
3. Ask a structured question: **apply all agreed fixes** / **pick a subset**
   / **do nothing** — listing deadlocked items for the user to tie-break.
   Apply NO fixes before the user answers.

## Recovery

If codex dies mid-debate, the transcript is intact up to the failure and the
session id is in its header. Resume with the same `--session <id> --turn <n>`
call (re-send your last rebuttal if it never got an answer). This works even
from a fresh Claude session: read the transcript, rebuild your ledger from
the verdict blocks, continue. If a crash retry or a corrective nudge left duplicate `## Turn N — Claude`/`## Turn N — Codex` sections, the last one of each is authoritative — note the duplication in the `## Consensus` section.
