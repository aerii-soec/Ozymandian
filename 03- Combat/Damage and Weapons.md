# Damage and Weapons

Status: Proposed; numbers provisional. Mathematical melee hit detection remains the preferred M0 prototype approach; it is not proven. See [[Roblox Architecture]] and [[Testing Strategy]].

## Purpose
Predictable damage with no random rolls, and weapons that play differently.

## Player-facing behavior
The sword is quick and safe. The maul is slow, hits harder and fills Fracture faster. The shield blocks well. Anyone can use any of them.

## Rules and mechanics

### Damage formula
`damage = max(1, floor(base × upgrade × (1 + scaling) × motion × (1 − resist)))`

- `upgrade` = 1 + 0.08 × upgrade level (0–5).
- `scaling` = sum of effective STR and DEX × weapon coefficients ([[Attributes and Builds]]).
- `resist` = 0 for all slice enemies.
- Critical: `floor(base × upgrade × (1 + scaling) × 3.0 × (1 + 0.01 × effective CRT) × (1 − resist))`.

The server calculates every final damage amount from server-held weapon/config/state and confirmed hit geometry. Clients may predict a hit effect, never a damage value.

### Weapons
| Weapon | Base | Light / third / heavy / Rebuke motion | STR | DEX | Reach |
|---|---|---|---|---|---|
| Sword | 20 | 1.0 / 1.25 / 1.9 / 2.2 | 0.010 | 0.010 | 6 studs, 100° arc |
| Great maul | 32 | 1.0 / — / 1.9 / 2.2 | 0.020 | 0 | 8 studs, 120° arc |
| Shield | — | blocks only | — | — | — |

The maul is two-handed, so blocking with it is a weapon-only block.

### Preferred hit-detection model
Use server-evaluated mathematical shapes during an attack's authoritative Active interval. At each fixed simulation step, validate candidate targets against an authored attack shape derived from the attacker's server-known position and accepted facing/aim, weapon reach and arc. No client hit request and no client-owned `Touched` event can confirm a hit.

The existing basic shape is a horizontal arc: distance ≤ reach plus target radius, angle within half the authored arc, and vertical overlap within a target-specific capsule/height. The current 5-stud height threshold is provisional; replace it with defined target radius/height data for M0. Arc, distance and vertical tests use server-side target positions and server-approved attack data.

### Unresolved requirements that M0 must test
- **Moving targets:** compare attacker and target positions at every fixed step. Evaluate relative motion across the interval (swept/interpolated candidate test) so a target crossing the arc between samples is not silently missed. Record the maximum movement tested.
- **Attack arc and facing:** capture or derive the legal attack orientation from server-accepted aim/facing and the active weapon definition. Reject a client-supplied arc or orientation that expands the configured arc. Test boundaries and rapid aim changes.
- **Target radius and height:** define per-NPC and player test capsules or equivalent radius/height bounds. Handle large bosses with multiple server-defined capsules/points without allowing their size to extend attack reach unexpectedly.
- **Wall obstruction:** perform a server-side obstruction query from the attack origin/shape to candidate target sample points. `WorldRoot:Raycast` is documented with simulation access, but test the exact query, filters and geometry in the target Studio configuration. A miss or unsupported shape cast must not be treated as clear line-of-sight. Test thin, thick, angled and moving walls.
- **Simultaneous attacks:** resolve all valid active attacks from one step with a deterministic ordering rule. Test two or four players attacking the same target and reciprocal attacks in one step; record whether already-active attacks trade before newly applied stagger takes effect.
- **One hit per target:** server creates the attack identity and keeps a server-side set of targets already hit by that attack. The attack can hit multiple distinct targets but can add each target at most once, including after rollback, duplicate packets or target re-entry.
- **Attack interruption:** server state decides if stagger, death, downing, dodge/cancel or other interruption ends the active hit window. An attack stopped before its hit-resolution step cannot hit later; already-confirmed damage is not undone unless the authoritative state itself rolls back.
- **Server confirmation:** only the server applies HP, Fracture, stagger, aggro and rewards. The client does not send hit targets or outcome claims.
- **Predicted hit effects:** the client can show a reversible contact spark/brief hit-stop keyed by local attack sequence and target. Server confirmation promotes it; rejection or rollback withdraws it. Never predict authoritative HP or persistent rewards.
- **Rollback and correction:** resimulation must not duplicate hit IDs, damage or one-hit sets. If the target/attacker trajectory changes, server confirmation wins and the client reconciles visual effects once.

## Technical requirements
- Keep pure math helpers separate from engine queries. Prove that the math and any exact raycast/query APIs used are legal in the chosen server simulation path; do not infer simulation compatibility just because an API exists.
- Prefer a per-step broad phase followed by precise arc/height/obstruction checks. Measure work for four players and multiple NPCs before choosing the query frequency or target cap.
- Give each attack a server-created identity based on player/session and attack sequence; keep authoritative attack phase and already-hit targets on server/synchronized state as appropriate.
- Enemy attacks use server-authored shapes (arc, circle or line) and server-owned telegraph phase.

## Dependencies
[[Combat]] · [[Fracture]] · [[Attributes and Builds]] · [[Renown and Equipment]] · [[Networking and Security]]

## Edge cases
- Target dies mid-swing: later distinct targets may still be tested while the attack remains valid.
- Attacker staggered, downed or killed before Active resolution: no subsequent hit from that attack.
- Very large enemies: multiple authored capsules/points; avoid broadening the full arc by using one oversized radius.
- Fast movement: test full Active interval with moving attacker and target, not only one point at attack start.
- Target crosses a wall during Active: obstruction is evaluated at the authoritative hit time/step.

## Failure conditions
Visible hits that do nothing without explanation; hits through tested walls; one attack damaging one target twice; damage accepted from a client; missing fast-moving targets; or corrections duplicating/retaining rejected effects.

## Testing criteria
- Unit tests: sword light with no points = 20, heavy = 38, Rebuke = 44; maul heavy = 60.
- Boundary tests at reach, arc, target radius and vertical limits.
- Dedicated T-03 test: four moving player targets and multiple NPCs, including opposing/simultaneous attacks, interruption, a target crossing the arc, wall obstruction and repeated overlap. Verify each target receives at most one hit per attack.
- A forged client message cannot change damage; latency/rollback cannot duplicate a confirmed result.
