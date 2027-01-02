--!strict
-- NPCs, conversations and quest state. The client only ever names a choice it was offered; conditions
-- are checked and actions applied here, atomically, on the saved profile.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local DialogueTypes = require(Shared.Types.DialogueTypes)
local Types = require(Shared.Types.GameTypes)
local NPCs = require(Shared.Data.NPCDatabase)
local StoryConfig = require(Shared.Config.StoryConfig)
local Progression = require(Shared.Config.ProgressionConfig)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local ProfileSchema = require(script.Parent.Parent.Data.ProfileSchema)
local DataService = require(script.Parent.DataService)
local CombatService = require(script.Parent.CombatService)
local CharacterService = require(script.Parent.CharacterService)
local InventoryService = require(script.Parent.InventoryService)
local InteractionService = require(script.Parent.InteractionService)
local MonolithService = require(script.Parent.MonolithService)
local Hostile=require(script.Parent.Parent.AI.HostileController)
local EnemyBase = require(script.Parent.EnemyBase)

local TALK_RANGE = 18
local MONOLITH_RANGE = 16
local BRETHREN = { "Petrified Brother Ammon", "Petrified Brother Teth" }
local VAEL = "Vael the Hollow"

type Conversation = {
	npc: string?, -- nil for a custom prompt (the throne)
	stage: string,
	node: string,
	origin: Vector3,
	offered: { [string]: boolean },
	custom: ((choiceId: string) -> ())?,
}

local janitor = Janitor.new()
local conversations: { [Player]: Conversation } = {}
local hunters: { [Player]: EnemyBase.Enemy } = {}
local npcParts: { [string]: { BasePart } } = {}
local continueHandler: ((Player) -> boolean)? = nil

local QuestService = {}

---------------------------------------------------------------- progress

function QuestService.bossCount(data: Types.ProfileData): number
	local count = 0
	for id, defeated in data.Progression.bossesDefeated do
		if defeated and Release.boss(id) then
			count += 1
		end
	end
	return count
end

function QuestService.stage(data: Types.ProfileData): DialogueTypes.Stage
	local bosses = QuestService.bossCount(data)
	return if bosses >= 4 then "Endgame" elseif bosses >= 2 then "PostBoss2" elseif bosses == 1 then "PostBoss1" else "Early"
end

local function spotIndex(data: Types.ProfileData): number
	local bosses = QuestService.bossCount(data)
	return if bosses >= 4 then 4 elseif bosses >= 2 then 3 elseif bosses == 1 then 2 else 1
end

-- Where each NPC stands for this player (0: nowhere).
function QuestService.spot(data: Types.ProfileData, npc: string): number
	-- Vael leaves his stall to hunt once robbed, and does not come back.
	if npc == "Vael" and (data.Quest.flags.vael_hostile or data.Quest.flags.vael_slain) then
		return 0
	end
	return spotIndex(data)
end

local function publish(player: Player)
	local data = DataService.peek(player)
	if not data then
		return
	end
	player:SetAttribute("OZ_Cycle", data.Quest.cycle)
	for _, id in NPCs.Order do
		player:SetAttribute("OZ_Npc_" .. id, QuestService.spot(data, id))
	end
end

function QuestService.setFlag(player: Player, flag: string): boolean
	return DataService.update(player, function(draft)
		draft.Quest.flags[flag] = true
		return true
	end)
end

---------------------------------------------------------------- conditions and actions

local function nearMonolith(player: Player): string?
	local c = CombatService.combatantOf(player)
	if not c then
		return nil
	end
	for _, monolith in Progression.Monoliths do
		local dx, dz = c.root.Position.X - monolith.x, c.root.Position.Z - monolith.z
		if Release.monolith(monolith.id) and math.sqrt(dx * dx + dz * dz) <= MONOLITH_RANGE then
			return monolith.id
		end
	end
	return nil
end

function QuestService.meets(player: Player, data: Types.ProfileData, condition: DialogueTypes.Condition?): boolean
	if not condition then
		return true
	end
	local quest = data.Quest
	for _, flag in condition.flags or {} do
		if not quest.flags[flag] then
			return false
		end
	end
	for _, flag in condition.notFlags or {} do
		if quest.flags[flag] then
			return false
		end
	end
	if condition.item and ProfileSchema.countItem(data, condition.item) < (condition.count or 1) then
		return false
	end
	if condition.noItem and ProfileSchema.countItem(data, condition.noItem) > 0 then
		return false
	end
	if condition.essence and data.Essence < condition.essence then
		return false
	end
	if condition.counter then
		local value = quest.counters[condition.counter] or 0
		if condition.atLeast and value < condition.atLeast then
			return false
		end
		if condition.below and value >= condition.below then
			return false
		end
	end
	if condition.minBosses and QuestService.bossCount(data) < condition.minBosses then
		return false
	end
	if condition.nearMonolith and not nearMonolith(player) then
		return false
	end
	return true
end

-- Applies the data half of an action list to a draft. False means nothing may be committed.
local function apply(data: Types.ProfileData, actions: { DialogueTypes.Action }): boolean
	for _, action in actions do
		local key, amount = action.key or "", action.amount or 1
		if action.kind == "flag" then
			data.Quest.flags[key] = true
		elseif action.kind == "unflag" then
			data.Quest.flags[key] = nil
		elseif action.kind == "add" then
			data.Quest.counters[key] = (data.Quest.counters[key] or 0) + amount
		elseif action.kind == "spend" then
			if data.Essence < amount then
				return false
			end
			data.Essence -= amount
		elseif action.kind == "take" then
			if not ProfileSchema.takeItem(data, key, amount) then
				return false
			end
		elseif action.kind == "give" then
			if not ProfileSchema.addItem(data, key) then
				return false
			end
		elseif action.kind == "giveOnce" then
			local flag = "got:" .. key
			if not data.Quest.flags[flag] then
				data.Quest.flags[flag] = true
				ProfileSchema.addItem(data, key)
			end
		end
	end
	return true
end

---------------------------------------------------------------- Vael's invasion

function QuestService.invade(player: Player)
	local data = DataService.peek(player)
	local c = CombatService.combatantOf(player)
	if hunters[player] or not c or not data or not data.Quest.flags.vael_hostile or data.Quest.flags.vael_slain then
		return
	end
	local behind = c.root.Position - c.root.CFrame.LookVector * 18
	if not Release.contains(behind.X, behind.Z) then
		behind = c.root.Position:Lerp(Vector3.zero, 0.04)
	end
	local hunter=Hostile.spawn({id="forsworn_executioner",x=behind.X,z=behind.Z,squad="invasion"..player.UserId,slot=1},nil,VAEL,player)
	hunters[player] = hunter
	local combatant = hunter.combatant
	if combatant then
		combatant.humanoid.MaxHealth = 420
		combatant.humanoid.Health = 420
		combatant.humanoid.WalkSpeed = 15
		hunter.target = c
	end
	c.model:SetAttribute("OZ_SafeUntil", os.clock() + 3.5)
	Bridge.story(player, {
		kind = "Cinematic",
		cue = {
			id = "Invasion", focus = Vector3.new(behind.X, 4, behind.Z), title = "Vael the Hollow has invaded",
			subtitle = NPCs.Profiles.Vael.trees.Hostile.nodes.main.text,
		},
	})
end

local function dismiss(player: Player)
	local hunter = hunters[player]
	if hunter then
		hunters[player] = nil
		EnemyBase.remove(hunter)
	end
end

---------------------------------------------------------------- conversations

local function alive(player: Player): CombatService.Combatant?
	local c = CombatService.combatantOf(player)
	return if c and c.humanoid.Health > 0 then c else nil
end

function QuestService.close(player: Player)
	if conversations[player] then
		conversations[player] = nil
		Bridge.story(player, { kind = "DialogueEnd" })
	end
end

local function show(player: Player, conversation: Conversation, nodeId: string): boolean
	local npc = conversation.npc :: string
	local profile = NPCs.Profiles[npc]
	local node = profile.trees[conversation.stage].nodes[nodeId]
	local data = DataService.peek(player)
	if not node or not data then
		return false
	end
	conversation.node = nodeId
	if node.actions then
		local actions = node.actions
		DataService.update(player, function(draft)
			return apply(draft, actions)
		end)
		data = DataService.peek(player) :: Types.ProfileData
	end

	local views: { DialogueTypes.ChoiceView } = {}
	table.clear(conversation.offered)
	for _, option in node.choices or {} do
		local met = QuestService.meets(player, data, option.condition)
		-- A condition that can never hold again (already paid) hides the line instead of locking it.
		local spent = false
		for _, flag in (option.condition and option.condition.notFlags) or {} do
			spent = spent or data.Quest.flags[flag] == true
		end
		if met or (option.lockedHint and not spent) then
			table.insert(views, { id = option.id, text = option.text, locked = not met, hint = if met then nil else option.lockedHint })
			conversation.offered[option.id] = met
		end
	end
	if not node.choices then
		table.insert(views, { id = "__next", text = if node.next then "Continue" else "Farewell", locked = false })
		conversation.offered.__next = true
	end

	Bridge.story(player, {
		kind = "Dialogue",
		view = {
			speaker = node.speaker or profile.name, title = profile.title, text = node.text,
			voice = NPCs.voiceKey(npc, conversation.stage, nodeId), pitch = profile.voicePitch,
			focus = conversation.origin, choices = views,
		},
	})
	return true
end

function QuestService.talk(player: Player, npc: string): boolean
	local profile = NPCs.Profiles[npc]
	local data = DataService.peek(player)
	local c = alive(player)
	if not profile or not data or not c or c.role == "Invader" or c.role == "CoOpPhantom" then
		return false
	end
	local spot = QuestService.spot(data, npc)
	local parts = npcParts[npc]
	local part = parts and parts[spot]
	if not part or (c.root.Position - part.Position).Magnitude > TALK_RANGE then
		return false
	end
	local stage: string = if data.Quest.flags[profile.hostileFlag] then "Hostile" else QuestService.stage(data)
	local dialogue = profile.trees[stage]
	local conversation: Conversation = { npc = npc, stage = stage, node = "", origin = part.Position, offered = {} }
	conversations[player] = conversation
	for _, entry in dialogue.entry do
		if QuestService.meets(player, data, entry.condition) then
			return show(player, conversation, entry.node)
		end
	end
	conversations[player] = nil
	return false
end

-- A one-off prompt with server-side consequences (the Sunken Throne).
function QuestService.prompt(player: Player, view: DialogueTypes.DialogueView, handler: (string) -> ())
	local offered: { [string]: boolean } = {}
	for _, option in view.choices do
		offered[option.id] = not option.locked
	end
	conversations[player] = { npc = nil, stage = "", node = "", origin = view.focus, offered = offered, custom = handler }
	Bridge.story(player, { kind = "Dialogue", view = view })
end

function QuestService.choose(player: Player, choiceId: string): Types.RequestResult
	local conversation = conversations[player]
	local c = alive(player)
	if not conversation or not c then
		return { ok = false, error = "NoConversation" }
	end
	if (c.root.Position - conversation.origin).Magnitude > TALK_RANGE then
		QuestService.close(player)
		return { ok = false, error = "TooFar" }
	end
	if not conversation.offered[choiceId] then
		return { ok = false, error = "Locked" }
	end
	if conversation.custom then
		conversations[player] = nil
		Bridge.story(player, { kind = "DialogueEnd" })
		conversation.custom(choiceId)
		return { ok = true }
	end

	local npc = conversation.npc :: string
	local node = NPCs.Profiles[npc].trees[conversation.stage].nodes[conversation.node]
	local next: string? = nil
	local actions: { DialogueTypes.Action } = {}
	if choiceId == "__next" then
		next = node.next
	else
		for _, option in node.choices or {} do
			local data = DataService.peek(player)
			if option.id == choiceId and data and QuestService.meets(player, data, option.condition) then
				next, actions = option.next, option.actions or {}
				if #actions > 0 then
					local applied = DataService.update(player, function(draft)
						return QuestService.meets(player, draft, option.condition) and apply(draft, actions)
					end)
					if not applied then
						return { ok = false, error = "Unavailable" }
					end
					InventoryService.recalculate(player)
				end
				break
			end
		end
	end

	for _, action in actions do
		if action.kind == "rest" then
			local monolith = nearMonolith(player)
			if monolith then
				QuestService.close(player)
				MonolithService.rest(player, monolith)
				return { ok = true }
			end
		elseif action.kind == "invade" then
			-- let his last words be read first
			janitor:Add(task.delay(4, function()
				QuestService.close(player)
				QuestService.invade(player)
			end), nil, "invade" .. player.UserId)
		end
	end

	if next then
		show(player, conversation, next)
	else
		QuestService.close(player)
	end
	return { ok = true }
end

---------------------------------------------------------------- kills and deaths

local function grantBoss(player: Player, bossId: string, remembrance: string)
	local granted = DataService.update(player, function(draft)
		if draft.Quest.kills[bossId] then
			return false
		end
		draft.Quest.kills[bossId] = true
		draft.Quest.bossesSlain += 1
		ProfileSchema.addItem(draft, remembrance)
		ProfileSchema.addItem(draft, "star_metal") -- constructs hoard it
		return true
	end)
	if granted then
		Bridge.notify(player, { kind = "Essence", message = "A Remembrance settles into your hands" })
	end
end

local function onDefeated(enemy: CombatService.Combatant, _reward: number)
	local earners: { [Player]: boolean } = {}
	for player in enemy.contributors do
		if CombatService.earned(enemy,player) then earners[player]=true end
	end
	local model = enemy.model
	local bossId = model:GetAttribute("OZ_BossId")
	if type(bossId) == "string" and not Release.wardens then
		return
	end
	local name = model.Name
	for player in earners do
		if type(bossId) == "string" then
			local remembrance = StoryConfig.Colossus.remembrance
			for _, warden in StoryConfig.Wardens do
				if warden.id == bossId then
					remembrance = warden.remembrance
				end
			end
			grantBoss(player, bossId, remembrance)
		else
			for index, brother in BRETHREN do
				if name == brother then
					local metal = false
					local changed = DataService.update(player, function(draft)
						local flags = draft.Quest.flags
						local key = "brethren_" .. index
						local first = not flags[key]
						flags[key] = true
						-- Resting restores the brothers. Replace crushed metal only up to Mika's cost.
						if not flags.mika_paid then
							local count = ProfileSchema.countItem(draft, "star_metal")
							for _, item in draft.Storage do
								if item.itemId == "star_metal" then count += 1 end
							end
							if count >= 3 then return first end
							metal = ProfileSchema.addItem(draft, "star_metal") ~= nil
						end
						return first or metal
					end)
					if changed then
						local message = if metal then "A sentinel's watch ends  +1 Star-Metal Remnant" else "A sentinel's watch ends"
						Bridge.notify(player, { kind = "Essence", message = message })
					end
				end
			end
		end
	end
	for player, hunter in hunters do
		if hunter.combatant == enemy then
			hunters[player] = nil
			DataService.update(player, function(draft)
				draft.Quest.flags.vael_slain = true
				for _, piece in { "ash_helm", "ash_chest", "ash_gauntlets", "ash_greaves" } do
					apply(draft, { { kind = "giveOnce", key = piece } })
				end
				return true
			end)
			Bridge.notify(player, { kind = "Essence", message = "Vael folds up his rags, neatly, and is still" })
			janitor:Add(task.defer(function()
				EnemyBase.remove(hunter)
			end))
		end
	end
end

---------------------------------------------------------------- world

local function part(model: Model, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Parent = model
	return p
end

local groundY = require(script.Parent.Desolation.Walkable)

-- One figure per NPC per spot; each client shows only the spot that is current for its player.
local Witnesses = require(Shared.Data.Witnesses)
function QuestService.witness(p,id,origin)
	local w,d = Witnesses[id],DataService.peek(p)
	if not w or not d then return end
	if NPCs.Profiles[id] and d.Quest.flags[NPCs.Profiles[id].hostileFlag] then QuestService.talk(p,id) return end
	local key="Witness:"..id
	local flags,b=d.Quest.flags,d.Progression.bossesDefeated
	local function showLine(text,choices,handler)
		QuestService.prompt(p,{speaker=id,title=w.role,text=text,voice="",pitch=1,focus=origin,
			choices=choices or {{id="bye",text="Leave",locked=false}}},handler or function() end)
	end
	local options={}
	local function option(key,text) table.insert(options,{id=key,text=text,locked=false}) end
	if not flags[key] then option("ask","What did you lose?")
	elseif flags[key..":found"] and not flags[key..":paid"] then option("give","Show the "..w.relic)
	else option("past","Before the Sundering…") end
	if b.khem_ra then option("watch","The watch has ended.") end
	if b.ankh_vor then option("storm","The storm has passed.") end
	if id~="Traveller" then option("trade","Other matters") end
	option("leave","Leave")
	local greeting=if d.ChapterCompleted then w.last elseif not flags[key] then w.meet elseif flags[key..":paid"] then w.answer else w.relic.." · "..w.site
	showLine(greeting,options,function(choice)
		if choice=="trade" then QuestService.talk(p,id)
		elseif choice=="ask" then
			QuestService.setFlag(p,key)
			showLine(w.secret.."  Seek the "..w.relic.." — "..w.site..".")
		elseif choice=="give" then
			if DataService.update(p,function(slot)
				local f=slot.Quest.flags
				if not f[key] or not f[key..":found"] or f[key..":paid"] then return false end
				f[key..":paid"]=true
				ProfileSchema.addEssence(slot,900)
				return true
			end) then showLine(w.answer.."  +900 Essence") end
		elseif choice~="leave" then showLine(if choice=="watch" then w.k elseif choice=="storm" then w.a else w.secret) end
	end)
end

local function buildNpc(folder: Folder, profile: DialogueTypes.NPCProfile, index: number)
	local spot = profile.spots[index]
	local y = groundY(spot.x, spot.z)
	local model = Instance.new("Model")
	model.Name = `{profile.id}_{index}`
	model:SetAttribute("OZ_Npc", profile.id)
	model:SetAttribute("OZ_Spot", index)
	local robeColor = Color3.fromRGB(profile.robe[1], profile.robe[2], profile.robe[3])
	local accent = Color3.fromRGB(profile.accent[1], profile.accent[2], profile.accent[3])
	local height = if profile.id == "Kaelen" then 5 elseif profile.id == "Vael" then 3.2 else 3.6
	local material = if profile.id == "Kaelen" then Enum.Material.Slate else Enum.Material.Fabric
	local base = CFrame.new(spot.x, y, spot.z)
	local robe = part(model, "Robe", Vector3.new(1.8, height, 1.3), base * CFrame.new(0, height / 2, 0), robeColor, material)
	local head = part(model, "Head", Vector3.new(1.2, 1.2, 1.2), base * CFrame.new(0, height + 0.6, 0),
		Color3.fromRGB(186, 156, 128), Enum.Material.SmoothPlastic)
	head.Shape = Enum.PartType.Ball
	part(model, "Sash", Vector3.new(1.9, 0.35, 1.4), base * CFrame.new(0, height * 0.6, 0), accent, Enum.Material.Metal)
	if profile.id == "Mika" then
		part(model, "Blindfold", Vector3.new(1.25, 0.25, 1.25), head.CFrame, Color3.fromRGB(30, 30, 40), Enum.Material.Fabric)
		part(model, "Staff", Vector3.new(0.25, 5, 0.25), base * CFrame.new(1.4, 2.5, 0), accent, Enum.Material.Metal)
	elseif profile.id == "Kaelen" then
		part(model, "Halberd", Vector3.new(0.3, 8, 0.3), base * CFrame.new(-1.5, 4, 0), accent, Enum.Material.CorrodedMetal)
		part(model, "Shoulders", Vector3.new(3.2, 0.9, 1.6), base * CFrame.new(0, height - 0.4, 0), robeColor, Enum.Material.Slate)
	elseif profile.id == "Vael" then
		part(model, "Pack", Vector3.new(2.6, 2.6, 1.6), base * CFrame.new(0, 2.4, 1.4), Color3.fromRGB(86, 58, 34), Enum.Material.Wood)
	else
		local halo = part(model, "Halo", Vector3.new(0.15, 2, 2), head.CFrame * CFrame.new(0, 0.2, 0.7) * CFrame.Angles(0, math.rad(90), 0),
			accent, Enum.Material.Neon)
		halo.Shape = Enum.PartType.Cylinder
		halo.CanCollide = false
		halo.Transparency = 0.4
	end
	model.PrimaryPart = robe
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	model.Parent = folder
	npcParts[profile.id] = npcParts[profile.id] or {}
	npcParts[profile.id][index] = robe

	local id = `Npc:{profile.id}:{index}`
	robe:SetAttribute("OZ_Npc", profile.id)
	robe:SetAttribute("OZ_Spot", index)
	janitor:Add(InteractionService.register(robe, {
		id = id, kind = "Dialogue", action = "Talk", title = profile.name, range = 9,
		handler = function(player)
			local data = DataService.peek(player)
			if data and QuestService.spot(data, profile.id) == index then
				QuestService.witness(player,profile.id,robe.Position)
			end
		end,
	}))
end

---------------------------------------------------------------- requests

-- EndingService owns what "Continue" means.
function QuestService.onContinue(handler: (Player) -> boolean)
	continueHandler = handler
end

local function request(player: Player, payload: any): Types.RequestResult
	local action, id, option = payload.action, payload.id, payload.option
	if action == "Choose" and id then
		return QuestService.choose(player, id)
	elseif action == "Close" then
		QuestService.close(player)
		return { ok = true }
	elseif action == "Continue" then
		local handler = continueHandler
		return { ok = handler ~= nil and handler(player) }
	elseif action == "UseItem" and id then
		return InventoryService.use(player, id)
	elseif action == "Transpose" and id and option then
		return InventoryService.transpose(player, id, option)
	end
	return { ok = false, error = "InvalidPayload" }
end

function QuestService.Init() end

function QuestService.Start()
	Bridge.handle("StoryAction", request)
	local folder = Instance.new("Folder")
	folder.Name = "OzNPCs"
	folder.Parent = workspace
	janitor:Add(folder)
	for id,w in Witnesses do
		local key="Witness:"..id..":found"
		local relic=part(folder,w.relic,Vector3.new(2,1,1.4),CFrame.new(w.x,(w.y or groundY(w.x,w.z))+1,w.z),Color3.fromRGB(211,167,83),Enum.Material.Metal)
		janitor:Add(InteractionService.register(relic,{id=key,kind="Lore",title=w.relic,action="Inspect",range=7,handler=function(p)
			QuestService.setFlag(p,key)
			Bridge.world(p,{kind="Dialogue",title=w.relic,text=w.find.."  Return to "..id.."."})
		end}))
	end
	for _, id in NPCs.Order do
		local profile = NPCs.Profiles[id]
		for index = 1, #profile.spots do
			buildNpc(folder, profile, index)
		end
	end
	for i,spot in {{-11,109,"dune_husk"},{-27,78,"brass_scarab"}} do
		Hostile.spawn({id=spot[3],x=spot[1],z=spot[2],squad="sepulchre"..i,slot=1},0.5)
	end
	for index, spot in StoryConfig.Brethren do
		Hostile.spawn({id=if index==1 then "buried_legionary" else "tally_guard",x=spot.x,z=spot.z,
			squad="brethren",slot=index},groundY(spot.x,spot.z),BRETHREN[index])
	end

	CombatService.onDefeated(onDefeated)
	janitor:Add(CombatService.onDamaged(function(victim)
		local player = victim.player
		if player then
			QuestService.close(player)
		end
	end))
	janitor:Add(CharacterService.onDeath(function(player)
		conversations[player] = nil
		Bridge.story(player, { kind = "DialogueEnd" })
		dismiss(player) -- he waits: re-approaching the world calls him back
		local c = CombatService.combatantOf(player)
		if not c or (c.role ~= "CoOpPhantom" and c.role ~= "Invader") then
			DataService.update(player, function(draft)
				draft.Quest.deaths += 1
				return true
			end)
		end
		janitor:Add(task.delay(Progression.RespawnDelay + 8, function()
			QuestService.invade(player)
		end), nil, "return" .. player.UserId)
	end))
	janitor:Add(DataService.onLoaded(function(player)
		publish(player)
		janitor:Add(task.delay(12, function()
			QuestService.invade(player)
		end), nil, "return" .. player.UserId)
	end))
	janitor:Add(DataService.onChanged(publish))
	janitor:Add(DataService.onReleasing(function(player)
		dismiss(player)
		conversations[player] = nil
		janitor:Remove("return" .. player.UserId)
		janitor:Remove("invade" .. player.UserId)
	end))
	janitor:Add(Players.PlayerRemoving:Connect(function(player)
		conversations[player] = nil
		dismiss(player)
	end))
	for _, player in Players:GetPlayers() do
		publish(player)
	end
end

function QuestService.Destroy()
	janitor:Cleanup()
	for _, id in NPCs.Order do
		for index = 1, #NPCs.Profiles[id].spots do
			InteractionService.unregister(`Npc:{id}:{index}`)
		end
	end
	table.clear(conversations)
	table.clear(hunters)
	table.clear(npcParts)
	continueHandler = nil
end

return QuestService
