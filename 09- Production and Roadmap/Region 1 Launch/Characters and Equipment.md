# Character, combat and equipment systems
Confirmed rules: four unrestricted starting classes, three independent slots, level cap 30, preserved stats/mastery, owner equipment layout. Numeric design targets below need balance testing.

## Character flow and class presets
Main Menu -> Continue/select slot or New Game(empty slot) -> appearance -> class selection -> confirmation -> atomic starter creation -> opening cutscene -> Threshold Camp. Existing saves are migrated to slot 1; no reset. Three slots each with independent class, level, gear, quests, flags, death marker, mastery, cosmetic loadout and last monolith. Switching loads only selected character; deletion requires explicit confirmation and never affects another.
| Class | STR | VIG | DEX | CRT | END | INT | RES | Total | Initial gear and mastery affinity |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| Knight |14|13|10|10|13|10|10|80| Ruin Sword + Bronze Shield, lightened Legion body; Blade/Great/Shield |
| Hunter |10|11|14|13|12|10|10|80| Sand Fang + hunting bow as inventory alternate, light body; Dagger/Spear/Bow |
| Cleric |12|13|10|10|10|15|10|80| new ceremonial mace/sacred catalyst compatible loadout, vestments; Mace/Sacred |
| Wizard |10|10|10|11|11|18|10|80| new apprentice staff, scholar body; Staff/Catalyst |
Starter gear must meet class requirements and allow a full solo clear; use actual weight budgets to prevent accidental overload. All begin level 1, equal base budget, no class-locked requirements, no permanent skill trees excluding another class. Starter kits are provisional; new gear must be added before its class is enabled.

## Stats and level math
| Stat | Effect |
|---|---|
| Strength (STR) | heavy physical weapon scaling and requirements |
| Vigor (VIG / VIT) | max health; a single canonical Vigor key |
| Dexterity (DEX) | finesse and ranged scaling; weapon requirements |
| Critical (CRT) | random crit chance and damage, separate from guaranteed posture/riposte attacks |
| Endurance (END) | stamina and equipment weight capacity |
| Intelligence (INT) | magical/rite damage and mana capacity |
| Resonance (RES) | preserve Essence multiplier from existing game |
Preserve physical defense, magical resistance (add if absent), poise, weapon speed, equipment capacity, health, stamina, Essence and existing dodge/equip-load behavior. Mana is a new server-authoritative resource, used by spells/rites, restored by monolith and limited consumables, finite during encounters; no infinite regeneration exploit. Start with physical damage formula and effective points function in Formulas; extension must be deterministic and derive from saved attributes + legal equipment. Never save derived stats. Base class stats separate from invested points: effective attribute = class baseline + allocated points. Current source saves allocated points on top of 10 and calculates level 1 + sum of points. Update for CRT and INT; only invested points count toward level. Cap = 30, 29 invested points for a fresh character; preserve old earned points/gear, don't silently truncate over-cap legacy progress; disallow further spending above cap and document compatibility. Use existing level cost floor(50 * level^1.5) initially, calibrate after route tests. Respec resets allocated points, never baseline/class or mastery; no negative or duplicated balance. No respec while in battle. Candidate critical formula (test): chance min(35%, 5% + 0.4 percentage points per CRT above 10), crit multiplier min(2.25, 1.5+0.01 per CRT above 10). Roll server-side only once per eligible committed hit; avoid stacking separate guaranteed crit. Final caps include equipment. Existing damage/poise, charge, parry/rebuke and dodge mechanics must remain intact. 
Magic/ranged: shared combat action state machine applies windup/recovery/stamina/mana, projectiles have attributed origin/LOS, travel time and server-owned hit validation; client predicts effects only. Hunter can aim/lock from ranged; classes retain a resource-free viable melee option. Cleric support not a solo requirement. Give all bosses grounded attack windows for melee.

## Expanded catalog and visual rules
The owner confirmed visible equipment except Talisman, premium-only Avatar skins, and exactly four unlockable skills per weapon: three family skills and one exclusive signature. [Equipment Catalog and Weapon Skills](Equipment%20Catalog%20and%20Weapon%20Skills.md) is authoritative for the 20 proposed weapon designs and 50 skill definitions; [Premium Avatars and Visual Equipment](Premium%20Avatars%20and%20Visual%20Equipment.md) governs presentation and entitlement; see [Mobile UX](Mobile%20and%20Cross%20Platform%20UX.md) for controls. Original ArtCleave/ArtGale docs below describe the old implementation only.

## Mastery
Family mastery (not individual weapon upgrades or character level), rank 1–50 provisional. Class affinity grants modest initial rank (e.g. 5 primary, 1 otherwise; confirm after playtests), all families available to all players. Novice starts with viable basic moveset; proposed rank 10/20/30 unlocks three family skills, rank 40 plus discovery unlocks the individual weapon signature; rank 50 may grant non-Avatar recognition (title or mastery badge, not a free premium cosmetic). Unlocks should favor sidegrades and readability over damage inflation. Weapon XP only server-validated active participation, capped per encounter and target, no training dummy XP, no endless respawn/party AFK farms. XP is awarded once for eligible activity; save rank/XP/selected unlocked variations per character. Preserve mastery across sessions and future NG+.

## Current weapon inventory (latest ItemDatabase, reference only)
| ID | Name | Underlying class | Base | STR/DEX | Art |
|---|---|---|---:|---|---|
| ruin_sword | Ruin Sword | Blade | 20 | 10/10 | Sand Cleave |
| sand_dagger | Sand Fang | Dagger | 15 | 8/14 | Piercing Gale |
| pilgrim_spear | Pilgrim's Spear | Spear | 23 | 12/14 | Piercing Gale |
| colossus_greatsword | Colossus Greatsword | Great | 36 | 24/16 | Sand Cleave |
| sovereign_khopesh | Sovereign's Gilded Khopesh | Blade | 28 | 16/18 | Sand Cleave |
| sunweaver_needle | Sun-Weaver's Needle | Dagger | 19 | 10/20 | Piercing Gale |
| gate_halberd | Brethren's Halberd | Spear | 30 | 18/14 | Piercing Gale |
| glass_cleaver | Shattermoon Cleaver | Great | 33 | 20/16 | Sand Cleave |
| bronze_shield | Bronze Shield | Shield/offhand | — | none | guard |
Maul exists only in legacy M0 prototype. Existing weapon animation families Blade/Dagger/Spear/Great and 2 arts; do not pretend each current weapon has a unique moveset. Several existing weapons are earned through legacy boss transposition/quests; reassign appropriate Region 1 sources or defer until later, preserve existing owned IDs. Aim for 20 proposed obtainable weapons at launch, as enumerated in the expanded catalog. Priority new families: Maul/Warhammer, Axe, Bow, Mace, Staff, Catalyst; design at least one functional starter bow, mace/sacred catalyst and staff first. Distinct hit shapes, tempo, guard behavior, clear telegraphs, animations, sounds, arts and upgrade paths. The new detailed proposed catalog is the planning reference; owner may add more later.
 
## Equipment contract
| Functional slot | Rule |
|---|---|
| Weapon | main weapon UID and compatible shield/catalyst where loadout supports it; two-handed weapon suppresses shield effects; no second independent displayed stat slot |
| Body | one complete functional outfit; defense, poise, resistance, weight |
| Accessory1/2 | two independent slots, passive utility or moderate stats; no duplicate UID/unique-effect exploits |
| Talisman | exactly one meaningful build-defining item |
| Avatar Weapon/Body/Accessories | premium-only cosmetic override only, compatible silhouettes with active family; no hitbox, weight, attack speed, reach or stats |
All functional slots have visible models/attachments except Talisman (UI icon only); equipped cosmetics replace corresponding functional visuals, not stats. All slots server validates item ownership, category, compatibility, state and requirements. UI previews actual effect; equip outside combat. IDs stable; migrate old main/offhand into valid loadout, map eligible chest body where safe, preserve helm/gauntlets/greaves and surplus/old talismans in storage; no item deletion or forced duplicate. Existing gear remains accessible even if not obtainable in Region 1; old boosts recalculated consistently. Consider accessory classification for current simple relics (Sun Disc/Green Scarab/Stone Anchor); confirm actual mapping, record in migration table. Never grant cosmetics power. Upgrades consume Essence/materials atomically, not mastery; preserve existing upgradeLevel and expose only balanced max tiers after audit.
