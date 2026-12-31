# 2026-12-31: M0 Technical Validation Implementation (T-01 through T-07)

Implemented the Ozymandian M0 technical validation prototype inside `roblox/` using the preferred **Roblox Server Authority** architecture (`Workspace.AuthorityMode = Server`), built into `build/Ozymandian_M0.rbxl` and `build/Ozymandian_M0.rbxlx` via Rojo 7.8.1, and completed static review. **No Roblox Studio playtests were executed; all M0 criteria remain `Awaiting manual test`.** `T-08` remains `Not started` and strictly conditional on the M0 fallback gate in [[Roadmap]].

## Implemented scope (T-01 through T-07)
- **T-01 (Server authority foundation):** Configured Workspace Server Authority properties (`AuthorityMode = Server`, `NextGenerationReplication = Enabled`, `PlayerScriptsUseInputActionSystem = Enabled`, `SignalBehavior = Deferred`, `UseFixedSimulation = Enabled`, `StreamingEnabled = true`), `Players.CharacterAutoLoads = false`, `Players.MaxPlayers = 4`, `StarterPlayer.CreateDefaultPlayerModule = false`, per-player `InputContext` (`OzymandianContext`) cloning, R15 greybox rigs with welded weapon/shield visuals (no `Tool` instances), and shared `RunService:BindToSimulation(..., Enum.StepFrequency.Hz60, 2000)` simulation (`PlayerSimulation.luau`).
- **T-02 (Combat simulation):** Centralized all gameplay constants in `CombatConfig.luau`. Implemented deterministic `CombatStateMachine.luau` with all 12 states, Sword Light 1/2/3 + Heavy + Rebuke (and Maul config/fixture toggle), Dodge (`0.6s`, `~12 studs`, `[0.10, 0.40]` i-frames), Block (`120°` front arc, `0.12s` raise, shield 90% / weapon-only 50% + 1.5x stamina, guard break `1.2s`), Stamina (`40/s` regen after `0.8s`, `20/s` while blocking, `8/s` sprint in combat), `0.25s` 1-slot input buffering, `0.4s` combo reset, `0.10s` startup dodge cancel, last-40% recovery cancel, same-step priority (`Dead > Downed > Stagger > Input`), and anti-stuck state guards.
- **T-03 (Melee hit detection):** Separated pure math (`HitDetectionMath.luau`) from engine queries (`ServerCombatResolver.luau` using `Workspace:Raycast` inside server `BindToSimulation` with compatibility probe logging). Implemented swept moving-target interpolation, Sword (`6 studs`, `100°`) and Maul (`8 studs`, `120°`) authored arcs, explicit target radius/height capsules + multi-capsule `LargeBossTargetFixture`, thin/thick/angled/moving wall fixtures, deterministic `UserId` simultaneous-attack ordering, unique server `attackId` (`userId:atkSeq`) one-hit-per-target sets, interruption gating, and reversible client predicted contact sparks (`PredictedEffects.luau`).
- **T-04 (Lock-on and camera):** Implemented local client lock-on acquisition (`60 studs`, `35°`, LOS, priority formula with `-0.2` boss bonus), switching (`0.25s` cooldown, mouse/right-stick/touch flick), break rules (`75 studs`, `2s` LOS loss, `0.2s` death retarget), streaming-aware local unavailability tracking, `BossAimChest` aim-point support, wall-colliding shoulder camera, and viewport-center ray aim transport via `CameraAim` (`Direction3D` `Scriptable` `InputBinding:Fire`) plus toggleable rate-limited `AimInputRemote` fallback for U3 testing.
- **T-05 (Animation synchronization):** Implemented rollback-safe `AnimationSync.luau` querying live tracks via `Animator:GetTrackByAnimationId()` / `Animator:GetPlayingAnimationTracks()` (no cached `AnimationTrack` references), immediate interruption stopping on `OzAnimVer`/state change, and procedural R15 Motor6D pose rendering for immediate Studio verification without fabricated `rbxassetid://` assets.
- **T-06 (Four-player Sweeper encounter):** Implemented server-authoritative `SweeperAI.luau` with 4 Hz threat evaluation (`damage x1`, `Fracture x1.5`, `revive +20`, `proximity 5/s <= 10 studs`, `10%/s` decay, `20%` & `3s` switch rule), attack tokens (`max 2` per player), replicated telegraphs (`Windup`/`Active`/`Kneel`), 1–4 player scaling + 15s disconnect rescaling keeping percentages, cooperative Fracture break (`2.5s` kneel, `criticalTaken` single critical enforcement, `2s` post-kneel immunity), co-op Downed/Revive (`3s` within `6 studs`), and Party Wipe reset.
- **T-07 (Stress-testing & security preparation):** Implemented `M0Diagnostics.luau`, `RemoteValidator.luau`, and `TouchAndHudUI.luau` (`F9` / `M0 Diag`) with Workspace audit, unit test suite, `GetPredictionStatus` readout, server step timing, and 1,000 req/s + malformed/forged payload fuzz launcher.

## API behavior & implementation notes discovered during static inspection
- `Enum.AuthorityMode.Server` serializes as token `0` (`Automatic = 1`). `NextGenerationReplication` and `UseFixedSimulation` are `NotScriptable` and must be authored in the `.rbxl` place file (verified in generated `.rbxlx`).
- `RunService:BindToSimulation` requires all state that participates in rollback to reside in predicted instance attributes (<= 64 attributes, names <= 50 chars, total <= 1 KB); `StateAttributes.luau` budgets 40 attributes on `HumanoidRootPart`.
- `RunService.Misprediction` passes `(time: number, instances: { Instance }, stats: Dictionary)`.
- `InputBinding.KeyCode` uses `Enum.KeyCode.MouseLeftButton` and `Enum.KeyCode.MouseRightButton` (not `UserInputType`).
- `InputAction:Fire` is deprecated; `InputBinding` with `Type = Enum.InputBindingType.Scriptable` + `InputBinding:Fire(...)` is used for `CameraAim` (`Direction3D`) and Touch controls.
- `WorldRoot:Raycast` simulation access inside `BindToSimulation` is probed dynamically on the server and reported in `M0 Diag` (`RaycastInSim`) for U2 verification.

## Provisional M0 values requiring owner review & measurement
- Movement speeds (`BaseMoveSpeed = 16`, `SprintSpeed = 24`, `CrawlSpeed = 5`, state movement multipliers `0.55`/`0.25`/`0.45`, `AccelGain = 18`).
- Turn-rate limits (`BodyTurnRateDegPerSec = 720`, `AimTurnRateDegPerSec = 1080` angular validation envelope).
- Target geometry capsules replacing the provisional 5-stud height threshold (`Player` `R=1.5, H=5.5`; `Sweeper` `R=2.2, H=6.5`; `TestNpc` `R=1.6, H=5.5`; `BossFixtureCapsules` 3 sub-capsules).
- Placeholder R15 procedural Motor6D poses (to be replaced by Studio animation IDs in `CombatConfig.PlaceholderAnimationIds`).

## Changed files
- `00- Home.md`
- `09- Production and Roadmap/Task Breakdown.md`
- `09- Production and Roadmap/Roadmap.md`
- `11- Changelog/2026-12-31 M0 Technical Validation Implementation.md`
- `roblox/` (Rojo project, 18 Luau modules/scripts, `MANUAL_TESTING_GUIDE.md`)
- `build/Ozymandian_M0.rbxl` & `build/Ozymandian_M0.rbxlx`
