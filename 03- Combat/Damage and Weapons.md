# Damage and Weapons

Status: Proposed; numbers provisional.

## Purpose
Predictable damage with no random rolls, and weapons that play differently.

## Player-facing behavior
The sword is quick and safe. The maul is slow, hits harder and fills Fracture faster. The shield blocks well. Anyone can use any of them.

## Rules and mechanics

### Damage formula
`damage = max(1, floor(base × upgrade × (1 + scaling) × motion × (1 − resist)))`

- `upgrade` = 1 + 0.08 × upgrade level (0–5).
- `scaling` = sum of effective STR and DEX × weapon coefficients ([[Attributes and Builds]]).
- `resist` = 0 for all slice enemies.
- Critical: `floor(base × upgrade × (1 + scaling) × 3.0 × (1 + 0.01 × effective CRT) × (1 − resist))`.

### Weapons
| Weapon | Base | Light / third / heavy / Rebuke motion | STR | DEX | Reach |
|---|---|---|---|---|---|
| Sword | 20 | 1.0 / 1.25 / 1.9 / 2.2 | 0.010 | 0.010 | 6 studs, 100° arc |
| Great maul | 32 | 1.0 / — / 1.9 / 2.2 | 0.020 | 0 | 8 studs, 120° arc |
| Shield | — | blocks only | — | — | — |

The maul is two-handed, so blocking with it is a weapon-only block.

### Hit detection
- During Active time the server tests each target against an arc: horizontal distance ≤ reach plus target radius, angle within half the arc, height difference ≤ 5 studs.
- One hit per target per attack. A sword may hit several targets.
- No friendly fire.
- Enemy attacks use the same kind of shapes (arc, circle, line).

## Technical requirements
- Math shapes in a shared pure module, so they run in simulation without physics events (Unverified: U2).
- Each attack has an ID and a set of already-hit targets.
- Walls: if line-of-sight queries are allowed in simulation, block hits through walls; if not, design arenas to avoid thin walls and test.
- Client effects only react to confirmed or predicted results, and can be withdrawn.

## Dependencies
[[Combat]] · [[Fracture]] · [[Attributes and Builds]] · [[Renown and Equipment]]

## Edge cases
- Target dies mid-swing: later targets still hit.
- Attacker staggered before Active: no hit.
- Very large enemies: use several circles.
- Fast movement: test the arc once per step for the whole Active time.

## Failure conditions
Visible hits that do nothing; hits through walls; damage accepted from a client.

## Testing criteria
- Unit tests: sword light with no points = 20, heavy = 38, Rebuke = 44; maul heavy = 60.
- Boundary tests at the reach and arc edges.
- A forged client message cannot change damage.

## Open questions
- Damage types and resistances after the slice?
- More weapon families (spear, bow)?
