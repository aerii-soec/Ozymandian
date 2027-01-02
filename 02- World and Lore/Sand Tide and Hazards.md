# Sand Tide and Hazards

> **Historical scope.** Start with [CODEX_REGION1.md](../CODEX_REGION1.md). The [Region 1 launch package](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) supersedes conflicting proposals and milestone order here. Earlier validation evidence and unresolved risks remain relevant.

Status: Sand Tide Confirmed; rules Proposed; numbers provisional.

## Purpose
The same place offers different routes, so the desert feels alive.

## Player-facing behavior
After a party rest the sand may have moved. The obelisk shows the coming tide, and a short view shows what changed.

## Rules and mechanics
- Two states: High and Low. Start High.
- In the slice each completed party rest toggles the state.
- **Low:** the dungeon stair is open. **High:** the stair is buried; the dune ridge to an optional reward is open.
- Once a party member is inside the dungeon, the tide is locked until all are out. Resting inside never traps anyone.
- Tide is world state, saved to the leader's profile.

### Hazards
| Hazard | Effect |
|---|---|
| Soft sand | Move speed −25% |
| Collapsing crust | Cracks for 1 s, drops you to a ledge, 15% max HP |
| Pit | Return to last safe ground, 20% max HP |

Lethal hazard damage follows [[Death and Recovery]]. Sandstorms are a later idea.

## Technical requirements
- Swap between two prepared model sets on the server; no terrain deformation in the slice.
- Change only when no character or Effigy is inside a changing volume; otherwise relocate them safely.
- Safe ground is recorded every second while grounded outside hazards.

## Dependencies
[[Shade Obelisks and Dungeons]] · [[Exploration and Regions]] · [[Data Persistence]]

## Edge cases
- Joiner or rejoiner: receives the current state before spawning.
- Effigy in a buried spot: moved to the nearest valid point.
- Crust collapsing under several players: applies to each once.

## Failure conditions
A player inside geometry; the dungeon unreachable in both states; clients seeing different tides.

## Testing criteria
- 50 toggles with players standing at boundaries, none stuck.
- All four clients show the same state.
- Testers can say what changed.

## Open questions
- Should the party choose the tide instead of alternating?
