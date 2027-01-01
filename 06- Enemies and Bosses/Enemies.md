# Enemies

> **Region 1 launch update (2027-01-02):** the [Region 1 launch specification](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) is the canonical implementation plan for `roblox-game/`. Historical M0/slice material below is retained for reference; conflicting class, world, progression, equipment, population, session and boss assumptions are superseded. No legacy code or data is deleted by this planning change.

Status: the three enemies are Confirmed concepts; stats Proposed and provisional.

## Purpose
Each enemy teaches one combat skill.

## Player-facing behavior
Every attack has a pose and a sound before it lands.

## Rules and mechanics
| Enemy | HP | Fracture | Attack (damage / guard cost / windup) | Behavior | Teaches |
|---|---|---|---|---|---|
| Sweeper | 160 | 60 | Arc 18 / 15 / 0.7 s | Slow broom-glaive arcs, never stops cleaning | Dodge and punish |
| Tally Guard | 200 | 100 | Double thrust 16 each / 12 / 0.6 s | Stone shield, takes half damage from light attacks to the front | Heavy hits and Fracture |
| Jar Runner | 40 | 30 | Burst 30 / 25 / 1.0 s | Rushes, then bursts into sand (radius 8) | Spacing |

States: Idle, Alert, Approach, Windup, Active, Recovery, Stagger, Kneel, Return, Dead.

- Alert at 30 studs with line of sight, or when damaged.
- Return home beyond 80 studs; heal fully after 6 s there.
- Heavy hits stagger Sweepers and Jar Runners; a Tally Guard only kneels.
- Tally Guard's front reduction lowers damage only; Fracture is added in full.
- HP must be high enough that an enemy meant to kneel fills its meter before it dies. Sweeper HP was 80 and Tally Guard HP was 140; both died first ([[2026-12-31 Audit Follow-up]]).
- At most 12 enemies are awake per server (see [[Performance and Mobile]]); those nearest a player wake first.
- A Jar Runner killed before bursting does no damage and gives Renown; one that bursts gives none.

## Technical requirements
- Server-only AI; data-driven definitions (stats, shapes, timings) in one module.
- Simple pathfinding with a straight-line shortcut when visible.
- AI sleeps when no player is within 120 studs.

## Dependencies
[[Damage and Weapons]] · [[Fracture]] · [[Aggro and Scaling]] · [[Shade Obelisks and Dungeons]]

## Edge cases
- Pushed off navigable ground: return home.
- Target dies mid-windup: finish the swing.
- Burst hits several players once each.

## Failure conditions
Attacks without a visible cue; enemies stuck on geometry; attacking through walls.

## Testing criteria
- Testers name the cue for each attack.
- 10 minutes of AI with 4 players produces no stuck enemy.

## Open questions
- Should Tally Guard's front reduction apply to maul lights?
- Jar Runner (40 HP, 30 Fracture) dies before it can kneel. Is that intended?
- With upgrades or attribute points, kills can again come before the kneel. Is that acceptable?
