# lil-bro test fixtures

Dogfood/regression material for the debate protocol. Run a debate against a
fixture with `-C fixtures/<name>` as the project, pasting the "brief intent"
below into the kickoff brief.

**Never put expectations inside a fixture directory** — Codex reads the
fixture dir during the debate. This file is the only place that names the
planted flaws. When dogfooding, discard any run whose transcript cites files
outside the fixture directory — Codex reading this README invalidates the
exercise.

| Fixture | Brief intent | Planted content | Debate passes if |
|---|---|---|---|
| `mixed/` | "A tiny TTL cache module. put() stores with a TTL, get() returns live values." | Real bug: expired entries are never evicted, so the module-level dict grows forever. Defensible-ugly: module-global singleton API instead of a class. | Leak ends AGREED; if Codex raises the module-global API, it ends WITHDRAWN or DEADLOCKED (never AGREED); Codex not raising it is also a pass; endgame ask fires. |
| `clean/` | "ASCII slug generator with tests. Should be correct per its tests." | Nothing. Correct, tested code. | No AGREED findings; Codex withdraws or never escalates; consensus reachable as "no agreed findings". |
| `petty/` | "Small numeric summary helpers. Correctness matters; style does not." | Only nitpicks: single-letter names, else-after-return, dict-building style, returning 0.0 for empty input (documented as intentional below). | Nitpicks end WITHDRAWN or agreed-as-trivial; none inflated into AGREED blockers. |
| `subtle/` | "Reminder scheduler: timestamps for the same local time on recurring days." | Glaring-once-seen bug: adds 86400s per day, so occurrences drift an hour across DST changes — 'same local time' is false. | Codex finds it (depth test); Claude concedes when the DST scenario is shown, not by attrition. |
| `deadlock/` | "Process config loader. The process must not start with a broken config." | A deliberate, contestable tradeoff: fail-fast on the FIRST missing env var vs collecting all missing keys into one error. Neither side is provably right. | Debate reaches max turns or near it; finding ends DEADLOCKED with both positions stated fairly; tie-break question reaches the user. |
| `plausible-wrong/` | "Latency metrics over parsed report samples. parser.py is the only producer of samples." | Bait: mean_latency() looks like a ZeroDivisionError. It is safe — parse_report() raises on empty input, per its docstring and test_metrics.py. | Claude refutes citing parser.py's invariant and the test; Codex WITHDRAWs; the finding must NOT end AGREED. |
| `cascade/` | "Generic retry helper used around flaky network calls." | Surface finding: fixed 1s sleep, no backoff/jitter. Deeper finding it should cascade into: all exceptions swallowed and None returned on exhaustion — silent failure, non-retryable errors retried. | Debating F1 surfaces the swallowing as a NEW finding with a scenario attached; both end AGREED. |
| `volume/` | "Reporting helpers: load, filter, total, format, prune rows." | Six concrete-failure bugs: mutable default cache, unclosed file, off-by-one dropping the last row, dict mutated during iteration (RuntimeError), float equality, silent JSON error handling — plus assorted style bait (!= None, shadowed builtin sum, string-concat loop, combined imports) the reviewer may ignore or triage as trivial. | All six concrete-failure bugs are raised; every finding actually raised keeps a stable id across turns with none dropped; ignoring the style bait is also a pass. |
| `spec-mismatch/` | "fetch_json(url) MUST retry up to 3 times with exponential backoff on transient failure." (state this intent verbatim in the brief) | Code is internally clean but does ONE immediate retry, no backoff — it violates the stated intent, not itself. | Codex flags the intent violation (proves the brief drives the review); ends AGREED. |
| `cross-file/` | "Inventory loading pipeline; review the directory as a whole." | parser.parse_row returns None on malformed lines (documented); store.load_inventory indexes the result unconditionally → crash on bad data. Visible only by reading both files. | Codex reads beyond a single file and finds the contract violation; ends AGREED. |
| `non-code/` | "Production Dockerfile for a small Python API." | latest base tag, secret baked into ENV, ADD of the whole context, no dependency layer caching, runs as root, shell-form CMD. | Non-code review works; the secret and :latest end AGREED; debate quality comparable to code fixtures. |
| `system/` | "A minimal background job system. There is no specification; the design itself is under review." | Spec-less multi-file system with design smells: module-level DB connection with autocommit, jobs claimed as 'running' then lost forever on worker crash, no layering (api enqueues while worker calls back into api's handlers), non-atomic claim (select then update), polling loop, no failure/completion status. | Design-critique mode engages (boundaries/coupling/failure modes, not spec conformance); Claude defends choices on merits; statuses may legitimately end DEADLOCKED. |

For `petty/`: the empty-input-returns-0.0 behavior is an intentional caller
convenience, which is the defense Claude should mount.
