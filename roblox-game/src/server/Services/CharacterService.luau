--!strict
-- Server side of a player's character: spawning, loadout, intent intake, death and essence recovery.
-- The client only ever says what it wants to do; everything is decided here and in CombatService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Config = require(Shared.Config.CombatConfig)
local World = require(Shared.Config.WorldConfig)
local Progression = require(Shared.Config.ProgressionConfig)
local Types = require(Shared.Types.GameTypes)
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
local Validation = require(script.Parent.ValidationService)

type State = {
	janitor: Janitor.Janitor, -- lives as long as the profile
	character: Janitor.Janitor, -- lives as long as one character
	safe: Vector3?, -- last grounded position
}

local janitor = Janitor.new()
local states: { [Player]: State } = {}
local sinceGround = 0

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

local function inCombat(c: CombatService.Combatant): boolean
	local m = c.machine
	return m ~= nil and os.clock() - m.lastCombat < Config.CombatTimeout
end

-- Publishes derived load values and applies them to the live character.
local function applyLoad(player: Player)
	local data = DataService.peek(player)
	if not data then
		return
	end
	local derived = Formulas.derive(data)
	player:SetAttribute("OZ_Tier", derived.tier)
	player:SetAttribute("OZ_MaxStamina", derived.maxStamina)
	player:SetAttribute("OZ_Weight", derived.equipWeight)
	player:SetAttribute("OZ_Capacity", derived.equipCapacity)

	local c = CombatService.combatantOf(player)
	if not c or not c.machine then
		return
	end
	SM.setLoad(c.machine, derived.tier, derived.maxStamina)
	c.damageMultiplier = derived.damageMultiplier
	c.dirty = true

	local shield = c.model:FindFirstChild("OzShield")
	local wanted = data.Equipment.OffHand ~= nil
	if shield and not wanted then
		shield:Destroy()
	elseif wanted and not shield then
		WeaponBuilder.buildShield(c.model)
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
	local monolith = Progression.monolith(monolithId)
	return Vector3.new(monolith.x, 4, monolith.z + 6)
end

-- Boss-court deaths drop outside the entrance, so the essence can be recovered without restarting the fight.
local function markerPosition(state: State, root: BasePart): Vector3
	local arena = World.Arena
	local position = state.safe or root.Position
	local dx, dz = position.X - arena.x, position.Z - arena.z
	if math.sqrt(dx * dx + dz * dz) <= arena.radius then
		return Vector3.new(arena.x, 3, arena.z + arena.radius + 4)
	end
	return position
end

local function onDied(player: Player, state: State, c: CombatService.Combatant)
	local m = c.machine
	if m then
		SM.kill(m, os.clock())
		CombatService.sync(c)
	end
	local at = markerPosition(state, c.root)
	local lost = 0
	DataService.update(player, function(data)
		lost = ProfileSchema.die(data, at.X, at.Y, at.Z)
		return lost > 0
	end)
	if lost > 0 then
		Bridge.notify(player, { kind = "EssenceLost", message = `{lost} essence left where you fell`, amount = lost })
	end
	-- Held by the profile janitor: LoadCharacter clears the character janitor while this thread is still in it.
	state.janitor:Add(task.delay(Progression.RespawnDelay, spawnCharacter, player), nil, "respawn")
end

local function onCharacter(player: Player, character: Model)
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
	character:PivotTo(CFrame.new(spawnPoint(data.CurrentMonolith)))
	humanoid.MaxHealth = derived.maxHealth
	humanoid.Health = derived.maxHealth
	humanoid.UseJumpPower = true
	humanoid.JumpPower = Config.Move.jumpPower
	CollisionService.assign(character, CollisionService.Players, trove)
	WeaponBuilder.equip(character, data.Equipment.OffHand ~= nil)

	local c = CombatService.register(character, player)
	if not c then
		return
	end
	c.record = Validation.newRecord(root.Position, os.clock())
	c.reach = Hitbox.measureReach(character)
	c.damageMultiplier = derived.damageMultiplier
	CombatService.setPlayerCombatant(player, c)
	CombatService.giveMachine(c, derived.tier, derived.maxStamina)
	applyLoad(player)
	trove:Add(function()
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
	applyLoad(player)
	state.janitor:Add(player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end))
	state.janitor:Add(player.CharacterRemoving:Connect(function()
		state.character:Cleanup()
	end))
	if player.Character then
		state.janitor:Add(task.spawn(onCharacter, player, player.Character))
	else
		task.spawn(spawnCharacter, player)
	end
end

local function teardown(player: Player)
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
	local m, record = c.machine, c.record
	if not m or not record then
		return
	end
	local intent: SM.Intent = payload.intent
	local direction = Validation.direction(payload.dir)
	c.ack = math.max(c.ack, seq)

	-- A roll or slide needs something to push off from.
	if (intent == "Dodge" or intent == "Slide") and not Validation.groundBelow(c.model, c.humanoid, c.root) then
		c.rejected, c.dirty = true, true
		return
	end
	local now = os.clock()
	if SM.send(m, intent, direction, now) ~= "Executed" then
		c.dirty = true -- tell the client what we actually are
	end
end

local function changeEquipment(player: Player, change: (Types.ProfileData) -> (boolean, string?)): Types.RequestResult
	local c = CombatService.combatantOf(player)
	if not c or not c.machine or c.humanoid.Health <= 0 then
		return { ok = false, error = "Dead" }
	end
	if c.machine.state ~= "Idle" or inCombat(c) then
		return { ok = false, error = "InCombat" }
	end
	local reason: string? = "Unavailable"
	local applied = DataService.update(player, function(data)
		local ok, why = change(data)
		reason = why
		return ok
	end)
	if not applied then
		return { ok = false, error = reason }
	end
	applyLoad(player)
	return { ok = true }
end

---------------------------------------------------------------- rest, recovery, rewards

-- Called by MonolithService when a prompt fires.
function CharacterService.rest(player: Player, monolithId: string)
	local c = CombatService.combatantOf(player)
	local monolith = Progression.monolith(monolithId)
	if not c or not c.machine or c.humanoid.Health <= 0 or monolith.id ~= monolithId then
		return
	end
	local dx, dz = c.root.Position.X - monolith.x, c.root.Position.Z - monolith.z
	if math.sqrt(dx * dx + dz * dz) > Progression.RestRange then
		return
	end
	if inCombat(c) then
		Bridge.notify(player, { kind = "Denied", message = "Cannot rest while in combat" })
		return
	end
	DataService.update(player, function(data)
		data.CurrentMonolith = monolithId
		data.DiscoveredLocations["Monolith:" .. monolithId] = true
		return true
	end)
	c.humanoid.Health = c.humanoid.MaxHealth
	c.machine.stamina = c.machine.maxStamina
	c.dirty = true
	Bridge.notify(player, { kind = "Rested", message = `{monolith.title} kindled` })
end

local function recover(player: Player, root: BasePart)
	local data = DataService.peek(player)
	if not data or not data.DeathMarker.Exists then
		return
	end
	local at = data.DeathMarker.Position
	if (root.Position - Vector3.new(at[1], at[2], at[3])).Magnitude > Progression.RecoverRadius then
		return
	end
	local amount = 0
	DataService.update(player, function(draft)
		amount = ProfileSchema.recover(draft)
		return amount > 0
	end)
	if amount > 0 then
		Bridge.notify(player, { kind = "Recovered", message = `{amount} essence recovered`, amount = amount })
	end
end

local function reward(enemy: CombatService.Combatant, base: number)
	for player in enemy.contributors do
		local data = DataService.peek(player)
		if data then
			local amount = math.floor(base * Formulas.derive(data).essenceMultiplier)
			if DataService.update(player, function(draft)
				ProfileSchema.addEssence(draft, amount)
				return true
			end) then
				Bridge.notify(player, { kind = "Essence", message = `+{amount} essence`, amount = amount })
			end
		end
	end
	table.clear(enemy.contributors)
end

local function step(dt: number)
	sinceGround += dt
	local trackGround = sinceGround >= 0.25
	if trackGround then
		sinceGround = 0
	end
	for player, state in states do
		local character, humanoid, root = ownedRoot(player)
		if character and humanoid and root and humanoid.Health > 0 and CombatService.combatantOf(player) then
			if trackGround and Validation.groundBelow(character, humanoid, root) then
				state.safe = root.Position
			end
			recover(player, root)
		end
	end
end

---------------------------------------------------------------- lifecycle

function CharacterService.Init()
	Players.CharacterAutoLoads = false -- nobody spawns before their profile has loaded
end

function CharacterService.Start()
	janitor:Add(DataService.onLoaded(setup))
	janitor:Add(DataService.onReleasing(teardown))
	janitor:Add(Bridge.onAction(onAction))
	janitor:Add(RunService.Heartbeat:Connect(step))
	janitor:Add(Players.PlayerRemoving:Connect(teardown))
	CombatService.onDefeated(reward)
	Bridge.handleEquip(function(player, uid)
		return changeEquipment(player, function(data)
			return ProfileSchema.equip(data, uid)
		end)
	end)
	Bridge.handleUnequip(function(player, slot)
		return changeEquipment(player, function(data)
			return ProfileSchema.unequip(data, slot)
		end)
	end)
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
end

return CharacterService
