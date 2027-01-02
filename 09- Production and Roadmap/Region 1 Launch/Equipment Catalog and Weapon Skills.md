# Region 1 equipment catalog and weapon skills
**Plan only.** Owner update: functional equipment is visible on character except Talisman; Avatar skins are premium-only cosmetics. Each weapon has exactly 4 unlockable active skills: 3 distinct family skills plus 1 signature unique to the particular named weapon. This document realizes the prior 18–24 weapon target with 20 proposed launch weapons; all new names/art/requirements/effects and tuning here are design proposals. Existing IDs and saved ownership remain respected. No code, asset upload or Robux pricing is authorized by this planning update.

## Weapon system
Ten design families, two weapons per family. Existing Blade/Dagger/Spear/Great classes are initial implementation mapping (Blade can include curved sword; Spear includes halberd), then add new classes for Axe, Warhammer, Bow, Mace, Staff, Catalyst. Each family has 3 shared moves (unlock via mastery 10/20/30, provisional) plus each weapon has 1 unique signature (mastery 40 + weapon owned + a specific discovery/quest or upgrade unlock; no repeat paid unlock). Four skill buttons/slots maximum equipped for weapon; family skills persist across weapon swap, signatures only available on correct weapon; do not leave stale hotbar actions after swapping. All 4 are distinct active skills; normal attack, heavy, guard/parry, roll, sprint and basic cast/aim remain base commands, not counted in 4. Preserve old ArtCleave/ArtGale routes until migrated and remap old input to skill panel. Skill unlock UI shows requirements/cooldown/resource costs, cannot cast locked slot. No extra signature skill on a premium skin.
 
Each skill has original animation, readable silhouette/telegraph, windup/active/recovery and interrupt rules, resource cost/cooldown, hit/range shape, target cap, effect/poise and VFX/audio. Use stamina for physical, mana for magical/rites, plus stamina for movement; strong displacement/interrupts require clear recoveries. Never grant unconditional invulnerability or guaranteed full-length hard lock; server validates hits/cooldowns/resources/scope, projectile LOS and no client-chosen damage. Skills must work with mobile selection + tap, hold where clear. Mastery sidegrades; no requirement to grind for a basic viable moveset. Skills below define intended behavior, not final coefficients.

## Family skills (3 per family, 30 total)
| Family / baseline identity | F1 rank 10 | F2 rank 20 | F3 rank 30 |
|---|---|---|---|
| Sword (balanced STR/DEX) | Crosscut — two staggerable opposing arcs | Guard Reversal — time a guarded impact then short counter lunge | Ring of Dust — spinning space-making sweep with long recovery |
| Dagger (DEX/CRT) | Needle Step — short directional sidestep + puncture | Sand Stitch — three close staggered thrusts, low poise | Vanishing Angle — feint then real backstep strike, no true invisibility |
| Spear & Halberd (reach STR/DEX) | Linebreaker — long straight thrust | Crescent Brace — plant shaft, intercept charging foe, interrupt if posture breaks | Pivot Sweep — broad haft rotation then reposition |
| Greatblade (STR) | Weight of Stone — charged overhead slam | Shattered Arc — wide delayed sweep with high posture | Burden's Turn — commit to slow advancing cleave, counterable recovery |
| Axe (STR) | Hook and Hew — inward hook then diagonal chop | Twin Arc — two spaced cleaves | Splintering Ground — short cone of debris after heavy chop |
| Warhammer (STR/posture) | Fault Strike — narrow crushing strike | Resonant Stomp — hammer hits ground for short radial posture pulse | Anvil Raise — braced lift then slow rising blow |
| Bow (DEX/CRT) | Split Fletching — limited spread volley (separate projectiles capped per target) | Pinning Shot — mark target movement briefly, bosses resist hard slow | Retreating Draw — short backstep then single aimed shot |
| Mace (STR/INT hybrid) | Censer Strike — physical hit + minor sacred damage | Sanctified Ring — short defensive pulse, converts spent mana into temporary mitigation | Bellward — timed ward against one incoming hit, limited duration |
| Staff (INT) | Glass Lance — aimed traveling bolt | Refraction Field — short telegraphed circular hazard | Orbit Step — limited lateral relocation with trailing projectile, no wall crossing |
| Catalyst (INT support/utility) | Ember Rite — durable small area damage, timed | Warding Verse — visible brief shield for target/ally, nonstacking | Mirror Pulse — cone of stagger/cleanse utility, capped effect |
 
## Full weapon roster — 20 weapons, 20 exclusive signatures
The **numbers match reference sheet callouts**. Skills are provisional names/behaviors but each signature intentionally differs. Existing eight source items are marked E; new concept N. Preserve existing requirements for E until balance test; starter bow/mace/staff/catalyst must meet associated class base stats. Damage/upgrades/prices not locked. Use unique visual geometry matching reference sheet before assigning cosmetics. Each weapon has exactly three listed family skills plus its own signature below.
| # | Item name (stable or proposed ID) | Family | E/N | Exclusive signature (rank 40 + discovery) | Proposed source |
|---:|---|---|---|---|---|
|01|Ruin Sword (ruin_sword)|Sword|E|Oath of Ruin — parry-window empowered single forward cleave, requires successful guard timing|Knight starter; camp vendor|
|02|Sovereign's Gilded Khopesh (sovereign_khopesh)|Sword|E|King's Recall — hooked blade draws a short arc inward then sweeping gold slash; heavy foes resist pull|Fallen Court relic vault (legacy remembrance reward rerouted)|
|03|Sand Fang (sand_dagger)|Dagger|E|Scavenger's Mark — precision cut tags target; next successful rear hit consumes mark for bonus|Hunter starter; Broken Colossi|
|04|Sun-Weaver's Needle (sunweaver_needle)|Dagger|E|Daybreak Thread — rapid thin light-line strike along aimed opening, narrow and interruptible|Glass Ravines hidden chamber|
|05|Pilgrim's Spear (pilgrim_spear)|Spear & Halberd|E|Long Road — sustained forward thrust with measured short advance and endpoint recovery|Existing early loot near Pedestal|
|06|Brethren's Halberd (gate_halberd)|Spear & Halberd|E|Ninefold Vigil — stationary two-stage guard sweep then overhead finisher after posture hit|Gates garrison quest|
|07|Colossus Greatsword (colossus_greatsword)|Greatblade|E|Fallen Monument — massive slab drop, delayed fracture ring; early preview, late requirements|Broken Legs remains|
|08|Shattermoon Cleaver (glass_cleaver)|Greatblade|E|Shattered Moon — glass edge breaks into short fan of shards after charged slash, limited range|Glass Ravines forge cache|
|09|Dune Reaver Axe (dune_reaver_axe)|Axe|N|Ravager's Crescent — leaping chop with angled recovery step|Garrison blacksmith stock|
|10|Twin-Sun Axe (twin_sun_axe)|Axe|N|Double Zenith — opposed horizontal crescents separated by beat; second may be canceled before commitment|Buried Sanctum side chamber|
|11|Quarry Maul (quarry_maul)|Warhammer|N|Quarry Split — overhead blow drives narrow ground crack, posture focus|Restore M0 Maul concept; quarry cache|
|12|Bell of Ash (bell_of_ash)|Warhammer|N|Ashen Toll — hammer bell rings three diminishing nearby posture waves, clear warning|Fallen Court construct reward|
|13|Threshold Bow (threshold_bow)|Bow|N|Wayfarer's Eye — brace for aimed bolt against marked weakpoint, movement cancels charge|Hunter starter inventory; camp|
|14|Bonewind Bow (bonewind_bow)|Bow|N|Bonewind Flight — arcing shot descends at marked position after visible delay, no homing lock|Bone Dunes loot|
|15|Pilgrim's Censer Mace (pilgrim_censer_mace)|Mace|N|Pilgrim's Shelter — strike then short protective incense circle around self; no invulnerability|Cleric starter; sanctum merchant|
|16|Dawnkeeper Mace (dawnkeeper_mace)|Mace|N|Dawn's Judgment — telegraphed sacred descending fan after slow raise|Sanctum quest reward|
|17|Glass Apprentice Staff (glass_apprentice_staff)|Staff|N|Apprentice's Prism — single bolt splits when it meets the first legal target, lower secondary damage|Wizard starter; scholar stock|
|18|Orrery Shard Staff (orrery_shard_staff)|Staff|N|Measured Eclipse — orbiting glyph releases timed radial bolts around a marked point|Rare Glass Ravines relic foreshadowing Region 4|
|19|Rite of Embers (rite_of_embers)|Catalyst|N|Phoenix Seal — delayed rite that heals eligible allies modestly then extinguishes, no revive|Cleric compatible starter or early sanctum|
|20|Mirror Scripture (mirror_scripture)|Catalyst|N|Unwritten Verse — reflect one eligible minor magical projectile as reduced pulse; bosses/heavy attacks not reflected|Scholar quest in Glass Ravines|
E items may share current underlying moves; this plan requires distinct family skill sets and named signatures, not a claim of current implementation. Candidate total 50 unique skill definitions (30 shared + 20 signatures); player has 4 per active weapon. All obtainables must have a viable Region 1 source. Do not require legacy bosses or future zones.
 
## Shields — visible as compatible weapon loadout component, not another weapon class
Shield has its own silhouette, grip, material, guard efficiency and weight tradeoff, but no fifth skill or separate mastery interface. Compatible one-handed weapons may equip a shield; two-handed/bow/staff loadouts stow it and suppress any effects. Catalyst usage with shield or mace only if the loadout rules permit; never gain both incompatible effects.
| Sheet # | Shield | Functional identity | Source |
|---:|---|---|---|
|01|Bronze Shield (existing bronze_shield)|balanced guard|Knight starter/camp|
|02|Tally Bulwark (new tally_bulwark)|high guard/posture, heavy|Tally Guard quest/drop|
|03|Dustwalker Buckler (new dustwalker_buckler)|light, parry-friendly, lower block stability|Broken Colossi|
|04|Sanctum Ward (new sanctum_ward)|moderate physical, magical guard|Buried Sanctum|
 
## Body outfits — visible full-body equipment; one functional slot
Existing piece IDs remain in save/storage; migrate to outfit associations/selectable outfit where owner can preserve legacy gear, never silently collapse pieces and delete them. Use visual variants/attachments from individual pieces as appropriate; no extra functional slots. Physical/magic defense, weight, poise/light resistance differ. Don't overgear starter loadouts.
| Sheet # | Outfit (proposed outfit ID) | Role | Source |
|---:|---|---|---|
|01|Wanderer's Linens (body_wanderer)|light starter, low defense|camp|
|02|Legion Harness (body_legion)|medium knight defense|Knight starter/Legion garrison|
|03|Ash-Bound Ragged Set (body_ashbound)|light, weather-resistant|Broken Colossi|
|04|Sentinel Plate of the Dunes (body_sentinel)|heavy physical/poise|Gates of Dust|
|05|Glass-Scholar Robes (body_scholar)|light magic resistance|Wizard starter/Glass Ravines|
|06|God-King's Burial Raiment (body_burial)|medium sacred resistance|Fallen Court vault|
|07|Colossus Plate (body_colossus)|highest load, physical defense|late Fallen Court|
|08|Dune Scout Leathers (body_scout)|light mobility|Hunter starter/camp|
|09|Sanctum Vestments (body_sanctum)|light/medium rite defense|Cleric starter|
|10|Boneweaver Leathers (body_boneweaver)|medium weather and piercing resist|Bone Dunes|
 
## Accessories (2 slots) — visible physical objects
Each has a distinct attachment point and visible object on the rendered character; two equipped should not overlap, use left/right or alternate placement if collision. No hidden stat effect based on visual suppression. Old IDs should be reused where practical; existing relic stats are retained unless explicitly balanced.
| Sheet # | Accessory | Attachment | Effect direction |
|---:|---|---|---|
|05|Sun Disc Relic (sun_relic)|neck pendant|max HP|
|06|Green Scarab (scarab_relic)|chest brooch|max stamina|
|07|Stone Anchor (anchor_relic)|waist charm|equip capacity|
|08|Desert Headwrap (desert_headwrap)|head/neck scarf|Glass Storm protection|
|09|Glass-Eyed Remnant (glass_eyed_remnant)|shoulder clasp|Essence gain|
|10|Shard of Desolation (shard_desolation)|wrist cuff|max stamina|
|11|Vael's Sunwheel (vael_sunwheel)|shoulder/hip rotating clasp|HP/stamina|
|12|Dune Runner's Sash (dune_runner_sash)|waist sash|minor sprint stamina efficiency|
Sources: camp merchant, early ruins, weather quest, scholar and Traveller/Vael quest routes, hidden late loot. Avoid two unique effects on same UID, no duplicate stacking exploit. Headwrap visible over base body hood via alternate neck placement.
 
## Talisman (1 slot) — invisible on character, inventory icon only
No 3D wearable, no visual attachment, no premium Talisman avatar slot. Icons/inspect UI only. [Talisman icon atlas](Visual%20References/Talisman%20Icons.jpg) numbers 01–06 correspond to the table below in order. Standard skill effects may still render in combat.
| Name | Build identity | Proposed source |
|---|---|---|
|Seal of the King of Kings (king_seal existing)|Essence multiplier|Fallen Court|
|Sentry's Oath (sentry_oath)|guard stability while braced|Khem-Ra chapter reward|
|Glass Ward (glass_ward)|magic resistance|Glass Ravines|
|Sandheart Knot (sandheart_knot)|limited healing efficiency|Buried Sanctum|
|Windstep Sigil (windstep_sigil)|minor dodge stamina reduction|Bone Dunes|
|Mirage Thread (mirage_thread)|modest mana efficiency|scholar quest|
Chrono-Talisman remains preserved legacy/future Region 4 gear, not a Region 1 required source. Effects and stacking capped after playtests; no mandatory talisman to clear boss. 
