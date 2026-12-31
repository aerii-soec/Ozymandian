# Task Breakdown

## Decide before or during M0
- [ ] Review Proposed items in [[Decision Log]]
- [ ] Is solo play allowed?
- [ ] Choose the reference phone

## M0: technical spikes
- [ ] T-01 New place with server authority on ([[Roblox Architecture]])
- [ ] T-02 Four clients moving and dodging with added lag, including a phone
- [ ] T-03 State module and arc hit math inside the simulation
- [ ] T-04 Camera and aim direction as input actions
- [ ] T-05 Attack animation that survives rollback

## M1: four-player combat (needs M0)
- [ ] T-06 CombatConfig and state machine with tests
- [ ] T-07 Input actions for PC, gamepad, touch
- [ ] T-08 Lock-on and camera
- [ ] T-09 Sword attacks, buffering, damage on a dummy
- [ ] T-10 Stamina, block, Rebuke, dodge frames
- [ ] T-11 Sweeper AI
- [ ] T-12 Fracture and critical
- [ ] T-13 Threat, attack tokens, scaling
- [ ] T-14 Downed, revive, wipe
- [ ] T-34 HUD (HP, stamina), touch layout, ally indicators and ping
- [ ] T-15 Four-player playtest; write down frustrations

## M2: death loop and progression (needs M1)
- [ ] T-16 Profile save with session lock
- [ ] T-35 Remote router with validation and rate limits ([[Networking and Security]])
- [ ] T-17 Obelisk touch, rest vote, Waterskin
- [ ] T-18 Renown, leveling, attributes, respec
- [ ] T-19 Death and Effigy
- [ ] T-20 Maul and upgrades

## M3: boss (needs M2)
- [ ] T-21 Surveyor phase 1
- [ ] T-22 Ground shapes and phase 2
- [ ] T-23 Contribution and rewards

## M4: sessions (needs M2)
- [ ] T-24 Camp and party
- [ ] T-25 Reserved server travel and admission
- [ ] T-26 Disconnect and rejoin

## M5: region (needs M3 and M4)
- [ ] T-27 Grey-box Ankle Fields and Undercroft
- [ ] T-28 Tally Guard and Jar Runner
- [ ] T-29 Sand Tide, hazards, journal

## M6: polish (needs M5)
- [ ] T-30 Performance pass on the reference phone
- [ ] T-31 Art, sound, UI
- [ ] T-32 Exploit test and closed playtest
- [ ] T-33 Content rating questionnaire and publishing checks
