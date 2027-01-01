# Data Persistence

> **Region 1 launch update (2027-01-02):** the [Region 1 launch specification](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) is the canonical implementation plan for `roblox-game/`. Historical M0/slice material below is retained for reference; conflicting class, world, progression, equipment, population, session and boss assumptions are superseded. No legacy code or data is deleted by this planning change.

Status: Proposed.

## Purpose
Never lose or duplicate progress.

## Player-facing behavior
Your character is as you left it, on any device.

## Rules and mechanics

### Profile (DataStore `PlayerData_v1`, key `p_<userId>`)
version, level, renown, attribute points, unspent points, owned weapons and upgrades, equipped, discovered obelisks, journal flags, world flags (bosses, tide), boss credit, effigy, free respec used, session lock.

### Session record (MemoryStore, 5 minute expiry)
reserved server ID, party, HP, Waterskin charges, downed state.

### Save moments
Obelisk touch, purchase, level up, death, recovery, boss defeat, rest, leaving, shutdown, and every 120 s.

## Technical requirements
- `UpdateAsync` for all writes.
- Session lock: server job ID and expiry 180 s, refreshed every 60 s. A second server waits and retries; it may take over only after expiry.
- Retry with backoff; queue one write per player at a time.
- Schema version with migration functions.
- Documented limits: 4,194,304 characters per value; per-server budget 60 + 40 × players reads and writes per minute.
- Requests can fail during shutdown, so never rely only on `BindToClose`.
- Separate test data store for development.

## Dependencies
[[Sessions]] · [[Renown and Equipment]] · [[Death and Recovery]]

## Edge cases
- Load fails: do not create a blank profile over it; keep the player in Camp and retry.
- Corrupt or future version: refuse to save, log.
- Lock lost during play: stop writing and return the player to Camp.

## Failure conditions
Blank overwrite; rollback after a purchase; two servers writing one profile.

## Testing criteria
- Unit tests for migration and sanitizing.
- Force save failures and server shutdown; no loss beyond the last 120 s of unsaved non-purchase changes.
- Rapid rejoin 20 times: no duplication.

## Open questions
- Data deletion and support restore procedure?
