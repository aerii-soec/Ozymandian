# Sessions

Status: 4 players Confirmed (C1); structure Proposed.

## Purpose
Put up to four players in a private, stable expedition.

## Player-facing behavior
Meet at the Camp, form a party, set out together. If you drop, you can rejoin.

## Rules and mechanics
- Maximum 4 players. 1–3 allowed (Proposed).
- **Camp** (public place): party invite, ready check, leader starts.
- **Expedition** (reserved server, max 4): the game itself.
- **World state** (bosses defeated, dungeon open, tide) is loaded from the leader's save.
- **Personal state** (level, Renown, gear, Effigy, boss credit) is always your own.
- No joining an expedition mid-way, except rejoining.
- **Disconnect:** profile saves at once; a session record keeps HP and Waterskin charges for 5 minutes. Rejoin restores them.
- Leaving while downed or at 0 HP counts as death.
- **Leader leaves:** world state continues; the next player leads votes. Later world progress is not written to the old leader's save, or to anyone else's world; personal rewards and boss credit still save.
- **Everyone leaves:** enemies and the current fight reset; saved progress stays.

## Technical requirements
- `TeleportService:TeleportAsync` with a server-generated `ReservedServerId`.
- Confirm arrival with a non-empty `game.PrivateServerId` and `game.PrivateServerOwnerId == 0`.
- Party membership and leader stored server-side in MemoryStore; do not trust TeleportData.
- Admit only listed user IDs.
- Release the data lock before teleporting.
- Must be tested in a published place; Studio playtests do not cover teleporting.
- M1 uses one place limited to 4 players, with no teleport.

## Dependencies
[[Data Persistence]] · [[Networking and Security]] · [[Aggro and Scaling]] · [[Co-op Play and Rewards]]

## Edge cases
- Teleport fails for one player: retry twice, then offer rejoin from Camp.
- Server crash: players return to Camp; world state is as last saved.
- Rejoin after 5 minutes: enter only if a slot is free, with fresh resources at the last obelisk, and count as dead if downed when leaving.
- Player in two devices: the newer join waits for the lock.

## Failure conditions
A fifth player admitted; a stranger entering a private expedition; progress lost in a teleport.

## Testing criteria
- Four accounts on mixed devices travel together 10 times without loss.
- Kill one client in a fight and rejoin within 5 minutes.
- A direct join attempt by an unlisted user is rejected.

## Open questions
- Public matchmaking for strangers?
- Friend-only option at launch?
- Should world progress pass to the new leader's save when the leader leaves?
