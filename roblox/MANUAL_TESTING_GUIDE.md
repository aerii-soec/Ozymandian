# Ozymandian M0 — Manual Roblox Studio Testing Guide

**Important:** No automated playtests were run. All M0 acceptance criteria remain `Awaiting manual test` until verified in Roblox Studio and on the reference mobile device.

## 1. Opening & Running the Prototype
1. Download and open `Ozymandian_M0.rbxl` (or `Ozymandian_M0.rbxlx`) in **Roblox Studio** (2026 release supporting Server Authority GA).
2. In Explorer -> `Workspace` Properties, record the actual Studio values for:
   - `AuthorityMode` (must be `Server`)
   - `NextGenerationReplication` (`Enabled`)
   - `PlayerScriptsUseInputActionSystem` (`Enabled`)
   - `SignalBehavior` (`Deferred`)
   - `UseFixedSimulation` (`Enabled`)
   - `StreamingEnabled` (`Enabled`)
3. Press **Play** (single-player) first for baseline sanity, then press `F9` (or click `M0 Diag (F9)` top-right) to open the diagnostic panel.
   - Click **Run Server Unit Tests** -> verify `7/7 passed`.
   - Confirm `PredStatus: Predicted` and `RaycastInSim: tested=true ok=true` after landing a melee swing.
4. For multiplayer & latency tests, open **Test -> Server & Clients**, select **4 Players**, and configure **Network Simulation** Incoming/Outgoing Replication Lag to `100 ms`, `200 ms`, and `300 ms` (half each way or per Studio's lag setting — record exact Studio setting!).

## 2. Test Scenarios & Pass/Fail Criteria (Aligned with Vault)
- **T-01 Foundation & 4-Player Sync:** All 4 players spawn with R15 greybox rigs, `PredStatus: Predicted`, no jumping (`P13`), WASD/LeftStick/Touch moves cleanly, `-25%` speed inside `SoftSandZone`.
- **T-02 Combat Simulation:** Light 1-2-3 combo, Heavy, Block (`120°`), Rebuke (`R`/RT within `0.35s` of blocked Sweeper hit), Dodge (`0.6s`, `~12 studs`, 5 dodges exhausts 100 stamina, no 6th), `0.25s` input buffer, `0.10s` startup dodge cancel, Waterskin heal at `0.7s` (interrupting before `0.7s` spends 0 charges), zero stuck states.
- **T-03 Melee Hit Detection:** Test Sword (`6 studs / 100°`) and toggle to Maul (`8 studs / 120°`) against `StandingDummy`, `MovingTarget_A/B/C`, and across `ThinWall`, `ThickWall`, `AngledWall`, `MovingWall`. Verify zero hits through walls, max 1 hit per target per swing even with 4 simultaneous attackers, no hit after server stagger/downing, and predicted sparks vanish on rejection.
- **T-04 Lock-On & Camera:** Press `Q`/R3/Lock to acquire `Sweeper_M0` or `LargeBossTargetFixture` (`BossAimChest`), flick mouse (`MiddleMouse/Alt` drag)/RightStick/Touch right-swipe to switch targets (`0.25s` cooldown), dodge while locked on, test camera wall pull-in behind `ThickWall`, test streaming out `LargeBossTargetFixture` (walk > streaming range) and returning without treating local absence as death. Compare `InputAction3D` vs `Action+Remote` aim transport in `M0 Diag`.
- **T-05 Animation Sync:** Verify local predicted vs remote player Attack/Block/Dodge/Stagger poses remain consistent across 4 clients; get hit/staggered by Sweeper mid-swing and verify swing pose stops immediately without lingering tracks or duplicate hit sparks.
- **T-06 Four-Player Sweeper Encounter:** Fight `Sweeper_M0` with 4 players. Verify `4P` HP (`328`) and Fracture (`150`) scaling, Windup (`0.7s`) / Active (`0.18s`) / Kneel (`2.5s`) telegraph agreement across all 4 clients, threat switching (`20%` advantage & `3s` cooldown, never mid-windup), exactly **one** `3.0x` Heavy critical per kneel (`criticalTaken`), Downed bleedout (`20s/15s/10s`) and `3s` `E`/Revive, and Party Wipe reset.
- **T-07 Latency, Mobile & Security:**
  - Repeat T-06 at `100`, `200`, `300 ms` simulated latency; record client FPS, Server `AvgStep` / `PeakStep` ms, `Mispredictions`, and any telegraph mismatch.
  - Test on named **reference phone**: verify touch thumbstick + `ATK/HVY/DODGE/BLOCK/LOCK/FLASK/REVIVE` multitouch + right-side camera swipe work without swallowing inputs and FPS >= 30.
  - Click **Run Security Fuzz (1k/s)** in `M0 Diag`: verify `SecurityRejects` & `FuzzRequestsHandled` increment cleanly, server `AvgStep` stays healthy, and HP/Fracture/Sweeper state never changes from forged client claims.

## Regression checks to run in Studio
These are covered by `python3 roblox/tests/run.py` against a mock engine, but still need confirming in Studio.
- Die (solo), respawn after 3 s with no Output errors, then hit the same dummy again: damage must register.
- Toggle Sword/Maul, then hit an enemy you already hit: damage must register.
- Attack and lock on through a teammate: neither is blocked, and the camera does not jump inward.
- Press `W`, release, press `S`: the character turns fully around.
- Down the Sweeper's target in a 2+ player test: it switches to another player.
- Kill the Sweeper, then sprint: stamina must not drain.
- Get hit while reviving: the revive stops until `E` is pressed again.
