# Attributes and Builds

> **Region 1 launch update (2027-01-02):** the [Region 1 launch specification](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) is the canonical implementation plan for `roblox-game/`. Historical M0/slice material below is retained for reference; conflicting class, world, progression, equipment, population, session and boss assumptions are superseded. No legacy code or data is deleted by this planning change.

Status: free build Confirmed (C3); attributes Proposed; numbers provisional.

## Purpose
Let players shape a character by choices, not by class.

## Player-facing behavior
Every level gives one point for any attribute. Specialization comes from attributes and weapons, and can be redone.

## Rules and mechanics
| Attribute | Effect per effective point | In slice |
|---|---|---|
| VIT | +8 max HP | Yes |
| STR | Weapon scaling, mostly heavy weapons | Yes |
| DEX | Weapon scaling, quick weapons | Yes |
| AGI | +3 max stamina | Yes |
| CRT | +1% critical damage | Yes |
| INT | Rite power | Hidden until rites exist |

- Base 100 HP, 100 stamina, all attributes 0. No class choice.
- **Diminishing returns:** points 1–20 count fully, 21–40 at half, above 40 at a quarter. `eff(p) = min(p,20) + 0.5 × clamp(p−20,0,20) + 0.25 × max(p−40,0)`.
- One point per level. Slice level cap 20.
- No attribute requirements on equipment.
- Example directions, not classes: heavy hitter (STR, VIT), skirmisher (DEX, AGI), breaker (STR, CRT).

## Technical requirements
- Derived stats computed by one pure server module from saved points; never saved themselves.
- Menu shows before and after values.

## Dependencies
[[Renown and Equipment]] · [[Damage and Weapons]] · [[Data Persistence]]

## Edge cases
- Raising VIT or AGI: maximum rises; current value is not refilled.
- Rebalancing: recompute from points; offer a free respec.
- Unspent points persist.

## Failure conditions
One attribute clearly best for every weapon; negative or duplicated points; a build that cannot finish the slice.

## Testing criteria
- Points spent plus unspent always equals level − 1.
- `eff(20)=20`, `eff(40)=30`, `eff(60)=35`.
- A tester can finish the boss with all points in any one combat attribute, though it may be harder.

## Open questions
- Post-slice level cap?
- What rites does INT power?
