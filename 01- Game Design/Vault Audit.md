# Vault Audit (2026-12-31)

What the previous notes got wrong or left out, and how it was resolved.

## Contradictions and outdated assumptions
| Finding | Resolution |
|---|---|
| Plan said solo and 2-player co-op | Four players (C1) |
| Classes listed as open or out of scope | Free build (C3) |
| Minecraft link listed as open; attributes "carried over" from it | Separate project (C4); attributes stand as Ozymandian proposals |
| Combat compared regeneration with the Minecraft project | Removed |
| Touch used tap for light and hold for heavy, which delays attacks and breaks the 0.35 s Rebuke window | Separate Heavy button |
| "No cancel after the swing starts" left recovery and combos undefined | Full cancel table in [[Combat]] |
| "STR heavy weapon damage" could mean heavy attacks or heavy weapons | Scaling is per weapon |
| Resting respawns enemies, which one player could force on others | Party rest vote |
| Milestones built one-player combat before multiplayer | Four-player prototype first |

## Gaps that are now specified
State machine, buffering, sprint stamina, block reduction, guard break, damage formula, hit detection, lock-on rules, sessions, aggro, scaling, disconnects, rewards, revive, leveling, weapon upgrades, respec, Sand Tide rules, hazards, dungeon layout, persistence, anti-exploit, performance targets, testing, risks and dependencies.

## Follow-up audit
A second pass checked the numbers against each other. Findings and fixes are in [[2026-12-31 Audit Follow-up]].

## Main technical risks
Server authority behavior, mobile controls and camera, data safety. See [[Risk Register]].

## Still unclear
The open questions in [[Decision Log]].
