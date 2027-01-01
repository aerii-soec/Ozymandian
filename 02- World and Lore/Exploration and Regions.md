# Exploration and Regions

> **Region 1 launch update (2027-01-02):** the [Region 1 launch specification](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) is the canonical implementation plan for `roblox-game/`. Historical M0/slice material below is retained for reference; conflicting class, world, progression, equipment, population, session and boss assumptions are superseded. No legacy code or data is deleted by this planning change.

Status: region names Confirmed; order and rules Proposed.

## Purpose
Curiosity guides the player, not a checklist.

## Player-facing behavior
Broken statues point the way. No quest markers; a journal records what people said.

## Rules and mechanics
| Order | Region | Opens after | Scope |
|---|---|---|---|
| 1 | Ankle Fields | Start | Vertical slice |
| 2 | Cistern City | Surveyor | Deferred until the slice passes |
| 3 | Salt Mirror | Water Tax | Deferred |
| 4 | Buried Court | Twin Criers | Deferred |

- Only Ankle Fields is designed in detail. The others are deliberately limited to concept until the slice is proven.
- From every obelisk there are at least 3 things to do.
- You can leave a hard boss and return stronger.
- Statues' hands point to the next point of interest.
- Teammate indicators are allowed; objective markers are not.
- Journal entries: who said it, where, and the words.

### Ankle Fields
Heel Camp (start obelisk), the two legs (landmark), a Sweeper yard, a Tally Guard ledger-house, a Jar Runner gully, the dune ridge (high tide) and the dungeon stair (low tide) with its obelisk.

## Technical requirements
- Streaming enabled; landmarks always visible through low-detail persistent models.
- Journal entries are saved flags.

## Dependencies
[[Sand Tide and Hazards]] · [[Shade Obelisks and Dungeons]] · [[Performance and Mobile]]

## Edge cases
- Players spread far apart: each streams their own area; the server still simulates enemies near each.
- Leaving the map edge: soft sandstorm turns you back.
- A guest sees the leader's world, so their own progress may differ.

## Failure conditions
Testers lost with nothing to do; landmarks popping in; skipping the boss by accident.

## Testing criteria
- Testers find the boss without being told.
- From each obelisk a tester names 3 things to try.

## Open questions
- How large is Ankle Fields in studs? Decide from a grey-box walk test.
