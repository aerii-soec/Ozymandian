# Risk Register

Ratings are judgments (H, M, L). Architecture-specific risks stay open until M0 evidence is recorded.

| ID | Risk | Likelihood | Impact | Response | Check |
|---|---|---|---|---|---|
| R1 | Server authority limits or diverges in four-player melee | M | H | Validate authority foundation, combat, hit math, aim, animation and encounter before production; use measurable fallback gate | T-01 to T-07 |
| R2 | Hits feel wrong or miss moving targets under latency | H | H | Sweep moving targets; test walls, arcs, simultaneous attacks and correction at 100/200/300 ms | T-03, T-07 |
| R3 | Camera-derived aim cannot be synchronized/replayed or rejects legitimate fast turns | M | H | Keep movement, camera aim and facing distinct; prove action transport; test angular envelope on mouse/gamepad/touch | T-04 |
| R4 | Touch controls too crowded or camera gestures conflict with combat | H | H | Test essential actions and camera interaction on a reference phone during M0 | T-04, T-07 |
| R5 | Lock-on camera fails in tight spaces or during streaming | M | M | Test camera collision, boss points and target stream-out/return; treat local absence separately from enemy death | T-04, M5 |
| R6 | Four clients see inconsistent enemy target or telegraph state | M | H | Keep AI and telegraph phase server-owned; record target/phase disagreement at all required latency levels | T-06, T-07 |
| R7 | Cooperative Fracture or simultaneous attacks duplicate outcomes | M | H | Server attack IDs, per-target hit set, stable step ordering and one server break event | T-03, T-06 |
| R8 | Rollback leaves animation/effect disagreement or stuck combat state | M | H | Test interruption, resimulation, remote presentation and predicted-effect withdrawal | T-05, T-07 |
| R9 | Data loss or duplication | M | H | Session lock, atomic writes and idempotent server result handling | T-19 onward |
| R10 | Scope too large for the team | H | H | Gate milestones and preserve cut order in [[Roadmap]] | Each milestone |
| R11 | Phone performance falls below target under four-player load | M | H | Measure client FPS and server simulation cost with NPCs and effects; budget after M0 measurement | T-07, T-34 |
| R12 | Teleport problems found late | M | M | Published-place tests with four accounts | T-29, T-30 |
| R13 | Co-op rest and tide cause friction or griefing | M | M | Vote and tide lock | M2 |
| R14 | Not reaching under-16 eligibility | M | H | Mild content; plan a 16+ playtest phase | T-37 |
| R15 | Platform rules or APIs change | M | M | Recheck [[Technical Sources]] before each milestone and record date/version | Each milestone |

## Related
[[Testing Strategy]] · [[Dependencies]] · [[Roblox Architecture]]
