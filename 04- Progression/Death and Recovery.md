# Death and Recovery

Status: Effigy recovery Confirmed; downed and revive Proposed; numbers provisional.

## Purpose
Make death matter without erasing progress, and give teammates a reason to help each other.

## Player-facing behavior
At 0 HP in a group you go down and can be revived. If you die, your carried Renown waits in your Effigy.

## Rules and mechanics

### Waterskin
3 drinks, each restoring 40% of max HP. 1 s to drink; healing and the charge apply at 0.7 s. Refilled by resting.

### Downed (2 or more players in the session)
- Bleed-out 20 s, then 15 s, then 10 s for later downs; resets on rest.
- Cannot act or be targeted; can crawl slowly.
- Ally holds Interact for 3 s within 6 studs. Revived with 35% HP.
- Damage to the reviver stops the revive.
- Solo: no downed state; death is immediate.

### Death
- Carried Renown goes into your Effigy. Levels, items and upgrades are never lost.
- Respawn at your last obelisk. During a boss fight, spectate until it ends.
- Touch your Effigy to recover all of it.
- Die again first: the old Effigy crumbles and its Renown is gone.
- Dying with 0 Renown leaves an existing Effigy unchanged.
- Each player has their own Effigy; only the owner sees and collects it.

### Party wipe
All players down or dead: everyone dies, the encounter resets.

## Technical requirements
- Effigy saved in the profile (region, position, amount) and shown in any session of that region.
- Server picks the position: the last safe ground; for boss deaths, outside the arena entrance.

## Dependencies
[[Combat]] · [[Sessions]] · [[Data Persistence]] · [[Sand Tide and Hazards]]

## Edge cases
- Pit death: Effigy at last safe ground.
- Effigy spot buried by the tide: move to the nearest valid point of that obelisk area.
- Reviver disconnects: revive cancels, bleed-out continues.
- Boss dies while you are downed: you stand up and get rewards.
- Leaving while downed counts as death.

## Failure conditions
Unreachable Effigy; Renown duplicated; a player left downed forever.

## Testing criteria
- Two deaths in a row leave exactly one Effigy.
- Effigy survives rejoining.
- All four down at once triggers one clean wipe.

## Open questions
- Should solo players get one self-revive?
