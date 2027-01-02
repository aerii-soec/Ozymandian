# Codex implementation roadmap and release acceptance
Treat this as the execution queue, not a declaration that features are done. Each phase starts by inspecting current files and tests. Use small commits, record progress and evidence, no gameplay changes in the planning commit. Keep README and docs accurate. Only deploy after gates pass and owner asks to publish.

## Source mapping
Canonical project roblox-game/: src/shared Types/GameTypes, Stats/Formulas, Data/ItemDatabase, ItemLoreDatabase, RegionDatabase, BossDatabase, FieldBossDatabase, ProgressionFlags, NPCDatabase, Config/WorldConfig, StoryConfig, WorldObjectConfig, ProgressionConfig, Network/NetworkBridge; server Data/ProfileSchema, Services/DataService, InventoryService, LevelingService, CharacterService, MonolithService, DeathDropService, CombatService, EnemyBase, EnemyService, MultiplayerService, WardenService, BossAIService, EndingService, QuestService, WorldObjectService, SpatialGridService, ArenaService, ProgressionService, RegionGates; client controllers for Menu/HUD/Inventory/Inputs/LockOn/Cinematic/Map/Compass. Inspect actual imports and remotes before renaming. Existing modules are extension points, not automatic replacements. Older roblox/ M0 tests/checklist remain valuable for validation; root source not canonical.
 
## Phase 14 — foundation (P0)

> **In review, acceptance pending.** [Phase 14 audit](Phase%2014%20Audit.md) records the baseline and remaining checks. R1-001 has no runtime baseline. R1-002 has source changes, unrun regression scenarios and a local Rojo build. R1-003 updates project and vault guidance. Testing was deferred by owner request. The owner directed Phase 15 work to begin with Phase 14 verification still outstanding.

R1-001 Baseline audit: record commit, runnable Rojo paths, run existing test sets, reproduce Studio manual risks. Verify actual module dependencies and generated build; do not edit generated rbxlx as canonical. Exit: baseline report with pass/fail/unrun, no claims of Studio validation not performed.
R1-002 Release gating: create explicit release content allowlist; enable only 1, seal 2–5 regardless of existing preview flags or saved unlocks. Disable legacy boss spawn, court fog, endings and quest blockers; preserve future IDs. Exit: two bosses, 0 extra and no travel bypass; all active quests completable.
R1-003 Reconcile vault and release docs; retain historical proposals with superseded notice. Exit: Codex reads this package first.
 
## Phase 15 — characters and RPG (P0)

> **Source changes packaged, acceptance pending.** See [Phase 15 notes](Phase%2015%20Notes.md) for R1-004 through R1-007, migration decisions and open checks. The owner deferred all test execution. Review the isolated migration and rejoin cases before exposing real data. No Phase 16 sign-off.

R1-004 Add versioned account/slot schema & migration with isolated fixture tests; existing save in slot 1. R1-005 ClassDatabase, starting stat baseline vs investments, level cap, character select/create menu and profile lifecycle; beginner starter specs. R1-006 Extend pure formulas with CRT, INT, mana and existing RES; server validation, respec, UI preview. R1-007 Family mastery persistence and unlock gates; anti-farm. Exit: three independent slots, creation atomic, cap enforced, existing progression retained; mock + Studio rejoin test. Never grant starter while account loading before selected slot.
 
## Phase 16 — gear and combat (P0)
> Local implementation packaged. See [Phase 16 notes](Phase%2016%20Notes.md) for provisional behavior and deferred acceptance checks.

R1-008 New equipment and avatar loadout types + migration/inspect/preview. R1-009 Add starter mace/catalyst, bow, staff and routes to obtain weapons; extend animation/weapon model builder, damage math (physical/magic), projectiles/spells, mana and telegraphs. R1-010 Implement 20-weapon catalog/10 families: 30 unique family skills and 20 unique weapon signatures; each weapon has exactly 4 unlockable active skills. Keep existing basic attacks and resource rules; ensure slot 4 is weapon-specific. Add acquisition/upgrades, all 4 classes viable. R1-010A Visible equipment resolver (all functional slots except Talisman): 10 body outfits, 4 shields in compatible loadouts, 8 accessories and 6 invisible talismans; rig fittings/holster/clipping. R1-010B Plan and model 4 premium cosmetic bundles (12 skins), separate entitlement; launch purchase flow only after owner product/pricing approval and validated purchase handling. Implement mobile skill selection early alongside skills (see Mobile UX), not a late retrofit. Exit: exact 4 per weapon, skill unlocks persisted, unavailable actions denied and canceled when swapping, no cosmetic stat differences, invalid payloads rejected, load/crit/mana values deterministic; no weapon-family soft lock; all intended starter gear legal. 20 weapon target, visible functional gear and no Talisman attachment; all 4 skills accessible on touch.
 
## Phase 17 — hostile AI and combat encounters (P0)
> Local implementation packaged. See [Phase 17 notes](Phase%2017%20Notes.md) for encounter locations and deferred acceptance checks.

R1-011 Typed enemy definitions and shared state machine/controller/attack scheduler. R1-012 pack+garrison; 013 ambush+rushdown; 014 ranged+aerial; 015 mounted+heavy. R1-016 authored encounter registry and twenty distinct models/attacks/loot; use stable IDs and two grouped 10-mob reference sheets in Enemies and Bosses; make mobile-readable silhouettes and rig/animation/telegraph budgets. R1-017 leash/LOS/stuck handling, pathfinding budget, streaming lifecycle, cooperative aggro and safe spawn/respawn. Exit: exact roster, every type taught and counterable by melee/ranged; no NPC stuck, no attack clipping/wall hits, no unlimited alert reinforcement.
 
## Phase 18 — public world and multiplayer (P0)
> Packaged locally. See [Phase 18 notes](Phase%2018%20Notes.md) for controls and deferred acceptance checks.

R1-018 Party service plus UI; public visibility and non-friendly-fire; validate >4 players on same server. R1-019 scoped instance service + isolated boss arena runtime, ready roster, local cutscene isolation, cleanup/return; integrate existing BossBase. R1-020 per-slot rewards, public spawn timers, personal rest, global weather; verify simultaneous independent boss attempts. R1-021 terrain greybox eight districts, two continuous dungeons, eight monolith targets, visible landmarks, routes, boundary validation. R1-022 authored enemies/loot/camps/shortcuts, vertical traversal and Sand Tide. Exit: shared public routes, unrelated players visible, bosses scoped, dungeons public, both bosses accessible and defeat both; no map edge bypass or orphaned save.
 
### Phase 18R — world rebuild (current next work)
See [Phase 18R world reconstruction](World%20Rebuild/README.md). Replace greybox R1-021/R1-022 via slices 18R-A–F; retain R1-018–020 multiplayer architecture and runtime acceptance. Do not proceed to Phase 19 until world, source anchor validation and public/private separation are reviewed.

## Phase 19 — narrative and full loop (P0)
R1-023 first-time opening cinematic after atomic creation, skip/continue/fail handling, accessibility. R1-024 class onboarding, questline revisions for 5 quests, journal and story encounters; ensure old flags not required. R1-025 personal chapter completion after both bosses, gated canal and optional post-completion activities, no forced NG+. Exit: new and legacy players can complete Region 1 without external test cheats, no inaccessible objectives, save on rejoin.
 
## Phase 20 — polish & QA (P0)
R1-026 authored environment/art/rigs, animations, unique silhouettes, readable attack cues, sound and UI for all input types. R1-026A Mobile redesign and actual-device QA: implement adaptive safe-area touch layout and 4-skill palette, all menus/character slots/Avatar preview, control-state cleanup, toggle reduced VFX; preserve keyboard/gamepad. Follow Mobile and Cross Platform UX acceptance matrix. R1-026B Model/animation quality and visibility pass across functional equipment and premium sets; verify both R6/R15, no clipping or geometry-based hit changes, invisible Talisman and no extra cosmetic skills. R1-027 balance routes and drop rates; record first playthrough, boss attempts and avoid mandatory repetitive farming; 6–10 hr target not fixed by artificial gates. R1-028 profile, server and mobile performance, accessibility, network latency, memory cleanup; load-test candidate max server count. R1-029 security and data recovery, failure tests, migration audit, save rollback plan; premium entitlements/receipt replay and ownership tests before enabling shop. R1-030 closed alpha feedback, fix launch blockers.
 
## Phase 21 — release candidate (P0)
R1-031 freeze release build, clean Rojo build, smoke test published staging place and verify correct config, no legacy flags. R1-032 final acceptance checklist, document each test result / device / build / latency / reproduction. Owner approves publish and release configuration, not Codex automatically. Stage/test/live separated; keep rollback build and schema compatibility plan.
 
## Parallelism/dependencies
14 -> 15 -> 16; 17 can begin after shared combat interface confirmed; party/data interfaces in 15 precede 18 sessions; 18 geometry may greybox while 17 develops behaviors; 19 depends on 15 and 18; 20/21 require all P0. Optional quantities and variants are tunable, not excuses to skip confirmed requirements. Suggested 1st task for Codex: Phase 14 baseline audit and release gating only, then wait for review; don't attempt all phases in one unreviewable change.
 
## Tests and measurable acceptance
- Re-run canonical mock pure rules and simulation: python3 tests/run.py; python3 tests/sim/run.py "$(which luau)" bosses.luau, client.luau, exploration.luau, progression.luau, narrative.luau, openworld.luau (each as separate invocation); discover current CLI before running. Preserve M0 validation evidence; tests not substitutes for Studio.
- Add pure tests: class equal budgets/requirements, allocated points level accounting, cap30, old v3 migration incl overcap, 3 isolated slots, idempotent grants, mastery and anti-farm, CRT/INT/mana, avatar no combat delta, equip compatibility and reward transactions.
- Add server sim tests: attack tokens/alerts/ambush/projectile/air/melee counter/mounted/leash, every enemy ID count, region gates including existing unlocked profiles, public rests not globally resetting mobs, public party max4, no stale remotes, encounter cross-scope attacks and targeting rejected, same boss 2 concurrent parties plus public spectators, wipe/disconnect/rejoin/cleanup, slot switching and intro.
- Manual Studio: PC, actual reference phone and gamepad; at least 5 public players, two groups simultaneously, both boss fights solo and party, public dungeons and cutscene visibility. Test 100/200/300 ms simulated latency, no duplicative rewards, input/telegraph usable, no false anti-exploit. Mobile target provisional steady 30 FPS on reference phone, no unbounded memory growth across 10 boss sessions; record frame time and server heartbeat vs candidate 12/20/30 players. No performance claim until measured. Verify 4-skill touch access, safe insets, no overlap/accidental casts, all screens and orientation/hold cleanup; see mobile matrix.
- Content release audit: 4 viable classes, 20 hostile types excluding dummy/elite variants, 2 boss IDs only, all regions except 1 sealed, clear chapter and post-completion play, no mandatory replay grind. Do full first journey for 4 classes and collect playtime to test targets. All reachable items and quests valid, no old ending dependency, no inaccessible required loot.
- Release blockers: data loss/duplication, cross-slot or cross-encounter effects, progression softlock, illegal region access, uncontrolled replication or AI, unusable mobile, inaccessible boss damage windows, critical crashes. Don't publish with any open blocker.
 
## Required repo skills per phase
Before coding each ticket read relevant existing `skills/<name>/SKILL.md` in this repository, and follow linked reference files where applicable. These skills are mandatory workflow input; do not merely mention them in the report. They do not authorize unrelated modifications. Record the skills actually read and applied in ticket notes.
| Phase | Required repo skills |
|---|---|
|14 foundation|roblox-architecture, roblox-luau, roblox-code-review, roblox-testing, roblox-tooling, roblox-security|
|15 RPG|roblox-game-systems, roblox-data-stores, roblox-networking, roblox-security, roblox-ui, roblox-testing|
|16 gear/skills/avatar|roblox-game-systems, roblox-characters-animation, roblox-world-building, roblox-input, roblox-ui, roblox-monetization, roblox-security, roblox-data-stores, roblox-audio, roblox-performance, roblox-testing|
|17 mobs|roblox-npc-ai, roblox-characters-animation, roblox-world-building, roblox-physics, roblox-audio, roblox-performance, roblox-testing|
|18 public world|roblox-world-building, roblox-architecture, roblox-networking, roblox-security, roblox-performance, roblox-testing|
|19 story|roblox-input, roblox-ui, roblox-characters-animation, roblox-audio, roblox-testing|
|20 polish/mobile|roblox-ui, roblox-input, roblox-performance, roblox-characters-animation, roblox-monetization, roblox-security, roblox-testing, roblox-studio-mcp, roblox-code-review|
|21 release|roblox-testing, roblox-code-review, roblox-tooling, roblox-security, roblox-analytics-liveops|
For mobile use the Input and UI skills' cross-platform checklists, safe-area constraints and preferred-input behavior; for gear use character animation rig/appearance guidance; for purchases use monetization idempotent receipt handling and security server validation; for crowds use NPC AI/pathfinding and performance update budget guidance. No requirement to install duplicate skills or invent missing tooling. If a skill references current APIs, verify official documentation before implementation.

## Codex operating rules
Start with paths named here. Review AGENTS.md if present and relevant repo skill files under skills/ where applicable (architecture, NPC AI, game systems, data stores, networking, performance, UI, testing, world building). Use strict Luau and existing conventions; keep server authoritative, no leaked secrets, no destructive migration, no untested mass rewrites. Report file changes, test commands/results, remaining risks and next ticket. Ask before changing owner-approved scope, replacing working systems, deleting data, or deploying public production. No copyrighted assets or exact unrelated game reproduction; original visuals/music, licensed/owned assets only.
