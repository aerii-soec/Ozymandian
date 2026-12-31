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

## M1: four-player combat (requires M0 gate)
- [ ] T-08 CombatConfig and complete state machine with tests
- [ ] T-09 Input actions for PC, gamepad and touch
- [ ] T-10 Lock-on and camera
- [ ] T-11 Sword attacks, buffering and damage on a dummy
- [ ] T-12 Stamina, block, Rebuke and dodge frames
- [ ] T-13 Sweeper AI
- [ ] T-14 Fracture and critical
- [ ] T-15 Threat, attack tokens and scaling
- [ ] T-16 Downed, revive and wipe
- [ ] T-17 HUD (HP, stamina), touch layout, ally indicators and ping
- [ ] T-18 Four-player playtest; record frustrations

## M2: death loop and progression (needs M1)
- [ ] T-19 Profile save with session lock
- [ ] T-20 Remote router with validation and rate limits ([[Networking and Security]])
- [ ] T-21 Obelisk touch, rest vote and Waterskin
- [ ] T-22 Renown, leveling, attributes and respec
- [ ] T-23 Death and Effigy
- [ ] T-24 Maul and upgrades

## M3: boss (needs M2)
- [ ] T-25 Surveyor phase 1
- [ ] T-26 Ground shapes and phase 2
- [ ] T-27 Contribution and rewards

## M4: sessions (needs M2)
- [ ] T-28 Camp and party
- [ ] T-29 Reserved server travel and admission
- [ ] T-30 Disconnect and rejoin

## M5: region (needs M3 and M4)
- [ ] T-31 Grey-box Ankle Fields and Undercroft
- [ ] T-32 Tally Guard and Jar Runner
- [ ] T-33 Sand Tide, hazards and journal

## M6: polish (needs M5)
- [ ] T-34 Performance pass on the reference phone
- [ ] T-35 Art, sound and UI
- [ ] T-36 Exploit test and closed playtest
- [ ] T-37 Content rating questionnaire and publishing checks
