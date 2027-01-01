# Testing Strategy

> **Historical scope.** Start with [CODEX_REGION1.md](../CODEX_REGION1.md). The [Region 1 launch package](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) supersedes conflicting proposals and milestone order here. Earlier validation evidence and unresolved risks remain relevant.

Testing distinguishes documented API behavior, Studio integration results, simulated latency results and real-device measurements. No layer by itself proves another.

## M0 technical validation
M0 runs before full production. Complete T-01 through T-07 in [[Task Breakdown]] and use the acceptance criteria in [[Roadmap]]. Test four simultaneous players throughout.

| M0 area | Required evidence |
|---|---|
| Authority setup | Actual Workspace property values; client/server simulation; four-player movement and same-frame input synchronization |
| Combat simulation | Sword light/heavy, dodge, block, stamina, state transitions, attack interruption, no permanently stuck state |
| Melee detection | Four moving player targets plus multiple NPCs; attack arc/radius/height boundaries; walls; simultaneous attacks; duplicate prevention; interruption; server-only damage; reversible predicted hit effects |
| Lock-on and camera | Acquisition/switch, movement/dodge, aim conversion and transport, accepted facing, large target, streamed target loss/return, mobile controls |
| Animation | Attack/dodge/stagger, rollback/resimulation, remote-player consistency, interruption, predicted/confirmed effects and recovery from disagreement |
| Encounter | One server-controlled Sweeper, four combatants, threat choice, replicated telegraph agreement, cooperative Fracture once, revival and simultaneous attacks |
| Latency/performance | 100, 200 and 300 ms with four players; client FPS, server simulation cost, correction frequency, state divergence, telegraph disagreement and mobile usability |

Use at least one reference phone and record its model/OS. Performance must be measured, not inferred from a desktop Studio run. If a platform or API behavior cannot be tested in Studio, mark it unverified and state the next validation environment.

## Layers
| Layer | What | When |
|---|---|---|
| Unit | State table, damage, level cost, scaling, attribute formula, hit math, data migration | Every implementation change |
| Integration | Server with 1–4 test clients in Studio | Every implementation task; four clients for M0/M1 combat |
| Network | Added latency at 100, 200 and 300 ms | M0 and each later milestone |
| Device | PC, gamepad, reference phone, tablet | M0 and each milestone |
| Published place | Teleport, data store, rejoin | M2 and M4 onward; not established by M0 |
| Security | Malformed and spammed requests; client manipulation; duplicate/replay attempts | M0 combat boundary, then M2, M4, M6 |
| Playtest | Observed groups, no coaching | M1, M3, M5, M6 |

## Fixed cases for every release
Four join; one disconnects in a boss fight; all four down; rest with one declining; die twice before recovery; buy then leave at once; server shutdown.

## Bug priority
1. Data loss, duplication, exploit. Blocks release.
2. Stuck player, crash, unfair hit. Blocks milestone.
3. Everything else.

## Record
For each test: players, devices, Studio/published environment, exact latency, server/client frame measurements, deaths and their causes, correction/telegraph mismatches, failures, confusion and quotes. Mark each result as pass, fail or unverified.

Each specification lists its own detailed testing criteria.

## Related
[[Roadmap]] · [[Task Breakdown]] · [[Risk Register]] · [[Performance and Mobile]]
