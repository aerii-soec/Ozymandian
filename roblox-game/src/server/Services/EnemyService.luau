--!strict
-- Populates the world with EnemyBase instances (training dummies and streamed encounters) and drives them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Progression = require(Shared.Config.ProgressionConfig)
local Hostile=require(script.Parent.Parent.AI.HostileController)
local Janitor = require(Shared.Util.Janitor)
local CombatService = require(script.Parent.CombatService)
local EnemyBase = require(script.Parent.EnemyBase)

local janitor = Janitor.new()
local EnemyService = {}

function EnemyService.Start()
	local spawnPad = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	local origin = if spawnPad then spawnPad.Position else Vector3.zero

	local function dummy(name: string, offset: Vector3, color: Color3, aggressive: boolean)
		EnemyBase.new({
			name = name, position = origin + offset, color = color, mobile = false, aggressive = aggressive,
			autoRespawn = true, reward = Progression.Reward.dummy, damage = 14, poise = 34,
		})
	end
	dummy("Straw Sentinel", Vector3.new(-9, 0, -20), Color3.fromRGB(190, 160, 110), false)
	dummy("Ashen Duelist", Vector3.new(11, 0, -24), Color3.fromRGB(150, 60, 45), true)

	janitor:Add(CombatService.onDamaged(Hostile.provoke))
	janitor:Add(CombatService.onDamaged(EnemyBase.provoke))
	janitor:Add(RunService.Heartbeat:Connect(EnemyBase.step))
	janitor:Add(EnemyBase.destroyAll)
end

function EnemyService.Destroy()
	janitor:Cleanup()
end

return EnemyService
