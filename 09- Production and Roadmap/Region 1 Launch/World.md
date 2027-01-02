# World and level design — five regions
Status: owner-approved topology, Region 1 scope; locations/quantities provisional.
Reference source: roblox-game/src/shared/Data/RegionDatabase.luau, WorldConfig, TerrainBuilder, MonumentBuilder, SpatialGridService, RegionGates.

## Region 1 detailed rebuild references
The dedicated [Phase 18R Region 1 world reconstruction](World%20Rebuild/README.md) includes the latest source-coordinate manifest and detailed navigation, encounter, quest, dungeon and art references. Use it for actual Region 1 work rather than the five-region concept map.

## Visual references

![Top-down terrain design map](World%20Map%20-%20Top%20View.jpg)

The top view establishes region adjacency, major terrain and four gates. It is a concept, not a scale drawing or final asset. Do not recreate the artwork pixel-for-pixel in Roblox.

[Open the illustrated world atlas](World%20Map%20-%20Atlas.jpg) for biome and architectural mood; it uses an angled viewpoint, while the top view is the layout reference.

## Global layout
Use the existing plus-shaped region arrangement as the starting coordinate system, with natural rocky barriers in the corners. North = negative Roblox Z; east = positive X. One continuous landmass, no teleport between open-world regions. A future expansion may enlarge or reshape bounds only after profiling, route and coordinate migration validation.
| ID / region | Location | Current X,Z bounds (studs; half-open) | Visual language | Future progression |
|---|---|---|---|---|
| Region1_Desolation / The Wastes of Desolation | Center | X -512..512; Z -512..512 | Ochre dunes, broken colossi, bronze fortress, glass canyons, buried sanctums | Launch: Khem-Ra, Ankh-Vor |
| Region2_Gardens / The Sunken Gardens of Aethelgard | West | X -1536..-512; Z -512..512 | Emerald drowned forest, canals, flooded temples | Vespera and Thalor |
| Region3_Forges / The Calcified Forges of Hubris | East | X 512..1536; Z -512..512 | Charcoal basalt, amber furnaces, canals of molten material, industrial ruins | Malok and Glass-Weaver |
| Region4_Orrery / The Grand Orrery of Scribes | South | X -512..512; Z 512..1536 | Violet slate, astrolabe rings, libraries, observatories | Orren and Archivist |
| Region5_Necropolis / The Necropolis of the Colossus | North | X -512..512; Z -1536..-512 | Black basalt and gold, tomb avenues, throne citadel | Triumvirate, Phidias, Ozymandias |
The existing future boss database is not an implementation commitment for Regions 2–5. The global atlas is a visual direction reference, not exact geometry. Use the coordinate layout below as authoritative over artwork.

```text
                            NORTH (-Z)
                      [5 NECROPOLIS]
                        Eclipse Causeway
                              |
 WEST (-X) [2 GARDENS]--Canal--[1 WASTES]--Kiln Road--[3 FORGES] EAST (+X)
                              |
                         Scribes' Stair
                        [4 ORRERY]
                            SOUTH (+Z)
```
Each gate links to the region named in RegionGates. Existing unlock graph: Ankh-Vor -> Region 2, Thalor -> Region 3, Glass-Weaver -> Region 4, Archivist -> Region 5; release eligibility overrides preview flags. Region 1 completion requires both story bosses; keep future eligibility in save and physically/server-side close all unfinished boundaries, including fast travel, old saves, map teleports and dev switches.

## Region 1 districts and routes
| District | Placement direction from Threshold | Encounter/content role | Reward/return reason |
|---|---|---|---|
| Threshold Camp | Center, current spawn (0,0) | safe hub, Traveller, blacksmith, merchants, training, monolith | prepare, level, equip, refine build |
| Broken Colossi | west/northwest | scavenger packs, collapse passages, ruins | early gear, secret route, spear/dagger |
| Gates of Dust | east/southeast, preserve Khem-Ra anchor (300,150) | garrison, watchtowers, side entrances, fortress dungeon | Khem-Ra, Sand-Strider, weapon/route |
| Bone Dunes | west/southwest, preserve Ankh-Vor anchor (-330,90) | leviathan skeletons, ambushes, aerial enemies | Ankh-Vor, chapter victory |
| Glass Ravines | southeast, avoid arena footprint | zoners, storms, scholar laboratories, canyon paths | magic equipment, shortcut |
| Buried Sanctum | south, surface-to-underground connected dungeon | false idols, rites, traps, multiple entrances | cleric gear, lore, unlockable return path |
| Fallen Court | north, former Colossus position (0,-124) | ruins, late combat, foreshadow final region | treasure, story; no Colossus boss |
| Inner Empire Canal | western border | checkpoint, sealed future gate, concluding interaction | personal Region 1 completion flag |
Use all three current Region 1 monoliths as a starting point; revise/reposition without orphaning saves. Aim for 8 total, short return routes and at least 3 meaningful choices visible or hinted from each checkpoint. Two major dungeons = Gates fortress and Buried Sanctum; both public, connected to surface. Boss arenas are the only private encounter space. No invisible teleports between ordinary subareas.
 
### Exploration pacing and density
- Greybox first; measure walking/sprinting and combat detours before expanding current 1024×1024 footprint. Density is more important than size. Prefer vertical relief, tunnels, switchbacks, broken giant limbs and landmark silhouettes.
- 6–8 small ruins and garrisons, 15–20 discoveries, 8–12 shortcuts; unique rewards, no copies solely for filler. Safely bypass or retreat from hard enemies. Main routes avoid mandatory grinding and arbitrary item gates.
- Teach one new mechanic per early encounter, then combine mechanics (e.g. guard + archer + horncaller) in later encounters. Every mob type has at least one authored showcase and a later mixed encounter, not uniform random per-chunk distribution.
- Sand-Strider gives optional aerial access to treasure and shortcuts. No player can trap themselves by missing a dash.
- Sand Tide concept: weather cycles reveal optional entrances or relics, affect enemy patrols, and change visibility; never block mandatory routes or expire player progress. Shared weather in public world, not personal rest-triggered reset. Telegraph storms and provide shelter; avoid seizure-like effects and camera shake by accessibility options.
- 5 questlines, use existing Traveller, Mika, Kaelen, Maiden and Vael as candidates after checking quests/NPC data. Replace old Colossus/remembrance/ending requirements with Region 1 stages; no quest should require unavailable content.

## Cinematic and chapter
Intro 60–90 s, skippable and local/private: Zenith of Gold, sun fractures, centuries of sand, chosen character awakens, Traveller. Original narration: "The king commanded the heavens to remember him. Even the sun was made to serve. Yet stone forgets. Gold decays. And eternity is a promise no mortal can keep. Now, beneath the ruins of his ambition, another rises without a name." Reuse CinematicController. Character saved before playback; input gated; abort/skip restores control exactly once. No cinematics replay automatically on Continue after completion. End after both bosses: canal interaction, personal completion flag, return to accessible gameplay (no forced NG+).
