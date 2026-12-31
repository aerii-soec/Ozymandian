# Combat

All numbers are untested starting values. Keep them in one config module so they are easy to tune.

## Actions
| Action | PC | Gamepad | Touch | Stamina |
|---|---|---|---|---|
| Light attack | Left click | RB | Attack tap | 15 |
| Heavy attack | R | RT | Attack hold | 28 |
| Block | Right click | LB | Block hold | Per hit, 10–30 |
| Rebuke | Heavy just after a block | RT | Attack hold | 22 |
| Dodge | Space | B | Dodge | 20 |
| Lock on | Q | R3 | Lock | 0 |
| Drink Waterskin | F | X | Flask | 0 |

## Stamina
- Maximum 100. Regenerates 40 per second after 0.8 s without spending.
- Half regeneration while blocking.
- An action needs more than 0 stamina; it can empty the bar.
- A block that empties the bar staggers you.

The Minecraft project used 10 per second. That is too slow for this style of fight.

## Timing
- **Dodge:** 0.6 s total, invulnerable from 0.10 s to 0.40 s.
- **Rebuke window:** 0.35 s after a successful block.
- **Input buffer:** 0.25 s.
- **Enemy windup:** at least 0.5 s for basic attacks.

## Fracture
- Each enemy has a Fracture meter. Light 10, heavy 25, Rebuke 40.
- Starts draining 3 s after the last hit.
- Full meter: enemy kneels for 2.5 s and can be struck once for 3× damage.
- Sweeper 60, Tally Guard 100, Surveyor 250.

## Build order
1. Dodge and light attack
2. Stamina
3. One enemy with a single clear attack
4. Block and Rebuke
5. Fracture
6. Lock on and touch controls polish

Test touch controls from step 1.
