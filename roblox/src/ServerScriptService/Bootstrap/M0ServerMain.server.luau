--!strict
--[[
	M0ServerMain.server.luau
	Server entry point for Ozymandian M0 Technical Validation Prototype (T-01..T-07).
	Sets up Arena & Test Fixtures, InputContexts, R15 Greybox Rigs, Shared Simulation,
	Server Combat Resolver, Sweeper AI, Remote Security Validator, and Diagnostics.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

Players.CharacterAutoLoads = false

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local AimSource = require(ReplicatedStorage.Shared.Input.AimSource)
local InputFactory = require(ReplicatedStorage.Shared.Input.InputFactory)
local StateAttributes = require(ReplicatedStorage.Shared.Simulation.StateAttributes)
local PlayerSimulation = require(ReplicatedStorage.Shared.Simulation.PlayerSimulation)
local AnimationSync = require(ReplicatedStorage.Shared.Animation.AnimationSync)

local RigTemplates = require(ServerStorage.Templates.RigTemplates)
local M0Diagnostics = require(script.Parent.Parent.Diagnostics.M0Diagnostics)
local RemoteValidator = require(script.Parent.Parent.Security.RemoteValidator)
local SweeperAI = require(script.Parent.Parent.Systems.SweeperAI)
local ServerCombatResolver = require(script.Parent.Parent.Systems.ServerCombatResolver)

-- 1. Build Greybox M0 Arena, Wall Fixtures, Moving Targets, Sweeper, and Boss Lock-On Fixture
RigTemplates.buildArenaAndFixtures()

-- 2. Character spawn & cleanup
local spawnIndex = 0
local function getSpawnCFrame(): CFrame
	spawnIndex = (spawnIndex % 4) + 1
	local arena = workspace:FindFirstChild("M0_Arena")
	local pad = arena and arena:FindFirstChild("Spawn_" .. tostring(spawnIndex))
	if pad and pad:IsA("BasePart") then
		return pad.CFrame + Vector3.new(0, 3.2, 0)
	end
	return CFrame.new(0, 4, 24)
end

local function spawnPlayerCharacter(player: Player, weaponOverride: string?)
	local old = player.Character
	local weaponId = weaponOverride or "Sword"
	local atkSeq = 0
	if old then
		local oldRoot = old:FindFirstChild("HumanoidRootPart")
		if oldRoot and oldRoot:IsA("BasePart") and not weaponOverride then
			weaponId = (oldRoot:GetAttribute("OzWeapon") :: string) or "Sword"
		end
		-- Hit de-duplication is keyed on userId:AtkSeq, so the counter must never restart mid-session
		if oldRoot then
			atkSeq = (oldRoot:GetAttribute("OzAtkSeq") :: number) or 0
		end
		old:Destroy()
	end

	local rig = RigTemplates.buildPlayerRig(player.Name, weaponId, getSpawnCFrame())
	local root = rig:WaitForChild("HumanoidRootPart") :: BasePart
	StateAttributes.seedRoot(root, weaponId)
	root:SetAttribute("OzAtkSeq", atkSeq)

	rig.Parent = workspace
	player.Character = rig
	player.ReplicationFocus = root
end

local function onPlayerAdded(player: Player)
	InputFactory.buildForPlayer(player)
	spawnPlayerCharacter(player, "Sword")
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	if player.Character then
		player.Character:Destroy()
		player.Character = nil
	end
	RemoteValidator.clearPlayer(player)
	ServerCombatResolver.removePlayer(player.UserId)
	SweeperAI.onPlayerDisconnected()
end)

ServerCombatResolver.setRespawnCallback(function(player: Player)
	if player.Parent == Players then
		spawnPlayerCharacter(player, nil)
	end
end)

-- 3. Studio Test Fixture Actions (no reward/damage/progression endpoints)
RemoteValidator.Initialize(function(player: Player, actionName: string, _payload: any)
	local diagRemote = ReplicatedStorage.Remotes:FindFirstChild("M0DiagRemote") :: RemoteEvent?
	if actionName == "ToggleWeapon" then
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local cur = (root:GetAttribute("OzWeapon") :: string) or "Sword"
			local nextWeapon = if cur == "Sword" then "Maul" else "Sword"
			spawnPlayerCharacter(player, nextWeapon)
		end
	elseif actionName == "ResetSweeper" then
		SweeperAI.resetEncounter()
	elseif actionName == "RunUnitTests" then
		local report = M0Diagnostics.runUnitTests()
		if diagRemote then
			diagRemote:FireClient(player, { UnitTests = report })
		end
	elseif actionName == "SelfDamageTest" then
		-- Allows testing Waterskin healing / Stagger / Downed in single-player Studio test
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and root:GetAttribute("OzState") ~= "Dead" then
			local curHP = (root:GetAttribute("OzHP") :: number) or 100
			root:SetAttribute("OzHP", math.max(10, curHP - 30))
		end
	end
end)
AimSource.setRemoteProvider(RemoteValidator.getRemoteSample)

-- 4. Initialize Shared Fixed-Step Simulation & Server Hit Resolver
PlayerSimulation.setServerPostStepHook(function(dt: number)
	ServerCombatResolver.stepSimulation(dt)
end)
PlayerSimulation.Initialize()
AnimationSync.Initialize()

-- 5. Log initial Workspace Authority Audit
local wsAudit = M0Diagnostics.auditWorkspaceProperties()
print("[Ozymandian M0 Server] Initialized. Workspace audit:", wsAudit)
local unitReport = M0Diagnostics.runUnitTests()
print(string.format("[Ozymandian M0 Server] Boot Unit Tests: %d/%d passed", unitReport.PassedCount, unitReport.TotalCount))
