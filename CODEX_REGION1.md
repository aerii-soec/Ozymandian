# Codex handoff — Ozymandian Region 1

Canonical playable project: `roblox-game/`. Read the [Region 1 launch specification](09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md), [Implementation roadmap](09-%20Production%20and%20Roadmap/Region%201%20Launch/Implementation.md), [World map](09-%20Production%20and%20Roadmap/Region%201%20Launch/World.md), and mandatory design supplements below. Phase 19A is the active task. Do not publish or merge.

## Mandatory design supplements

- [Equipment and skills](09-%20Production%20and%20Roadmap/Region%201%20Launch/Equipment%20Catalog%20and%20Weapon%20Skills.md): four skills per weapon (three family and one unique signature), 20 proposed weapons, visible functional equipment except Talisman.
- [Premium avatars](09-%20Production%20and%20Roadmap/Region%201%20Launch/Premium%20Avatars%20and%20Visual%20Equipment.md): paid cosmetics only, no gameplay differences.
- [Mobile/cross-platform](09-%20Production%20and%20Roadmap/Region%201%20Launch/Mobile%20and%20Cross%20Platform%20UX.md): release-critical UX and device tests.
- [Grouped visual sheets](09-%20Production%20and%20Roadmap/Region%201%20Launch/Visual%20Reference%20Index.md): design reference for equipment, cosmetics and mobs.
- Apply relevant repository skills before implementation phases and report the skills actually used.

## Current task — Phase 19B through 19L approved

See the execution ledger below. The prior scope is historical.

## Historical Phase 19A instructions

Use [PHASE19.md](PHASE19.md) for the source audit, narrative bible and progression redesign. The owner's scope is Phase 19A only; the later phase implementation instruction in PHASE19.md is superseded for this task. Do not change gameplay code. Complete the audit and report evidence, conflicts, and a testable 19B task list. Docs do not prove runtime behavior. Do not publish or merge.

### Precedence and logged design overrides

The Phase 19 specification overrides the Region 1 Launch specification only for narrative, progression, tutorial and cinematics where the two conflict. All other launch requirements remain in force. This precedence and each concrete override are recorded in [Decision Log](01-%20Game%20Design/Decision%20Log.md):

1. Replace the launch specification's first-journey guide flow as the required onboarding with the Phase 19 opening cinematic and connected Sepulchre prologue/tutorial. Preserve existing guide systems unless a later approved implementation changes them.
2. Replace the launch-era immediate Threshold-to-Pedestal/spear/Khem-Ra route as the intended new-character narrative progression with the Phase 19 15–25 minute prologue and exploratory level bands; those bands are recommendations, not gates.
3. Replace the launch narrative's existing boss-intro/ending presentation expectations with Phase 19's authored first-time boss introductions, phase scenes, defeat scenes, and Inner Empire Canal chapter conclusion.
4. Apply these owner-specified cinematic rules: existing characters count as having seen the opening and skip the new prologue; in co-op, skip is per player's view and combat resumes when all finish/skip or timeout ends; boss intro and phase scenes play in full for first-time parties and use a version of three seconds or less afterward, with the full version if any party member is new; defeat scenes are skippable.

## Phase 19A audit — source and evidence

Evidence below distinguishes repository artifacts from executed tests and Studio play. Historical phase notes record what their author reported; this turn does not rerun their tests. No unrun test is represented as passed.

### 1. Phases 14–18R status

| Phase | Status | File and test evidence |
|---|---|---|
| 14 | Partial | `09- Production and Roadmap/Region 1 Launch/Phase 14 Audit.md` records release gates, source changes and a local Rojo package, but explicitly says acceptance pending and pure Luau/simulation/Studio tests unrun. It lists added scenarios, which is not evidence they passed. |
| 15 | Partial | `Phase 15 Notes.md` records account/slot migration, progression and fixtures. It says no tests were executed and lists migration, multi-client, device and balance checks outstanding. |
| 16 | Partial | `Phase 16 Notes.md` records gear/combat source and local packaging; no tests were run. Balance, fitting, touch, migration and network behavior remain unverified. |
| 17 | Partial | `Phase 17 Notes.md` records hostile AI and encounter source, and says acceptance is pending with no simulation, Studio, device, balance or performance results. |
| 18 | Partial | `Phase 18 Notes.md` describes local source/package and explicitly says no tests were run. |
| 18R | Partial | `World Rebuild/18R Review.md` reports A–E implemented and F partial. It records 162 pure checks, simulation runs for characters/release/world18r (10/77/319), a local Rojo build, Studio route/navmesh checks and scripted encounter defeats. Seven simulations still failed; earlier versions failed in the loader; normal boss wins, persistence and full multiplayer/device acceptance remain unverified. This is historical report evidence, not a rerun in this turn. |

None is marked done because each phase retains material acceptance gaps. “Partial” means documented source/package work exists, not that all player-facing behavior works.

### 2. New-character path, menu to Region 1 completion

Observed source path:

1. `client/Main.client.luau` starts `CharacterSelect`; `UI/CharacterSelect.luau` lists three slots. An empty slot offers mantle, class, loadout preview and Create. A populated slot offers Continue.
2. `AccountSchema.create` creates a level 1 slot, sets `IntroCompleted = false`, and equips class starter gear. `AccountSchema.load` marks migrated pre-v4 characters' intro complete.
3. Server roster/character setup loads the selected slot and spawns through `CharacterService` at the saved monolith; new profiles default to Threshold. There is no Sepulchre spawn or prologue route in the inspected canonical code.
4. Client `UI/FirstSteps.luau` is an optional guide: kindle Threshold, practice against the Straw Sentinel, read Pedestal, find Pilgrim's Spear, then directs the player to Khem-Ra. It can be dismissed for the session. This is a short objective guide, not the Phase 19 tutorial/prologue.
5. `QuestService`, `ProgressionService`, boss services and NPC dialogue track personal boss wins and quest stages. Current Region 1 has Khem-Ra and Ankh-Vor as the two canonical bosses; the gate remains sealed and no Phase 19 Canal chapter-completion sequence is implemented.

The code path can support existing Region 1 exploration and boss progression, but it does not implement the requested new-character experience or ending. Actual complete playthroughs are not evidenced here.

### 3. Why the opening cinematic does not play

The new-character flag exists but is not wired to playback. `AccountSchema.create` sets `IntroCompleted = false`; `AccountSchema.load` sets migrated characters true; `ProfileSchema.template` defaults true. A source-wide search found no consumer or setter for `IntroCompleted`. `CinematicController` is started and handles `BossIntro`, `BossDefeat`, monolith/dialogue-style cues, but no opening/prologue cue is requested by character selection, profile load, or character spawn. `CharacterService` spawns at the saved monolith (Threshold for new slots). Therefore a new slot has a false flag with no playback trigger or completion path, while old/migrated slots are already marked complete. This is a source-level explanation, not a Studio observation.

### 4. Every system in PHASE19 sections 15 and 17

Legend: “working” means source path exists, not Studio verified. “Partial” means some source behavior exists but required scope/acceptance is incomplete. “Docs only” is a design requirement without a corresponding demonstrated implementation. “Missing” means no source path found in the audit.

| System | Status | Evidence / gap |
|---|---|---|
| Exactly two Region 1 bosses | Working (source) | `ReleaseContent`, `BossDatabase`, `BossBase`; 18R review reports exact allowlist. Studio acceptance remains open. |
| Twenty normal hostile mob types | Working (source) | `Shared/Data/Hostiles.luau`; 18R review reports 20 IDs and 60 slots. Runtime population/AI acceptance remains partial. |
| Four starting classes | Working (source) | `ClassDatabase.luau`, `AccountSchema.create`, character selection. |
| Unrestricted future builds | Partial | Shared stat investment is not class-locked, but all build balance/progression is unverified. |
| Level cap 30 | Working (source rule) | `Classes.Limit` and `ProfileSchema.levelUp` reject purchases at cap. This does not establish reaching 30 before the ending. |
| Three independent character slots | Partial | Account schema and roster UI implement three slots; persistence/migration and multi-client lifecycle checks remain open. |
| Existing saves and item ownership | Partial | v3 migration and item-preserving schema exist; migration, rollback and real DataStore behavior unverified. |
| Existing combat mechanics | Partial | Combat/state modules exist and are used by gameplay; broad regression and all-class balance tests outstanding. |
| Public shared overworld | Partial | Terrain/world services and public districts exist; reported Studio use was local/single-client, and release-scale multiplayer remains open. |
| Maximum four-player parties | Partial | Party service and 18 notes define up to four; multi-client acceptance remains open. |
| Private boss encounters | Partial | Arena service creates isolated arenas and 18R reports scripted entry; full concurrency, normal combat, wipe and disconnect tests outstanding. |
| Visible functional equipment except Talisman | Partial | Builders/equipment UI and Phase 16 notes describe implementation; clipping and full rig/device verification outstanding. |
| Premium-only cosmetic Avatars | Partial | Avatar selection/entitlement source exists; payment products are intentionally inactive and visual/device checks remain. |
| Three family skills + one unique skill per weapon | Partial | Skill data and loadout/casting systems exist; catalog-wide behavior, balance and final presentation not fully verified. |
| Mobile and gamepad support | Partial | Input/UI branches exist; actual device and hardware acceptance is not evidenced. |
| Existing future-region release gates | Working (source) | `ReleaseContent` and `RegionGates`; 18R review reports boundary checks, but full bypass testing remains open. |
| New-character opening, reliable transition to movement | Missing | No playback invocation; no opening sequence. |
| Existing characters skip new prologue | Partial | Migration flag is set true, but no prologue exists to skip and newly created false flag is unused. |
| Sepulchre connected prologue | Missing | No map/route/scene or source references found in canonical project. |
| Natural tutorial for listed mechanics | Partial | `FirstSteps` covers a subset of combat/rest/loot; not the Phase 19 prologue teaching list. |
| No immediate major-boss direction | Missing (design conflict) | `FirstSteps.nextStep` directs new players to Khem-Ra after starter steps. |
| Five coherent NPC histories/questlines and progress reactions | Partial | `NPCDatabase` and `QuestService` contain dialogue/stages; Phase 19 biographies, relationships, quest depth and all reactions not evidenced. |
| Meaningful exploration in all eight districts | Partial | 18R review documents terrain, sites and routes; gaps/sparse stretches and playtest density remain. |
| Narrative buildup for both bosses | Partial | Existing lore/NPC/world text and boss definitions exist; Phase 19 buildup is not complete. |
| Animated boss introduction scenes | Partial | `BossBase` sends an Intro cue; `CinematicController` renders a short generic title cue. No authored full Khem-Ra/Ankh-Vor scene or first-time party tracking found. |
| Animated boss phase scenes | Missing | Boss phase state changes are server-side, but no phase cinematic cue path found. |
| Meaningful defeat sequences | Partial | BossDefeat cue/title presentation exists; authored cinematic defeat/reactions are not established. |
| Quest/dialogue states react to progress | Working (source), runtime open | QuestService and NPCDatabase use boss flags/stages; route and dialogue testing is incomplete. |
| Boss fairness for all four classes | Partial | Shared combat supports classes; all-class boss playtests and balance evidence absent. |
| PC, mobile and gamepad | Partial | Source input branches exist; cross-device acceptance absent. |
| Co-op cinematic personal skip and synchronized resume | Missing | No opening or party cinematic coordination/skip barrier found. Current boss cue is client presentation and does not implement the requested rules. |
| Safe save migration | Partial | Schema migration exists; DataStore and interrupted migration acceptance open. |
| Death, respawn, skip, disconnect, rejoin safety | Partial | Respawn and service cleanup paths exist; cinematic skip/rejoin lifecycle and full multiplayer tests absent. |
| Region 2 remains inaccessible | Working (source) | ReleaseContent/gates and 18R review; end-to-end adversarial acceptance remains open. |
| No additional boss IDs | Working (source policy) | Boss allowlist is two IDs; source retains legacy definitions behind release restrictions. |
| Canonical playable build contains latest implementation | Partial | 18R review records a local Rojo build, but no build was run in this task and freshness is not independently verified. |

### 5. Spec/code conflicts and map/level findings

- The launch spec's optional first-journey guide (Threshold → Straw Sentinel/Pedestal → Pilgrim's Spear → Khem-Ra) conflicts with PHASE19's required Sepulchre prologue and exploration-led progression. Phase 19A precedence applies; log entry R19-O01 in Decision Log.
- The launch spec's progression assumes the current quick first-boss route; PHASE19 specifies recommended level bands and a longer exploratory journey. Those are targets, not source-enforced levels. Existing code does not gate boss access by recommended level. Log R19-O02.
- Existing intro behavior is a short generic boss title cue, while PHASE19 requires authored first-time boss and phase scenes and skippable defeat scenes. Log R19-O03 and R19-O04.
- Level 30 is the purchase cap (`Classes.Limit`, `ProfileSchema.levelUp`), not a level promised before the ending. New characters start at level 1. Two boss rewards and optional hostile rewards feed Essence; ordinary play can earn more, but no source rule auto-grants enough Essence or requires the player to hit level 30 before a chapter ending. Current ending is gated off by release policy. So: the cap exists, but reaching it before the eventual Phase 19 ending is neither guaranteed nor currently testable as an implemented path.
- No Sepulchre geometry exists in the Phase 18R map set. The eight approved districts and route graph do not reserve a connected Sepulchre footprint. Existing bounds/anchors and save coordinates are explicitly to be preserved. Whether a suitable chamber fits without map expansion or coordinate migration cannot be established from docs alone; 18R maps show the Threshold area is already composed around camp/training and the east starter route. Treat fit as unresolved and measure routes/clearance in Studio before deciding. It is not evidenced as fitting as-is.
- PHASE19 section 14 specifies an Inner Empire Canal conclusion after both bosses, while current release gate keeps canal sealed and `ChapterCompleted` is not set by any source path. This is future work, not currently reachable completion.

### 6. Phase 19B task list with acceptance checks

| 19B task | Testable acceptance check | Verification |
|---|---|---|
| Define a reusable sequence schema and cinematic state owner | A fixture sequence with camera, subtitle, cue, skip, cancel and cleanup completes with camera, controls, HUD and attributes restored on completion/cancel | Codex-verifiable unit/simulation; Studio for camera/input feel |
| Wire per-slot opening completion and legacy behavior | New slot requests opening once; skip/finish persists completion; existing/migrated slot bypasses opening | Codex-verifiable service simulation; Studio for actual client flow and save/rejoin |
| Author 75–90 second opening | Sequence includes all nine specified beats, selected character, subtitle/audio cues and seamless playable handoff | Studio required for cinematic composition, animation, timing and transition; static sequence assertions Codex-verifiable |
| Add personal co-op opening skip | One player skipping affects only that client's presentation; each view ends independently; combat/input state resumes only after all party members finish/skip or timeout | Studio required with two or more clients; Codex-verifiable state-machine simulation |
| Implement boss intro/phase first-time memory and short replay variant | First-time Khem-Ra/Ankh-Vor intro and phase are full; repeat is ≤3 seconds; any new party member forces full sequence | Codex-verifiable roster/state tests; Studio required for timing and presentation |
| Make defeat scenes skippable and safe | Each boss defeat scene can be skipped; rewards/state are granted once; skip/death/disconnect cannot leave controls or encounter state stuck | Codex-verifiable reward/state simulation; Studio required for client cleanup and co-op |
| Pause participant combat during synchronized boss scenes | During intro/phase sequence no participant takes or deals unintended combat damage; resume occurs at authoritative server transition | Studio required for actual multi-client combat; harness simulation can check server states |
| Route streaming/disconnect/death cleanup through one cancel/complete path | Cancel restores camera/control/HUD and clears scene-owned state after respawn, leaving encounter rewards idempotent | Codex-verifiable cleanup simulation; Studio required for streaming and death lifecycle |

## Skills used in this task

No repository Roblox skill files were present in the workspace, and no Roblox Studio skill tools were invoked. This task was a documentation/source audit only; no implementation skill was applied. Relevant project notes and specifications were read, but they are not represented as skills.

## Previous task — Phase 18R world rebuild

Read [Phase 18R reconstruction brief and maps](09-%20Production%20and%20Roadmap/Region%201%20Launch/World%20Rebuild/README.md). Historical handoff: 18R-A baseline, then B–F in reviewable slices; preserve source anchors/IDs, gameplay scope, multiplayer/party/private-boss features, save compatibility, mobile support and release gates. No publication or merge. The retained review is [18R Review](09-%20Production%20and%20Roadmap/Region%201%20Launch/World%20Rebuild/18R%20Review.md). Its implementation and test claims are summarized above as partial and historically reported.

## Historical first task prompt

Implement Phase 14 (R1-001 through R1-003) only. Study actual current project source, skills, test scripts and Rojo config. Audit and test existing code; report baseline results and unrun checks. Implement Region 1 release allowlist so Regions 2–5, extra legacy boss encounters and unfinished endings cannot be accessed in production; preserve code, assets and player saves. Add focused tests for exact two story boss IDs and region gates, including old unlocked profiles and development flag bypass. Keep all current working gameplay. Do not publish or merge changes unless explicitly asked. This remains historical context, not the current task.

## Phase 19 execution ledger

Owner approved 19B–L in order. Local baseline 375440c, docs/region-1-launch-master-plan. Historical 19A audit above. Studio NOT RUN unless explicitly recorded. Local commands in roblox-game are `python -X utf8 tests/run.py <luau>` (pure) and `python -X utf8 tests/sim/run.py <luau> <name>.luau` (simulation). Counts below indicate exit 0. Baseline pure 162, characters 10, release 77, world18r 319. Historical bosses/client/exploration/progression/narrative/openworld failed during UI initialization and scenario expected a public boss at spawn (exit 1). Keep these separate from release acceptance.

### 19B · Opening and sequence lifecycle

Implemented. AccountSchema now distinguishes new Journey19 slots from old false flags. CharacterService starts Scenes after equipment setup. CinematicController consumes Films via FilmStage with camera recovery, local stage, selected character, skip and timeout. Pure 162, characters 14, release 77, world18r 324. Studio and art review pending. Royal effigy, miniature skyline, subtitles and reused sound cues stand in for final art, VO and score. Next 19C.

### 19C · Connect the Sepulchre to Threshold

19B ed80fdc. DuneMath, DistrictService, Sepulchre, CharacterService, QuestService and FirstSteps now use the unoccupied southern pocket for a new-slot tomb with optional rewards and combat. Characters 18, world18r 324, release 77. Updated the rest fixture after it correctly failed from the new spawn. Studio NOT RUN for navigation, teaching and 15–25 minute pacing. Next 19D.

### 19D · Give five witnesses personal histories and recoverable evidence

19C 1f949a1. Witnesses, WorldObjectService and QuestService add optional conversations to existing actors and retain original quests via Other matters. Characters 44, release 77, world18r 324. Studio NOT RUN for framing, readability and personal stage visibility. Next 19E.

### 19E · Replace the spear-to-boss guide with a branching journey journal

19D d6320d2. FirstSteps and DiscoveryController share Journey hints for exploration, reverse order and witness returns. Characters 48, release 77, source compiled. No level gates. Studio NOT RUN for scroll focus, player comprehension or actual arrival levels. Next 19F.

### 19F · Link paired environmental records across eight districts

19E cbbe9e1. Echoes, DistrictService and Journey add 16 inspectable halves with unique text, paired rewards and journal entries. World18r 356, characters 48. Studio NOT RUN for accessibility or reward pacing. Next 19G.

### 19G · Stage the last watch and synchronize private encounter scenes

19F 880ad66. BossBase, ArenaService, KhemRa, BossHUDController, Films, FilmStage and Dungeons. World18r 371 including concurrent groups, skip barrier and 60% floor, release 77. Kill simulation uses damage injection. Studio NOT RUN for poses, pillar occlusion, telegraphs and full fights. Next 19H.

### 19H · Animate the bound storm and defer hazards to combat resume

19G aeb9b39. AnkhVor, BossBase, Films, FilmStage and DistrictArt add wreckage, 34s emergence, 10s transition and release. World18r 378 including 70% floor and vortex deferral. Studio NOT RUN for composition, natural combat and audio. Next 19I.

### 19I · Conclude Chapter I at the dry lock for eligible slots

19H 7f85219. DistrictService, Scenes, Films and FilmStage check both victories, project the Maiden and a client-only garden, and retain exploration with the border closed. Release 77. World18r initially failed at Threshold rest, then two runs of 385 passed. Investigate fixture isolation in K. Studio NOT RUN for the reveal and persistence. Next 19J.

### 19J · Direct district ambience, NPC gestures and scalable film effects

19I 6f6e084. ChapterSound, AtmosphereController, DialogueUIController and FilmStage add district mixes, procedural looks, live shroud and lower touch effect counts. Characters 50 and compile. Partial art/audio. Score slots intentionally silent, no new IDs. Studio NOT RUN for visual or audio quality. Next 19K.

### 19K · PARTIAL, testing paused by owner

19J da0ccf7. Rojo packaged c8562aa from roblox-game via `rojo build default.project.json -o "build/Ozymandian Latest.rbxlx"` (exit 0). One temporary Studio copy opened. Studio Play, device, multiplayer and persistence validation NOT RUN. No live save testing. Partial mock work in tests/sim/engine.luau. Latest client, bosses and narrative runs failed at a missing mock UI signal in Gilt.button. Other baseline failures and intermittent Threshold rest require investigation. Resume only when testing is requested again. See [manual review and asset list](roblox-game/PHASE19_REVIEW.md).

### 19L · NOT STARTED

Full first-time runs, class balance, times, level at conclusion and performance NOT RUN. Code checkpoints B–J are local. Presentation uses placeholders and release acceptance is open.

### Skills used during implementation

Read the 13 skills from AIbreakers-Phase-Skills.zip directly. Used repository-preflight, skill-discovery, autonomous-phase-executor, implementation-auditor, gameplay-implementation, cinematic-director, save-compatibility-guardian, asset-integrity, automated-test-engineer, git-checkpoint-manager, progress-and-recovery, roblox-studio-validation and soulslike-quality-gate. Used repository skills/roblox-advanced-animation and roblox-advanced-combat-vfx for pose timing, scoped cues and mobile budgets, plus local AIbreakers/skills guidance on cinematic direction, boss animation and creature animation. The earlier 19A claim that repository skills were absent was incorrect. No Studio skill session was connected during preflight.

### 19B follow-up · Opening storyboard revision

Source checkpoint fefa6c7 replaces the old opening with nine 3D scenes timed to the owner's 82-second reference. The final shots pose a temporary copy of the chosen character and hand the camera back to the Sepulchre. The red mantle is a cinematic costume. Existing slot eligibility, server timing and save data remain unchanged. See [shot checklist and missing assets](roblox-game/PHASE19_REVIEW.md#opening-storyboard-review).

Applied cinematic-director and asset-integrity from the supplied phase skills, AIbreakers roblox-cinematic-director, roblox-rig-analyzer, roblox-motion-synthesis and roblox-animation-polish, plus repository roblox-advanced-animation and roblox-advanced-combat-vfx. This revision uses procedural art, subtitles and existing effects. No uploaded assets or Blender export.

Rojo packaged roblox-game/build/Ozymandian Latest.rbxlx locally (exit 0). Automated tests and Studio playback **NOT RUN** at the owner's request. Camera framing, character fit, lighting restoration, skip and device performance remain unverified. 19K stays paused and 19L remains open. No publish or merge.

### R6 cast and silent opening

Local checkpoints d3dd0f9, 385158b and 2de8e50. Removed opening sound markers, suppressed pooled effects and biome sound during playback, and removed the fallback murmur for unrecorded dialogue. The owner will supply audio later. The opening retains nine shots and 82 seconds.

Ozymandias uses the shared Roblox R6 skeleton at 1.5 scale in both appearances, with head-mounted regalia, articulated arms, armor and a moving cape. Pilgrims, witnesses, citizens, the sentry, Traveller, Mika, Kaelen, Vael, Maiden and her projection use the same skeleton. The playable avatar, stone monument, legacy combat Colossus and save schema are unchanged. Quest prompts now use the torso and retain their interaction IDs.

Used the supplied AIbreakers roblox-rig-analyzer and roblox-animation-polish guidance. Packaged build/Ozymandian Latest.rbxlx locally with Rojo (exit 0). Automated tests and Studio checks **NOT RUN** at the owner's request. See the [manual checklist](roblox-game/PHASE19_REVIEW.md#opening-storyboard-review) for audio, R6 posing and dialogue. No publish or merge.

### R15 supersedes the R6 cast

The owner requested articulated movement for players and the cast. Interpreted R16 as Roblox R15. Local checkpoints 7e0a704 and 6da0e78 set the place avatar type to R15, retain native player spawning and adapt the player animation layer to avatar height. Ozymandias, the cinematic cast and all five witnesses now use R15. Gestures, the procession and the selected avatar's awakening use separate joint movement. The opening remains silent. No progression or save format changes.

Used AIbreakers roblox-rig-analyzer, roblox-motion-synthesis and roblox-animation-polish. Rojo packaged [Ozymandian R15](roblox-game/build/Ozymandian%20R15.rbxlx) locally (exit 0). The existing Latest place had a Studio lock and was left untouched. Automated tests and Studio playback **NOT RUN** at the owner's request. Check player rig on spawn and respawn, gear clipping, feet, conversation turns, silhouette and crowd performance when validation resumes. [Manual handoff](roblox-game/PHASE19_REVIEW.md). 19K and 19L remain open.
