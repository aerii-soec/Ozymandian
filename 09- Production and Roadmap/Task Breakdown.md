# Task Breakdown

The immediate priority is M0. It validates the architecture before full production. No Roblox scripts or game build are part of this documentation revision.

## Decide before or during M0
- [ ] Review Proposed items in [[Decision Log]]
- [ ] Is solo play allowed?
- [ ] Choose the reference phone

## M0: technical validation prototype
Run these tasks in order. Record Studio version, Workspace settings, player/device setup, latency, measurements, failures and corrections. M0 acceptance is in [[Roadmap]].

- [ ] **T-01: Server authority foundation** — configure the required Workspace properties; confirm server and client simulation; verify four-player input synchronization and movement in one place.
- [ ] **T-02: Combat simulation** — prototype sword light and heavy attacks, dodge, block, stamina and combat state transitions; verify prediction and server state agree or correct without stuck state.
- [ ] **T-03: Melee hit detection** — preserve mathematical hit shapes as the preferred approach; test server-side damage, authored attack arcs, moving targets, target radius/height, wall obstruction, simultaneous attacks, one-hit-per-target, attack interruption, server confirmation and reversible client hit effects. Use four moving players and multiple NPCs.
- [ ] **T-04: Lock-on and camera** — test acquisition and switching, camera aim conversion, separate movement/aim/facing, server-usable input transport, facing synchronization, target invalidation/streaming, large boss aim points, movement/dodge and mobile controls.
- [ ] **T-05: Animation synchronization** — test attack, dodge and stagger animations; interruption; rollback and resimulation; confirmed versus predicted effects; correction recovery; remote player animation consistency.
- [ ] **T-06: Four-player enemy encounter** — one Sweeper, server-controlled AI, threat selection, replicated attack telegraphs, four simultaneous combatants, cooperative Fracture break, revival and simultaneous attacks. Include a large boss target fixture for lock-on even though the enemy remains a Sweeper.
- [ ] **T-07: Stress testing** — four simultaneous players at 100, 200 and 300 ms simulated latency; repeat essential combat on mobile; measure client frame rate, server simulation cost, correction frequency, stuck states and telegraph agreement.
- [ ] **T-08: Conventional server-validated architecture fallback (conditional)** — only activate if the server-authority experiment fails an architecture-related M0 acceptance criterion after one documented correction attempt (see [[Roadmap]]); do not activate merely because an unrelated gameplay or usability criterion fails.
  - Prototype: client-responsive movement and animation; client attack-intent requests; server-side attack timing and cooldown validation; server-side range, facing and attack-arc validation; server-side melee hit detection and damage; server-controlled enemy AI and threat; server-authoritative Fracture, death and combat outcomes; protection against forged requests, replay and duplicate damage.
  - Repeat the relevant M0 tests: four simultaneous players; moving targets and wall obstruction; simultaneous attacks; lock-on and camera aim; animation consistency; 100, 200 and 300 ms simulated latency; mobile usability; client manipulation and exploit resistance.
  - Record the same measurements used for the server-authority experiment so both architectures can be compared under equivalent conditions.

## M1: four-player combat (requires M0 gate)
- [ ] T-09 CombatConfig and complete state machine with tests
- [ ] T-10 Input actions for PC, gamepad and touch
- [ ] T-11 Lock-on and camera
- [ ] T-12 Sword attacks, buffering and damage on a dummy
- [ ] T-13 Stamina, block, Rebuke and dodge frames
- [ ] T-14 Sweeper AI
- [ ] T-15 Fracture and critical
- [ ] T-16 Threat, attack tokens and scaling
- [ ] T-17 Downed, revive and wipe
- [ ] T-18 HUD (HP, stamina), touch layout, ally indicators and ping
- [ ] T-19 Four-player playtest; record frustrations

## M2: death loop and progression (needs M1)
- [ ] T-20 Profile save with session lock
- [ ] T-21 Remote router with validation and rate limits ([[Networking and Security]])
- [ ] T-22 Obelisk touch, rest vote and Waterskin
- [ ] T-23 Renown, leveling, attributes and respec
- [ ] T-24 Death and Effigy
- [ ] T-25 Maul and upgrades

## M3: boss (needs M2)
- [ ] T-26 Surveyor phase 1
- [ ] T-27 Ground shapes and phase 2
- [ ] T-28 Contribution and rewards

## M4: sessions (needs M2)
- [ ] T-29 Camp and party
- [ ] T-30 Reserved server travel and admission
- [ ] T-31 Disconnect and rejoin

## M5: region (needs M3 and M4)
- [ ] T-32 Grey-box Ankle Fields and Undercroft
- [ ] T-33 Tally Guard and Jar Runner
- [ ] T-34 Sand Tide, hazards and journal

## M6: polish (needs M5)
- [ ] T-35 Performance pass on the reference phone
- [ ] T-36 Art, sound and UI
- [ ] T-37 Exploit test and closed playtest
- [ ] T-38 Content rating questionnaire and publishing checks
