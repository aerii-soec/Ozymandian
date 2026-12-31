# Risk Register

Ratings are judgments (H, M, L).

| ID | Risk | Likelihood | Impact | Response | Check |
|---|---|---|---|---|---|
| R1 | Server authority limits or bugs | M | H | Spikes first; keep logic in pure modules | M0 |
| R2 | Hits feel wrong under latency | H | H | Long windups; test at 200 ms | M1 |
| R3 | Touch controls too crowded | H | H | Test on phones from M0 | M1 |
| R4 | Lock-on camera fails in tight spaces | M | M | Wide dungeon spaces; camera tests | M5 |
| R5 | Data loss or duplication | M | H | Session lock, atomic writes | M2 |
| R6 | Scope too large for the team | H | H | Gates and cut order in [[Roadmap]] | Each |
| R7 | Phone performance | M | H | Budgets; measure early | M1 |
| R8 | Teleport problems found late | M | M | Published-place tests | M4 |
| R9 | Animation sync or track limits | M | M | Few tracks; spike T-05 | M0 |
| R10 | Co-op rest and tide cause friction or griefing | M | M | Vote and tide lock | M2 |
| R11 | Not reaching under-16 eligibility | M | H | Mild content; plan a 16+ playtest phase | M6 |
| R12 | Platform rules change | M | M | Recheck [[Technical Sources]] each milestone | Each |

## Related
[[Testing Strategy]] · [[Dependencies]]
