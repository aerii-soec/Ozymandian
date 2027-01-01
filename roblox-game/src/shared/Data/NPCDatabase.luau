--!strict
-- The four who remain. Each has a dialogue tree per stage of the journey, and a hostile (or hollow) state.
-- Voice keys are derived from npc / stage / node, so the script table can never drift from the trees.
local Types = require(script.Parent.Parent.Types.DialogueTypes)

type Node = Types.DialogueNode
type Choice = Types.DialogueChoice
type Tree = Types.DialogueTree

local function choice(id: string, text: string, next: string?, condition: Types.Condition?, actions: { Types.Action }?, hint: string?): Choice
	return { id = id, text = text, next = next, condition = condition, actions = actions, lockedHint = hint }
end

local function say(id: string, text: string, next: string?, actions: { Types.Action }?): Node
	return { id = id, text = text, next = next, actions = actions }
end

local function ask(id: string, text: string, choices: { Choice }): Node
	return { id = id, text = text, choices = choices }
end

local function branch(node: string, condition: Types.Condition?): Types.ConditionalBranch
	return { node = node, condition = condition }
end

local function tree(entry: { Types.ConditionalBranch }, nodes: { Node }): Tree
	local map: { [string]: Node } = {}
	for _, node in nodes do
		map[node.id] = node
	end
	return { entry = entry, nodes = map }
end

local function flag(key: string): Types.Action
	return { kind = "flag", key = key }
end

local function leave(text: string?): Choice
	return choice("leave", text or "Leave")
end

---------------------------------------------------------------- Mika, the Blind Astrologer

local METAL: Types.Condition = { item = "star_metal", count = 3, notFlags = { "mika_paid" } }
local handMetal = choice("give", "Hand over three Star-Metal Remnants", "paid", METAL, {
	{ kind = "take", key = "star_metal", amount = 3 },
	{ kind = "giveOnce", key = "glass_eyed_remnant" },
	flag("mika_paid"),
}, "Bring 3 remnants. The stone brothers west of the Sunken Gate carry them.")
local refuseMetal = choice("refuse", "Refuse", "refused", METAL)
local crushMetal = choice("crush", "Grind a remnant under your heel", "crushed", { item = "star_metal", notFlags = { "mika_paid" } }, {
	{ kind = "take", key = "star_metal", amount = 1 },
	flag("mika_hostile"),
})
local paid = say("paid", "Cold. Heavy. Yes... this fell from somewhere that has no king. Here, take the glass that used to be my eye. I have seen enough with it. Someone else ought to see.")
local refused = say("refused", "Keep them, then. They will not grow warmer in your pocket, and I will not grow less blind.")
local crushed = say("crushed", "...I heard that. Nine hundred years I have listened for that note, and you made it into a scraping. Go.")

local mika: Types.NPCProfile = {
	id = "Mika", name = "Mika", title = "The Blind Astrologer", robe = { 46, 52, 92 }, accent = { 190, 200, 240 }, voicePitch = 1.25,
	spots = { { x = -44, z = 52 }, { x = -92, z = 128 }, { x = 30, z = 196 }, { x = -40, z = -196 } },
	hostileFlag = "mika_hostile",
	trees = {
		Early = tree({ branch("done", { flags = { "mika_paid" } }), branch("again", { flags = { "mika_met" } }), branch("meet") }, {
			say("meet", "Stop there. Your feet are too light for a husk and too uncertain for a king. Tell me: what colour is the sun today?", "meet2", { flag("mika_met") }),
			ask("meet2", "No, do not tell me. You would only say what you see, and seeing was never the difficulty. Was it ever real?", {
				choice("real", "\"It warms me. It is real.\"", "real", nil, { flag("mika_sun_real") }),
				choice("unsure", "\"I do not know.\"", "unsure", nil, { flag("mika_sun_doubted") }),
			}),
			say("real", "A stove warms you. Still... you said it without looking up first, and I find that I like you for it.", "task"),
			say("unsure", "Good. That is the only answer the observatory would have accepted, and they are all dead of being right.", "task"),
			say("task", "The stone brothers west of the Sunken Gate carry iron from the sky. Rest at a monolith and they rise again. Bring me three remnants. If there is metal from beyond the blue, then there is a beyond."),
			ask("again", "The light-footed one. Have you brought me something from the other side of the sky?", {
				handMetal, refuseMetal, crushMetal,
				choice("sun", "\"Why do you doubt the sun?\"", "why"),
				leave(),
			}),
			say("why", "Because it never once went behind a cloud. I charted it forty years. Nothing alive keeps an appointment so well."),
			say("done", "I hold the iron at night. It is cold the way a true thing is cold."),
			paid, refused, crushed,
		}),
		PostBoss1 = tree({ branch("done", { flags = { "mika_paid" } }), branch("main") }, {
			ask("main", "One watch has ended. I felt it in the soles of my feet. The king used to ask me what such tremors meant.", {
				handMetal, refuseMetal, crushMetal,
				choice("king", "\"What was he to you?\"", "king"),
				leave(),
			}),
			say("king", "An employer. He asked me for an omen of eternity. I gave him a very long one and did not mention that it was about a tortoise."),
			say("done", "One shadow less between me and the horizon. The iron hums when you come near. I think it likes that you keep moving."),
			paid, refused, crushed,
		}),
		PostBoss2 = tree({ branch("taught", { flags = { "knows_extinguish", "mika_paid" } }), branch("main") }, {
			ask("main", "Two of the great ones have laid down, and the noon has begun to flicker. You have noticed? Every seventh breath. The lamp is low.", {
				handMetal, refuseMetal, crushMetal,
				choice("lamp", "\"Can it be put out?\"", "teach"),
				leave(),
			}),
			say("teach", "Anything that is lit can be. But the wick is far beyond the canal. For now, listen to the dark between those flickers.", nil, { flag("knows_extinguish") }),
			say("taught", "I have told you how a lamp ends. Whether you do it is not astronomy."),
			paid, refused, crushed,
		}),
		Endgame = tree({ branch("main") }, {
			ask("main", "All the remembrances are loose. The sky is so thin that I can hear wind above it. Before you choose, answer me again: was it ever real?", {
				choice("no", "\"It was a lamp. The real one is above it.\"", "above", nil, { flag("mika_truth"), flag("knows_extinguish") }),
				choice("yes", "\"It was real to those who warmed by it.\"", "warmed", nil, { flag("mika_comfort") }),
				handMetal, refuseMetal, crushMetal,
				leave("\"Not yet.\""),
			}),
			say("above", "Above it. Oh. Then I was not merely broken, all those years. I was early."),
			say("warmed", "That is a priest's answer, or a kind one. I have known only a few of either, and could not always tell them apart."),
			paid, refused, crushed,
		}),
		Hostile = tree({ branch("main") }, {
			ask("main", "Heavy heel. I know you. I have nothing to chart for you.", {
				choice("sorry", "\"I was wrong.\" (Offer 400 essence)", "mend", { essence = 400 }, { { kind = "spend", amount = 400 }, { kind = "unflag", key = "mika_hostile" } }, "Requires 400 essence"),
				leave(),
			}),
			say("mend", "Essence. Other people's years. Well... it is the only currency there is. Sit. Do not step on anything."),
		}),
	},
}

---------------------------------------------------------------- Kaelen, the Shattered Sentinel

local MERCY: Types.Condition = { flags = { "brethren_1", "brethren_2" }, notFlags = { "kaelen_rewarded" } }
local kaelenReward = choice("report", "\"Your brothers are at rest.\"", "rest", MERCY, {
	{ kind = "giveOnce", key = "gate_halberd" },
	{ kind = "giveOnce", key = "sentinel_helm" },
	{ kind = "giveOnce", key = "sentinel_chest" },
	{ kind = "giveOnce", key = "sentinel_gauntlets" },
	{ kind = "giveOnce", key = "sentinel_greaves" },
	flag("kaelen_rewarded"),
})
local kaelenScorn = choice("scorn", "\"Let them stand there for ever.\"", "scorned", { notFlags = { "kaelen_rewarded" } }, { flag("kaelen_hostile") })
local rest = say("rest", "Did they... no. Do not tell me if they raised their weapons. They would have. Take mine, and the plate. I have no more gate. A man with no gate should not be dressed for one.")
local scorned = say("scorned", "For ever. You say the word as he did, as though it were a gift. Walk on.")

local kaelen: Types.NPCProfile = {
	id = "Kaelen", name = "Kaelen", title = "The Shattered Sentinel", robe = { 112, 102, 88 }, accent = { 172, 126, 66 }, voicePitch = 0.65,
	spots = { { x = 92, z = -54 }, { x = 92, z = -112 }, { x = 178, z = -44 }, { x = 40, z = -200 } },
	hostileFlag = "kaelen_hostile",
	trees = {
		Early = tree({ branch("rested", { flags = { "kaelen_rewarded" } }), branch("report", MERCY), branch("wait", { flags = { "kaelen_accepted" } }), branch("meet") }, {
			say("meet", "Halt. ...Forgive me. The mouth says it by itself. My legs are stone to the knee and the mouth still thinks it has a post.", "meet2"),
			say("meet2", "My brothers hold the Sunken Gate. They did not step from their places. They are all stone now but for the part that suffers.", "plea"),
			ask("plea", "I cannot raise a blade against them; I have tried, and my arm remembers the oath. Will you give them what I cannot?", {
				choice("accept", "\"I will end their watch.\"", "accepted", nil, { flag("kaelen_accepted") }),
				choice("why", "\"Why did you leave the line?\"", "why"),
				kaelenScorn,
				leave("\"Not now.\""),
			}),
			say("why", "A child was under a lintel. I moved. One step. The others saw me do it and did not turn their heads.", "plea"),
			say("accepted", "Two still move, west of the gate. Strike true. They were good men and they will not make it easy."),
			ask("wait", "Do they still stand? I can hear stone grinding at night.", { kaelenScorn, leave("\"They do. Not for long.\"") }),
			ask("report", "You have the dust of them on you.", { kaelenReward, leave("Say nothing.") }),
			say("rested", "It is quiet at the gate. I find that I can sit down. I had not known my knees still did that."),
			rest, scorned,
		}),
		PostBoss1 = tree({ branch("rested", { flags = { "kaelen_rewarded" } }), branch("main") }, {
			ask("main", "One guardian has fallen. My brothers still hold the Sunken Gate. Tell me, did you pass them?", {
				kaelenReward,
				choice("accept", "\"I will end their watch.\"", "accepted", { notFlags = { "kaelen_accepted", "kaelen_rewarded" } }, { flag("kaelen_accepted") }),
				kaelenScorn,
				choice("king", "\"He never gave you leave to rest.\"", "king"),
				leave(),
			}),
			say("accepted", "West of the gate. Two. Do not let them see your face; it will only confuse them."),
			say("king", "No. I waited for the order nine hundred years. It occurs to me now that he may simply have forgotten us. That is worse than being refused."),
			say("rested", "My brothers sleep and the gate is quiet. I am a man without a sentence to finish."),
			rest, scorned,
		}),
		PostBoss2 = tree({ branch("rested", { flags = { "kaelen_rewarded" } }), branch("main") }, {
			ask("main", "The stone has reached my ribs. My brothers stand west of the Sunken Gate. Will you free them?", {
				kaelenReward,
				choice("accept", "\"I will end their watch.\"", "accepted", { notFlags = { "kaelen_accepted", "kaelen_rewarded" } }, { flag("kaelen_accepted") }),
				kaelenScorn,
				choice("girl", "\"The child under the lintel. Did she live?\"", "girl"),
				leave(),
			}),
			say("accepted", "Two of them, just west of the Sunken Gate. Come back when they can rest."),
			say("girl", "She lived. Small, royal linen, moth dust on her fingers. She should have been in the vault below. She had come up to ask when her father was coming."),
			say("rested", "Strange. The stone stopped at the ribs when they were freed. I think it was their weight I was carrying."),
			rest, scorned,
		}),
		Endgame = tree({ branch("main") }, {
			ask("main", "So. The throne. I held a gate for a man who sat in it. If you mean to sit, I will ask one thing: give the order this time. When someone has stood long enough, tell them.", {
				kaelenReward,
				choice("swear", "\"I will give the order.\"", "sworn", nil, { flag("kaelen_oath") }),
				kaelenScorn,
				leave(),
			}),
			say("sworn", "Then I am content to wait once more. This wait, at least, has an end in it."),
			rest, scorned,
		}),
		Hostile = tree({ branch("main") }, {
			ask("main", "Halt. This time the mouth and I agree.", {
				choice("sorry", "\"I spoke in cruelty. Let me end their watch.\"", "mend", nil, { { kind = "unflag", key = "kaelen_hostile" }, flag("kaelen_accepted") }),
				leave(),
			}),
			say("mend", "Cruelty I know how to forgive. I was raised on it. Go west of the gate, and be quick."),
		}),
	},
}

---------------------------------------------------------------- Vael, the Desert Scavenger

local function buy(id: string, label: string, item: string, price: number): Choice
	return choice(id, `{label} ({price} essence)`, "sold", { essence = price }, {
		{ kind = "spend", amount = price },
		{ kind = "give", key = item },
		{ kind = "add", key = "vael_buys", amount = 1 },
	}, `Requires {price} essence`)
end

local function wares(extra: { Choice }?): { Choice }
	local list = {
		buy("tears", "Tears of the Sunken Altar", "tears_sunken_altar", 250),
		buy("ember", "Ember of the Zenith", "ember_zenith", 800),
		buy("knot", "Husk's Prayer Knot", "husk_knot", 260),
	}
	local shard = buy("shard", "Glass Shard", "glass_shard", 300)
	shard.condition = { essence = 300, noItem = "glass_shard", notFlags = { "maiden_shard" } }
	table.insert(list, shard)
	table.insert(list, choice("prime", "\"The wheel on your belt.\" (500 essence)", "warning",
		{ counter = "vael_buys", atLeast = 2, essence = 500, notFlags = { "vael_hostile" } }, nil,
		"Trade twice and carry 500 essence"))
	for _, option in extra or {} do
		table.insert(list, option)
	end
	table.insert(list, leave())
	return list
end

-- The same three stages of forgetting at every point in the journey.
local function scavenger(sane: string, fraying: string, hollow: string, extra: { Choice }?, more: { Node }?): Tree
	local nodes: { Node } = {
		ask("sane", sane, wares(extra)),
		ask("fraying", fraying, wares(extra)),
		ask("hollow", hollow, wares(extra)),
		ask("sold", "Done. Done and done. No returns; I would not know where to return it to.", {
			choice("more", "\"Show me the rest.\"", "sane", { counter = "vael_buys", below = 2 }),
			choice("more2", "\"Show me the rest.\"", "fraying", { counter = "vael_buys", atLeast = 2, below = 4 }),
			choice("more3", "\"Show me the rest.\"", "hollow", { counter = "vael_buys", atLeast = 4 }),
			leave(),
		}),
		ask("warning", "That is not... no. Yes? Everything is for sale. I have said so. If I sell it I do not know what I will be for. Are you sure you want it?", {
			choice("take", "Take the Sunwheel", "taken", { essence = 500 }, {
				{ kind = "spend", amount = 500 },
				{ kind = "giveOnce", key = "vael_sunwheel" },
				flag("vael_hostile"),
				{ kind = "invade" },
			}),
			choice("keep", "\"Keep it.\"", "kept", nil, { flag("vael_spared") }),
		}),
		say("taken", "Five hundred. A good price. A very good... what was it for? What was it FOR? Give it. Give it back."),
		say("kept", "Keep it. Yes. I was keeping it for someone. Thank you. I had nearly sold her."),
	}
	for _, node in more or {} do
		table.insert(nodes, node)
	end
	return tree({
		branch("hollow", { counter = "vael_buys", atLeast = 4 }),
		branch("fraying", { counter = "vael_buys", atLeast = 2 }),
		branch("sane"),
	}, nodes)
end

local vael: Types.NPCProfile = {
	id = "Vael", name = "Vael", title = "The Desert Scavenger", robe = { 128, 82, 48 }, accent = { 214, 172, 88 }, voicePitch = 0.95,
	spots = { { x = 44, z = 40 }, { x = 100, z = 48 }, { x = -130, z = -6 }, { x = -30, z = -214 } },
	hostileFlag = "vael_hostile",
	trees = {
		Early = scavenger(
			"A customer! A real one, with a jaw and everything. Vael buys, Vael sells, Vael does not ask whose it was. Look, look.",
			"You again? Good. Good. I was counting my stock and got to... I got to a number. Buy something so there is less to count.",
			"Welcome, welcome, w-welcome. I have sold my second boots. I think they were second. Have you seen a little girl? Never mind. Wares!"),
		PostBoss1 = scavenger(
			"One guardian down! Marvellous for business. Travellers are coming back with pockets full of gold.",
			"When the guardian fell the ground jumped and everything in my pack changed places. Now I do not know which thing is the important one.",
			"Who felled... who fell? I wrote my name on my arm. It says VAEL. Is that the name of the shop?",
			{ choice("ash", "\"You are wrapped in rags under that coat.\"", "ash") },
			{ say("ash", "For the draught. Only for the draught. If a finger comes off I sell it; waste nothing.") }),
		PostBoss2 = scavenger(
			"Business is strange. The noon keeps blinking. Husks have been coming to me asking to buy their own names.",
			"The light goes out and comes back and each time it comes back I have less... less. Buy. While I know the prices.",
			"How much is this? How much am I? Take it all, take it, the numbers have gone soft."),
		Endgame = scavenger(
			"End of the world sale! Second end. I was here for the first and did very poorly.",
			"You are going to the chair. Everyone who goes to the chair buys nothing after. Buy now.",
			"...sun... wheel... goes round. Somebody liked it. Somebody small."),
		Hostile = tree({ branch("main") }, {
			say("main", "THIEF. Thief thief. You paid. I know you paid. It was not ENOUGH. Give her back."),
		}),
	},
}

---------------------------------------------------------------- the Maiden of the Withered Monolith

local guide = choice("level", "\"Guide my strength.\"", "guide", { nearMonolith = true }, { { kind = "rest" } }, "Only beside a monolith")
local SHARD: Types.Condition = { item = "glass_shard", notFlags = { "maiden_shard" } }
local giveShard = choice("shard", "Hand over the Glass Shard", "shard", SHARD, {
	{ kind = "take", key = "glass_shard", amount = 1 },
	{ kind = "giveOnce", key = "tears_sunken_altar" },
	{ kind = "giveOnce", key = "shard_desolation" },
	flag("maiden_shard"),
})
-- The merchant may already be gone on an older save. Recover his stock only once.
local recoverShard = choice("pack", "Search Vael's abandoned pack for glass", "pack", {
	flags = { "vael_slain" }, noItem = "glass_shard", notFlags = { "maiden_shard", "got:glass_shard" },
}, { { kind = "giveOnce", key = "glass_shard" } })
local pack = say("pack", "He left that bundle at the foot of my stone. Hold the shard up to the sun. Do you see the little hand on the dial?")
local refuseShard = choice("refuse", "Refuse", "refused", SHARD)
local shard = say("shard", "Noon. It still says noon. My father hung this above my window so I would never have a bedtime. Thank you. Take these; I have been saving them for someone who gives things back.")
local declined = say("refused", "As you like. It is a poor thing to carry. It will keep telling you that there is still time.")
local guided = say("guide", "Rest your hand on the stone. I will hold the count of what you were while you become something more.")

local maiden: Types.NPCProfile = {
	id = "Maiden", name = "The Maiden", title = "of the Withered Monolith", robe = { 196, 188, 172 }, accent = { 240, 204, 120 }, voicePitch = 1.4,
	spots = { { x = 24, z = 16 }, { x = -28, z = -46 }, { x = 172, z = -66 }, { x = 4, z = -200 } },
	hostileFlag = "maiden_hostile",
	trees = {
		Early = tree({ branch("main", { flags = { "maiden_met" } }), branch("meet") }, {
			say("meet", "You woke. Most do not, any more. I tend the withered stones, and I count what travellers gather. Essence is only other people's time. Spend it kindly.", "meet2", { flag("maiden_met") }),
			say("meet2", "Rest at a monolith and I can set what you carry into your body. It costs more each time. Becoming always does.", "main"),
			ask("main", "What do you need, traveller?", {
				guide, giveShard, refuseShard, recoverShard,
				choice("how", "\"How do I grow stronger?\"", "how"),
				choice("who", "\"Who are you?\"", "who"),
				leave(),
			}),
			say("how", "Vigor keeps you standing. Endurance keeps you moving. Strength and Dexterity wake your weapon. Resonance... Resonance means the dead are more generous to you."),
			say("who", "Someone who was told to stay and keep the moths off. I have forgotten what moths. Ask me something with an answer."),
			guided, shard, declined, pack,
		}),
		PostBoss1 = tree({ branch("main") }, {
			ask("main", "One of the guardians has fallen. I wonder if the king heard it. He never heard anyone small.", {
				guide, giveShard, refuseShard, recoverShard,
				choice("name", "\"You speak as though you knew him.\"", "name"),
				leave(),
			}),
			say("name", "He had a way of frowning while he listened, as if your words were the wrong weight. I... how would I know that? Rest. I am tired.", nil, { flag("maiden_hint") }),
			guided, shard, declined, pack,
		}),
		PostBoss2 = tree({ branch("known", { flags = { "maiden_truth" } }), branch("main") }, {
			ask("main", "Things are coming back to me with the flickering. A vault. Linen that smelled of cedar. A very tall man lifting me to see a statue of himself.", {
				guide, giveShard, refuseShard, recoverShard,
				choice("daughter", "\"You are his daughter.\"", "daughter", { flags = { "maiden_hint" } }, nil, "Ask her name, then speak to her again."),
				choice("press", "\"What is your name?\"", "press"),
				leave(),
			}),
			say("press", "Amu... It stops there. The rest is behind a door, and someone told me to wait beside it.", nil, { flag("maiden_hint") }),
			say("daughter", "Amunet. Last child of Ozymandias. He said he would come down for me after the ceremony. I have been very good. I have waited so long.", "daughter2", { flag("maiden_truth"), flag("knows_extinguish") }),
			say("daughter2", "The noon is him still refusing. Even now I wait for his footsteps. The canal is silent."),
			ask("known", "You know what I am now, and you still come to have your strength counted. That is kind.", { guide, giveShard, refuseShard, recoverShard, leave() }),
			guided, shard, declined, pack,
		}),
		Endgame = tree({ branch("main", { flags = { "maiden_truth" } }), branch("reveal") }, {
			say("reveal", "I remember it all. I am Amunet, last daughter of Ozymandias, and the moths never came, and neither did he.", "main", { flag("maiden_truth"), flag("knows_extinguish") }),
			ask("main", "The throne is below the sand behind the court. Whatever you choose there, choose it as yourself, and not as him.", {
				guide, giveShard, refuseShard, recoverShard,
				choice("you", "\"What would you choose?\"", "you"),
				choice("claim", "\"I will take his crown.\"", "claim", nil, { flag("maiden_hostile") }),
				leave(),
			}),
			say("you", "An evening. Just one. I have never seen the sun go down, and I am nine hundred and seven years old."),
			say("claim", "...Then you have already begun to frown while you listen."),
			guided, shard, declined, pack,
		}),
		Hostile = tree({ branch("main") }, {
			ask("main", "Your Majesty. I will count your strength, since that is what daughters of this house do. Please do not ask me for more than that.", {
				guide,
				choice("sorry", "\"I am not him.\"", "mend", nil, { { kind = "unflag", key = "maiden_hostile" } }),
				leave(),
			}),
			say("mend", "No. He never once said so. Come, then."),
			guided,
		}),
	},
}

local NPCDatabase = {}
NPCDatabase.Order = { "Mika", "Kaelen", "Vael", "Maiden" }
NPCDatabase.Profiles = { Mika = mika, Kaelen = kaelen, Vael = vael, Maiden = maiden } :: { [string]: Types.NPCProfile }
NPCDatabase.Stages = { "Early", "PostBoss1", "PostBoss2", "Endgame", "Hostile" }

function NPCDatabase.voiceKey(npc: string, stage: string, node: string): string
	return `VO_{npc}_{stage}_{node}`
end

-- Voice script table for recording: key -> spoken line.
local voice: { [string]: string } = {}
for id, profile in NPCDatabase.Profiles do
	for stage, dialogue in profile.trees do
		for nodeId, node in dialogue.nodes do
			voice[NPCDatabase.voiceKey(id, stage, nodeId)] = node.text
		end
	end
end
NPCDatabase.Voice = voice

-- Paste uploaded audio ids here as they are recorded: ["VO_Mika_Early_meet"] = "rbxassetid://...".
-- Lines without one play a pitched murmur.
NPCDatabase.VoiceAssets = {} :: { [string]: string }

return NPCDatabase
