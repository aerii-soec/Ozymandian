# Region 1 hostile bestiary and AI
Exactly 20 normal hostile types and two story bosses; these are distinct behavior definitions/silhouettes, not skins. Named roster from the approved planning discussion; attack numbers and loot need tuning. Preserve old names where appropriate. No extra roaming boss, optional miniboss, or boss health bar in launch.
 
## Enemy roster
| # | Name / proposed stable ID | Family | First encounter | Signature behavior / counterplay |
|---:|---|---|---|---|
|1|Dustfang Jackal / dustfang_jackal|Pack & Swarm|Broken Colossi|pack circling and lunges; separate, dodge committed lunge|
|2|Brass Scarab / brass_scarab|Pack & Swarm|Broken Colossi|small armored swarm, exposed underside after attack; heavy punish|
|3|Dune Husk / dune_husk|Pack & Swarm|Threshold outskirts|takes turns rushing from staggered sides; spacing|
|4|Buried Legionary / buried_legionary|Garrison & Sentry|Gates of Dust|spear patrol, coordinated thrust; parry or flank|
|5|Tally Guard / tally_guard|Garrison & Sentry|Gates of Dust|frontal shield, reduced light damage, rear/posture weakness|
|6|Dune Horncaller / dune_horncaller|Garrison & Sentry|Gates of Dust|retreat then audible alert, interruptible before bounded squad reinforcement|
|7|Sand Husk / sand_husk|Ambush & Camouflage|Bone Dunes|buried; rippling sand before emerge; detect/reposition|
|8|Dune Stalker / dune_stalker|Ambush & Camouflage|Glass Ravines|wall/ceiling cling, drop and retreat; audiovisual cue and landing punish|
|9|False Idol / false_idol|Ambush & Camouflage|Buried Sanctum|statue mimic; tight proximity or LOS trigger, readable crack/glint cue|
|10|Jar Runner / jar_runner|Rushdown & Hyper-Armor|Broken Colossi|rush and telegraphed sand burst; interrupt or evade|
|11|Redmaw Ravager / redmaw_ravager|Rushdown & Hyper-Armor|Bone Dunes|lunges, claw combos, armor only during specific committed attacks|
|12|Forsworn Executioner / forsworn_executioner|Rushdown & Hyper-Armor|Fallen Court|sidestep/chase retreat, sweeps; final swing recovery|
|13|Sunblind Archer / sunblind_archer|Ranged Artillery & Zoner|Gates of Dust|high ground, projectile windup, relocate close to melee; cover/flank|
|14|Glass Scribe / glass_scribe|Ranged Artillery & Zoner|Glass Ravines|projectiles, persistent hazard zones, limited teleports; interrupt and close range|
|15|Salt Pilgrim / salt_pilgrim|Ranged Artillery & Zoner|Buried Sanctum|readable seals and ally shields; break ward or close distance|
|16|Bone Vulture / bone_vulture|Aerial Harasser|Bone Dunes|circle above reach, telegraphed dive, grounded recovery|
|17|Mirage Wisp / mirage_wisp|Aerial Harasser|Glass Ravines|lateral projectile evasion, swoop, vulnerable landing|
|18|Sunscorched Cavalier / sunscorched_cavalier|Mounted Cavalry & Chariot|Gates road|wide laps, drive-by sweeps, rear-up, dismount on posture break|
|19|Sweeper / sweeper|Heavy Bruiser & Siege Construct|Fallen Court|slow wide glaive arcs, recovery; timing and side positioning|
|20|Monument Breaker / monument_breaker|Heavy Bruiser & Siege Construct|Fallen Court|slow turn, massive slams and ankle-clearing stomp; punish recovery|
Count by family: 3+3+3+3+3+2+1+2 = 20. Elite variants do not increase count and do not become additional bosses; training targets excluded.

## Modeling references (all 20 mobs)
Use [Mobs A (01–10)](Visual%20References/Mobs%20A.jpg) and [Mobs B (11–20)](Visual%20References/Mobs%20B.jpg) alongside this table. See [Visual Reference Index](Visual%20Reference%20Index.md) for sheet mapping and modeling handoff. Read repo skills roblox-npc-ai, roblox-characters-animation, roblox-world-building, roblox-performance, roblox-audio, roblox-testing before implementation. Reference art is not a rig/asset ID; build distinct mobile-readable silhouettes and complete animation sets. Model in groups but ensure each stable ID matches its own appearance and strategy; use the textual roster if a caption differs.

## Shared design
Use EnemyBase, CombatService, SpatialGridService; preserve existing APIs/tests while introducing typed EnemyDefinition and BehaviorStrategy interfaces and authored EncounterDatabase. Common pipeline: dormant/ambient/active -> perception/threat -> navigation/reservation -> tell/commit/active/recovery -> stagger/kneel/return/death. Server-owned final hit outcome. Attack records include shape, damage, poise, guard cost, windup, active window, recovery, cooldown, movement and audio/visual cue. Hit each target at most once per strike, configurable per explicit combo strike; validate obstruction, reach, target scope, line-of-sight and alive state. Respect parry, dodge iframes, guard, Fracture/posture and hyper-armor windows.
- Pack: shared reservations and limited attack tokens per target/encounter (start 2 for solo), distinct ring/flank slots, release on death/interruption, de-overlap.
- Garrison: patrol waypoint graphs, guard posts, horn alert radius/squad IDs; bounded reinforcements, no infinite chain/reset abuse.
- Ambush: dormant camouflage, server proximity+LOS trigger, recognizable tells and safe warning grace. No unavoidable spawn-on-player attack.
- Rushdown: speed/side-step and lunge selection with navigable corridor; interruptible or armored only where defined.
- Ranged: useful altitude, cover, LOS, retreat/teleport cooldown, telegraphed/projectile path; not infinite kiting.
- Aerial: 3D orbit and dodge, obstacle-aware dive, accessible melee recovery, lock-on camera support; no random hits from offscreen.
- Mounted: wide loops and charge path planning, obstacle checks, readable turn and rear-up, dismount on posture and compatible rig lifecycle.
- Heavy: capped yaw, AoE shape + ground indicators and large punishable recovery; no permanent invincibility.
Target switching based on recent threat/LOS/distance with hysteresis; fair distribution between participants, can fight unrelated public players but never target them from private session. Avoid clipping via collision groups/reservations. AI update budgets and active/dormant tiers, stagger path requests, avoid full-world per-frame scans. Existing 256-stud chunk/tier settings baseline only; measure before setting live cap.
 
## Bosses (exactly two)
| Boss | Current base health/essence | Phases | Existing unlock | Region 1 role |
|---|---|---|---|---|
| Khem-Ra — The Boundless Sentry |1500 / 2500|The Long Watch, Boundless Wrath at 60%|Sand-Strider ground/air dash|Gates of Dust, combat fundamentals, traversal milestone|
| Ankh-Vor — Scourge of the Dune-Sea |1900 / 3500|The Circling, The Screaming Sky at 70%|Region 2 eligibility|Bone Dunes, movement and ranged awareness|
Use existing BossBase/ArenaService/KhemRa/AnkhVor modules. Preserve stable IDs khem_ra and ankh_vor. Make solo and party challenge accessible based on active slot eligibility, personal completion and instance roster. Prefer Khem-Ra first through natural map progression; both required for chapter completion; no circular unlock or dead-end. All classes need fair hit opportunities, tell/recovery on all phases. Boss completion is account character-slot personal, server-confirmed; one reward per first clear; optional repeat practice or party assist gives bounded non-first-clear rewards. Scale at encounter entry (provisional HP multipliers 1/1.55/2.1/2.65 for 1–4; do not inflate damage linearly). Freeze scaling roster at entry; disconnect rules in Multiplayer and Data.md.
 
### Legacy content
Disable Region 1 spawn paths for Apep-Sha (FieldBossDatabase/SpatialGridService), Colossus (BossAIService/WorldObjectService court fog), and Ilsabet/Ankhet/Nahum (StoryConfig/WardenService). Keep code/assets/IDs for future regions; audit old NPC and endings/remembrances/rewards/spawn references and repurpose or defer safely. Colossus final story belongs Region 5 in BossDatabase. No boss or completion requirement from other regions in release. Explicit test: run all Region 1 chunks/quests and see exactly two boss IDs; no old boss fog barrier trapping exploration.
