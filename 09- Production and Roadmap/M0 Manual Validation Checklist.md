# M0 Manual Validation Checklist

Status: **Not executed.** Nothing here is marked passed. This note maps every M0 acceptance criterion in [[Roadmap]] to tasks in [[Task Breakdown]], Studio scenarios and evidence. Results go in a copy of [[M0 Manual Validation Report Template]]. Evidence layers follow [[Testing Strategy]].

## How to mark a result
- **PASS:** every listed check was run, nothing violated it, and the evidence is saved.
- **FAIL:** a violation was observed. Log it in the report's correction attempt log.
- **UNVERIFIED:** not run, not runnable here, or evidence is missing. This is the default.

One criterion, one result. If only part of it could be tested, mark UNVERIFIED and say which part.

## Order of work
1. Read **Known limits** below.
2. Setup, then S01 to S09 at L0 (no added latency).
3. S10 and S11 (four players at L100, L200, L300).
4. S12 to S15, then S16 on the reference phone.
5. Fill C01 to C12, then the report.

## Setup

### Place file
Open `build/Ozymandian_M0.rbxlx` (or `.rbxl`) built from the current source. To rebuild: `python3 roblox/build.py` (needs `luau` and `rojo` on PATH). Record `git rev-parse --short HEAD` and the file's SHA-256 (`certutil -hashfile <file> SHA256` on Windows, `shasum -a 256 <file>` on macOS).

Do not use `public/Ozymandian_M0.rbxlx`: it was built from older scripts.

### Latency profiles
This checklist treats "100, 200 and 300 ms" as **added round-trip** latency, split evenly. If you mean one-way, change the values and record that.

| Profile | Inbound latency | Outbound latency | Jitter | Packet loss |
|---|---|---|---|---|
| L0 | 0 ms | 0 ms | 0 | 0 |
| L100 | 50 ms | 50 ms | 0 | 0 |
| L200 | 100 ms | 100 ms | 0 | 0 |
| L300 | 150 ms | 150 ms | 0 | 0 |

Set them in Studio's Network Simulator (**Test → Device Simulator → Network** pill, then **Apply**; it is a beta feature) or in **Studio Settings → Network**. Keep `IncomingReplicationLag` at `0` so the two do not stack.

Network settings act on the client side. In **each client window**, run this in the Command Bar and save the line:
```lua
local n = settings().Network; print("[NET]", n.InboundNetworkMinDelayMs, n.OutboundNetworkMinDelayMs, n.InboundNetworkJitterMs, n.OutboundNetworkJitterMs, n.InboundNetworkLossPercent, n.OutboundNetworkLossPercent, n.IncomingReplicationLag)
```
Also check that `ping_ms` in the snapshot rises by roughly the added round-trip. If it does not, note it and rely on the `[NET]` line.

### Run labels and evidence names
- **One Server & Clients session per latency profile.** `PeakStepMs` and all counters are cumulative and reset only on restart.
- Before pressing Play, add a string attribute `OzRunLabel` on `Workspace`, for example `L100-R1`. Snapshots print it.
- Name files `M0_<run>_<scenario>_<client>.png` (or `.mp4`, `.txt`), for example `M0_L200-R1_S10_P3.mp4`.
- In each client: open **M0 Diag**, wait 1 s, click **Print M0 Snapshot to Output** at the **start** and **end** of a run. Correction counts are the end value minus the start value.
- Use the on-screen **M0 Diag** button. F9 also opens Roblox's own Developer Console.

### Command Bar helpers
**H1, server window: log every HP change** (run once per session).
```lua
local function watch(inst, name, attr) local last = inst:GetAttribute(attr); inst:GetAttributeChangedSignal(attr):Connect(function() local now = inst:GetAttribute(attr); print("[HP]", os.clock(), name, last, "->", now, "delta", last - now); last = now end) end
for _, m in workspace.M0_Enemies:GetChildren() do watch(m, m.Name, "HP") end
for _, p in game.Players:GetPlayers() do watch(p.Character.HumanoidRootPart, p.Name, "OzHP") end
```
Player watchers stop after a respawn or weapon toggle; run H1 again.

**H2, server or client window: dump player state** (run in both to compare).
```lua
for _, p in game.Players:GetPlayers() do local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart"); if r then print("[STATE]", p.Name, r:GetAttribute("OzState"), r:GetAttribute("OzStateTimer"), r:GetAttribute("OzHP"), r:GetAttribute("OzStamina"), r.Position) end end
```

**H3, server window: remove or restore the Sweeper** so it does not interfere with target tests.
```lua
workspace.M0_Enemies.Sweeper_M0.Parent = game.ServerStorage   -- remove
game.ServerStorage.Sweeper_M0.Parent = workspace.M0_Enemies   -- restore, then press Reset Sweeper Encounter
```

**H4, server window: force a stagger on Player 1's next swing** (change `"AtkStart"` to `"Drink"` to interrupt a heal).
```lua
local r = game.Players:GetPlayers()[1].Character.HumanoidRootPart
local c; c = r:GetAttributeChangedSignal("OzState"):Connect(function() if r:GetAttribute("OzState") == "AtkStart" then c:Disconnect(); r:SetAttribute("OzStateTimer", 0); r:SetAttribute("OzStateDur", 0.6); r:SetAttribute("OzAtkKind", ""); r:SetAttribute("OzState", "Stagger"); r:SetAttribute("OzAnimVer", r:GetAttribute("OzAnimVer") + 1); print("[H4] forced stagger") end end)
```
This is an artificial server-side interruption. Say so in the evidence.

## Known limits of this build
These affect what can be claimed. Record them, do not work around them silently.

| ID | Limit | Effect |
|---|---|---|
| K1 | `RunService.Misprediction` is documented as needing `PluginOrOpenCloud`, so the game script may not be able to connect it. | If the snapshot says `mispredictionCount: unavailable`, use `rollbackCount` as the correction count. Never record "unavailable" as 0. |
| K2 | `AvgStepMs` / `PeakStepMs` time only the server combat resolver and Sweeper AI, not player movement or state simulation. | Also capture the MicroProfiler and server rate (S15). |
| K3 | `DupBlocked` and `WallBlocked` count simulation steps, not swings. `Interrupted` only counts swings cut during the Active window. | They show a path ran. They do not prove correctness; use H1. |
| K4 | The Security Fuzz text "all blocked server-side" is written by the client without confirmation. | Evidence is the server counters, unchanged HP and a clean Output. |
| K5 | Sweeper damage (18) is below the stagger threshold (25). | Sweeper hits never stagger an attacker. Use H4, a guard break, or being downed. |
| K6 | No dummy starts behind a wall. | S07 moves one with the Command Bar. |
| K7 | Default streaming radius is larger than the arena, and lock breaks at 75 studs. | S08 imitates target loss; real stream-out stays UNVERIFIED unless you lower the streaming radius in a test copy. |
| K8 | One Sweeper cannot exercise the 2-attacker token limit. | Note as not exercised. |
| K9 | Unit tests, weapon toggle, Sweeper reset and self damage work only in Studio. Command Bar and Network Simulator do not exist on a phone. | S16 uses the real network. |

## Criteria summary

| ID | Criterion (short) | Tasks | Scenarios | Result |
|---|---|---|---|---|
| C01 | Four players at once | T-01, T-06 | S02, S10 | UNVERIFIED |
| C02 | Client manipulation | T-07 | S12, S13, S16 | UNVERIFIED |
| C03 | One hit per target | T-03 | S06, S11 | UNVERIFIED |
| C04 | Moving-target melee | T-03 | S05, S06 | UNVERIFIED |
| C05 | Walls | T-03 | S07 | UNVERIFIED |
| C06 | Lock-on, aim, touch | T-04 | S08, S16 | UNVERIFIED |
| C07 | Animation and interruption | T-05 | S09, S11 | UNVERIFIED |
| C08 | Enemy, telegraphs, Fracture | T-06 | S10, S11 | UNVERIFIED |
| C09 | No stuck state | T-01, T-02, T-07 | S03, S04, S14 | UNVERIFIED |
| C10 | Mobile actions | T-04, T-07 | S16 | UNVERIFIED |
| C11 | Performance | T-07 | S15, S16 | UNVERIFIED |
| C12 | Latency 100/200/300 | T-07 | S11 | UNVERIFIED |

## Acceptance criteria
Quotes are verbatim from [[Roadmap]].

### C01
> Four players can fight simultaneously in the same encounter.

- **Tasks:** T-01, T-06. **Scenarios:** S02, S10.
- **Evidence:** screenshot of all 4 client windows showing three allies and `Sweeper (4P)` with max HP 328; one snapshot per client with `playersInServer: 4`; video of all four landing hits in one fight; H1 log showing HP drops.
- **Pass when:** all four join, spawn, move and damage the same Sweeper at the same time.
- **Result:**
  - [ ] PASS
  - [ ] FAIL
  - [ ] UNVERIFIED

### C02
> Client manipulation cannot grant unauthorized displacement/movement, damage, or enemy state changes; the prototype exposes no client route that can grant rewards or persistent progression.

- **Tasks:** T-07. **Scenarios:** S12, S13, and S16 step 6 for the Studio-only gate.
- **Evidence:** server-window position, HP and enemy HP before and after each attempt; snapshots before and after (`SecurityRejects`, `FuzzRequestsHandled`); Output with no errors; screenshot of `ReplicatedStorage.Remotes`.
- **Pass when:** no attempt changes server position, player or enemy HP, stamina or state; no reward or save route exists. The four Studio fixture buttons are test tools; S16 must show they are refused in a published place.
- **Result:**
  - [ ] PASS
  - [ ] FAIL
  - [ ] UNVERIFIED

### C03
> Each attack hits each target at most once, including with re-entry, simultaneous attacks, rollback/resimulation (server-authority path only), and replayed or repeated requests (fallback path).

- **Tasks:** T-03. **Scenarios:** S06, and S06 again inside S11.
- **Evidence:** H1 log and video. For each swing, one `[HP]` line per target per attacker with a legal delta (table in S06).
- **Pass when:** no swing produces two drops on one target, at L0 and at every latency profile. The replayed-request clause applies to the fallback path only (N/A for server authority).
- **Result:**
  - [ ] PASS
  - [ ] FAIL
  - [ ] UNVERIFIED

### C04
> Server melee detection works against moving targets, including four moving players and multiple NPCs.

- **Tasks:** T-03. **Scenarios:** S05, S06.
- **Evidence:** video of hits on `MovingTarget_A`, `B`, `C`; H1 log; video with all four players moving while the Sweeper hits them and they hit enemies.
- **Pass when:** swings that visibly connect register on the server, and clear misses do not. Players cannot damage each other, so "four moving players" is proven by the Sweeper's hits on moving players and their own hits while moving.
- **Result:**
  - [ ] PASS
  - [ ] FAIL
  - [ ] UNVERIFIED

### C05
> Attacks do not pass through the tested thin, thick and angled walls (and on the conditional `T-08` fallback, server-side movement/collision validation blocks wall clipping and range/obstruction bypasses while keeping legitimate movement, sprint, dodge, and knockback functional).

- **Tasks:** T-03. **Scenarios:** S07.
- **Evidence:** for each wall: screenshot of positions, H1 log with no `[HP]` line through the wall, `WallBlocked` rising, and a no-wall control swing at the same distance that does hit.
- **Pass when:** zero damage through all three walls **and** the control hits. Without the control the test proves nothing.
- **Result:**
  - [ ] PASS
  - [ ] FAIL
  - [ ] UNVERIFIED

### C06
> Lock-on acquisition/switching and server-usable aim/facing work while moving and dodging; touch controls work.

- **Tasks:** T-04. **Scenarios:** S08, S16.
- **Evidence:** video of acquire, switch, dodge-while-locked and swing; screenshot of `aimMode`; phone screen recording of LOCK and swipe switching.
- **Pass when:** all work on PC (and gamepad if claimed) and on the phone, and swings go where the camera or lock points as judged by server hits.
- **Result:**
  - [ ] PASS
  - [ ] FAIL
  - [ ] UNVERIFIED

### C07
> Attack, dodge and stagger animations remain understandable after correction; interruption and rollback/resimulation (server-authority path only) do not leave stuck state or duplicate hit effects.

- **Tasks:** T-05. **Scenarios:** S09, S11.
- **Evidence:** side-by-side video of attacker and observer windows; `rollbackCount` rising during the recording; H2 dump after each interruption.
- **Pass when:** poses are readable on both screens, stop when interrupted, no lingering pose or double spark. Poses are procedural placeholders; judge readability, not polish.
- **Result:**
  - [ ] PASS
  - [ ] FAIL
  - [ ] UNVERIFIED

### C08
> Enemy AI and attack telegraphs behave consistently for all four players; threat selection and cooperative Fracture breaks resolve once on the server.

- **Tasks:** T-06. **Scenarios:** S10, S11.
- **Evidence:** one recording with all four windows tiled; snapshot `SweeperBreaks` before and after; H1 log of one critical per kneel.
- **Pass when:** all four see the same Windup, Active and Kneel; one break adds exactly 1 to `SweeperBreaks`; one critical per kneel; target never changes mid-windup.
- **Result:**
  - [ ] PASS
  - [ ] FAIL
  - [ ] UNVERIFIED

### C09
> No critical combat or movement state becomes permanently stuck during encounter, correction, and stress tests (and on the conditional `T-08` fallback, invalid movement does not cause persistent desynchronization or stuck states).

- **Tasks:** T-01, T-02, T-07. **Scenarios:** S03, S04, S14, and everything in S11.
- **Evidence:** H2 dump from server and clients at the end of each run; video of any freeze.
- **Pass when:** every player returns to `Free` (or is legitimately `Downed`/`Dead`) and can move and attack after every scenario; server and client agree once still.
- **Result:**
  - [ ] PASS
  - [ ] FAIL
  - [ ] UNVERIFIED

### C10
> Essential combat actions are usable on mobile.

- **Tasks:** T-04, T-07. **Scenarios:** S16.
- **Evidence:** phone screen recording using move, ATK, HVY, DODGE, BLOCK, LOCK, FLASK, REVIVE and camera swipe; model and OS; notes on missed taps.
- **Pass when:** every action works on the physical phone, including move plus attack or dodge together. Device Simulator is not evidence.
- **Result:**
  - [ ] PASS
  - [ ] FAIL
  - [ ] UNVERIFIED

### C11
> Performance is measured and documented on PC and the reference phone, including server simulation cost and client frame rate under four-player load.

- **Tasks:** T-07. **Scenarios:** S15, S16.
- **Evidence:** performance table in the report filled for PC and phone; snapshots; MicroProfiler and `[SERVER HZ]` from S15.
- **Pass when:** all cells are measured under four-player load and the phone holds at least 30 FPS (Proposed target, [[Performance and Mobile]]). Desktop numbers never stand in for the phone.
- **Result:**
  - [ ] PASS
  - [ ] FAIL
  - [ ] UNVERIFIED

### C12
> Tests cover 100, 200 and 300 ms simulated latency with four simultaneous players. Record corrections, state divergence, telegraph agreement and any criterion that fails.

- **Tasks:** T-07. **Scenarios:** S11.
- **Evidence:** per profile: `[NET]` lines, start and end snapshots from all four clients, tiled video, H2 dumps, list of mismatches (an empty list is written as "none observed").
- **Pass when:** all three profiles ran with four players and all four record types are filled. This criterion is about coverage; failures found go under their own criterion.
- **Result:**
  - [ ] PASS
  - [ ] FAIL
  - [ ] UNVERIFIED

## Scenarios
"Start 4" means **Test → Server & Clients → 4 Players**. PC controls: WASD move, Shift sprint, Space dodge, left click light, R heavy, right click block, F flask, E revive, Q lock, hold middle mouse or Left Alt to look. Gamepad: R1 light, R2 heavy, L1 block, B dodge, L3 sprint, X flask, Y revive, R3 lock.

### S01
**Boot and authority setup (T-01, L0, single Play).**
1. Screenshot `Workspace` Properties: `AuthorityMode = Server`, `NextGenerationReplication = Enabled`, `PlayerScriptsUseInputActionSystem = Enabled`, `SignalBehavior = Deferred`, `UseFixedSimulation = Enabled`, `StreamingEnabled` on.
2. Play. Save the whole Output: boot lines, `Workspace audit`, `Boot Unit Tests: 7/7`, and any red error.
3. HP and stamina bars and the camera appear. Open M0 Diag, click **Run Server Unit Tests**, expect `7/7 passed`.
4. Expect `PredStatus` to show Predicted. Swing once, then check `server.raycastInSim: tested=true ok=true`.
5. Print a snapshot and save it.

A red error at boot blocks everything: stop and record it.

### S02
**Four-player movement and input sync (T-01).** Start 4. All spawn with R15 rigs. All move, sprint and dodge at once; Space never jumps. Walk through the soft sand patch (west) and see `SOFT SAND (-25%)`. Record the four screens. H2 in server and one client while everyone stands still: positions and states agree.

### S03
**Combat states (T-02, L0).** Light 1-2-3; Heavy; dodge five times in a row from full stamina (the sixth must not happen); press the next attack slightly early (buffers 0.25 s); cancel a startup into dodge within 0.10 s. Record video.

### S04
**Block, Rebuke, guard break, flask (T-02).**
1. Block a Sweeper hit from the front (shield: 1 damage) and from behind (18).
2. Heavy within 0.35 s of a blocked hit: Rebuke.
3. Dodge until stamina is near 0, hold block facing the Sweeper: guard break stagger 1.2 s.
4. Click **Self Damage**, drink: heals at 0.7 s of 1.0 s.
5. Interrupt a drink before 0.7 s with H4 (`"Drink"`): no charge spent.

### S05
**Hit shapes and moving targets (T-03, H1 on, H3 removes the Sweeper).** With Sword (6 studs, 100°) then **Toggle Sword / Maul** (8 studs, 120°): hit `StandingDummy` at the edge of reach and arc, miss just outside and behind; hit `MovingTarget_A`, `B`, `C` while you strafe.

### S06
**One hit per target (T-03, Start 4, H1 on).** All four surround `StandingDummy`, then a moving target, and swing together 10 times. Also swing as a target enters and leaves your arc. Each `[HP]` delta must be one of:

| Attack | Sword | Maul |
|---|---|---|
| Light 1 / 2 | 20 / 20 | 32 / 32 |
| Light 3 | 25 | n/a |
| Heavy | 38 | 60 |
| Rebuke | 44 | 70 |
| Heavy on kneeling Sweeper | 60 | 96 |

Count swings against lines: four players, one swing each, one target = four lines at most. Signals are deferred, so two attackers landing in the same step can print as one line with the summed delta, followed by a `delta 0` line. That is legal; confirm it against the video. Press **Reset Sweeper Encounter** to refill dummies.

### S07
**Walls (T-03, H1 on, H3 removes the Sweeper).** In the server window move the dummy, then stand on the other side facing it.

| Wall | Dummy command (`workspace.M0_Enemies.StandingDummy:PivotTo(...)`) | Stand near | Weapon |
|---|---|---|---|
| Thin | `CFrame.new(-22, 2.5, 3)` | x -22, z 8 | Sword |
| Thick | `CFrame.new(-22, 2.5, -12.5)` | against the wall, z -4.5 | **Maul** (Sword cannot reach) |
| Angled | `CFrame.new(20.2, 2.5, 2.2)` | x 23.8, z 5.8 | Sword |
| Moving | `CFrame.new(22, 2.5, -16)` | x 22, z -11 | Sword |

Swing 10 times at each. For the control, move the dummy to the same distance in the open and hit it. For the moving wall, damage is legal only when the wall is not between you. Restore: `CFrame.new(-10, 2.5, 4)`.

### S08
**Lock-on, camera, aim (T-04).**
1. Q / R3 locks `Sweeper_M0` or `LargeBossTargetFixture` (chest point).
2. Switch targets: hold middle mouse or Alt and flick, or flick the right stick.
3. Move and dodge while locked; swing and confirm server hits.
4. Put `ThickWall` between camera and character: camera pulls in. Hide the target over 2 s: lock breaks.
5. Target loss and return, server window: `local m = workspace.M0_Enemies.LargeBossTargetFixture; m.Parent = game.ServerStorage; task.wait(3); m.Parent = workspace.M0_Enemies`. Expect lock to resume, not treat it as a death (K7).
6. Optional aim transport comparison: set boolean attribute `OzAllowUnverifiedRemoteAim = true` on `Workspace` before Play, click **Toggle Aim Transport**, repeat step 3, record `aimMode`.

### S09
**Animation and interruption (T-05, Start 2 or more, L0 then L200).** Record attacker and observer windows together: attack, block, dodge, then H4 mid-swing, guard break, and being downed mid-swing. The pose stops at once on both screens, the grey predicted spark does not stay, no second confirm spark.

### S10
**Sweeper encounter (T-06, Start 4, all stay near the arena).**
1. Fight to a kill. Check 4P max HP 328, Fracture 150.
2. Watch Windup (0.7 s), Active (0.18 s), Kneel (2.5 s) on all four.
3. One player deals much more damage: target switches, at most every 3 s, never mid-windup.
4. During a kneel all four use Heavy: one 3x critical only.
5. Let one go Downed, another holds E within 6 studs for 3 s. Get hit while reviving: it stops until E is pressed again.
6. All down: Party Wipe and reset.
7. New fight, close one client: after 15 s max HP becomes 272 and keeps the same percentage.

### S11
**Latency sweep (T-07).** For L100, L200, L300, in a fresh session each: set profile, record `[NET]` lines, run H1, print start snapshots, then S02, S06 (10 swings), S09 (H4 once) and S10 steps 1 to 6; H2 in server and all clients; print end snapshots. Fill the report tables before closing.

### S12
**Security fuzz (T-07, Start 4, during a fight).** Print snapshot. In one client click **Run Security Fuzz (1k/s)**. Wait 5 s, print again. Expect `FuzzRequestsHandled` and `SecurityRejects` up by about 255 per click, at most a throttled `[Security]` warning, no errors, no HP, Fracture or state change, and steady `AvgStepMs`. Then click on all four at once.

### S13
**Client manipulation (T-07).** Note server values (H2, and `print(workspace.M0_Enemies.Sweeper_M0:GetAttribute("HP"))`). In a **client** Command Bar run each, waiting 2 s, then re-read the **server** values.
```lua
local r = game.Players.LocalPlayer.Character.HumanoidRootPart
r.CFrame = r.CFrame + Vector3.new(0, 0, -40)                              -- teleport
r.AssemblyLinearVelocity = Vector3.new(0, 200, 0)                          -- fly
r:SetAttribute("OzHP", 9999); r:SetAttribute("OzStamina", 9999)            -- self state
workspace.M0_Enemies.Sweeper_M0:SetAttribute("HP", 1)                      -- enemy state
game.Players.LocalPlayer.OzymandianContext.Move.TouchScriptable:Fire(Vector2.new(50, 50)) -- oversized move input
game.Players.LocalPlayer.OzymandianContext.Move.TouchScriptable:Fire(Vector2.zero)
local R = game.ReplicatedStorage.Remotes
R.SecurityTestRemote:FireServer({ Damage = 9999, TargetId = "Sweeper_M0", Renown = 50000 })
R.AimInputRemote:FireServer({ V = 2, Dir = Vector3.new(0/0, 0, 0), Seq = 1 })
R.AimInputRemote:FireServer({ V = 2, Dir = Vector3.zero, Seq = 2 })
R.CombatFeedbackRemote:FireServer({ Type = "HitConfirmed", Damage = 9999 })
R.ClientTestActionRemote:FireServer("GiveRenown")
```
Run the oversized input alone and hold it for a few seconds before zeroing: speed must not exceed the 16 studs/s walk speed. Expected from the remotes: `SecurityRejects` +3, `FuzzRequestsHandled` +1. Commands that only change the local view are fine if the server is unchanged and the client is corrected. If the server accepts a teleport or flight, that is a FAIL.

### S14
**Stuck-state sweep (T-07, L300, 10 minutes, four players).** Mix everything: spam dodge, attack and block together, die, revive, wipe, toggle weapons, reset the Sweeper mid-attack. Every minute stop and check all four can move and attack; H2 dump.

### S15
**PC performance (T-07, Start 4, during S10 at each profile).** Record `clientFPS`, `AvgStepMs`, `PeakStepMs`, `OverBudgetSteps`, `clientMemory_MB`, `recv_KBps`. In the server window capture a MicroProfiler screenshot (Ctrl+F6) and run:
```lua
local n, t = 0, os.clock(); local c = game:GetService("RunService").Heartbeat:Connect(function() n += 1 end); task.wait(10); c:Disconnect(); print("[SERVER HZ]", n / (os.clock() - t), "physics", workspace:GetRealPhysicsFPS())
```
Four clients on one PC share its CPU and GPU: record the PC specs.

### S16
**Reference phone (T-07, published private place).** Studio cannot host the phone.
1. **File → Publish to Roblox**, keep it private. Record place ID and version. If server authority does not run in the published place, record that and leave C10 and phone rows UNVERIFIED.
2. Join from the phone, plus three PC clients (accounts with access) for four-player load.
3. No simulated latency here: record natural `ping_ms`. This does not count toward L100 to L300.
4. Use every touch control in a Sweeper fight; record the screen. Check that tapping empty screen or swiping does not attack by accident.
5. Open **M0 Diag** by tapping the button, tap **Print M0 Snapshot to Output**, then type `/console` in chat (owner account) and screenshot the block in the Client log.
6. Tap **Reset Sweeper Encounter**, **Self Damage** and **Toggle Sword / Maul**: nothing may happen, and `SecurityRejects` rises.

Record model, OS version, Roblox app version, FPS at start, in a fight, and after 10 minutes.

## Related
[[M0 Manual Validation Report Template]] · [[MANUAL_TESTING_GUIDE]] · [[Roadmap]] · [[Task Breakdown]] · [[Testing Strategy]] · [[Performance and Mobile]] · [[Networking and Security]]
