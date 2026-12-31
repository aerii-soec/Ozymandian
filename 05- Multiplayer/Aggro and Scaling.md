# Aggro and Scaling

Status: Proposed; numbers provisional.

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
- Server-only threat table per enemy, evaluated about 4 times per second.
- Attack tokens released on stagger, death or timeout.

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

## Open questions
- Should more players add enemies or attack patterns later?
