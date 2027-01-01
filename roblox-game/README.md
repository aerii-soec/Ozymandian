# Ozymandian

A desert of Shelley's *Ozymandias*: exploration, target lock, a poem journal, and the Colossus combat slice.

## Open it
- **Studio:** open `build/Ozymandian.rbxlx` and press Play. The dunes and monuments are generated
  by the server when Play starts, so the edit view is empty apart from the spawn pad.
- **Rojo:** `rojo serve default.project.json`, into an empty place.

## Controls
| Action | Keyboard / mouse | Touch | Gamepad |
|---|---|---|---|
| Lock on / off | Q, Tab, middle click | LOCK, or tap a ruin | R3 |
| Examine (hold) | E | HOLD TO EXAMINE | X |
| Journal | J | JOURNAL | D-pad up |
| Sprint | Shift (hold) | SPRINT (toggle) | L3 |
| Jump / Roll | Space | JUMP / ROLL | A / B |
| Attack, heavy, guard | LMB, R, RMB | ATTACK, HEAVY, BLOCK | RB, RT, LB |
| Slide | C while sprinting | SLIDE | D-pad down |

Near an enemy or inside the Colossus' court, jumping is off: Space rolls, and the touch HUD swaps JUMP
for the combat buttons. Lock acquires within 80 studs and breaks past 100 (the Colossus: 120 and
135), or after 0.8 s out of sight. It also works on the dummies. Inside the court, Q only considers targets in the
court.

## Where things are
```
src/StanzaData.luau            ReplicatedStorage.StanzaData
src/shared/Config/WorldConfig  monument positions, lock ranges, terrain size
src/shared/World               DuneMath, VoxelMesher, MonumentShapes
src/shared/LockOn, UI          camera framing maths, touch button layout
src/server/Services            TerrainBuilder, MonumentBuilder, DiscoveryService (+ combat)
src/client/Controllers         TargetLock, MobileHUD, Atmosphere, Discovery, JournalGui (+ combat)
```
The client files are ModuleScripts started by `Main.client.luau`, because lock-on, movement and input
share state.

## Tests (need the `luau` CLI)
```
python3 tests/run.py
python3 tests/sim/run.py
python3 tests/sim/run.py "$(which luau)" client.luau
python3 tests/sim/run.py "$(which luau)" exploration.luau
python3 tools/preview.py "$(which luau)" out.png   # render the monuments (needs Pillow)
```
The tests use a mock engine. Rendering, physics, real raycasts, touch feel and multiplayer need a
Studio playtest.

## Studio playtest checklist
1. Output window: no errors on Play.
2. The court floor does not flicker against the terrain.
3. Lock a ruin, strafe around it with A/D, then walk behind a dune.
4. Test > Device (phone): thumbstick, swipe camera, every button, and holding BLOCK while moving.
5. Examine all five monuments and check the dusk change.
6. Fight the Colossus while locked on.

Not included: saving progress between sessions. Stanzas reset when you leave.
