# Stamina and Defence

Status: Proposed; numbers provisional.

## Purpose
Stamina limits aggression; blocking, Rebuke and dodge give three different answers to an attack.

## Player-facing behavior
A green bar drains as you act and refills when you stop. Blocking is safe but costly, Rebuke rewards a block, dodging avoids damage if timed.

## Rules and mechanics

### Stamina
- Base maximum 100, plus AGI (see [[Attributes and Builds]]).
- Regenerates 40/s after 0.8 s without spending or blocking a hit; 20/s while holding block.
- No regeneration during attacks or dodges.
- An action needs more than 0 stamina. It may empty the bar; the value never goes below 0.
- Sprinting costs 8/s only in combat.

### Block
- Covers the front 120°.
- Shield: removes 90% of damage. Weapon only: 50%, and 1.5× stamina cost.
- Raise time 0.12 s.
- Each attack has a guard cost of 10–30.
- If a blocked hit empties the bar: guard break, 1.2 s stagger, hit still reduced.
- Some attacks are unblockable and are telegraphed by dust on the ground.

### Rebuke
- Press Heavy within 0.35 s after a successful block. Costs 22.
- A second blocked hit restarts the window.
- A guard break gives no Rebuke.

### Dodge
- 0.6 s total, about 12 studs, costs 20.
- Invulnerable from 0.10 s to 0.40 s.
- Direction follows movement input relative to the camera; no input means a backstep.
- While locked on, the character keeps facing the target.

## Technical requirements
- Stamina, block start and last-block-hit time are predicted attributes.
- The server alone decides hit results. The block arc is tested with character facing.
- Invulnerability is a time check in the hit resolver, not a physics change.

## Dependencies
[[Combat]] · [[Damage and Weapons]] · [[Lock-on]] · [[Networking and Security]]

## Edge cases
- Attack from behind a blocking player: full damage.
- Two hits in one step: resolve in enemy ID order; each pays guard cost.
- Lingering ground hazard: one hit per activation, so a dodge cannot be punished twice.
- Dodging off a ledge: see hazards in [[Sand Tide and Hazards]].

## Failure conditions
Endless dodging or blocking with no pause; blocking that is always better than dodging; hits landing on screen that clearly showed a dodge at normal latency.

## Testing criteria
- A full bar allows 5 dodges before empty, and no sixth.
- Regeneration starts 0.8 s after the last spend, within one step.
- Invulnerability boundaries tested at 0.09, 0.11, 0.39, 0.41 s.
- Playtest: each of block, Rebuke and dodge is used by most testers.

## Open questions
- Is 0.30 s of invulnerability enough on touch and high ping?
- Add a parry after the slice?
