# Technical Sources

Roblox Creator Hub pages reviewed on 2026-12-31 for this architecture revision. Engine behavior can change; recheck the linked official page and record the current Studio/API behavior before relying on it. Documentation is evidence of the documented API contract, not proof that this game's implementation passes M0.

| Topic | Official source | Used in |
|---|---|---|
| Server authority model, required Workspace settings, prediction and rollback | [Server authority model](https://create.roblox.com/docs/projects/server-authority) | [[Roblox Architecture]], [[Roadmap]] |
| Input contexts, per-player InputActions, input synchronization/resimulation, discrete remotes, simulation animation | [Server authority model: implementation](https://create.roblox.com/docs/projects/server-authority) | [[Networking and Security]], [[Lock-on]], [[Combat]] |
| Server authority techniques, rollback effects and animation track recovery | [Server authority techniques](https://create.roblox.com/docs/projects/server-authority/techniques) | [[Roblox Architecture]], [[Combat]], [[Damage and Weapons]] |
| Fixed simulation callback and synchronized access | [RunService](https://create.roblox.com/docs/reference/engine/classes/RunService) | [[Roblox Architecture]], [[Combat]] |
| Input data meanings: Bool, Direction2D, Direction3D, ViewportPosition | [InputActionType](https://create.roblox.com/docs/reference/engine/enums/InputActionType) | [[Networking and Security]], [[Lock-on]] |
| Input action state and bindings | [InputAction](https://create.roblox.com/docs/reference/engine/classes/InputAction) · [InputBinding](https://create.roblox.com/docs/reference/engine/classes/InputBinding) | [[Networking and Security]], [[Lock-on]] |
| Client camera and viewport-ray conversion | [Camera](https://create.roblox.com/docs/reference/engine/classes/Camera) · [Customize the camera](https://create.roblox.com/docs/workspace/camera) | [[Lock-on]], [[Networking and Security]] |
| Camera-derived direction caveat | [InputActionType](https://create.roblox.com/docs/reference/engine/enums/InputActionType) · [InputAction](https://create.roblox.com/docs/reference/engine/classes/InputAction) | [[Networking and Security]], [[Lock-on]] |
| Remote input validation and client/server boundary | [Securing the client-server boundary](https://create.roblox.com/docs/scripting/security/client-server-boundary) | [[Networking and Security]] |
| Network ownership risks and server ownership option | [Network ownership](https://create.roblox.com/docs/physics/network-ownership) · [Network ownership and movement validation](https://create.roblox.com/docs/scripting/security/network-ownership) | [[Roblox Architecture]], [[Networking and Security]] |
| Animation graph replication and local prediction | [Animation Graph Editor](https://create.roblox.com/docs/animation/graph-editor) · [Server authority techniques](https://create.roblox.com/docs/projects/server-authority/techniques) | [[Combat]], [[Roblox Architecture]] |
| Streaming, per-model availability and persistence modes | [Instance streaming](https://create.roblox.com/docs/workspace/streaming) · [ModelStreamingMode](https://create.roblox.com/docs/reference/engine/enums/ModelStreamingMode) | [[Lock-on]], [[Roblox Architecture]] |
| Raycast availability and parameters | [WorldRoot](https://create.roblox.com/docs/reference/engine/classes/WorldRoot) | [[Damage and Weapons]] |
| Data store limits | [Errors and limits](https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits) | [[Data Persistence]] |
| Reserved servers | [Teleport to private servers](https://create.roblox.com/docs/projects/teleport-private-servers) | [[Sessions]] |
| Under-16 publishing | [Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select) | [[Roblox Architecture]] |
| Publishing | [Publish games](https://create.roblox.com/docs/production/publishing/publish-games-and-places) | [[Roblox Architecture]] |

## Explicitly unverified by documentation alone
- Whether a camera-derived world direction can be represented by an InputAction, synchronized for the same simulation frame and replayed during rollback. `Direction3D` is documented as a composite directional-binding value; it does not automatically represent camera forward.
- Whether the chosen melee arc + moving-target + wall-query implementation behaves correctly in a server-authority simulation. `WorldRoot:Raycast` being documented does not validate this combat design or its results.
- Whether the chosen animation assets/graph and interruption rules stay clear through rollback on the target client devices.
- Whether local lock-on remains usable while relevant enemy models stream in/out under the actual encounter layout.
- Whether the four-player/mobile frame and server simulation budgets can be met.
- Whether any API behavior or publishing condition changes after this review.

These assumptions are tracked in [[Decision Log]], tested by T-01 through T-07 in [[Task Breakdown]], and gated by [[Roadmap]].
