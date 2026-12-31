# Technical Sources

Roblox documentation read on 2026-12-31 (some through stored copies from earlier in December). Recheck before relying on it.

| Topic | Source | Used in |
|---|---|---|
| Server authority | [Model](https://create.roblox.com/docs/projects/server-authority) · [Techniques](https://create.roblox.com/docs/projects/server-authority/techniques) | [[Roblox Architecture]] |
| Data store limits | [Errors and limits](https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits) | [[Data Persistence]] |
| Reserved servers | [Teleport to private servers](https://create.roblox.com/docs/projects/teleport-private-servers) | [[Sessions]] |
| Under-16 publishing | [Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select) | [[Roblox Architecture]] |
| Publishing | [Publish games](https://create.roblox.com/docs/production/publishing/publish-games-and-places) | [[Roblox Architecture]] |

## Not covered by what was read
- Spatial queries for hit detection inside the simulation.
- Whether teleport data can be tampered with. The design does not trust it.
- Direction input actions for camera and aim.
- Current animation track limits.

These are tracked as unverified in [[Decision Log]] and [[Risk Register]].
