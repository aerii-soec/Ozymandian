# Ozymandian — Region 1 launch specification
**Decision date:** 2027-01-02 | **Status:** owner-approved core scope; tuning and implementation details proposed
**Canonical playable project:** `roblox-game/` (Rojo; strict Luau). Do not confuse this with the root legacy combat sample or the separate `roblox/` M0 validation experiment.

## Read order for Codex
1. This entry point and [Decision Log](../../01-%20Game%20Design/Decision%20Log.md).
2. [World and map brief](World.md).
3. [Character, combat and progression](Characters%20and%20Equipment.md).
4. [Enemy and boss bestiary](Enemies%20and%20Bosses.md).
5. [Public multiplayer, persistence and instancing](Multiplayer%20and%20Data.md).
6. [Implementation roadmap and release gates](Implementation.md).
7. [Equipment catalog and weapon skills](Equipment%20Catalog%20and%20Weapon%20Skills.md): 20 weapons, ten families, four skills per item.
8. [Premium avatars and visible equipment](Premium%20Avatars%20and%20Visual%20Equipment.md).
9. [Mobile UX, cross-platform controls and QA](Mobile%20and%20Cross%20Platform%20UX.md).
10. [Grouped visual reference index](Visual%20Reference%20Index.md) for equipment and twenty mobs.
11. Inspect actual source and tests before editing. Existing implementation may differ from specification; never treat intended mechanics as already shipped.

## Non-negotiable (owner-confirmed)
- Region 1 is the first independently publishable chapter: The Wastes of Desolation. Exactly 2 region bosses (Khem-Ra and Ankh-Vor) and 20 distinct hostile normal mob types across eight AI families.
- Four starter classes (Knight, Hunter, Cleric, Wizard), unrestricted future build choices, saved starter attributes and family mastery. Three independent character slots. Level cap 30 for Region 1.
- Shared public-server MMORPG overworld: every player in that server is visible subject to normal streaming distance. Party size max 4 including leader. Only cutscenes and instanced boss fights isolate unrelated players; party members enter the same boss encounter. Underground dungeons remain part of the connected public world unless inside a boss arena.
- Functional equipment: Weapon (shield is a compatible part of the loadout), Body, two Accessories, one Talisman. All functional equipment visible on the character except invisible Talisman. Avatar weapon/body/accessories are premium-only and cosmetic only; no stats, reach, hitbox, attack timing or weight changes. Each weapon has 3 unlockable family skills plus its own unique fourth signature skill.
- Attributes: STR, VIG (Vit/Vigor, one attribute), DEX, CRT (chance and damage), END, INT (magic and mana). Preserve existing Resonance and other existing derived stats unless explicitly changed.
- New game: character selection/creation and original opening cutscene before the player enters the world.
- One continuous five-region world. Only Region 1 is playable at initial launch; completion records future Region 2 eligibility without opening unfinished content.

## Release experience
Design targets: 6–10 hours first playthrough, 12–16 hours completionist; 2 major bosses, 8 districts, 8 checkpoints, 2 major dungeons, 6–8 small ruins and camps, 5 NPC questlines, 8–12 shortcuts, 15–20 hidden discoveries, 20 proposed obtainable weapons (10 families), 10 body outfits, 4 shields, 8 visible accessories, 6 invisible talismans and 4 premium cosmetic bundles (12 skins). Targets are adjustable after playtests, not measured guarantees. Main objectives must not demand repetitive farming. A player should typically choose between advancement, a side objective, and revisiting content with a new traversal ability.

## Scope and precedence
This package supersedes conflicting older vault proposals (Ankle Fields, Surveyor as launch boss, classless start, private expedition world, Renown vocabulary, old equipment model, and M0-first release sequencing). Retain older prototypes, lore and documents as references. M0's unresolved manual testing is evidence of risk, not proof of readiness. Existing latest game calls currency Essence and checkpoints Monoliths; use these names in player-facing code. Keep separate Ozymandian Expansion project, lock-on, desert theme, original assets and the existing deliberate combat loop.

## Implementation contract
No large speculative rewrite. Make small testable changes in dependency order. Preserve data compatibility and existing working combat, UI and controls. Do not expose future regions by dev flags in the production configuration. Default to no PvP/invasions or trading at Region 1 launch until owner explicitly approves. No pay-to-win. Premium-only Avatar category, not functional gear or skills; pricing/product type requires owner confirmation. Mobile UI and controls are a release gate. No extra bosses including renamed optional bosses: strong normal elites may have interesting attacks but no boss UI, flags or reward category. Future region concepts are visual planning only.

## Completion
Release requires the acceptance gates in Implementation.md, measured Studio sessions on PC, touch, gamepad, actual data-store isolation/rejoin and a multi-client test. No files in this specification imply those tests have passed.
