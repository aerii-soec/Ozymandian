# Decision Log

> **Region 1 launch update (2027-01-02):** the [Region 1 launch specification](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) is the canonical implementation plan for `roblox-game/`. Historical M0/slice material below is retained for reference; conflicting class, world, progression, equipment, population, session and boss assumptions are superseded. No legacy code or data is deleted by this planning change.

## Confirmed — Region 1 release (2027-01-02)
| ID | Decision | Supersedes / clarifies |
|---|---|---|
| R1-C01 | Latest playable roblox-game/ is canonical release project; first release Wastes of Desolation | legacy slice order and scope |
| R1-C02 | Exactly 20 unique hostile mob types across eight AI families and 2 bosses Khem-Ra and Ankh-Vor | old enemy/Surveyor slice and other legacy boss spawns |
| R1-C03 | Knight, Hunter, Cleric, Wizard; initial stats and mastery preserved, unrestricted future builds | C3 classless start |
| R1-C04 | Level cap 30 in Region 1; 3 independent character slots | old cap and single-character assumptions |
| R1-C05 | Shared public server, players see each other; parties max 4 including leader; only cutscenes and boss fights isolate unrelated players; party members share boss fight | C1 clarified; P2/P3 private expedition rejected |
| R1-C06 | One connected open world, public underground dungeons, Region 2–5 inaccessible at launch | private dungeons/Ankle Fields topology proposals |
| R1-C07 | Weapon (shield as compatible loadout), Body, Accessories ×2, Talisman; cosmetic Avatar Weapon/Body/Accessories | old armor and dual talisman model |
| R1-C08 | STR, VIG, DEX, CRT (chance/damage), END, INT (magic/mana), retain existing other stats including Resonance | legacy AGI/CRT/INT proposal |
| R1-C09 | New-game opening cinematic after class/character creation | new onboarding |

## Confirmed — equipment, avatar and mobile supplement
| ID | Decision |
|---|---|
| R1-C10 | Every functional weapon, Body outfit and both Accessories render visibly; compatible shield in Weapon loadout renders; Talisman never renders on character. |
| R1-C11 | Avatar equipment is premium-only cosmetic appearance; no combat effects or skills. Product/pricing not yet decided. |
| R1-C12 | Each weapon has exactly four unlockable active skills: three distinct family moves and one signature exclusive to that weapon. |
| R1-C13 | Mobile usability is a release requirement; adapt 4-skill control scheme, safe layouts and all menus and verify real devices. |
| R1-C14 | Codex must read and apply existing repository Roblox skills per phase. Use grouped equipment/premium/mob reference sheets, not separate image for every design. |
See [equipment catalog](../09-%20Production%20and%20Roadmap/Region%201%20Launch/Equipment%20Catalog%20and%20Weapon%20Skills.md), [premium visuals](../09-%20Production%20and%20Roadmap/Region%201%20Launch/Premium%20Avatars%20and%20Visual%20Equipment.md), [mobile UX](../09-%20Production%20and%20Roadmap/Region%201%20Launch/Mobile%20and%20Cross%20Platform%20UX.md). New item names/stat effects, exact unlock ranks, account-wide cosmetic ownership, payment mechanisms and phone layouts remain proposals until playtest/approval.

## Phase 19A precedence log (2027-01-02)

The owner set PHASE19.md to override the Region 1 Launch specification only where they conflict on narrative, progression, tutorial or cinematics. All unrelated launch rules remain active. Phase 19A only is authorized for this task; the later “implement remaining phases” line in PHASE19.md is superseded by the owner's instruction.

| ID | Override | Applies because |
|---|---|---|
| R19-O01 | The required new-character onboarding is the Phase 19 opening cinematic and connected Sepulchre prologue/tutorial. The launch-era optional Threshold guide is no longer the required first-time path; retain compatible guide code until replacement is approved. | Tutorial / cinematics |
| R19-O02 | The quick Threshold → starter tasks → Khem-Ra progression is replaced as the intended narrative path by Phase 19's exploratory progression and recommended level bands. Bands are recommendations, not level gates. | Progression / narrative |
| R19-O03 | Boss presentation follows Phase 19: authored first-time boss introductions, phase scenes, skippable defeat scenes and a Canal chapter conclusion, replacing the launch-era presentation expectations where they conflict. | Narrative / cinematics |
| R19-O04 | Existing characters count as having seen the opening and skip the new prologue. In co-op, opening skip is local to that player's view; combat resumes when all finish/skip or timeout ends. Boss intro and phase scenes play in full the first time, then a version of 3 seconds or less; any new party member makes the full version play. Defeat scenes are skippable. | Cinematics |

These are design precedence records, not implementation evidence. See the Phase 19A audit in [CODEX_REGION1.md](../CODEX_REGION1.md). The source currently lacks the opening/prologue and requested boss phase choreography.

The current game uses Essence and Monoliths, not the older Renown/Shade Obelisk vocabulary. Exact numbers, gear names not yet approved, 18–24 weapon target and proposed implementation architecture require testing; see linked specification. Legacy IDs and design history are preserved below.

## Confirmed
| ID | Decision | Date |
|---|---|---|
| C1 | Multiplayer is 4 players | 2026-12-31 |
| C2 | Combat targeting is lock-on | 2026-12-31 |
| C3 | Free build, no predetermined classes | 2026-12-31 |
| C4 | Ozymandian Expansion is a separate project with independent progression and content | 2026-12-31 |
| C5 | Cooperative action RPG in a fallen desert empire | 2026-12-31 |
| C6 | Four pillars and core loop, see [[Vision and Pillars]] | 2026-12-31 |
| C7 | Keep the existing world, enemy, boss and mechanic concepts | 2026-12-31 |

C7 confirms the concepts, not their numbers or detailed rules.

## Proposed (approve or change)
| ID | Proposal | Specified in |
|---|---|---|
| P1 | 1–3 players may also play, with scaling | [[Sessions]] |
| P2 | Public Camp place forms parties; reserved server per expedition | [[Sessions]] |
| P3 | World state comes from the party leader; rewards are personal | [[Sessions]] |
| P4 | Downed and revive in co-op | [[Death and Recovery]] |
| P5 | Resting is a party vote | [[Shade Obelisks and Dungeons]] |
| P6 | Sand Tide changes on party rest | [[Sand Tide and Hazards]] |
| P7 | Separate Heavy button on touch | [[Combat]] |
| P8 | Weapon-based STR and DEX scaling with diminishing returns | [[Attributes and Builds]] |
| P9 | First respec free, then 50 × level Renown | [[Renown and Equipment]] |
| P10 | No friendly fire, no trading, instanced rewards | [[Co-op Play and Rewards]] |
| P11 | Hit detection by server math, not physics touches | [[Damage and Weapons]] |
| P12 | Slice dungeon is the Surveyor's Undercroft, ending in the boss | [[Shade Obelisks and Dungeons]] |
| P13 | No jump in the slice | [[Combat]] |
| P14 | Sweeper HP 160 and Tally Guard HP 200, so they can kneel | [[Enemies]] |
| P15 | Out of combat: not targeted and 5 s without damage | [[Combat]] |
| P16 | Dodge is allowed out of block | [[Combat]] |
| P17 | Encounter definition used for scaling and rewards | [[Aggro and Scaling]] |

## Unverified technical assumptions
| ID | Assumption | Tested by |
|---|---|---|
| U1 | Server authority handles four-player movement and combat at 100, 200 and 300 ms, including a phone | T-01 to T-07 |
| U2 | State transitions, melee math and the required server-side obstruction query work in the selected simulation path | T-02, T-03 |
| U3 | Camera-derived aim can reach the server for the correct simulation frame and be replayed; Direction3D alone does not establish this | T-04 |
| U4 | Attack, dodge and stagger animation behavior remains understandable through rollback, interruption and remote replication | T-05 |
| U5 | Moving-target hit detection works with arcs, target bounds, walls, simultaneous attacks and one-hit-per-target enforcement | T-03 |
| U6 | Lock-on remains usable as targets stream in/out, and touch camera/input gestures coexist | T-04 |
| U7 | Four-player enemy telegraphs, threat, cooperative Fracture and revival remain consistent under latency | T-06, T-07 |
| U8 | Mobile and server performance meet the eventual target under the measured encounter load | T-07; T-35 later |
| U9 | Conventional server-validated combat can meet any M0 criteria that server authority fails | T-08 (conditional, via M0 fallback gate in [[Roadmap]]) |

Task IDs are in [[Task Breakdown]].

## Open questions
1. Is solo play required, allowed, or disallowed?
2. Should a party be able to add someone mid-expedition?
3. Should jumping exist after the slice?
4. Is there PvP at any point? Assumed: none.
5. Monetization model? Not designed; nothing may sell combat power without a decision.
