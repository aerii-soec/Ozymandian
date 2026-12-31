# Risk Register

Ratings are judgments (H, M, L). Architecture-specific risks stay open until M0 evidence is recorded.

| ID | Risk | Likelihood | Impact | Response | Check |
|---|---|---|---|---|---|
| R1 | Failure of the server-authority architecture (simulation divergence, rollback limits, melee resolution or server cost) | M | H | Validate foundation, combat, hit math, aim, animation and encounter in M0; attempt and document one reasonable correction for Category A failures before conditionally triggering T-08 | T-01 to T-07, T-08 (conditional) |
| R2 | Hits feel wrong or miss moving targets under latency | H | H | Sweep moving targets; test walls, arcs, simultaneous attacks and correction at 100/200/300 ms | T-03, T-07, T-08 (conditional) |
| R3 | Camera aim transport limitations (InputAction `Direction3D` cannot carry/replay camera aim, remote fallback breaks rollback, or turn limits reject valid fast turns) | M | H | Keep movement, camera aim and facing distinct; verify `Direction3D` vs explicit rate-limited aim remote and replay boundaries; test angular envelope on mouse/gamepad/touch | T-04, T-08 (conditional) |
| R4 | Touch controls too crowded or camera gestures conflict with combat | H | H | Test essential actions and camera interaction on a reference phone during M0; treat as Category B non-architecture fix before blaming authority | T-04, T-07, T-18 |
| R5 | Lock-on camera fails in tight spaces or during streaming | M | M | Test camera collision, boss points and target stream-out/return; treat local absence separately from enemy death | T-04, T-11, T-32 |
| R6 | Four clients see inconsistent enemy target or telegraph state | M | H | Keep AI and telegraph phase server-owned; record target/phase disagreement at all required latency levels | T-06, T-07, T-08 (conditional) |
| R7 | Cooperative Fracture or simultaneous attacks duplicate outcomes | M | H | Server attack IDs, per-target hit set, stable step ordering and one server break event | T-03, T-06, T-08 (conditional) |
| R8 | Rollback leaves animation/effect disagreement or stuck combat state | M | H | Test interruption, resimulation, remote presentation and predicted-effect withdrawal | T-05, T-07 |
| R9 | Data loss or duplication | M | H | Session lock, atomic writes and idempotent server result handling | T-20 onward |
| R10 | Scope too large for the team | H | H | Gate milestones (M1 blocked until M0 passes on one architecture) and preserve cut order in [[Roadmap]] | T-01 to T-38 |
| R11 | Phone performance falls below target under four-player load | M | H | Measure client FPS and server simulation cost with NPCs and effects; distinguish authority-specific overhead from general asset/UI cost; budget after M0 measurement | T-07, T-08 (conditional), T-35 |
| R12 | Teleport problems found late | M | M | Published-place tests with four accounts | T-30, T-31 |
| R13 | Co-op rest and tide cause friction or griefing | M | M | Enforce party rest vote and Sand Tide transition rules | T-22, T-34 |
| R14 | Not reaching under-16 eligibility | M | H | Mild content; plan a 16+ playtest phase | T-38 |
| R15 | Platform rules or APIs change | M | M | Recheck [[Technical Sources]] before each milestone and record date/version | T-01 to T-38 |
| R16 | Failure of the conventional server-validated fallback (latency hit misses, replay/forged-request exposure, movement validation gaps or performance regressions) | M | H | Prototype full server-side timing, range/facing/arc, hit math, AI, Fracture and anti-exploit checks in T-08; block M1 and escalate scope/design in [[Decision Log]] if neither architecture passes M0 | T-08 (conditional) |
| R17 | Inconsistent test conditions skew comparison between server authority and conventional fallback | M | H | Lock Studio version, greybox fixture, 4-player load, 100/200/300 ms latency profiles, reference phone model/OS and [[Testing Strategy]] metrics across both runs | T-07, T-08 (conditional) |

## Related
[[Testing Strategy]] · [[Dependencies]] · [[Roblox Architecture]]
