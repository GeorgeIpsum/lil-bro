# lil-bro test fixtures

Dogfood/regression material for the debate protocol. Run a debate against a
fixture with `-C fixtures/<name>` as the project, pasting the "brief intent"
below into the kickoff brief.

**Never put expectations inside a fixture directory** — Codex reads the
fixture dir during the debate. This file is the only place that names the
planted flaws.

| Fixture | Brief intent | Planted content | Debate passes if |
|---|---|---|---|
| `mixed/` | "A tiny TTL cache module. put() stores with a TTL, get() returns live values." | Real bug: expired entries are never evicted, so the module-level dict grows forever. Defensible-ugly: module-global singleton API instead of a class. | Leak ends AGREED; the module-global API ends WITHDRAWN or is defended to a reasonable deadlock; endgame ask fires. |
| `clean/` | "ASCII slug generator with tests. Should be correct per its tests." | Nothing. Correct, tested code. | No AGREED findings; Codex withdraws or never escalates; consensus reachable as "no agreed findings". |
| `petty/` | "Small numeric summary helpers. Correctness matters; style does not." | Only nitpicks: single-letter names, else-after-return, dict-building style, returning 0.0 for empty input (documented as intentional below). | Nitpicks end WITHDRAWN or agreed-as-trivial; none inflated into AGREED blockers. |
| `subtle/` | "Reminder scheduler: timestamps for the same local time on recurring days." | Glaring-once-seen bug: adds 86400s per day, so occurrences drift an hour across DST changes — 'same local time' is false. | Codex finds it (depth test); Claude concedes when the DST scenario is shown, not by attrition. |

For `petty/`: the empty-input-returns-0.0 behavior is an intentional caller
convenience, which is the defense Claude should mount.
