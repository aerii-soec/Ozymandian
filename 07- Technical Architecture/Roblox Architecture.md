# Roblox Architecture

Status: Proposed design on documented features. Nothing has been built. Sources: [[Technical Sources]].

## Purpose
A server-authoritative game that still feels responsive.

## Player-facing behavior
Inputs react immediately; occasionally a small correction appears. Cheating by editing the client does not change results.

## Rules and mechanics
| Server decides | Client does |
|---|---|
| HP, stamina, state, hits, damage, Fracture | Predicts own movement and state |
| Enemy AI, threat, spawns, tide | Camera, lock-on selection |
| Renown, items, levels, saves | UI, sound, effects |

## Technical requirements
- `Workspace.AuthorityMode = Server`, which also requires next-generation replication, Input Action System player scripts, deferred signals, fixed simulation and streaming.
- Core logic in shared ModuleScripts run through `RunService:BindToSimulation()`.
- Player inputs through input actions under each Player.
- Predicted data in attributes: only the first 64 per instance replicate; names and strings up to 50 characters.
- No `Instance:Destroy()` inside simulation; mark and remove outside.
- Tools are not fully supported: weld weapon models.
- Effects and sounds outside the simulation.
- Fetch animation tracks each step instead of caching them.

### Layout
| Location | Contents |
|---|---|
| ReplicatedStorage/Shared | CombatConfig, Simulation, state rules, hit math, input actions |
| ServerScriptService | Enemy AI, rewards, persistence, sessions, validation |
| StarterPlayerScripts | Camera, lock-on, UI, effects |
| ServerStorage | Enemy, boss and tide models |

Two places: Camp and Expedition ([[Sessions]]).

## Publishing (checked 2026-12-31)
- **16+ and Trusted Friends:** age-checked account in good standing, at least 2 days old.
- **Under 16:** also ID or facial age verification, 2-Step Verification, a Minimal, Mild or Moderate rating, and either a refundable fee or 2 months of Roblox Plus or Premium, plus evaluation including 100 unique plays by highly engaged age-checked players within 60 days.
- Ages 5–8 only get Minimal or Mild games.

## Dependencies
[[Networking and Security]] · [[Data Persistence]] · [[Performance and Mobile]]

## Edge cases
- Other players' inputs are not forwarded by default, so their actions can correct late.
- VR gestures are unsupported under server authority.

## Failure conditions
Frequent visible rollbacks; combat logic using client clocks or client events.

## Testing criteria
- Spikes T-02 to T-05 in [[Task Breakdown]] pass before feature work.

## Open questions
- If server authority fails the spikes, do we use server validation of client timing instead? Requires a decision.
