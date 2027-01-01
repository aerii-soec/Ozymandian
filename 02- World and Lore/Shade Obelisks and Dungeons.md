# Shade Obelisks and Dungeons

> **Historical scope.** Start with [CODEX_REGION1.md](../CODEX_REGION1.md). The [Region 1 launch package](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) supersedes conflicting proposals and milestone order here. Earlier validation evidence and unresolved risks remain relevant.

Status: obelisks Confirmed; rules and layout Proposed; numbers provisional.

## Purpose
Safe points that pace the risk, and one hand-built dungeon.

## Player-facing behavior
Touch an obelisk to save and improve. Rest together to heal and refill, which brings ordinary enemies back.

## Rules and mechanics

### Obelisks
- **Touch (personal):** save, set respawn point, level up, upgrade, respec. No healing.
- **Rest (party):** full HP and stamina, Waterskin refill, downed counters reset, ordinary enemies return, tide toggles. Bosses stay defeated.
- Rest needs every living player within 30 studs, out of combat, confirming within 30 s. Solo rests at once. A player idle for 60 s is not required.
- Travel between discovered obelisks moves the whole party, with the same confirmation.
- Dead players respawning do not reset the world.

### Surveyor's Undercroft
Stair → counting hall → archive loop with a shortcut back → inner obelisk → boss arena.

### Enemy placement (starting budget)
| Area | Sweeper | Tally Guard | Jar Runner |
|---|---|---|---|
| Ankle Fields | 12 | 4 | 6 |
| Undercroft | 6 | 5 | 6 |

Renown: 18 × 30 + 9 × 60 + 12 × 20 = 1,320.

Rules: teach each enemy alone first; then pairs; no more than 6 in one fight; none within 30 studs of an obelisk.

## Technical requirements
- Spawn points with IDs; server respawns on rest.
- Vote state is server-owned with a timeout.
- Discovered obelisks are saved per player.

## Dependencies
[[Sand Tide and Hazards]] · [[Enemies]] · [[Renown and Equipment]] · [[Sessions]]

## Edge cases
- Player joins combat during a vote: vote cancels.
- Voter disconnects: recount.
- Downed player: rest unavailable until revived or dead.

## Failure conditions
One player blocking rest forever; enemies respawning on top of players; unlimited healing by touching.

## Testing criteria
- Rest with 1 and 4 players; one declines; one idles.
- Shortcut stays open after rest.

## Open questions
- Should the leader be able to force a rest?
