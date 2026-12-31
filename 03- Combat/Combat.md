# Combat

Status: actions are Confirmed concepts; rules Proposed; numbers provisional.

## Purpose
Make each action a commitment the player chooses, readable on a phone and fair with four players.

## Player-facing behavior
Light and heavy attacks, block, Rebuke, dodge, lock-on and the Waterskin. Attacks cannot be taken back once swung.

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

No jump in the slice.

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

Priority when events share a step: Dead, Downed, Stagger, then player input.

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

## Technical requirements
- A pure state module: (state, inputs, time) → new state. No UI or remotes inside it.
- Runs in `BindToSimulation` on client and server; state and state start time are attributes.
- Timers use `time()`.
- One CombatConfig module holds every number.
- Animations follow state; they never decide hits.

## Dependencies
[[Stamina and Defence]] · [[Damage and Weapons]] · [[Fracture]] · [[Lock-on]] · [[Roblox Architecture]]

## Edge cases
- Heavy pressed with no recent block: ordinary heavy.
- Hit and dodge start in the same step: invulnerability has not begun, so the hit lands.
- Weapon swap only in Free and out of combat.
- Text chat or a menu open: combat inputs ignored; the character stays vulnerable.
- Drinking interrupted before the heal point (0.7 s of 1 s): no charge spent.

## Failure conditions
A player stuck in a state; an attack hitting after its owner was staggered; client and server disagreeing on state for more than 0.2 s under normal latency.

## Testing criteria
- Every row of the transition table has an automated test.
- No state lasts beyond its timer in a 10-minute random-input test.
- At 200 ms ping, inputs respond on screen immediately.
- Touch testers can Rebuke on purpose after 5 minutes.

## Open questions
- Should light attacks interrupt small enemies (hyper-armor rules per enemy)?
- Do heavy attacks have a charge version after the slice?
- Only hits of 25 or more interrupt drinking, so Sweeper and Tally Guard attacks never do. Is that intended?
