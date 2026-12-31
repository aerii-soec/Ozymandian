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
  - **Acceptance criteria (pass/fail):** `T-08` passes **only** when the fallback satisfies all applicable M0 acceptance criteria in [[Roadmap]], including security and performance requirements, and fails if any applicable criterion is not met. Rollback-specific criteria (client simulation rewind/resimulation and rollback-induced effect replay) apply **only** to the server-authority path (`T-01`–`T-07`), not to `T-08`.
    - **Server-side timing, cooldown, range, facing and arc validation:** *Pass* if the server rejects or ignores attack-intent requests that violate weapon Startup/Active/Recovery timing, combo/buffer windows, dodge/block/stagger cooldown or state rules ([[Combat]]), weapon reach, server-accepted facing/aim direction, or authored attack arc ([[Damage and Weapons]]), and invalid aim/facing never widens an arc or produces a hit (exact fallback turn-rate and latency-tolerance bounds require M0 measurement and approval). *Fail* if any attack lands faster than authored timing, bypasses cooldown/stamina/state restrictions, exceeds reach/arc, or relies on unvalidated client facing/aim.
    - **Server-authoritative hit detection and damage:** *Pass* if the server computes all hit shapes, target eligibility, damage, Fracture buildup/breaks, stagger, death, and enemy AI/threat outcomes from server-owned state without trusting client hit claims or animation markers. *Fail* if any client hit report, damage value, or local contact/animation event changes authoritative HP, Fracture, or enemy state.
    - **No duplicate damage from simultaneous, replayed or repeated requests:** *Pass* if each server-approved attack uses a unique server attack ID and per-target hit set so every target takes damage at most once per attack across simultaneous four-player attacks, replayed packets, repeated request retries, and target re-entry, and cooperative Fracture breaks resolve once on the server. *Fail* if any attack damages a target more than once or a single Fracture break resolves multiple times.
    - **Resistance to forged attack requests and client manipulation:** *Pass* if forged attack/hit/damage/reward/state requests, malformed payloads (wrong types, `NaN`, infinity, zero vectors, out-of-range values), and high-rate spam (including the 1,000 requests/s fuzz test in [[Networking and Security]]) are rejected cleanly with no errors, unbounded allocation, or state/reward changes, and no client route grants rewards, Renown, or persistent progression (any fallback movement/displacement checks require M0 measurement and approval). *Fail* if forged, malformed, or spammed client messages grant damage, alter combat/enemy state illegally, grant progression, or degrade server stability.
    - **Moving targets and wall obstruction:** *Pass* if server hit evaluation across the Active window reliably registers valid hits against four moving players and multiple NPCs within tested movement speeds, and server-side obstruction checks block hits through all tested thin, thick, and angled walls. *Fail* if valid hits consistently miss moving targets under tested conditions or any hit penetrates tested wall obstruction.
    - **Four-player combat at 100, 200 and 300 ms simulated latency:** *Pass* if four simultaneous players complete the Sweeper encounter (`T-06` scope: server AI, threat, replicated telegraphs, cooperative Fracture, revival, and simultaneous attacks) at 100, 200, and 300 ms simulated latency with consistent telegraph/outcome behavior and zero permanently stuck combat states (acceptable latency miss/divergence ceilings are not pre-assumed and require M0 measurement and approval against `T-01`–`T-07`). *Fail* if any critical combat state sticks permanently, telegraphs/outcomes diverge beyond playable bounds, or four-player combat breaks under 100–300 ms latency.
    - **Lock-on, camera aim and animation behavior:** *Pass* if client-side lock-on acquisition, switching, boss aim points, and streamed target loss/return work while moving and dodging ([[Lock-on]]); camera-derived aim converts and passes server validation on PC, gamepad, and touch (with essential touch controls usable on the reference phone); and attack, dodge, block, and stagger animations remain understandable across all four clients while obeying server interruptions without stuck visuals or lingering rejected hit effects (rollback/resimulation animation criteria do not apply). *Fail* if aim transport/validation fails, lock-on/touch gestures conflict destructively, animations lock into stuck states, or server interruptions fail to override invalid client swings.
    - **Client frame rate and server performance under T-01–T-07 test conditions:** *Pass* if measurements are recorded on the identical Studio/place fixture, four-player load, 100/200/300 ms latency profiles, and named reference phone model/OS used for `T-01`–`T-07` ([[Testing Strategy]], `R17`), meeting existing Proposed targets in [[Performance and Mobile]] (at least 30 FPS on the reference phone with four players, no sustained drop from full server simulation rate, client memory under 1 GB, and network under 50 KB/s average), with any unestablished numerical thresholds (such as PC FPS floor and quantitative server step-time ceiling) explicitly logged as measured baselines requiring approval. *Fail* if test conditions are not equivalent, the reference phone falls below 30 FPS, or the server exhibits sustained simulation rate drops without an approved mitigation/budget.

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
