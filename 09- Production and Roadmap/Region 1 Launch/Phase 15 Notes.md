# Phase 15 | Character accounts and RPG progression

**Local implementation awaiting verification.** The starting revision was ~87ca32b~. The owner requested Phase 15 with testing deferred. Phase 14 checks remain open. No profiles were accessed, no publishing took place and no tests were executed.

## Implementation record

| Ticket | Source changes | Remaining evidence |
| --- | --- | --- |
| R1-004 | ~AccountSchema~, ~ProfileSchema~, ~DataService~, ~NetworkBridge~ and isolated fixtures. One ProfileService lock per account. | Run migration and corrupt/future-save cases. Exercise interrupted saves and rejoin in isolated Studio data. |
| R1-005 | ~ClassDatabase~, ~CharacterSelect~, starter catalog, gear, appearance, monolith slot switching and revision checks. | Verify four starters, all three slots and repeated transitions with multiple clients, keyboard, phone and gamepad. |
| R1-006 | ~Formulas~, ~LevelingService~, inventory, combat, bars and spend previews. | Measure breakpoints, critical distribution, incoming magic resistance, projectile collision and resource exhaustion. |
| R1-007 | ~Mastery~, ~MasteryService~, combat attribution, source cooldowns and monolith mastery view. | Exercise kill credit, assists, wipes, rejoin, mixed families and inactivity. Tune XP against playtime. |

The source commits are ~5ec254e~, ~1c3575e~ and ~979992c~. The fixtures are in ~f2b5268~. Rojo packaged the canonical project in ~04bc15d~. Packaging does not establish gameplay or Luau correctness.

## Compatibility and provisional decisions

- The v4 account uses the existing keys and separate Studio/live stores. Slots are a dictionary keyed by "1", "2" and "3". New accounts begin empty. A v3 character enters slot 1 as Legacy with a neutral baseline, its original invested points, equipment, quests, discovery history and death marker. An older build cannot safely edit a migrated account. Use isolated data for rollback work.
- The account menu exposes summaries only. Continue hydrates one character. A server revision guards roster changes and level spending. Selection epochs reject earlier gameplay packets. Creation/deletion wait for ProfileService's saved revision tag. An uncertain write requires a reload. Deletion requires a second request tied to one slot and expires after 20 seconds.
- Four classes share an 80-point budget. The chosen mantle color is cosmetic. Starter outfits use the current Chest slot. The Cleric carries a mace and alternate catalyst. Hunter starts with a dagger and alternate bow. The existing Art input fires the bow and magical bolts. Light and heavy melee remain available without mana. New models use Roblox primitives and the existing procedural rigs. Fine fitting and full equipment presentation continue in Phase 16.
- New characters can buy 29 points. Legacy over-cap investments stay intact. Free respec during safe rest converts investments to unspent points, preserving the earned level, class, mastery, equipment and Essence balance. Mana starts at 50 plus five per effective INT point above ten. A vial restores 35 percent on a successful drink. Monolith rest fully restores mana. The censer sweep costs 12 and staff/catalyst bolts cost 15. Critical chance and multiplier use the launch proposal.
- Provisional mastery starts at rank 5 for the primary family and 1 elsewhere. A qualifying target grants 32 XP or 180 for a boss after at least 8 percent damage in the most recent active family, with 25 seconds of inactivity expiring credit. The same source has a ten-minute cooldown across rest and rejoin. Ordinary credit is limited to eight sources per minute. Dummies and passive party members receive no credit. Thresholds are 10/20/30 and 40 plus an equipped weapon and a personal discovery or upgrade. ~Mastery.Discovery~ lists the provisional monument routes.
- The expanded gear model, four active moves per weapon and skill controls belong to Phase 16. The opening cinematic and chapter conclusion belong to Phase 19. The new slots retain intro and chapter flags for that work. Existing arena and world architecture remains subject to the Phase 18 changes.

## Skills and pending checks

The six ~skills/~ guides and relevant references informed service ownership (~roblox-game-systems~), one session lock and staged migration (~roblox-data-stores~), packet structure and pacing (~roblox-networking~), allowlisted inputs and server rewards (~roblox-security~), scrolling and selectable controls (~roblox-ui~) and isolated fixtures (~roblox-testing~).

When testing is requested, start in ~roblox-game/~ with ~python tests/run.py~ and ~python tests/sim/run.py <luau-path> characters.luau~. Then revisit the [Phase 14 scenarios](Phase%2014%20Audit.md), including historical assertions for retired content. Check all four classes against both bosses with fresh and migrated profiles. Include failed saves, simultaneous login, repeated create/delete, stale equipment packets, respec while fighting and device-specific UI focus. No mock, Studio, live data store, network, emulator or hardware results are available.
