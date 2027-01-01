--!strict
-- What every item remembers. Three ages: the Zenith of Gold, the Shattering of Glass, the Long Silence.
-- Armour sets are one entry each; `pieces` maps their item ids onto it.

export type Era = "Zenith of Gold" | "Shattering of Glass" | "The Long Silence"
export type Category = "Weapon" | "ArmorSet" | "Talisman" | "Consumable" | "Remembrance" | "Relic" | "KeyItem"

export type Transpose = { id: string, label: string, items: { string }, essence: number }

export type Entry = {
	id: string,
	name: string,
	category: Category,
	era: Era,
	summary: string,
	lore: string,
	requirements: { Strength: number?, Dexterity: number?, Intelligence: number? }, -- mirrors ItemDatabase; empty when none
	affinities: string,
	pieces: { string }?,
	transpose: { Transpose }?,
}

local entries: { Entry } = {}
local byItem: { [string]: Entry } = {}

local function add(entry: Entry)
	table.insert(entries, entry)
	byItem[entry.id] = entry
	for _, piece in entry.pieces or {} do
		byItem[piece] = entry
	end
end

local function pieces(prefix: string): { string }
	return { prefix .. "_helm", prefix .. "_chest", prefix .. "_gauntlets", prefix .. "_greaves" }
end

---------------------------------------------------------------- starter equipment
local function starter(id: string, name: string, category: Category, summary: string, lore: string, need: any?)
	add({id=id, name=name, category=category, era="The Long Silence", summary=summary, lore=lore,
		requirements=need or {}, affinities=if category == "Weapon" then "Threshold training" else "Travel attire"})
end
starter("threshold_bow", "Threshold Bow", "Weapon", "A short bow of pale horn.", "Scouts strung these with thread from the very banners they were ordered to defend.", {Dexterity=14})
starter("pilgrim_censer_mace", "Pilgrim's Censer Mace", "Weapon", "A bronze censer on a leather haft.", "Its last coal has burned since the roads were open. Each swing sends a prayer into the dust.", {Strength=12,Intelligence=12})
starter("glass_apprentice_staff", "Glass Apprentice Staff", "Weapon", "A rod of singing glass.", "A pupil once turned the noon light on a locked door. The door is gone. The lesson remains.", {Intelligence=14})
starter("rite_of_embers", "Rite of Embers", "Weapon", "A palm-sized bronze reliquary.", "A fire keeper carried this spark from the sanctum in the hollow of her hand.", {Intelligence=12})
starter("body_legion", "Legion Harness", "ArmorSet", "Lightened plates over a woven sash.", "The legion struck its crest from every breastplate on the long retreat.", nil)
starter("body_scout", "Dune Scout Leathers", "ArmorSet", "Oiled leather with a dust mantle.", "The stitching marks the distance between two wells, both long buried.", nil)
starter("body_sanctum", "Sanctum Vestments", "ArmorSet", "Layers of ivory linen.", "A hem of golden thread keeps the names of the absent.", nil)
starter("body_scholar", "Glass-Scholar Robes", "ArmorSet", "Indigo cloth lined with glass beads.", "Every bead bears a single letter of the first observatory charter.", nil)

---------------------------------------------------------------- weapons

add({
	id = "ruin_sword", name = "Ruin Sword", category = "Weapon", era = "The Long Silence",
	summary = "A plain longsword taken from beneath the broken king.",
	requirements = { Strength = 10, Dexterity = 10 }, affinities = "Balanced. Modest Strength and Dexterity scaling.",
	lore = "When the legions no longer had anyone to march for, they laid their swords at the feet of the Colossus and walked into the dunes in single file. None of them said why. The sand has given this one back twice: once to a thief who sold it for water, and once to a pilgrim who used it to mark her own grave. It is not a famous blade. It has simply outlasted everyone who might have made it one.",
})
add({
	id = "sand_dagger", name = "Sand Fang", category = "Weapon", era = "The Long Silence",
	summary = "A quick, curved knife favoured by those who survive by leaving.",
	requirements = { Strength = 8, Dexterity = 14 }, affinities = "Dexterity. Very fast.",
	lore = "Scavengers grind these from the ribs of fallen constructs, where the bronze is thin and holds an edge. The first rule of the scavenger camps was to strike once and run, for a husk does not tire and you will. The second rule was never to strike a husk that was praying. Nobody remembers the reason for the second rule. Those who broke it are not available to explain.",
})
add({
	id = "pilgrim_spear", name = "Pilgrim's Spear", category = "Weapon", era = "Zenith of Gold",
	summary = "A walking staff with a blade, carried to the Sun Altars.",
	requirements = { Strength = 12, Dexterity = 14 }, affinities = "Dexterity. Long reach.",
	lore = "In the golden years every subject walked once in their life to the Sun Altar, and the road was long enough to need a staff and dangerous enough to need a point. The shaft is notched for each day of the journey. This one has forty-one notches going and none returning. At the altar they gave pilgrims gold thread to tie below the blade. A few frayed strands remain, still bright, which is more than can be said for the pilgrim.",
})
add({
	id = "colossus_greatsword", name = "Colossus Greatsword", category = "Weapon", era = "Shattering of Glass",
	summary = "A stone finger of the king, ground into a blade.",
	requirements = { Strength = 24, Dexterity = 16 }, affinities = "Strength. Enormous damage and posture; slow.",
	lore = "The statues of Ozymandias were raised so that no man could look upon the king without tilting back his head until his neck ached. On the day of the Shattering the nearest one reached up to catch the falling sky, and the sky took its hand off at the knuckles. A mason who had spent nineteen years carving that hand dragged one finger home, and spent nineteen more sharpening it. He intended to kill the king with it. He could not lift it.",
})
add({
	id = "sovereign_khopesh", name = "Sovereign's Gilded Khopesh", category = "Weapon", era = "Zenith of Gold",
	summary = "The ceremonial blade of Ozymandias, never meant to be blunted.",
	requirements = { Strength = 16, Dexterity = 18 }, affinities = "Quality. Even Strength and Dexterity scaling.",
	lore = "With this hooked blade the king cut the first cord of every monument, declaring each one eternal. Scribes recorded three hundred and six cords. The court goldsmiths re-gilded the edge after each, because gold is soft and the king would not be seen holding anything that showed wear. Beneath the gilding the metal is black and older than the empire. The king never asked where his smiths had found it. The smiths were careful never to tell him that it had found them.",
})
add({
	id = "sunweaver_needle", name = "Sun-Weaver's Needle", category = "Weapon", era = "Zenith of Gold",
	summary = "A slender blade that once stitched light into royal linen.",
	requirements = { Strength = 10, Dexterity = 20 }, affinities = "Dexterity. Fast, precise, frail.",
	lore = "The Sun-Weavers were nine women who sewed daylight into the king's garments, so that he would shine in council even at midnight. The craft cost them their sight, one eye at a time. When the Hierophant announced that he would forge a second sun, the eldest weaver told him that light does not like to be made to stay. He had her tongue removed for pessimism. She kept her needle. The other eight were found afterwards, each sewn neatly shut inside her own finest work.",
})
add({
	id = "gate_halberd", name = "Brethren's Halberd", category = "Weapon", era = "Shattering of Glass",
	summary = "The polearm of the oathsworn who held the Sunken Gate.",
	requirements = { Strength = 18, Dexterity = 14 }, affinities = "Strength. Heavy thrusts at long range.",
	lore = "Nine sentinels swore to hold the Sunken Gate until the king ordered them to stand down. The order never came: the king was occupied with being eternal. As the glass fell the gate sank and the brethren sank with it, still at attention, and the stone sickness climbed them from the soles upward. Kaelen alone stepped out of line, to pull a child from beneath a lintel. He has regarded this as desertion ever since. The other eight would have agreed, if they could still agree to anything.",
})
add({
	id = "glass_cleaver", name = "Shattermoon Cleaver", category = "Weapon", era = "Shattering of Glass",
	summary = "A broad blade of sky-glass fused in a single instant.",
	requirements = { Strength = 20, Dexterity = 16 }, affinities = "Strength. Brutal, slow, splinters guard.",
	lore = "For one hour after the Shattering it rained in the observatory district, and what rained was glass, molten, in long ribbons. Where a ribbon struck sand it set into shapes that looked deliberate. This one looks like a blade because it fell through a man who was holding a sword, and took the memory of the sword's shape with it. Hold it to your ear and you can hear the Magister counting, very quietly, trying to find the place where she went wrong.",
})

---------------------------------------------------------------- armour sets (4, plus the older kit)

add({
	id = "set_ashbound", name = "Ash-Bound Ragged Set", category = "ArmorSet", era = "The Long Silence",
	summary = "Scorched rags wound tight by those who feel themselves coming apart.",
	requirements = {}, affinities = "Very light. Little protection.", pieces = pieces("ash"),
	lore = "Hollowing does not begin in the mind. It begins at the edges: a fingertip goes grey, then crumbles. The afflicted learned to bind themselves with whatever cloth would hold and to re-tie it every morning while reciting their own names. The merchants of the dunes wore these bindings under their good coats, and haggled loudly so that no one would hear them forget. A set left neatly folded means its owner had one last clear hour, and chose to spend it being tidy.",
})
add({
	id = "set_sentinel", name = "Sentinel Plate of the Dunes", category = "ArmorSet", era = "Zenith of Gold",
	summary = "The armour of the gate oathsworn, bronze over stone.",
	requirements = { Strength = 16 }, affinities = "Heavy. Superb defence and poise.", pieces = pieces("sentinel"),
	lore = "Each sentinel was fitted once, at eighteen, and never again; the smiths built room for the body he was expected to grow into. Inside the breastplate every man scratched one word he wished to remember when the watch grew long. Kaelen's says 'bread'. He was very hungry at the fitting and could think of nothing nobler, and for some centuries he was ashamed of it. It is now the only word of the nine that its owner can still read aloud.",
})
add({
	id = "set_scholar", name = "Glass-Scholar Robes", category = "ArmorSet", era = "Shattering of Glass",
	summary = "Vestments of the observatory that measured the false sun.",
	requirements = {}, affinities = "Light. Fair defence for little weight.", pieces = pieces("scholar"),
	lore = "The scholars of the Glass Observatory were charged with proving that the Sunwright's new sun would never set. They proved instead that it was not a sun at all, but a very large lamp with a finite supply of oil, and that the oil was people. The report ran to four hundred pages. The Magister read the first page to the king, observed his expression, and announced that the remaining pages confirmed his eternal glory. Her students kept the true figures stitched into their hems.",
})
add({
	id = "set_burial", name = "God-King's Burial Raiment", category = "ArmorSet", era = "Zenith of Gold",
	summary = "Funeral dress prepared for a man who refused to need it.",
	requirements = { Strength = 14 }, affinities = "Medium. Regal defence and poise.", pieces = pieces("burial"),
	lore = "Every king before him was buried in linen. Ozymandias ordered his own raiment made early, admired it, and then had the royal embalmers executed, because a man with burial clothes might be suspected of intending to die. The garments waited in a sealed vault below the throne. His youngest daughter was sent down to keep the moths from them. She was seven. It was the safest place in the city when the sky came down, and that is the only reason anyone of his blood still walks.",
})
add({
	id = "set_wanderer", name = "Wanderer's Linens", category = "ArmorSet", era = "The Long Silence",
	summary = "Salt-stiffened cloth for crossing open sand.",
	requirements = {}, affinities = "Light. Shade more than armour.", pieces = { "bone_hood", "wanderer_wraps" },
	lore = "Those who woke after the Silence found they did not remember falling asleep. They wrapped themselves against a sun that had grown strange, dimmer in colour and hotter on the skin, and set out to find anyone who could tell them the year. The salt in the cloth is from their own sweat, crusted in layers. Count the layers and you learn how many summers the wearer searched. No one has yet found a hood with an answer written inside it.",
})
add({
	id = "set_legion", name = "Legion Harness", category = "ArmorSet", era = "Zenith of Gold",
	summary = "The issue armour of the army that built by conquest.",
	requirements = {}, affinities = "Medium. Dependable.", pieces = { "legion_helm", "legion_mail", "legion_gauntlets", "legion_greaves" },
	lore = "The legions did not fight many battles; no neighbour cared to offer one. They spent their years hauling stone for the Colossi, and their armour is dented mostly from ropes, rollers and falling masonry. On the inside of each helm is a tally of blocks moved. Rations were issued by the tally. Men too old to haul were permitted to keep their armour, which was considered a great honour, and was also all they were permitted to keep.",
})
add({
	id = "colossus_plate", name = "Colossus Plate", category = "ArmorSet", era = "Shattering of Glass",
	summary = "Slabs of carved statue worn as armour.",
	requirements = { Strength = 18 }, affinities = "Overwhelming defence. Crushing weight.",
	lore = "After the sky broke, the survivors reasoned that the only things left standing were made of stone, and drew the obvious conclusion. A hauler named Oru strapped the fallen fragments of a royal knee to his chest and could not be harmed by anything, including by his own efforts to take them off again. He stood in the court for a season, cheerful at first, receiving visitors. Moss does not grow in the desert, or he would be wearing some.",
})

---------------------------------------------------------------- consumables and talismans (6)

add({
	id = "tears_sunken_altar", name = "Tears of the Sunken Altar", category = "Consumable", era = "Zenith of Gold",
	summary = "Holy water from the altar basin; restores your vials.",
	requirements = {}, affinities = "Refills Vials of Pure Sand.",
	lore = "The Sun Altar stood above a spring, and the priests taught that the water was the sun weeping with love for the king. It was a perfectly ordinary spring until the altar began to be fed. Afterwards the water came up warm, faintly sweet, and able to close wounds. Pilgrims queued for a thimbleful. Some noticed that the water ran strongest on the days after the dungeons had been emptied, and were thirsty enough to stop noticing.",
})
add({
	id = "ember_zenith", name = "Ember of the Zenith", category = "Consumable", era = "Zenith of Gold",
	summary = "A coal from the Sun Core, still burning with stored lives.",
	requirements = {}, affinities = "Grants 900 essence.",
	lore = "It gives off heat and no smoke, and it has not grown smaller in nine hundred years. Crush it and something rushes into you that remembers being a potter, a ferryman, a woman who was very good at riddles. This is what the Core burned. The Hierophant called it devotion and published a schedule of which districts would be devout on which days. You may use the ember. The people in it have no objection left to offer.",
})
add({
	id = "husk_knot", name = "Husk's Prayer Knot", category = "Consumable", era = "The Long Silence",
	summary = "A knotted cord worried smooth by a forgetting mind.",
	requirements = {}, affinities = "Grants 300 essence.",
	lore = "A husk keeps one habit after it has lost everything else, and for most it is this: tying and untying a length of cord. Each knot stood for someone to be prayed for. As memory failed the husks went on tying, and the knots went on meaning something, only nobody knew what. Take one from a husk's hand and it will search the sand for it with real distress. Then it will tear up its own sleeve and begin again.",
})
add({
	id = "glass_eyed_remnant", name = "Glass-Eyed Remnant", category = "Talisman", era = "Shattering of Glass",
	summary = "A lens from the observatory that still looks for things.",
	requirements = {}, affinities = "+15% essence found.",
	lore = "Mika wore this in the socket where her left eye had been, the better to read a sun that no one could look at directly. She saw it clearly, once. She saw the seams in it, the rivets, and the little maintenance hatch. She removed the lens that evening and has not asked for it back until now, and even now she does not ask for it back. She asks you to carry it, so that someone other than herself has seen.",
})
add({
	id = "shard_desolation", name = "Shard of Desolation", category = "Talisman", era = "The Long Silence",
	summary = "A splinter of sky that drinks fatigue along with everything else.",
	requirements = {}, affinities = "+30 stamina.",
	lore = "Where the largest pane of the false heaven struck, there is a hollow in the desert in which no wind blows and no sound carries. People who lie down there do not feel tired, or hungry, or that it matters whether they get up. This shard was broken from the centre of that place. Worn against the skin it takes only the weariness, at first. Its last owner ran from one end of the empire to the other, never stopping, and could not recall afterwards that there had been anything at either end.",
})
add({
	id = "vael_sunwheel", name = "Vael's Sunwheel", category = "Talisman", era = "Zenith of Gold",
	summary = "A tiny wheel of gold that the scavenger swore he would never sell.",
	requirements = {}, affinities = "+70 health, +10 stamina.",
	lore = "It is a child's toy. Spin it and the spokes throw little suns around the inside of a dark room. Vael bought it with a month's wages for a daughter whose district was scheduled to be devout that same week. He was away haggling over the price of lamp oil. He has kept the wheel through nine centuries of selling everything else, including his boots and, on two occasions, his name. While he had it, he knew why he was still walking.",
})

---------------------------------------------------------------- shield and older relics

add({
	id = "bronze_shield", name = "Bronze Shield", category = "Relic", era = "Zenith of Gold",
	summary = "A round parade shield that proved good in earnest.",
	requirements = {}, affinities = "Off hand. Strong guard.",
	lore = "Polished to throw the sun back into the eyes of the crowd during processions, these were never tested in war. The first real test was the Shattering, when men held them over their heads and over their children. The dents on this one are all on the outer face and all came from above. The leather grip is worn into the shape of one hand. A much smaller hand has worn a second, fainter shape just beside it.",
})
add({
	id = "sun_relic", name = "Sun Disc Relic", category = "Relic", era = "Zenith of Gold",
	summary = "A priest's disc, forever warm.", requirements = {}, affinities = "+40 health.",
	lore = "Priests of the Sun Altar wore these over their hearts and said the warmth was the king's regard. It is the residue of what passed through their hands: every offering placed upon the altar left a little heat behind. The disc is most comforting on cold nights. Its owner, an honest man by the standards of his order, tried to throw it down a well on three occasions, and on each of the three nights that followed climbed down to retrieve it.",
})
add({
	id = "scarab_relic", name = "Green Scarab", category = "Relic", era = "Zenith of Gold",
	summary = "A beetle of green stone that will not rest.", requirements = {}, affinities = "+20 stamina.",
	lore = "Royal couriers were given a scarab so that they would not stop between cities. It worked admirably. Several couriers delivered their message, turned, and delivered it again to an empty road. This one belonged to the rider sent to tell the outer provinces that the king had conquered death. He reached the last of them two years after the Shattering, found no one, and read the proclamation aloud in full, as instructed.",
})
add({
	id = "anchor_relic", name = "Stone Anchor", category = "Relic", era = "Zenith of Gold",
	summary = "A hauler's charm that lightens every burden.", requirements = {}, affinities = "+14 equip load.",
	lore = "The stone haulers believed that if one small rock agreed to be heavy on your behalf, the large ones would be kinder. They carved these from offcuts of the Colossi and slept with them. Overseers confiscated them for a time, on the grounds that the king's stone could not be privately owned, until output fell by a third. The charms were returned with an edict declaring them a gift.",
})
add({
	id = "king_seal", name = "Seal of the King of Kings", category = "Relic", era = "Zenith of Gold",
	summary = "The signet that made any sentence law.", requirements = {}, affinities = "+20% essence found.",
	lore = "Look on my works, ye mighty, and despair. The words are cut in reverse around the rim, to print true in wax. The king intended them for his rivals. As he had no rivals he stamped them on grain receipts, marriage licences and the notices of devotion that went out to each district. The seal is heavier than its size allows. Those who carry it find that others give them things more readily, and do not meet their eyes while doing it.",
})

---------------------------------------------------------------- quest items

add({
	id = "star_metal", name = "Star-Metal Remnant", category = "KeyItem", era = "Shattering of Glass",
	summary = "Iron that fell from beyond the painted sky.", requirements = {}, affinities = "Mika seeks three.",
	lore = "When the false heaven cracked, real things came through the gaps: cold, black, pitted iron, older than any king. The constructs that guard the ruins gathered it into their chests, as though someone had ordered them to hide the evidence. It rings faintly when struck, a note that no bronze makes. It is the only object in the empire that can be shown to have come from somewhere the king did not build.",
})
add({
	id = "desert_headwrap", name = "Desert Headwrap", category = "Relic", era = "The Long Silence",
	summary = "Layered linen worn by those who crossed the glass fields.",
	requirements = {}, affinities = "Wards off the Glass Storm.",
	lore = "The caravan guides tied it in nine folds, one for each day a crossing was meant to take. When the sky broke, the wind began to carry splinters of it, and the guides added a tenth fold. Those who trusted to nine are still out there, and some of them are still walking. The survivors do not call it a wind any more. They call it the sky looking for somewhere to lie down.",
})
add({
	id = "gardeners_rebreather", name = "Gardener's Rebreather", category = "Relic", era = "The Long Silence",
	summary = "A brass mask packed with living moss.",
	requirements = {}, affinities = "Wards off the rot of the Black Rain.",
	lore = "Aethelgard's gardeners breathed through moss so that their own breath would not frighten the rarest blooms. It was a courtesy. It became the only reason any of them outlived the first Black Rain, and they have never forgiven the flowers for not being grateful. The moss in this one is still green, and it still needs water.",
})
add({
	id = "ashen_cloak", name = "Ashen Cloak", category = "Relic", era = "The Long Silence",
	summary = "Cloth woven from the fibres that survived the kilns.",
	requirements = {}, affinities = "Wards off cinder burns.",
	lore = "The forge masters burned everything their workers owned to keep the furnaces fed on the last night. What did not burn was gathered up by a woman whose name is not recorded, carded, spun and woven. She made one cloak. She is said to have given it to the man who lit the fires. He wore it out of the city, and did not burn.",
})
add({
	id = "chrono_talisman", name = "Chrono-Talisman", category = "Talisman", era = "The Long Silence",
	summary = "A scribe's escapement that still keeps honest time.",
	requirements = {}, affinities = "Holds your hours steady in a Paradox Storm.",
	lore = "Every scribe of the Orrery wore one, so that when the great engine stuttered they could tell which of their own memories had happened twice. The talisman ticks against the chest. If it ever ticks in time with your heart, the scribes wrote, you are the one being remembered. Most of them stopped checking.",
})
add({
	id = "glass_shard", name = "Glass Shard", category = "KeyItem", era = "Shattering of Glass",
	summary = "A sliver of the broken sky, showing a blue that no longer exists.", requirements = {}, affinities = "Someone will want this.",
	lore = "Look into it and the sky is a deep, even, painted blue, with a warm disc fixed precisely at noon. This was the heaven the Hierophant hung over the city so that the king need never see another evening. Children born under it did not have a word for sunset. The shard goes on showing noon in the dead of night. Vael has been offered remarkable sums for it and has refused most of them.",
})

---------------------------------------------------------------- boss remembrances (4)

add({
	id = "rem_colossus", name = "Remembrance of the Colossus", category = "Remembrance", era = "Zenith of Gold",
	summary = "The king's memory of himself: very large, and entirely alone.",
	requirements = {}, affinities = "Transpose, or keep for the throne.",
	lore = "He remembers being small. He remembers his father's funeral, the linen face, and deciding at nine years old that this would never happen to him, and that anyone who said it would was a traitor. Everything after follows with a dreadful reasonableness: a monument so that he could not be forgotten, a sun so that no day of his could end, a law against the word 'after'. He remembers a daughter, and an instruction to keep the moths away, and that he meant to go down and fetch her, once the ceremony was over.",
	transpose = {
		{ id = "khopesh", label = "Sovereign's Gilded Khopesh", items = { "sovereign_khopesh" }, essence = 0 },
		{ id = "essence", label = "6000 essence", items = {}, essence = 6000 },
	},
})
add({
	id = "rem_magister", name = "Remembrance of the Glass Magister", category = "Remembrance", era = "Shattering of Glass",
	summary = "Ilsabet's last calculation, and the page she did not read aloud.",
	requirements = {}, affinities = "Transpose, or keep for the throne.",
	lore = "Ilsabet was the finest mind in the empire and she knew, to the hour, when the false sun would fail. She meant to tell him. She rehearsed it on the stair. But the king was in a good humour that day, and asked after her health, and it seemed a pity. There would be a better moment. For eleven years there was very nearly a better moment. When the heaven began to craze like old glaze she was at her desk, revising the introduction, so that the news would not sound so much like a complaint.",
	transpose = {
		{ id = "cleaver", label = "Shattermoon Cleaver", items = { "glass_cleaver" }, essence = 0 },
		{ id = "robes", label = "Glass-Scholar Robes", items = pieces("scholar"), essence = 0 },
	},
})
add({
	id = "rem_hierophant", name = "Remembrance of the Sunwright", category = "Remembrance", era = "Shattering of Glass",
	summary = "Ankhet's faith, which survived every fact.",
	requirements = {}, affinities = "Transpose, or keep for the throne.",
	lore = "Ankhet did not set out to burn anyone. He set out to give his friend the king an afternoon that would last. The first offering was a condemned man, and the sun stayed an hour longer, and the king wept and embraced him. No one had ever embraced Ankhet before. It is astonishing how far a lonely man will go for the second time. By the end he was feeding it whole districts and still explaining, to anyone brought before him, that the light was a sort of love and they would understand once they were inside it.",
	transpose = {
		{ id = "needle", label = "Sun-Weaver's Needle", items = { "sunweaver_needle" }, essence = 0 },
		{ id = "raiment", label = "God-King's Burial Raiment", items = pieces("burial"), essence = 0 },
	},
})
add({
	id = "rem_warden", name = "Remembrance of the Silent Warden", category = "Remembrance", era = "The Long Silence",
	summary = "Nahum's vigil over an empire that had stopped answering.",
	requirements = {}, affinities = "Transpose, or keep for the throne.",
	lore = "Nahum was the town crier. After the Shattering he went on calling the hours, because people like to know. Fewer answered each year. He called the hours for the husks, and then for the places where husks had been, and at last for the dunes. He did not dare stop: if no one said what time it was, then it was no time at all, and they would all be stuck in it for ever. When a traveller finally did answer him, he had been alone so long that he could only hear the reply as an attack.",
	transpose = {
		{ id = "shard", label = "Shard of Desolation", items = { "shard_desolation" }, essence = 0 },
		{ id = "essence", label = "9000 essence", items = {}, essence = 9000 },
	},
})

local ItemLoreDatabase = {}
ItemLoreDatabase.Entries = entries
ItemLoreDatabase.Remembrances = { "rem_colossus", "rem_magister", "rem_hierophant", "rem_warden" }

-- The lore for an item id (armour pieces resolve to their set).
function ItemLoreDatabase.forItem(itemId: string): Entry?
	return byItem[itemId]
end

function ItemLoreDatabase.transposeOption(itemId: string, optionId: string): Transpose?
	local entry = byItem[itemId]
	for _, option in entry and entry.transpose or {} do
		if option.id == optionId then
			return option
		end
	end
	return nil
end

return ItemLoreDatabase
