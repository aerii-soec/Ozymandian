# Testing Strategy

## Layers
| Layer | What | When |
|---|---|---|
| Unit | State table, damage, level cost, scaling, attribute formula, hit math, data migration | Every change |
| Integration | Server with 1–4 test clients in Studio | Every task |
| Network | Added latency 100, 200, 300 ms | Each milestone |
| Device | PC, gamepad, reference phone, tablet | Each milestone |
| Published place | Teleport, data store, rejoin | M2 and M4 onward |
| Security | Malformed and spammed requests | M2, M4, M6 |
| Playtest | Observed groups, no coaching | M1, M3, M5, M6 |

## Fixed cases for every release
Four join; one disconnects in a boss fight; all four down; rest with one declining; die twice before recovery; buy then leave at once; server shutdown.

## Bug priority
1. Data loss, duplication, exploit. Blocks release.
2. Stuck player, crash, unfair hit. Blocks milestone.
3. Everything else.

## Record
For each playtest: players, devices, ping, deaths and their causes, confusion, quotes.

Each specification lists its own testing criteria.

## Related
[[Roadmap]] · [[Risk Register]] · [[Performance and Mobile]]
