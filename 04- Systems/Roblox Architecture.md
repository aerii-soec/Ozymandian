# Roblox Architecture

Checked 31 December 2026. Recheck the linked pages before relying on them.

## Server authority from day one
The server decides hits, health and stamina; the client predicts so it still feels quick. Retrofitting this is painful.

Set `Workspace.AuthorityMode = Server`. This also sets the required replication, input, signal, fixed simulation and streaming settings.

- Put combat logic in a shared ModuleScript, run with `RunService:BindToSimulation()` on both sides.
- Read combat inputs through the Input Action System.
- Keep predicted state in attributes (only the first 64 per instance replicate).
- Play sounds and effects outside the simulation.
- Tools aren't fully supported: weld weapon models to the character instead.

Source: [Server authority model](https://create.roblox.com/docs/projects/server-authority)

## Layout
| Location | Contents |
|---|---|
| ReplicatedStorage/Shared | CombatConfig, Simulation, state rules, input actions |
| ServerScriptService | Enemy AI, damage, DataStore saving, rewards |
| StarterPlayerScripts | Camera, lock-on, UI, effects |
| ServerStorage | Enemy and boss templates |

## Rules
- Never accept damage, Renown or items reported by a client.
- Save with DataStoreService: a version number, retries, and a session lock.
- Test with simulated lag and two players at every milestone.

## Publishing
- **16+ and Trusted Friends:** age-checked account in good standing, at least 2 days old.
- **Under 16:** also ID or facial age verification, 2-Step Verification, a Minimal/Mild/Moderate rating, and either a refundable fee or 2 months of Roblox Plus or Premium.
- The game must then pass evaluation, including 100 unique plays by highly engaged age-checked players within 60 days.
- Ages 5–8 only get Minimal or Mild games.

Sources: [Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select), [Publishing](https://create.roblox.com/docs/production/publishing/publish-games-and-places)
