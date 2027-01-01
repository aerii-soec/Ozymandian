# Ozymandian M0: Manual Roblox Studio Testing Guide

**No Studio or device playtests have been run. Every M0 criterion is UNVERIFIED** until the project owner records evidence.

This is the short operating guide. Exact steps, commands and pass rules are in [[M0 Manual Validation Checklist]]; record results in a copy of [[M0 Manual Validation Report Template]].

## Before you start
1. Open `build/Ozymandian_M0.rbxlx` in Roblox Studio (not the older copy in `public/`).
2. Record the commit, file SHA-256, Studio version and the `Workspace` properties.
3. Press **Play** once. Any red error in Output blocks testing: save it and stop.
4. Open **M0 Diag** (on-screen button), click **Run Server Unit Tests**, expect `7/7 passed`.

## Evidence capture protocol
**Label the run.** New Server & Clients session per latency profile. Set `Workspace` string attribute `OzRunLabel` (`L0-R1`, `L100-R1`, `L200-R1`, `L300-R1`) before Play. Latency (added round-trip, split in/out): L100 = 50/50 ms, L200 = 100/100, L300 = 150/150, jitter and loss 0, `IncomingReplicationLag` 0.

**Print snapshots.** In every client: open M0 Diag, wait 1 s, click **Print M0 Snapshot to Output** at the start and end of the run, and again right after any failure.

**Copy from Output** (right-click → Copy, save as `M0_<run>_<scenario>_<client>.txt`):
- every `M0-SNAPSHOT-BEGIN` to `M0-SNAPSHOT-END` block
- server boot lines (`Workspace audit`, `Boot Unit Tests`)
- `[NET]`, `[HP]`, `[STATE]`, `[SERVER HZ]` lines from the checklist helpers
- all warnings and errors

**Screenshot:** `Workspace` properties; the four client windows with HUD; the Diag panel; MicroProfiler; phone model/OS screen.

**Record video** for anything about motion or timing: hits, walls, lock-on, animation, telegraphs, stuck states, phone touch.

**Rules:** corrections = `rollbackCount` end minus start. `unavailable` is not 0. The fuzz summary text is not proof; server counters are. A FAIL needs one documented correction attempt before the fallback gate in [[Roadmap]].

## Acceptance criteria (verbatim from [[Roadmap]])
| ID | Criterion |
|---|---|
| C01 | Four players can fight simultaneously in the same encounter. |
| C02 | Client manipulation cannot grant unauthorized displacement/movement, damage, or enemy state changes; the prototype exposes no client route that can grant rewards or persistent progression. |
| C03 | Each attack hits each target at most once, including with re-entry, simultaneous attacks, rollback/resimulation (server-authority path only), and replayed or repeated requests (fallback path). |
| C04 | Server melee detection works against moving targets, including four moving players and multiple NPCs. |
| C05 | Attacks do not pass through the tested thin, thick and angled walls (and on the conditional `T-08` fallback, server-side movement/collision validation blocks wall clipping and range/obstruction bypasses while keeping legitimate movement, sprint, dodge, and knockback functional). |
| C06 | Lock-on acquisition/switching and server-usable aim/facing work while moving and dodging; touch controls work. |
| C07 | Attack, dodge and stagger animations remain understandable after correction; interruption and rollback/resimulation (server-authority path only) do not leave stuck state or duplicate hit effects. |
| C08 | Enemy AI and attack telegraphs behave consistently for all four players; threat selection and cooperative Fracture breaks resolve once on the server. |
| C09 | No critical combat or movement state becomes permanently stuck during encounter, correction, and stress tests (and on the conditional `T-08` fallback, invalid movement does not cause persistent desynchronization or stuck states). |
| C10 | Essential combat actions are usable on mobile. |
| C11 | Performance is measured and documented on PC and the reference phone, including server simulation cost and client frame rate under four-player load. |
| C12 | Tests cover 100, 200 and 300 ms simulated latency with four simultaneous players. Record corrections, state divergence, telegraph agreement and any criterion that fails. |

## Steps
| Step | Task | Do | Criteria proven |
|---|---|---|---|
| S01 | T-01 | Boot, properties, unit tests | setup for all |
| S02 | T-01 | 4 players move, sprint, dodge | C01 "fight simultaneously" (movement half), C09 "permanently stuck" |
| S03, S04 | T-02 | Combos, dodge, block, Rebuke, flask | C09 "critical combat or movement state" |
| S05 | T-03 | Reach, arc, moving NPCs | C04 "against moving targets" |
| S06 | T-03 | 4 players, same target | C03 "at most once" |
| S07 | T-03 | Thin, thick, angled, moving walls | C05 "do not pass through" |
| S08 | T-04 | Lock, switch, aim, camera | C06 "while moving and dodging" |
| S09 | T-05 | Interrupt attacks, watch both screens | C07 "understandable after correction" |
| S10 | T-06 | Sweeper fight, revive, wipe | C01 "same encounter", C08 "resolve once on the server" |
| S11 | T-07 | Repeat at L100/L200/L300 | C12 "100, 200 and 300 ms", C03, C07 "rollback/resimulation" |
| S12, S13 | T-07 | Fuzz and manipulation | C02 "cannot grant unauthorized" |
| S14 | T-07 | 10-minute stress at L300 | C09 "during encounter, correction, and stress tests" |
| S15 | T-07 | PC and server measurements | C11 "server simulation cost and client frame rate" |
| S16 | T-07 | Published private place on the reference phone | C10 "usable on mobile", C06 "touch controls work", C11, C02 |

Read **Known limits** (K1 to K9) in the checklist first: some things, such as staggering an attacker or placing a target behind a wall, need a Command Bar helper.

## Regression checks to run in Studio
Covered by `python3 roblox/tests/run.py` against a mock engine, but still need confirming in Studio (supports C09 and C03).
- Die (solo), respawn after 3 s with no Output errors, then hit the same dummy again: damage must register.
- Toggle Sword/Maul, then hit an enemy you already hit: damage must register.
- Attack and lock on through a teammate: neither is blocked, and the camera does not jump inward.
- Press `W`, release, press `S`: the character turns fully around.
- Down the Sweeper's target in a 2+ player test: it switches to another player.
- Kill the Sweeper, then sprint: stamina must not drain.
- Get hit while reviving: the revive stops until `E` is pressed again.
