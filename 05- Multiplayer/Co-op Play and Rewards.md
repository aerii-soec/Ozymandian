# Co-op Play and Rewards

> **Region 1 launch update (2027-01-02):** the [Region 1 launch specification](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) is the canonical implementation plan for `roblox-game/`. Historical M0/slice material below is retained for reference; conflicting class, world, progression, equipment, population, session and boss assumptions are superseded. No legacy code or data is deleted by this planning change.

Status: Proposed.

## Purpose
Teamwork should help, and nobody should compete with teammates for loot.

## Player-facing behavior
Break an enemy together, revive each other, and everyone gets their own reward.

## Rules and mechanics
- No friendly fire; players do not block each other's movement.
- One player draws attention while another attacks from behind; Fracture is shared.
- Allies show name tags, HP and an edge-of-screen indicator.
- A ping button marks a place or enemy.
- **Eligibility:** in the session, within 150 studs, and did damage, blocked, or revived during the encounter. Downed or dead participants qualify.
- Full Renown to each eligible player; no splitting.
- Items are personal; no trading or dropping.
- Boss defeat is credited to each eligible player's own save.

## Technical requirements
- Server keeps a contribution set per enemy.
- Grants are tied to an encounter ID so they happen once.

## Dependencies
[[Aggro and Scaling]] · [[Renown and Equipment]] · [[Data Persistence]] · [[Death and Recovery]]

## Edge cases
- Disconnect before the kill: no reward. Rejoined before the kill and contributed: reward.
- Already defeated the boss on your save: Renown yes, one-time item no.
- Helping in a leader's world does not open your dungeon, only records your boss credit.

## Failure conditions
Duplicate rewards; idle players farming; a contributor receiving nothing.

## Testing criteria
- An idle fourth player gets no reward.
- A player who only revived gets the reward.
- Rejoining cannot grant twice.

## Open questions
- Text-free quick messages in addition to pings?
