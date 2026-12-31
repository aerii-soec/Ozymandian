# Combat

Status: actions are Confirmed concepts; rules Proposed; numbers provisional. The shared-simulation/server-authority design is an unverified M0 target in [[Roblox Architecture]].

## Purpose
Make each action a commitment the player chooses, readable on a phone and fair with four players.

## Player-facing behavior
Light and heavy attacks, block, Rebuke, dodge, lock-on and the Waterskin. Attacks cannot be taken back once swung. Client presentation reacts immediately; server-confirmed combat state determines outcomes.

## Rules and mechanics

### Controls
| Action | PC | Gamepad | Touch | Stamina |
|---|---|---|---|---|
| Light attack | Left click | RB | Attack | 15 |
| Heavy attack | R | RT | Heavy | 28 |
| Block (hold) | Right click | LB | Block | per hit |
| Rebuke | R after a block | RT | Heavy | 22 |
| Dodge | Space | B | Dodge | 20 |
| Sprint | Shift | L3 | Push stick fully | 8/s in combat |
| Lock on | Q | R3 | Lock | 0 |
| Waterskin | F | X | Flask | 0 |
| Interact / revive | E | Y | Context button | 0 |

No jump in the slice. Input action bindings and mobile layout are validated in M0, not assumed from the table.

### State machine
States: Free (idle, move, sprint), Attack Startup, Attack Active, Attack Recovery, Block, Block Stun, Dodge, Drink, Interact, Stagger, Downed, Dead.

A Rebuke uses Startup, Active and Recovery and follows the same transitions and cancel rules as an attack.

| From | To | Condition |
|---|---|---|
| Free | Attack Startup, Block, Dodge, Drink, Interact | Input and its cost rule met |
| Attack Startup | Attack Active | Startup timer ends |
| Attack Startup | Dodge | Only in the first 0.10 s |
| Attack Active | Attack Recovery | Active timer ends |
| Attack Recovery | Next light attack or Dodge | Last 40% of recovery |
| Attack Recovery | Free | Timer ends |
| Block | Block Stun | Hit blocked |
| Block / Block Stun | Rebuke Startup | Heavy within 0.35 s of the blocked hit |
| Block Stun | Block or Free | 0.25 s passes |
| Dodge | Free | 0.6 s passes |
| Block | Free | Block released |
| Block | Dodge | Dodge input and cost rule met |
| Drink | Free | 1 s passes |
| Interact | Free | Action completes or button released |
| Stagger | Free | 0.6 s passes (1.2 s after a guard break) |
| Downed | Free | Revived |
| Downed | Dead | Bleed-out ends |
| Dead | Free | Respawn |
| Any living state except Downed | Stagger | Unblocked hit of 25 damage or more, or guard break |
| Any living state | Downed or Dead | HP reaches 0 |

Priority when events share a step: Dead, Downed, Stagger, then player input. M0 must specify and test same-step hit/interruption ordering; an attack interrupted before its authoritative hit-resolution step cannot produce a later hit.

Stagger lasts 0.6 s (guard break 1.2 s). Hits of 25 damage or more stagger; smaller hits do not interrupt.

### Out of combat
A player is out of combat when no enemy is targeting them and 5 s have passed since they last dealt or took damage (Proposed). Sprint cost, equipment changes, resting, respec and travel use this definition.

### Attack phases (seconds)
| Attack | Startup | Active | Recovery |
|---|---|---|---|
| Sword light 1 | 0.25 | 0.15 | 0.35 |
| Sword light 2 | 0.22 | 0.15 | 0.35 |
| Sword light 3 | 0.30 | 0.18 | 0.55 |
| Sword heavy | 0.55 | 0.18 | 0.65 |
| Sword Rebuke | 0.22 | 0.18 | 0.50 |
| Maul light 1 | 0.45 | 0.18 | 0.50 |
| Maul light 2 | 0.45 | 0.18 | 0.60 |
| Maul heavy | 0.80 | 0.20 | 0.80 |
| Maul Rebuke | 0.35 | 0.18 | 0.60 |

### Buffering
- One slot, 0.25 s lifetime; the newest press replaces the older one.
- It fires at the first legal step, if the cost rule still passes.
- A combo resets 0.4 s after returning to Free.
- Being staggered, downed or killed clears the buffer.

### Animation synchronization
- In the server-authority path, attack, dodge, movement and stagger animation state follows the shared, synchronized combat state. The local player may play predicted animation immediately; server state is authoritative. In the fallback path, the client drives responsive animation while the server validates combat outcomes.
- Under rollback, rewind/replay animation state with the simulation. Treat cached track handles as invalid across frames and look up the live track when needed.
- Server interruption wins: stagger, downing, death or an invalid attack state stops/corrects an attack animation at the authoritative transition. Do not wait for an animation marker to decide whether the attack can hit.
- Dodge and stagger start/stop from state transitions, not client animation events. Remote players render replicated authoritative animation state and may be delayed by replication; their local view cannot authorize gameplay.
- Separate predicted contact effects from confirmed hit effects. Key the prediction to attack sequence and target, withdraw it after rejection/rollback, and promote one confirmed effect after server confirmation.
- If animation and combat state disagree after correction, re-read authoritative state, stop/reselect the current animation, clear stale transition/blend data and resume from that state. M0 T-05 must demonstrate recovery and check for stuck visuals/state.
- Animation markers/events may drive presentation or local timing diagnostics only. They never authorize damage, Fracture, stagger, rewards or enemy transitions.

## Technical requirements
- Pure deterministic player-state rules: `(state, synchronized inputs, simulation step) -> new state`. No UI, remotes, rewards, persistence or irreversible effects inside the rules.
- For the server-authority M0 path, run compatible state transitions and local-player prediction in shared logic bound through `RunService:BindToSimulation()` on client and server. Only the server's state can confirm damage, Fracture, enemy changes or rewards.
- Server validates all attack starts, stamina costs, state transitions, cooldowns, accepted aim/facing and interruption. A client-side state/animation/marker never authorizes a hit.
- Rollback restores synchronized state and resimulates inputs. Reconcile predicted UI/VFX by action sequence; do not replay reward, sound or other irreversible side effects.
- One CombatConfig module holds every gameplay number. Do not use client wall clocks for combat phase authority; use simulation steps/timers.
- See [[Damage and Weapons]] for server hit confirmation and [[Lock-on]] for target selection and aim.

## Dependencies
[[Stamina and Defence]] · [[Damage and Weapons]] · [[Fracture]] · [[Lock-on]] · [[Roblox Architecture]] · [[Networking and Security]]

## Edge cases
- Heavy pressed with no recent block: ordinary heavy.
- Hit and dodge start in the same step: invulnerability has not begun, so the hit lands, subject to the M0 same-step resolution rule.
- Weapon swap only in Free and out of combat.
- Text chat or a menu open: combat inputs ignored; the character stays vulnerable.
- Drinking interrupted before the heal point (0.7 s of 1 s): no charge spent.
- Rollback cancels a predicted attack: remove its speculative hit effect and restore the server-confirmed state.
- Remote player animations follow replicated authoritative state; remote clients do not make hit decisions.

## Failure conditions
A player stuck in a state; an attack hitting after its owner was authoritatively staggered/dead; client and server disagreeing on state for more than 0.2 s under normal latency; or predicted effects persisting after rejection.

## Testing criteria
- M0 T-02 tests each core transition with light/heavy/dodge/block/stamina and interruption; the full table remains a later unit-test requirement.
- At 100, 200 and 300 ms, local input gives immediate reversible feedback and correction never leaves a critical state stuck.
- M0 T-05 verifies attack interruption, rollback/resimulation and animation recovery.
- Touch testers can intentionally use the essential attack, dodge, block and lock-on actions after 5 minutes.

## Open questions
- Should light attacks interrupt small enemies (hyper-armor rules per enemy)?
- Do heavy attacks have a charge version after the slice?
- Only hits of 25 or more interrupt drinking, so Sweeper and Tally Guard attacks never do. Is that intended?
