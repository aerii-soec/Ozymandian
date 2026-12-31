# The Surveyor

Status: the boss is a Confirmed concept; two phases and attacks Proposed; numbers provisional.

## Purpose
Test everything the slice teaches and add one new lesson: watch the ground as well as the body.

## Player-facing behavior
A tall official who measures everything with a jointed rod, at the end of the Undercroft.

## Rules and mechanics
HP 1,200 and Fracture 250 at one player; scaling in [[Aggro and Scaling]].

| Attack | Phase | Damage | Guard cost | Windup |
|---|---|---|---|---|
| Long sweep (180° arc) | 1, 2 | 24 | 20 | 0.9 s |
| Marked-ground slam (circle) | 1, 2 | 35 | unblockable | 1.2 s |
| Delayed overhead | 1, 2 | 40 | 30 | 0.8–1.4 s |
| Erupting lines | 2 | 30 | unblockable | 1.0 s after drawing |

- Phase 2 starts below 50% HP after a 2 s transition with no damage taken or dealt.
- With 3–4 players the slam marks one extra circle, and lines are drawn toward two players.
- Never the same attack three times running.
- A player untargeted for 15 s gets the next ranged ground mark.
- The arena gate closes at the pull. Wipe: full reset. Defeat: gate opens, obelisk access, rewards.

## Technical requirements
- Server-side attack scheduler; ground shapes replicated as data and drawn by clients with the server's trigger time.
- One health bar for all players, showing Fracture.

## Dependencies
[[Enemies]] · [[Fracture]] · [[Aggro and Scaling]] · [[Co-op Play and Rewards]] · [[Sessions]]

## Edge cases
- A player outside when the gate closes waits and is not counted.
- Killed during a phase transition: not possible; HP stops at 50% until it ends.
- Disconnect mid-fight: rescale after 15 s.

## Failure conditions
Unreadable marks on a phone; overlapping attacks with no escape; a fight that cannot reset.

## Testing criteria
- A tester can say why they died.
- Every combination of two ground shapes leaves safe space.
- Fight length target 3–6 minutes for practiced groups.

## Open questions
- Should the Surveyor have an attack aimed at revivers?
