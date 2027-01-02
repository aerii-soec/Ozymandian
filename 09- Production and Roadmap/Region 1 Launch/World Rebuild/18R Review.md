# Region 1 reconstruction review

[Open the local Rojo build](../../../roblox-game/build/Ozymandian%20Latest.rbxlx) in Studio and use Play to generate the world. The temporary inspection places contain development tools and should be discarded after review. The latest build is local only. No release, merge or Phase 19 work.

**Review status** — A through E implemented. F is partial. Further testing was deferred at the owner’s request. The [district views](#district-views) below are from the earlier Studio session.

## A · Baseline at 88bceb8

The canonical Rojo project is roblox-game. The source and local XML place were backed up under %TEMP%/Ozymandian18R-88bceb8 before edits. The 216 CSV records agree with the JSON, including 4 excluded monoliths, 3 excluded loot entries, 4 disabled bosses, 4 legacy NPC stages and 4 unused husk definitions. No coordinate or schema migration is needed.

Studio Play on the backup created 307 route children, 8 monoliths, 5 monuments, 16 staged NPCs, 10 inscriptions and both arena shells. ProfileService reported no API access. Asset 203785492 still reports a type mismatch. The standalone pure suite failed on a missing Data reference. All nine simulation scenarios stopped at the module loader before assertions.

- SpatialGridService consumes EncounterDatabase (25 squads, 60 slots across 20 IDs). QuestService separately owns two Brethren and player-specific stages. WorldObjectConfig's four old husks are unused. A reserve currently gets a visible body even before a call.
- DistrictService owns 16 caches, 7 tents and 8 winches. WorldObjectService owns 15 accessible corpses, Traveller and Sunken Gate. Only Sunken Gate restores from a slot. Loot and NPCs use unfiltered overhead rays. E01 slot 2 shares I06 exactly.
- The old gates are force fields with a second invisible perimeter. TerrainBuilder also writes four unreleased regions. District labels miss the Court checkpoint and the first ravine. The bridge stair meets a solid roof, and the vault wall and reliquary overlap approach space.
- ReleaseContent excludes future regions, the old court encounter, field bosses and endings. ArenaService builds the public approaches and creates private copies. Preserve PartyService, BossBase, the first-clear reward transaction and all save IDs.

## B · Terrain and routes

The shared WastesRoutes paths drive the road grades and map. Thirty polylines connect the main roads, flanking lanes and district loops. DuneMath uses local path buckets and partial voxels for the approaches, canal cut and descent to the vault. TerrainBuilder limits generation to Region 1. Horizon and RegionGates combine ridges, broken structures and physical stops at the west canal, east Kiln Road, north Eclipse Causeway and south Scribes’ Stair. ReleaseContent still controls access.

## C · Public dungeons and returns

- In Gates of Dust, enter from the west breach or front arch, cross the garrison yard, climb either stair, and follow the high crossing at Y 16 to R01. The south exit leads toward Khem-Ra.
- In Buried Sanctum, follow either ramp mouth to the Y −11 floor. Side lanes pass five reliquaries, the archive and scripture. The east stair reaches the roof. Both dungeons stay on the public map.
- Masonry, Dungeons and Passages separate ornament from floors and ramp colliders. Eight winches and Sunken Gate share physical openings. Restoring a slot can reopen its discovered shortcuts. A passerby does not receive personal discovery credit for someone else’s opening.

## D · Encounters and discoveries

Walkable selects terrain or the specified structural layer. E01 and I06 keep their common anchor with a flat tablet. The colossus toes have two cutouts for U06 and U08. R03 and U33 have more clearance. A decorative needle at X 209 moved from Z 323 to 315 so R16 keeps its landing. The reward requires the personal Sand-Strider unlock and sufficient height. R01 keeps the existing Watch captain’s key label and gate_halberd grant pending a content decision.

The 25 squads retain all 60 slots and 20 types. Two horn reserves wait for a call before spawning. Grounding, line of sight and pursuit respect dungeon layers. The two fog gates use the existing ready checks and private party encounters. The public world keeps 15 corpse rewards, 16 caches, 10 inscriptions, five poem monuments, eight monoliths, seven camps, the Traveller, 16 NPC stages and both Brethren. First Steps recognizes all monoliths. Travel requests streaming before the move.

No changes to the profile schema, character slot keys, saved item IDs, weapon skill definitions or party membership rules. No persisted profiles were migrated.

## E · Art and mobile presentation

The four diagrams guided layout and the atlas guided materials and silhouettes. DistrictArt, Waystations, Horizon and the monument builders use original modular geometry. Look for the camp cistern and sails, the quarry hand tunnel and kiln, fortress parapets, fossil arches, glass viaduct and Sunwell, salt-lit galleries, vacant throne and dry lock. The world uses existing wind audio and adjusted daylight. Some stretches remain sparsely dressed. Character and equipment remodeling remain outside this pass.

The map shares the road graph. Private arenas keep combat actions available at long range. The final package also includes a map backdrop, larger travel confirmation, shorter touch actions and separation of weather and boss information. Those last UI changes were packaged after testing stopped.

### Skills applied

- `roblox-world-building`, `roblox-physics`, `roblox-performance` and `roblox-architecture` guided modular construction, simple ramp collision, non-queryable ornament, spatial buckets and atomic arena streaming.
- `roblox-npc-ai`, `roblox-security` and `roblox-networking` guided enemy leashes, visibility, reserve activation, server-owned grants and private encounter isolation.
- `roblox-ui` and `roblox-input` guided safe insets, touch controls and the four-skill palette. `roblox-audio` and `roblox-characters-animation` guided reuse of ambient sounds and existing rigs.
- `roblox-tooling`, `roblox-studio-mcp`, `roblox-testing` and `roblox-code-review` guided Rojo packaging, isolated Play sessions, simulated parties, route checks and review of placement changes.

## F · Evidence gathered before testing was paused

The commands below ran from roblox-game with Luau on Windows and Python UTF-8 mode. The harness was updated for missing imports, current schema and equipment names, engine stubs and the private arena model.

| Earlier run | Result |
| --- | --- |
| `luau-compile --null` over src | 160 source files compiled before the last UI edits |
| `python tests/run.py <luau>` | 162 checks passed |
| `python tests/sim/run.py <luau> characters.luau` | 10 passed |
| `python tests/sim/run.py <luau> release.luau` | 77 passed |
| `python tests/sim/run.py <luau> world18r.luau` | 319 passed |
| `rojo build default.project.json -o "build/Ozymandian Latest.rbxlx"` | Local build packaged, without temporary Studio hooks |

Seven older simulations still fail. Bosses expects public dormant rigs. Client and exploration expect a trace at startup. Progression expects a rest to respawn husks. Narrative encounters a thin threshold_bow entry. Openworld expects unavailable chunk enemies. Scenario expects a boss and dummies at spawn. Their baseline loader failed earlier, so regression status is unknown.

The world simulation covered five mock players, a party of four and a concurrent solo boss, late entry, personal contributions and returns, nine openings, repeated attempts at 31 grants including forced Sand Tide, lore, NPC stages and eight rests and travel destinations.

Studio Play used single-client local copies. Terrain checks covered all monoliths, camps and both fog approaches. Pathfinding reached interaction range on the requested layer for 96 of 96 probes during forced Sand Tide with radius 2, height 5 and jumping disabled. These were navmesh queries. Clearance checks led to the corrections described above.

Both ready checks opened private encounters. A temporary script credited contribution and forced boss defeats. The player returned to the public world and received progression. Ankh-Vor was also entered first in a separate run. Normal combat victories in both orders remain unverified. Studio reported ProfileService API access unavailable and a type mismatch for asset 203785492. Saves were in memory. The reported HostileAnimator parser error did not recur in the baseline session.

The Samsung Galaxy A06 landscape simulation used an 800 × 360 preset and 705 × 338 viewport with automatic graphics. Mouse interaction opened the map and skill palette. Arena attacks remained visible at range after the HUD correction. An earlier 90-frame sample during the Ankh-Vor introduction measured 16.88 ms median and 18.26 ms p95 under simulated network conditions with about 124 ms reported ping. This measures a short Studio sample only. Network and device simulation were reset and Play stopped.

**Deferred review** — Revisit the seven simulations, full dungeon traversal, jump and dash recovery, boundary bypass attempts, normal boss fights in both orders, five real clients with simultaneous parties, disconnects, wipes, late readiness, three persisted slots, hardware touch and gamepad controls, camera and sustained device performance. Phase 19 remains on hold for owner review.

## District views

These eight captures show the local Studio world with the HUD hidden.

### Threshold Camp

![Threshold Camp](Studio%20Review/View-0.jpg)

### Broken Colossi

![Broken Colossi](Studio%20Review/View-1.jpg)

### Gates of Dust

![Gates of Dust](Studio%20Review/View-2.jpg)

### Bone Dunes

![Bone Dunes](Studio%20Review/View-3.jpg)

### Glass Ravines

![Glass Ravines](Studio%20Review/View-4.jpg)

### Buried Sanctum

![Buried Sanctum](Studio%20Review/View-5.jpg)

### Fallen Court

![Fallen Court](Studio%20Review/View-6.jpg)

### Inner Empire Canal

![Inner Empire Canal](Studio%20Review/View-7.jpg)
