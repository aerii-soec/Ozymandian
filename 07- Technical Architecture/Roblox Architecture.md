# Roblox Architecture

> **Historical scope.** Start with [CODEX_REGION1.md](../CODEX_REGION1.md). The [Region 1 launch package](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) supersedes conflicting proposals and milestone order here. Earlier validation evidence and unresolved risks remain relevant.

Status: **M0 hypothesis; unverified.** Roblox server authority is the preferred first experiment, not a proven implementation. No game has been built. M0 in [[Roadmap]] must validate the full combat path before production work depends on this architecture. Sources: [[Technical Sources]].

## Purpose
Keep combat responsive while the server remains the source of truth for every consequential game result.

## Authority boundaries

### Client responsibilities
- Collect input through the Input Action System.
- Predict the local player's movement and combat state for immediate response.
- Select and switch lock-on targets locally.
- Drive the local camera and convert camera aim into a candidate simulation direction.
- Present animations, UI, sound and visual effects.
- Show reversible predicted effects while awaiting authoritative results.

### Server responsibilities
- Resolve final damage and confirm hits.
- Validate attacks, accepted aim/facing, timing, range, cooldowns and interruptions.
- Own enemy AI, enemy state, threat and aggro.
- Calculate Fracture and cooperative breaks.
- Grant rewards and Renown.
- Resolve player death and revival.
- Own persistent progression, party membership and expedition state.

Client prediction never grants authority over damage, rewards, enemy state or persistent progression. A client-side hit flash, health bar change or animation marker is presentation only.

### Shared simulation
Only logic that can execute safely and consistently on both client and server belongs here: deterministic state transitions, predicted player movement and combat state, input interpretation, and simulation-compatible calculations. Keep it free of UI, remotes, persistence, rewards and irreversible side effects. Use synchronized state and simulation-safe APIs only. The server executes the authoritative result; the local client predicts its own player and reconciles when the server disagrees.

## Rules and mechanics
| Area | Client | Server | Shared simulation |
|---|---|---|---|
| Movement | Collect input; predict local movement | Authoritative movement and collision result | Movement transition and compatible movement calculation |
| Combat | Predict own state and reversible presentation | Validate attack; resolve hit, damage, interruption and stamina result | Deterministic player combat-state transitions |
| Aim and lock-on | Select target; derive camera aim; present framing | Validate received aim/facing and use it for attack checks | Interpret accepted per-frame input; never rely on client target identity |
| Enemies | Render replicated state and telegraphs | AI, threat, telegraph phase and enemy state | No enemy authority in client prediction |
| Progression | Display server results | Renown, rewards, death, revival, saves, party and expedition ownership | No persistent writes |

## Technical requirements

### Required Workspace configuration
For the M0 server-authority experiment, set `Workspace.AuthorityMode` to `Server` and inspect the resulting settings. Roblox documents these required settings: `NextGenerationReplication` enabled, `PlayerScriptsUseInputActionSystem` enabled, `SignalBehavior` set to `Deferred`, `UseFixedSimulation` enabled, and `StreamingEnabled` enabled. Record the actual Studio values in the M0 report; do not assume they were applied just because the authority mode was changed.

### Simulation rules
- Bind shared deterministic logic through `RunService:BindToSimulation()` at the configured fixed step on both server and client. This callback can run again during client resimulation and rejects unsynchronized access; keep side effects out of it.
- Replicated player inputs must be read from each player's `InputContext` and `InputAction` in the simulation. Input contexts belong under the owning `Player`.
- Use synchronized state for data that must roll back. Update render-only properties and effects after simulation from that state.
- Do not destroy instances or perform persistence, remote routing, reward grants or other irreversible work inside the simulation callback.
- Do not assume ordinary physics events or arbitrary world queries are simulation-safe. Verify each API used by the M0 hit test against current documentation and Studio behavior.
- In the server-authority experiment, keep gameplay-critical physics under server authority; never accept a client-owned contact/position report as proof of a hit. If the fallback uses unanchored gameplay-critical assemblies, explicitly review network ownership and movement validation for those objects.
- Tools are not fully supported in this model. The prototype should use a welded weapon model if an equipped visual is needed.
- Animation state may be rewound and replayed. Do not retain `AnimationTrack` references across frames; query the live track when used.

### Project layout
| Location | Contents |
|---|---|
| `ReplicatedStorage/Shared` | Combat configuration, pure player-state rules, simulation-compatible movement and hit-shape math, input definitions |
| `ServerScriptService` | Enemy AI, authoritative hit resolution, threat, rewards, persistence, sessions and remote validation |
| `StarterPlayerScripts` | Camera, client lock-on selection, UI, sound and visual effects |
| `ServerStorage` | Enemy, boss and tide models |

Two places remain the later session proposal: Camp and Expedition ([[Sessions]]). M0 uses one place and does not depend on teleporting.

## Fallback architecture
If the M0 server-authority gate fails, use the conventional server-validated architecture described in [[Networking and Security]]: the client handles responsive movement and animation; the server validates attack requests, timing, range, facing and cooldowns, then calculates all damage. Enemy AI, rewards and progression remain server-authoritative. Client prediction is limited to responsive movement and reversible visual effects.

Choose the fallback if any M0 acceptance criterion fails after one documented correction pass, or if a documented engine limitation prevents the required input, hit-query, rollback or animation path. Preference alone is not a gate. The report must identify the failing criterion, reproduce it at the required player count/latency/device, and compare it with the fallback spike before the architecture decision is logged.

## Dependencies
[[Networking and Security]] · [[Data Persistence]] · [[Performance and Mobile]] · [[Task Breakdown]]

## Edge cases
- Other players' actions can cause normal mispredictions; correction must not duplicate hits, rewards or effects.
- Streaming can make a target unavailable on one client while it remains alive on the server. Local absence is not evidence of death.
- Remote events and attribute/property replication may arrive in different orders; do not infer state transitions from their arrival order.
- VR gestures are outside this prototype and are not supported by this authority model as currently documented.

## Failure conditions
Client input changes damage, rewards, enemy state or persistent progression; frequent visible corrections; client and server transition logic diverges; or a critical combat operation depends on an API that the simulation cannot use.

## Testing criteria
- Complete T-01 through T-07 in [[Task Breakdown]] before feature production.
- Pass the full M0 acceptance criteria in [[Roadmap]] at 100, 200 and 300 ms simulated latency, with four simultaneous players and a mobile client.
- Record Studio version, relevant Workspace settings, API behavior, frame/performance measurements, corrections and known limits.

## Open questions
- Does server authority pass M0 with the actual melee, aim, animation and mobile requirements?
- If it fails, does the measured conventional server-validated prototype meet the fallback gate?
