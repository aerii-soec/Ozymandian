# Renown and Equipment

> **Region 1 launch update (2027-01-02):** the [Region 1 launch specification](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) is the canonical implementation plan for `roblox-game/`. Historical M0/slice material below is retained for reference; conflicting class, world, progression, equipment, population, session and boss assumptions are superseded. No legacy code or data is deleted by this planning change.

Status: Renown Confirmed; rules Proposed; numbers provisional.

## Purpose
One currency with a real choice: levels or gear.

## Player-facing behavior
Defeat enemies to earn Renown. At an obelisk, level up, upgrade a weapon or respec.

## Rules and mechanics

### Income
Sweeper 30, Tally Guard 60, Jar Runner 20, Surveyor 1,500. Every eligible player receives the full amount ([[Co-op Play and Rewards]]).

A planned full clear gives about 1,320 plus the boss: 2,820, just enough for level 6. See [[Shade Obelisks and Dungeons]].

### Level cost
Cost of the next level = floor(100 × level^1.5)

| Current level | Cost | Total to reach next level |
|---|---|---|
| 1 | 100 | 100 |
| 5 | 1,118 | 2,819 |
| 10 | 3,162 | — |
| 20 | 8,944 | beyond slice cap |

Total Renown to reach level 8 is 6,140; level 10 is 11,102; level 20 is 67,128. The cap of 20 is far above what one slice run gives.

### Equipment
- Slots: main hand, off hand (shield or empty), one charm (no charms in the slice). No armor yet.
- Slice items: sword and shield at start; maul found in the dungeon.
- Upgrades +1 to +5, costing 300 × new level (4,500 total). Each adds 8% base damage.
- The maul is two-handed: while it is equipped, the shield is put away and gives no block bonus.
- Change equipment out of combat (defined in [[Combat]]).

### Respec
At an obelisk, out of combat. First free, then 50 × level Renown. Refunds all points; level and weapon upgrades stay.

## Technical requirements
- Server performs every purchase atomically: check, deduct, grant, save.
- Client sends intent only (what to buy), never price.

## Dependencies
[[Attributes and Builds]] · [[Data Persistence]] · [[Shade Obelisks and Dungeons]] · [[Death and Recovery]]

## Edge cases
- Double tap on buy: one purchase.
- Not enough Renown: refuse with a message.
- Already own a found weapon: nothing duplicated.
- Player at cap: Renown still usable for upgrades.

## Failure conditions
Renown created or lost by retries or rejoining; levels without payment.

## Testing criteria
- Spam 100 purchase requests: balance never negative.
- Median tester reaches level 4–5 before the boss (one full clear gives level 4; clearing respawned enemies once more gives level 5).
- Purchases survive immediately leaving the game.

## Open questions
- Is farming income too slow or too fast?
- Charm effects?
