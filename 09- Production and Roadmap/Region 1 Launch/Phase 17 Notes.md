# Phase 17 | Hostile AI and encounters

Local source and Rojo place. Acceptance pending. The owner requested no testing. No Studio, simulation, device, balance or performance results are available.

- R1-011. Hostiles defines the twenty IDs, movement settings, timed attacks, cues and first-kill drops. EnemyBase delegates these actors to HostileController and retains its original boss and training hooks. CombatService resolves guard, dodge, posture, parry, conditional armor and damage.
- R1-012 through R1-015. Two reservations per target and staggered squad starts. The horn can activate one existing reserve per group, never spawn a chain. Ambushes reveal before attacking. Archer and scribe projectiles sweep against cover. Seals and pools use fixed positions. Flying enemies land after their dives. Cavalier loses its mount on stagger. Heavy attacks turn slowly and commit to their facing.
- R1-016. EncounterDatabase uses the existing Region 1 dunes. Threshold outskirts start near (75, 56), Broken Colossi near (-108, 126), garrison near (222, 44), Bone Dunes near (-318, -68), ravines near (101, 174), sanctum near (-66, 217) and court near (84, -223). Coordinates are X and Z. These are provisional until Phase 18 geometry. The Brethren use legionary and guard variants. Hostile Vael uses an owner-restricted executioner variant. Existing bosses remain separate. Equipment drops are once per contributing character and species, with existing ownership respected.
- R1-017. Active movement uses server-driven anchored roots, ground probes, swept clearance, bounded path requests, leash and stuck reset. SpatialGridService owns sleep and wake. Client joint animation uses distance tiers. The active VFXSoundController renders both enemy and Phase 16 skill warnings.

The Mobs A and B reference sheets informed procedural silhouettes. The hanging stalker uses an authored shelf. Flight, rider and weapon poses are simplified procedural animations. Placement, occlusion, late streaming, concurrent aggro, private instances, rig alignment and low-end mobile cost need follow-up. The current monolith reset remains in place until Phase 18.

Applied the repository guides for NPC AI, character animation, world building, physics, audio, performance and testing, plus networking and security. Reviewed the Creator Hub pathfinding and WorldRoot references. No external assets or publishing.
