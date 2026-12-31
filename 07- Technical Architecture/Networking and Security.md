# Networking and Security

Status: Proposed. Server authority is the preferred M0 experiment and remains unverified; use [[Roblox Architecture]] and the gate in [[Roadmap]].

## Purpose
Accept player intent while keeping every consequential result under server control.

## Input Action System
Create named `InputContext` instances and child `InputAction` / `InputBinding` definitions in shared input assets. Clone each context under its owning `Player` before the player simulation begins. Use the same action names and binding meaning on PC, gamepad and touch. In the authority experiment, core simulation input comes from these actions, not `UserInputService.InputBegan`.

| Action/type | Purpose | Notes |
|---|---|---|
| Move / `Direction2D` | WASD, left stick, mobile movement stick | A 2D movement vector; normalize/clamp consistently. It is raw movement intent, not camera aim. |
| Light, Heavy, Block, Dodge, Sprint, Drink, Interact / `Bool` or button action | Discrete combat and interaction intents | Read the same per-player action in the client and server simulation. |
| Camera pointer / `ViewportPosition` | Pointer/touch pixel location when the camera uses a cursor or touch point | This is an absolute viewport coordinate, not a world-space ray or direction. |
| Camera-relative direction / candidate `Direction3D` | A world-space direction only if a tested binding actually supplies that value | Roblox documents this type as a composite Vector3 from directional bindings. It does not automatically read `CurrentCamera` or become camera forward. |

### Camera aim and facing conversion
Keep movement intent and camera aim as separate inputs. On the client, choose the current aim pixel (viewport center for center-screen aim, or the active pointer/touch coordinate when the control scheme uses one), call the camera viewport-ray conversion, and take the ray's world direction. Normalize it and treat it as an aim sample. Keep body facing as a separate simulation-facing direction derived from movement/accepted facing rules; do not substitute raw stick direction for camera aim.

M0 must prove how that world direction reaches the server and is replayable. First test a `Direction3D` action binding, but do not claim it works unless the server sees the intended direction for the same simulation frame and client rollback replays it. If the Action System cannot represent a camera-derived value, prototype an explicit aim-input remote as an input transport: include a monotonic sequence and client simulation-frame hint, rate-limit it, store only the latest accepted sample, and never accept a target ID or hit result. This remote path is not documented here as rollback-safe; it is a blocker or a measured fallback input path, not an assumed capability.

The server accepts only finite, nonzero directions, normalizes them, checks plausible angular change against elapsed time using a configurable M0 turn-rate limit, and checks aim against server-known character position, state and facing. Reject malformed or stale samples. For a valid but extreme turn, cap to the configured envelope or retain the last accepted direction; attacks use the accepted direction and the server-defined attack arc. Invalid aim never creates a hit. M0 records the limit and false-rejection results across mouse, gamepad and touch.

## Player input synchronization
- Input contexts must be descendants of the correct `Player` so ownership and input routing are unambiguous.
- Server-authority InputActions are intended to reach the server and be available again during client resimulation. T-01/T-04 must confirm every required action and frame association for all four players.
- Server validation reads each player's own input and simulation state. Never infer that a remote player's action occurred from a locally predicted animation.
- If a client stops sending valid input, retain safe neutral/default input and let server-owned timers and state transitions continue.

## Remote events
RemoteEvents are discrete communication or an explicitly tested input transport. They are not proof that an action succeeded. Roblox documents that remotes may not arrive in a fixed order relative to property/attribute replication.

| Request | Server validation |
|---|---|
| Party invite, accept, ready, start | In Camp, valid user IDs, party size at most 4, leader required to start |
| Level up, upgrade, respec | At obelisk, alive, out of combat, valid choice, server checks cost and balance |
| Rest or travel vote | In range, vote is open, destination discovered, one vote per party member |
| Equip | Item owned, valid slot, alive and out of combat |
| Ping | At most 1/s; finite location within allowed view/range |
| Camera aim input fallback | Strict payload/sequence/frame validation, configured rate limit, finite normalized direction, angular envelope; never a hit or damage request |
| Lock-on selection/settings | Client-side only; server does not accept target selection as authority |

Server-to-client messages report results, vote state, confirmed combat outcomes and presentation cues. Any server event handler must validate caller, argument types and structure, finite numeric values, range, current state, permissions and rate limit. Reject malformed input without throwing or doing work; log abuse with bounded detail. Remote spam must not cause unbounded allocation or expensive world queries.

## Combat replication and rollback
- Replicate authoritative player state and enemy state through supported synchronized state/replication. Treat the local player's predicted movement and combat state as provisional until reconciled.
- Replicate enemy attack telegraphs as server-created state with an attack/telegraph identifier, phase and authoritative start/transition frame or time. Clients display the telegraph; client clocks never decide whether the attack exists or deals damage.
- Melee candidate generation and final hit confirmation happen on the server. Clients may predict swing and reversible contact effects, keyed by attack sequence and target. On rejection or correction, fade/remove the prediction; on confirmation, promote or replace it once. Rollback/resimulation must not replay irreversible sound, reward, damage or duplicate VFX.
- Roll back and resimulate only data the engine supports in the shared simulation. A remote camera sample is not assumed to participate in the engine's input replay; verify or keep it outside the claimed rollback guarantee.

### Conventional fallback movement validation (conditional T-08)
Applies **only** if the M0 fallback gate in [[Roadmap]] activates `T-08` (see [[Task Breakdown]] for full requirements and pass/fail criteria). Under the fallback, the client supplies `Move` (`Direction2D`), discrete state intents (`Sprint`, `Dodge`, `Block`, `Light`, `Heavy`, `Drink`, `Interact`), validated camera aim, and provisional sequence-tagged position/velocity samples; the server remains authoritative over combat state (`[[Combat]]`), stamina eligibility (`Sprint` `8/s` in combat, `Dodge` `20` stamina), `Soft sand −25%` (`[[Sand Tide and Hazards]]`), server-applied knockback, hazard/Sand Tide relocations, and validated position.

- Server validates displacement over clamped intervals `Δt`, horizontal speed, acceleration, vertical displacement (`P13` no-jump in the slice), impossible transitions (`NaN`/infinity, teleports, movement while `Downed`/`Dead`), and swept obstacle/wall/gate collisions (`[[The Surveyor]]`, Sand Tide geometry) against `CombatConfig` and M0-measured/approved thresholds (preserving the `0.6 s` / `about 12 studs` dodge envelope in `[[Stamina and Defence]]`).
- Invalid segments are rejected, clamped along legal collision surfaces, or restored to the last valid safe/grounded position with a monotonic authoritative correction that clears stale velocity and prevents stuck geometry or combat states.
- Melee reach (`6` / `8` studs), attack arcs (`100°` / `120°`), `120°` block facing, and wall obstruction evaluate strictly from server-validated positions; bounded jitter/prediction tolerances at `100`, `200`, and `300 ms` require M0 measurement and approval so legitimate players are not falsely flagged.

## Server-only operations
Final damage, Fracture, enemy AI/state, threat/aggro, attack tokens, rewards/Renown, death/revival, saves, party membership and expedition ownership run on the server. No remote API accepts a damage amount, reward amount, enemy state transition, revive result or persistent-state mutation from a client.

## Threats
| Threat | Defense |
|---|---|
| Fake damage or Renown | No such request exists; server computes and grants values |
| Speed or teleport manipulation | Server-authority simulation experiment; if conditional `T-08` fallback is activated, server validates displacement, speed, acceleration, vertical bounds, state eligibility and swept collisions ([[Task Breakdown]]) |
| Forged aim or facing | Validate direction, state, rate, accepted facing and attack arc on server |
| Remote spam / malformed payload | Type, structure, finite-value, context and rate validation |
| Duplicate damage after replay/retry | Server attack ID and per-target hit set; idempotent result handling |
| Duplication through rejoin | Session lock and atomic server updates |
| Forged teleport data | Server-side session record; never trust TeleportData for membership |
| Quitting to avoid death | Rules in [[Sessions]] |
| Aim-assistance bots | Accepted limitation for co-op; keep server hit geometry authoritative |

## Dependencies
[[Roblox Architecture]] · [[Combat]] · [[Damage and Weapons]] · [[Lock-on]] · [[Data Persistence]] · [[Sessions]]

## Failure conditions
Any client message grants value or directly changes another player's/enemy's authoritative state; invalid aim is accepted for damage; or event ordering causes lost or duplicated combat results.

## Testing criteria
- T-01 confirms replicated actions for four players at the same simulation frame.
- T-04 records camera-to-direction conversion and rejects NaN, infinity, zero, stale sequence, excessive turn and wrong type.
- T-03 proves a forged client hit/damage message has no effect and duplicate attack results cannot duplicate damage; the M0 prototype exposes no client route for granting rewards or persistent progression.
- If conditional `T-08` is activated, fallback movement validation rejects forged movement, speed, teleport, vertical, and wall-clip attempts without breaking legitimate movement/sprint/dodge/knockback, bypassing melee range/obstruction, or leaving players stuck or persistently desynchronized across 100, 200, and 300 ms latency.
- A fuzz client sends wrong types, huge payloads, NaN/infinity and 1,000 requests/s; server remains stable and grants nothing.
- Enemy telegraphs, player inputs and predicted effects remain coherent at 100, 200 and 300 ms.
