# Networking and Security

Status: Proposed.

## Purpose
Trust the client with intentions only.

## Player-facing behavior
Invisible when working.

## Rules and mechanics

### Input actions (affect the simulation)
Move, camera direction, aim direction, light, heavy, block, dodge, sprint, drink, interact.

### Remote events (discrete requests)
| Request | Validation |
|---|---|
| Party invite, accept, ready, start | In Camp, size ≤ 4, leader for start |
| Level up, upgrade, respec | At obelisk, out of combat, can afford |
| Rest or travel vote | In range, vote open, discovered destination |
| Equip | Owned item, out of combat |
| Ping | Rate 1/s, position within view range |
| Lock or settings | Stays client-side; not sent |

Server to client: rewards, vote state, messages.

Every handler checks argument types, finite numbers, ranges, rate limit and current state, and ignores bad input silently with a log.

### Threats
| Threat | Defense |
|---|---|
| Fake damage or Renown | No such request exists |
| Speed or teleport hacks | Server authority |
| Remote spam | Rate limits |
| Duplication through rejoin | Session lock, atomic updates |
| Forged teleport data | Server-side session record |
| Quitting to avoid death | Rules in [[Sessions]] |
| Idle farming | Contribution rule |
| Aim assistance bots | Accepted limitation in co-op |

## Technical requirements
- One server module routes and validates all remotes.
- Attributes for predicted state are written only inside the simulation.
- Remote events may arrive out of order with attribute changes; never rely on order.

## Dependencies
[[Roblox Architecture]] · [[Data Persistence]] · [[Sessions]]

## Edge cases
- Very high ping: play continues; no extra leniency granted by client claims.
- Invalid direction vector: replace with facing.

## Failure conditions
Any client message that grants value or changes another player's state directly.

## Testing criteria
- A test client sends wrong types, huge numbers, NaN and 1,000 requests per second: no error, no gain.

## Open questions
- What logging and moderation tools are needed at launch?
