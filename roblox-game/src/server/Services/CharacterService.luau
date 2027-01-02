--!strict
-- Server side of a player's character: spawning, loadout, intent intake, death and essence recovery.
-- The client only ever says what it wants to do; everything is decided here and in CombatService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Config = require(Shared.Config.CombatConfig)
local Progression = require(Shared.Config.ProgressionConfig)
local Bridge = require(Shared.Network.NetworkBridge)
local Formulas = require(Shared.Stats.Formulas)
local SM = require(Shared.Combat.CharacterStateMachine)
local Hitbox = require(Shared.Combat.HitboxService)
local Janitor = require(Shared.Util.Janitor)
local WeaponBuilder = require(Shared.Assets.WeaponBuilder)
local ProfileSchema = require(script.Parent.Parent.Data.ProfileSchema)
local DataService = require(script.Parent.DataService)
local CombatService = require(script.Parent.CombatService)
local CollisionService = require(script.Parent.CollisionService)
local DiscoveryService = require(script.Parent.DiscoveryService)
local Guard = require(script.Parent.Parent.Security.AntiExploitGuard)
local InventoryService = require(script.Parent.InventoryService)
local DeathDropService = require(script.Parent.DeathDropService)
local EnemyBase = require(script.Parent.EnemyBase)

type State = {
	janitor: Janitor.Janitor, -- lives as long as the profile
	character: Janitor.Janitor, -- lives as long as one character
	safe: Vector3?, -- last grounded position
}

local janitor = Janitor.new()
local states: { [Player]: State } = {}
local sinceGround = 0
local deathListeners: { (Player) -> () } = {}
local airDashed: { [Player]: boolean? } = setmetatable({}, { __mode = "k" }) :: any -- spent until they land
local healed: { [SM.Machine]: number } = setmetatable({}, { __mode = "k" }) :: any

local Scenes = require(script.Parent.Scenes)
local CharacterService = {}

local function ownedRoot(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or not root or not root:IsA("BasePart") then
		return nil, nil, nil
	end
	return character, humanoid, root
end

-- Fires after a death has been settled (essence dropped, state published).
function CharacterService.onDeath(listener: (Player) -> ()): () -> ()
	table.insert(deathListeners, listener)
	return function()
		local index = table.find(deathListeners, listener)
		if index then
			table.remove(deathListeners, index)
		end
	end
end

local function spawnCharacter(player: Player)
	if states[player] and player:IsDescendantOf(Players) then
		local ok, message = pcall(function()
			player:LoadCharacterAsync()
		end)
		if not ok then
			warn(`[CharacterService] could not spawn {player.Name}: {message}`)
		end
	end
end

local function spawnPoint(monolithId: string): Vector3
	local monolith = Release.spawn(monolithId)
	return Vector3.new(monolith.x, 4, monolith.z + 6)
end

local function onDied(player: Player, state: State, c: CombatService.Combatant)
	Scenes.leave(player)
	local m = c.machine
	if m then
		SM.kill(m, os.clock())
		CombatService.sync(c)
	end
	player:SetAttribute("OZ_PassedFog", nil)
	-- Phantoms and invaders are visitors: their essence stays with them.
	if c.role ~= "CoOpPhantom" and c.role ~= "Invader" then
		DeathDropService.drop(player, player:GetAttribute("OZ_Return") or c.root.Position, state.safe)
	end
	DataService.update(player, function(data)
		data.FlaskCharges = data.FlaskMax
		return true
	end)
	for _, listener in table.clone(deathListeners) do
		task.spawn(listener, player)
	end
	-- Held by the profile janitor: LoadCharacter clears the character janitor while this thread is still in it.
	state.janitor:Add(task.delay(Progression.RespawnDelay, spawnCharacter, player), nil, "respawn")
end

local function onCharacter(player: Player, character: Model)
	airDashed[player] = nil
	local state = states[player]
	if not state then
		return
	end
	state.character:Cleanup()
	state.safe = nil
	local trove = state.character

	local function stale(): boolean
		return states[player] ~= state or player.Character ~= character
	end

	while not character:IsDescendantOf(workspace) do
		character.AncestryChanged:Wait()
	end
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if stale() or not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return
	end
	character:WaitForChild(if humanoid.RigType == Enum.HumanoidRigType.R15 then "RightHand" else "Right Arm", 10)
	task.wait(0.2) -- let avatar scaling settle before welding
	local data = DataService.peek(player)
	if stale() or not data then
		return
	end

	local derived = Formulas.derive(data)
	local regen = character:FindFirstChild("Health") -- default passive regeneration
	if regen then
		regen:Destroy()
	end
	local tomb = data.Quest.flags.Journey19 and not data.Quest.flags.LeftTomb
	character:PivotTo(CFrame.new(if tomb then Vector3.new(-14,4,143) else spawnPoint(data.CurrentMonolith)))
	humanoid.MaxHealth = derived.maxHealth
	humanoid.Health = derived.maxHealth
	humanoid.UseJumpPower = true
	humanoid.JumpPower = Config.Move.jumpPower
	CollisionService.assign(character, CollisionService.Players, trove)
	character:SetAttribute("OZ_WeaponClass", derived.weaponClass)
	WeaponBuilder.buildSword(character, derived.weaponClass)
	if data.Equipment.OffHand ~= nil then
		WeaponBuilder.buildShield(character)
	end

	local c = CombatService.register(character, player)
	if not c then
		return
	end
	c.reach = Hitbox.measureReach(character)
	CombatService.setPlayerCombatant(player, c)
	CombatService.giveMachine(c, derived.tier, derived.maxStamina)
	InventoryService.recalculate(player, true)
	trove:Add(player:GetAttributeChangedSignal("OZ_Resting"):Connect(function() InventoryService.recalculate(player) end))
	player:SetAttribute("OZ_Role", "Solo")
	if data.Quest.flags.Journey19 and not data.IntroCompleted then
		Scenes.begin({player},"Opening",82)
	end
	Guard.register(player, character, humanoid, root, function()
		local m = c.machine
		return if m then m.tier else "Medium"
	end)
	trove:Add(function()
		Guard.unregister(player, character)
		CombatService.unregister(character)
	end)
	trove:Add(humanoid.Died:Connect(function()
		onDied(player, state, c)
	end))
	-- Falling out of the world destroys the root without always firing Died, and nothing else respawns us.
	trove:Add(root.AncestryChanged:Connect(function()
		if not root:IsDescendantOf(workspace) and player.Character == character and humanoid.Health > 0 then
			humanoid.Health = 0
		end
	end))
end

local function setup(player: Player)
	if states[player] then
		return
	end
	local state: State = { janitor = Janitor.new(), character = Janitor.new(), safe = nil }
	states[player] = state
	state.janitor:Add(state.character)
	player.DevEnableMouseLock = false -- Shift is sprint, not shift-lock
	local data = DataService.peek(player)
	if data then
		DiscoveryService.restore(player, data.DiscoveredLocations)
	end
	InventoryService.recalculate(player)
	state.janitor:Add(player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end))
	state.janitor:Add(player.CharacterRemoving:Connect(function()
		Scenes.leave(player)
		state.character:Cleanup()
	end))
	if player.Character then
		state.janitor:Add(task.spawn(onCharacter, player, player.Character))
	else
		task.spawn(spawnCharacter, player)
	end
end

local function teardown(player: Player)
	airDashed[player] = nil
	Scenes.leave(player)
	Guard.forget(player)
	for _, enemy in EnemyBase.all() do
		if enemy.combatant then enemy.combatant.contributors[player] = nil enemy.combatant.credit[player]=nil end
	end
	for _, name in {"OZ_Cue","OZ_CueDeadline","OZ_Mana","OZ_MaxMana","OZ_Unlock_dash","OZ_Unlock_airDash","OZ_Region","OzStanzas","OZ_Role"} do
		player:SetAttribute(name, nil)
	end
	local state = states[player]
	if state then
		states[player] = nil
		state.janitor:Destroy()
	end
end

---------------------------------------------------------------- intents

local function onAction(player: Player, payload: Bridge.ActionPayload, seq: number)
	local c = CombatService.combatantOf(player)
	if not c or c.humanoid.Health <= 0 then
		return
	end
	local m = c.machine
	if not m then
		return
	end
	local intent: SM.Intent = payload.intent
	if (player:GetAttribute("OZ_Cue") or (c.model:GetAttribute("OZ_SafeUntil") or 0)>os.clock()) and intent~="BlockEnd" and intent~="SprintEnd" then
		c.rejected,c.dirty=true,true
		return
	end
	if player:GetAttribute("OZ_Resting") and intent ~= "BlockEnd" and intent ~= "SprintEnd" then
		c.rejected, c.dirty = true, true
		return
	end
	local direction = Guard.direction(payload.dir)
	c.ack = math.max(c.ack, seq)

	-- A roll or slide needs something to push off from.
	local airborne = (intent == "Dodge" or intent == "Slide")
		and (c.humanoid.FloorMaterial == Enum.Material.Air or not Guard.groundBelow(c.model, c.humanoid, c.root))
	if airborne then
		-- Sand-Strider allows a single dash per jump
		if intent ~= "Dodge" or airDashed[player] or player:GetAttribute("OZ_Unlock_airDash") ~= true then
			c.rejected, c.dirty = true, true
			return
		end
	end
	local now = os.clock()
	-- Stun, stagger and recovery reject the packet outright (nothing is buffered).
	if intent == "Art" and c.derived and (player:GetAttribute("OZ_Mana") or 0) < c.derived.artMana then
		c.rejected, c.dirty = true, true
		Bridge.notify(player, {kind="Denied", message="Not enough mana"})
		return
	end
	if not Guard.admit(player, m, intent, now) then
		c.rejected, c.dirty = true, true
		return
	end
	if SM.send(m, intent, direction, now, airborne) == "Executed" then
		if airborne then
			airDashed[player] = true
		end
	else
		if airborne then
			c.rejected = true
		end
		c.dirty = true -- tell the client what we actually are
	end
end

-- Everyone who fought shares the kill, and so does the rest of their session.
local Hostiles=require(Shared.Data.Hostiles)
local Items=require(Shared.Data.ItemDatabase)
local function reward(enemy: CombatService.Combatant, base: number)
	if enemy.model:GetAttribute("OZ_StoryBoss") then return end
	local earners: { [Player]: boolean } = {}
	for player in enemy.contributors do
		if CombatService.earned(enemy,player) then earners[player]=true end
	end
	for player in earners do
		local data = DataService.peek(player)
		if data then
			local drop:string?=nil
			local def=Hostiles[enemy.model:GetAttribute("OZ_Hostile") or ""]
			local amount = math.floor(base * Formulas.derive(data).essenceMultiplier)
			if DataService.update(player, function(draft)
				ProfileSchema.addEssence(draft, amount)
				if def and enemy.contributors[player] then
					local flag="Bestiary:"..def.id
					if not draft.DiscoveredLocations[flag] then
						local owned=ProfileSchema.countItem(draft,def.loot)>0
						for _,slot in draft.Storage do if slot.itemId==def.loot then owned=true end end
						if owned or ProfileSchema.addItem(draft,def.loot) then
							draft.DiscoveredLocations[flag]=true
							if not owned then drop=Items.Items[def.loot].name end
						end
					end
				end
				return true
			end) then
				Bridge.notify(player, { kind = "Essence", message = `+{amount} essence`, amount = amount })
				if drop then Bridge.notify(player,{kind="Item",message=`{drop} obtained`}) end
			end
		end
	end
	-- Quest listeners share the same defeat record. The corpse owns its lifetime.
end

-- The vial heals partway through the drink, so being hit early wastes the charge.
local function drink(player: Player, c: CombatService.Combatant, m: SM.Machine, now: number)
	local data = DataService.peek(player)
	if data and m.flask ~= data.FlaskCharges then
		DataService.update(player, function(draft)
			draft.FlaskCharges = m.flask
			return true
		end)
		player:SetAttribute("OZ_Flask", m.flask)
	end
	if m.state == "Drinking" and healed[m] ~= m.seq and now - m.enteredAt >= Config.Flask.healAt then
		healed[m] = m.seq
		local maximum = player:GetAttribute("OZ_MaxMana") or 0
		player:SetAttribute("OZ_Mana", math.min(maximum, (player:GetAttribute("OZ_Mana") or 0) + math.ceil(maximum * 0.35)))
		c.humanoid.Health = math.min(c.humanoid.MaxHealth, c.humanoid.Health + c.humanoid.MaxHealth * Config.Flask.heal * (if c.derived then c.derived.healRate else 1))
		c.dirty = true
	end
end

local function step(dt: number)
	sinceGround += dt
	local trackGround = sinceGround >= 0.25
	if trackGround then
		sinceGround = 0
	end
	local now = os.clock()
	for player, state in states do
		local character, humanoid, root = ownedRoot(player)
		local c = CombatService.combatantOf(player)
		if character and humanoid and root and humanoid.Health > 0 and c and c.machine then
			-- Physical gates can stream out. Reject out-of-bounds positions before recording safe ground.
			if not player:GetAttribute("OZ_Encounter") and (not Release.contains(root.Position.X, root.Position.Z) or root.Position.Y < -35 or root.Position.Y > 260) then
				local back = state.safe or spawnPoint("Threshold")
				Guard.allowTeleport(player)
				character:PivotTo(CFrame.new(back))
				root.AssemblyLinearVelocity = Vector3.zero
				table.clear(c.history)
				continue
			end
			if airDashed[player] and humanoid.FloorMaterial ~= Enum.Material.Air and Guard.groundBelow(character, humanoid, root) then
				airDashed[player] = nil
			end
			if trackGround and not player:GetAttribute("OZ_Encounter") and Guard.groundBelow(character, humanoid, root) then
				state.safe = root.Position
			end
			drink(player, c, c.machine, now)
		end
	end
end

---------------------------------------------------------------- lifecycle

function CharacterService.Init()
	Players.CharacterAutoLoads = false -- nobody spawns before their profile has loaded
end

function CharacterService.Start()
	Bridge.handle("EndCue",function(player,q)
		if player:GetAttribute("OZ_Film") then return {ok=Scenes.ack(player,q.id)} end
		if player:GetAttribute("OZ_Cue")~=q.id then return {ok=false,error="Expired"} end
		player:SetAttribute("OZ_Cue",nil)
		player:SetAttribute("OZ_CueDeadline",nil)
		return {ok=true}
	end)
	janitor:Add(DataService.onLoaded(setup))
	janitor:Add(DataService.onReleasing(teardown))
	janitor:Add(Bridge.onAction(onAction))
	janitor:Add(RunService.Heartbeat:Connect(step))
	janitor:Add(Players.PlayerRemoving:Connect(function(player)
		teardown(player)
		Guard.forget(player)
	end))
	CombatService.onDefeated(reward)
	for _, player in Players:GetPlayers() do
		if DataService.peek(player) then
			task.spawn(setup, player)
		end
	end
end

function CharacterService.Destroy()
	for player in states do
		teardown(player)
	end
	janitor:Cleanup()
	table.clear(deathListeners)
end

return CharacterService
