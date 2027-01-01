--!strict
-- Types for dialogue, quests, lore and endings. Types only: no runtime values, and no requires,
-- so GameTypes can depend on this file.

export type Stage = "Early" | "PostBoss1" | "PostBoss2" | "Endgame" | "Hostile"

-- Every field that is present must hold.
export type Condition = {
	flags: { string }?, -- all set
	notFlags: { string }?, -- none set
	item: string?, -- owns at least `count` of this item id
	count: number?,
	noItem: string?,
	essence: number?, -- carries at least this much
	counter: string?,
	atLeast: number?,
	below: number?,
	minBosses: number?, -- bosses slain this cycle
	nearMonolith: boolean?,
}

export type ActionKind =
	"flag" | "unflag" | "give" | "giveOnce" | "take" | "spend" | "add" | "rest" | "invade"

export type Action = {
	kind: ActionKind,
	key: string?, -- flag, item id or counter name
	amount: number?,
}

export type DialogueChoice = {
	id: string,
	text: string,
	next: string?, -- nil ends the conversation
	condition: Condition?,
	-- Shown greyed out with this hint when the condition fails. Without it the choice is hidden.
	lockedHint: string?,
	actions: { Action }?,
}

export type DialogueNode = {
	id: string,
	text: string,
	speaker: string?, -- defaults to the NPC's name
	next: string?, -- used when there are no choices
	choices: { DialogueChoice }?,
	actions: { Action }?, -- applied when the node is shown
}

-- The first branch whose condition holds decides where a conversation starts.
export type ConditionalBranch = {
	condition: Condition?,
	node: string,
}

export type DialogueTree = {
	entry: { ConditionalBranch },
	nodes: { [string]: DialogueNode },
}

export type Spot = { x: number, z: number }

export type NPCProfile = {
	id: string,
	name: string,
	title: string,
	robe: { number }, -- r, g, b
	accent: { number },
	voicePitch: number,
	spots: { Spot }, -- Early, PostBoss1, PostBoss2, Endgame
	hostileFlag: string,
	trees: { [string]: DialogueTree }, -- keyed by Stage
}

-- Saved inside the profile.
export type QuestState = {
	flags: { [string]: boolean },
	counters: { [string]: number },
	kills: { [string]: boolean }, -- boss ids slain in the current cycle
	deaths: number,
	essenceEarned: number,
	bossesSlain: number, -- lifetime
	cycle: number, -- 0 = first journey, 1 = NG+1
	endings: { [string]: boolean },
}

---------------------------------------------------------------- server -> client

export type ChoiceView = { id: string, text: string, locked: boolean, hint: string? }

export type DialogueView = {
	speaker: string,
	title: string,
	text: string,
	voice: string, -- key into NPCDatabase.Voice
	pitch: number,
	focus: Vector3,
	choices: { ChoiceView },
}

export type CinematicCue = {
	id: string, -- BossIntro | BossDefeat | Monolith | Fog | Invasion
	focus: Vector3,
	title: string,
	subtitle: string,
}

export type EndingStats = {
	deaths: number,
	bossesThisCycle: number,
	bossesTotal: number,
	essenceCollected: number,
	remembrances: number,
	level: number,
	vigor: number,
	endurance: number,
	strength: number,
	dexterity: number,
	resonance: number,
	weapon: string,
	armor: string,
	nextCycle: number,
}

export type StoryPayload = {
	kind: string, -- Dialogue | DialogueEnd | Lore | Cinematic | Ending | Resume
	view: DialogueView?,
	id: string?, -- inscription id or ending id
	focus: Vector3?,
	cue: CinematicCue?,
	stats: EndingStats?,
	flags: { [string]: boolean }?,
}

return nil
