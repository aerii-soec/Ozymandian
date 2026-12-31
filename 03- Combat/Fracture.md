# Fracture

Status: Confirmed concept; rules Proposed; numbers provisional.

## Purpose
Reward sustained pressure and teamwork with a visible posture break.

## Player-facing behavior
Stone enemies crack as they are hit. When the meter fills they kneel, and one player can land a heavy critical blow.

## Rules and mechanics
| Source | Sword | Maul |
|---|---|---|
| Light | 10 | 16 |
| Heavy | 25 | 40 |
| Rebuke | 40 | 55 |

- Enemy maximum at 1 player: Sweeper 60, Tally Guard 100, Jar Runner 30, Surveyor 250.
- Co-op multiplier: 1.0, 1.5, 2.0, 2.5 for 1–4 players (Surveyor at 4: 625).
- Starts draining 3 s after the last hit, at 15/s.
- Full meter: kneel 2.5 s. Nothing adds Fracture during the kneel.
- One critical blow per kneel, to the first valid Heavy the server processes. Others deal normal damage.
- After the kneel the meter resets to 0 and is immune for 2 s.

## Technical requirements
- Server-owned values replicated as attributes; cracks and bar are drawn client-side from them.
- A `criticalTaken` flag prevents a second critical.

## Dependencies
[[Damage and Weapons]] · [[Enemies]] · [[Aggro and Scaling]]

## Edge cases
- Fracture and death in the same hit: death wins.
- Two criticals in one step: lower server processing order wins; the other becomes a normal heavy.
- Boss phase change during a kneel: finish the kneel, then change phase.
- A player leaves: rescale maximum, keeping the same percentage.

## Failure conditions
Permanent chain-kneeling; meters that never fill solo; a critical consumed by an attack that missed.

## Testing criteria
- Solo Sweeper (160 HP) kneels after 6 sword lights with no 3 s gap, with no upgrades or attribute points.
- Solo Tally Guard kneels after 4 sword heavies before it dies.
- Four players never get two criticals from one kneel.
- Players describe the cracks as the cue without being told.

## Open questions
- Should the boss's threshold rise after each break?
- The co-op Fracture multiplier (2.5 at 4 players) grows faster than normal enemy HP (2.05). Should they match?
