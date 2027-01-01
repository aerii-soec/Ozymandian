# Aggro and Scaling

> **Region 1 launch update (2027-01-02):** the [Region 1 launch specification](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) is the canonical implementation plan for `roblox-game/`. Historical M0/slice material below is retained for reference; conflicting class, world, progression, equipment, population, session and boss assumptions are superseded. No legacy code or data is deleted by this planning change.

Status: Proposed; numbers provisional. All threat, target choice and scaling are server-owned. Four-player encounter behavior is a required M0 validation, not an established result.

## Purpose
Keep fights fair and challenging from 1 to 4 players.

## Player-facing behavior
Enemies react to who is hurting or near them, don't all pile on one person, and are tougher with more players without hitting harder.

## Rules and mechanics

### Threat
- Damage adds threat ×1; Fracture added ×1.5; reviving adds 20; proximity adds 5/s within 10 studs.
- Threat decays 10% per second.
- Switch only if another player exceeds the current target by 20%, at least 3 s after the last switch, and never during a windup or swing.
- Downed, dead and unreachable players are ignored.
- At most 2 enemies attack the same player at once; others circle.

### Scaling by player count
| Players | 1 | 2 | 3 | 4 |
|---|---|---|---|---|
| Boss HP multiplier | 1.0 | 1.65 | 2.3 | 2.95 |
| Surveyor HP | 1,200 | 1,980 | 2,760 | 3,540 |
| Normal enemy HP | 1.0 | 1.35 | 1.7 | 2.05 |
| Fracture maximum | 1.0 | 1.5 | 2.0 | 2.5 |

- Enemy damage and count do not scale in the slice.
- An encounter starts when an enemy or linked group first gains a target, and ends when all of them are dead or have reset. It has one ID, used for scaling and rewards. A boss fight is one encounter.
- Player count is fixed when the encounter starts, counting players within 150 studs.
- Death does not rescale. A disconnect rescales after 15 s, keeping HP and Fracture percentages.

## Technical requirements
- Server-only threat table per enemy, evaluated about 4 times per second. Client proximity/UI never assigns aggro.
- Server chooses each enemy target, attack token and telegraph phase. Replicate enough stable state for all four clients to display the same enemy target/telegraph; clients do not start or resolve enemy attacks from local animation timing.
- Attack tokens released on stagger, death or timeout. Resolve simultaneous player attacks and enemy interruption in a stable server order.
- Cooperative Fracture accumulation and break resolution are server-side. Replicate one confirmed break event so four players do not each apply a separate break/reward.
- Disconnect scaling is an authoritative encounter transition. Keep HP and Fracture percentages as specified; clients render the replicated encounter state rather than recalculating count.

## Dependencies
[[Enemies]] · [[The Surveyor]] · [[Fracture]] · [[Sessions]]

## Edge cases
- Equal threat: nearest player.
- Everyone out of reach: return home and reset after 6 s.
- A player waiting outside a boss arena does not count.

## Failure conditions
An enemy frozen between targets; one player never targeted; scaling that makes solo or four players trivial.

## Testing criteria
- Target changes follow the 20% and 3 s rules in a scripted test.
- Boss time-to-kill for 4 players is within 30% of solo.
- Never more than 2 simultaneous attackers on one player.
- M0 T-06 uses one server-controlled Sweeper and four simultaneous combatants to verify threat selection, target changes, attack tokens and replicated telegraph timing.
- M0 verifies cooperative Fracture break is applied once and visible consistently to all four players, including when their attacks land in the same simulation step.
- T-07 repeats the encounter at 100, 200 and 300 ms simulated latency and records client-to-client telegraph/target disagreement and server simulation cost.

## Open questions
- Should more players add enemies or attack patterns later?
