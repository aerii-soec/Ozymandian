# 2026-12-31: Audit follow-up

A second pass over [[2026-12-31 Vault Revision]]. All new rules are Proposed; see [[Decision Log]].

Task IDs in this historical entry use the pre-M0 breakdown: its T-34 HUD task is now T-18 and its T-35 remote-validation task is now T-21.

## Fixed
| Problem | Fix |
|---|---|
| Sweeper (80 HP) died before its Fracture meter filled, with every attack type | HP 160 |
| Tally Guard (140 HP) died before or as its meter filled | HP 200 |
| Test expected level 5–8 before the boss; one clear gives level 4 | Test now expects 4–5 |
| State machine had no exits for Stagger, Drink, Interact, Downed or Dead, and no Rebuke states | Rows added |
| Stagger trigger said "heavy hit" in one place and 25 damage in another | 25 damage or guard break |
| "Out of combat" and "encounter" were never defined | Defined in [[Combat]] and [[Aggro and Scaling]] |
| Shield with two-handed maul was unclear | Shield put away |
| Up to 24 field enemies against a budget of 12 active | Wake cap of 12 |
| World progress after the leader leaves was unclear | Stated in [[Sessions]] |
| Surveyor's two phases were marked Confirmed | Now Proposed |
| No tasks for HUD, ping or remote validation | T-34, T-35 |

## Not changed
- [[Roadmap]] milestones.
- The Ozymandian Expansion project.
