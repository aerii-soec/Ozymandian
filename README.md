# Ozymandian — The Wastes of Desolation

Use the [playable project](roblox-game/README.md) and [Phase 14 audit](09-%20Production%20and%20Roadmap/Region%201%20Launch/Phase%2014%20Audit.md). Open `roblox-game/build/Ozymandian Latest.rbxlx` for the local build.

## Archived combat slice with the Colossus

> **Region 1 release planning update (2027-01-02):** Start with [CODEX_REGION1.md](CODEX_REGION1.md) and the [canonical release plan](09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md). This older file is retained for reference and does not define current release scope.

Continues `build/Ozymandian FIX.rbxlx`. Strict Luau, Roblox primitives, and Roblox-owned asset IDs only.

## Open it

* **Studio:** open `build/Ozymandian.rbxlx` and press Play.
* **Rojo:** `rojo serve default.project.json` (or `rojo build default.project.json -o build/Ozymandian.rbxlx`).
  Use an empty place: the project defines its own Baseplate and SpawnLocation.

## Controls

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Light 3-hit combo | Left click | RB |
| Heavy (hold to charge) | R | RT |
| Parry / block (tap / hold) | Right click | LB |
| Rebuke | R just after a block or parry | RT |
| Dodge roll | Space | B |
| Sprint / slide | Shift / C while sprinting | L3 / D-pad down |

The arena is straight ahead of the spawn, past the two training dummies.

## Layout

```
src/shared   ReplicatedStorage.Ozymandian.Shared
  Config/     CombatConfig, BossConfig, AssetIds        (all tuning lives here)
  Combat/     CharacterStateMachine, HitboxService, Geometry
  Network/    NetworkBridge                             (ReplicatedStorage.Events)
  Assets/     WeaponBuilder, ProceduralAnimator
  Util/       Maid, Spring
src/server   Main + CombatService, ValidationService, DummyService, BossAIService, BossRig, ArenaBuilder
src/client   Main + Character, Input, Animation, BossAnimator, CombatVFX, Sound, Camera, Hud controllers
tests        spec.luau (pure rules) and sim/ (real scripts on a mock engine)
```

## Tests

```
python3 tests/run.py                          # combat rules, needs the `luau` CLI
python3 tests/sim/run.py                      # server scenario on the mock engine
python3 tests/sim/run.py "$(which luau)" client.luau   # client + server
```

The mock engine is not Roblox: physics, replication latency, rendering, real spatial queries and
real pathfinding still need a Studio playtest.

## Studio playtest checklist

1. Two-player test (Test → Clients and Servers): swings, parry flashes and the boss bar appear on both.
2. Network → Incoming Replication Lag 0.15 s: combo and roll stay responsive, no rubber-banding.
3. Parry the Cleave and Overhead (amber telegraphs). Red telegraphs must be rolled or walked out of.
4. Break the boss's posture (three parries), then check the kneel and bonus damage.
5. Push it under 50%: roar, sandstorm, new patterns, shockwave ring.
6. Walk out for 6 s: the encounter resets.

## Design notes

* Server poses are not affected by client procedural animation, so server hitboxes sweep a box volume
  along each attack's arc, with reach measured from the blade attachments.
* The combo is three hits (the FIX place had four); the old overhead finisher is now Light3.
* No public Roblox animation exists for a roll, parry or stagger in this set, so those are procedural,
  layered over the core tool slash and lunge animations.
* The vault's slice boss is the Surveyor; this encounter follows the Ozymandias brief instead.
* Not included (never in the FIX place): lock-on, flask, Fracture, downed/revive, persistence.
