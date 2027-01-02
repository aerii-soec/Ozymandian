# Phase 18 | Shared world and boss encounters

Source changes packaged locally in `roblox-game/build/Ozymandian Latest.rbxlx`. Runtime acceptance remains open. No tests were run.

## Playing together

- Use M, D-pad Left or PARTY to invite players on the same server, manage a party of up to four, or leave. Invitations expire after 30 seconds. The roster shows health and district.
- Gather within 36 studs of a fog gate and interact. Solo players also confirm. The ready check lasts up to 18 seconds. Only eligible players who opt in enter the fight.
- Each attempt uses a separate arena on the same server. The roster locks on entry. Boss health scales with the number entering. Victory returns survivors to the gate. Death uses the personal checkpoint. Empty arenas and attempts older than 30 minutes are cleaned up.
- Reward eligibility follows participation on the active slot. Repeating a boss does not duplicate first-clear essence. Rest is personal. Public enemies respawn on timers and weather is shared.

## Exploring

The eight districts are a terrain greybox. The Gates fortress and underground Sanctum have continuous public entrances. The Travel tab lists routes. Eight monoliths include the three original checkpoint IDs. Look for return winches, shelter tents, elevated paths and caches. Sand Tide exposes two caches and changes patrol pressure.

## Deferred acceptance

Verify visibility and friendly-fire prevention with more than four players on one server, simultaneous attempts at the same boss, both boss clears, late responses, disconnects, death and cleanup. Check slot rewards, old saves, rejoining, all eight checkpoints, dungeon access, shortcuts and map edges. Studio reported unavailable API services, so persistence could not be assumed in the reported session. The reported asset ID 203785492 was not found in the project.

The client startup fix removes an extra end in HostileAnimator. Reopen the rebuilt place for the updated source. The open Studio session was left untouched.

## World rebuild (planned)
See [Phase 18R world reconstruction](World%20Rebuild/README.md) for replacement of the visual greybox while preserving multiplayer, saved IDs and release gates. This is a design handoff; Studio acceptance remains open.
