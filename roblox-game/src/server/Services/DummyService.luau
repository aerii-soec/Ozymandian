--!strict
-- The two training dummies from the FIX place, now driven through CombatService.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Hitbox = require(Shared.Combat.HitboxService)
local WeaponBuilder = require(Shared.Assets.WeaponBuilder)
local Progression = require(Shared.Config.ProgressionConfig)
local Janitor = require(Shared.Util.Janitor)
local CombatService = require(script.Parent.CombatService)
local CollisionService = require(script.Parent.CollisionService)

local DummyService = {}
local origin = Vector3.zero

local function spawnDummy(name: string, position: Vector3, color: Color3, aggressive: boolean)
	local ground = workspace:Raycast(position + Vector3.new(0, 50, 0), Vector3.new(0, -200, 0))
	local y = if ground then ground.Position.Y else 0
	local home = CFrame.new(position.X, y + 3, position.Z) * CFrame.Angles(0, math.pi, 0)
	local model = WeaponBuilder.buildDummy(name, home, color)
	model.Parent = workspace
	local c = CombatService.register(model, nil)
	if not c then
		return
	end
	CombatService.giveMachine(c)

	local janitor = Janitor.new()
	janitor:LinkToInstance(model)
	CollisionService.assign(model, CollisionService.Enemies, janitor)
	janitor:Add(c.humanoid.Died:Connect(function()
		CombatService.defeated(c, Progression.Reward.dummy)
		task.delay(3, function()
			CombatService.unregister(model)
			janitor:Destroy()
			model:Destroy()
			spawnDummy(name, position, color, aggressive)
		end)
	end))

	if not aggressive then
		return
	end
	janitor:Add(task.spawn(function()
		while model.Parent and c.humanoid.Health > 0 do
			task.wait(2.2)
			local m = c.machine
			if not m or m.state ~= "Idle" then
				continue
			end
			local target: CombatService.Combatant? = nil
			for _, other in CombatService.alivePlayers() do
				if (other.root.Position - c.root.Position).Magnitude < 10 then
					target = other
				end
			end
			if not target then
				continue
			end
			local look = (target.root.Position - c.root.Position) * Vector3.new(1, 0, 1)
			if look.Magnitude < 0.1 then
				continue
			end
			c.root.CFrame = CFrame.lookAt(c.root.Position, c.root.Position + look)
			local seq = m.seq
			CombatService.emit("Telegraph", c.root.Position + Vector3.new(0, 3.5, 0), model, model, 0.7)
			task.wait(0.7)
			if m.seq ~= seq or c.humanoid.Health <= 0 then
				continue -- interrupted by stagger or death
			end
			for _, other in CombatService.alivePlayers() do
				if (other.root.Position - c.root.Position).Magnitude <= 8 and Hitbox.isFacing(c.root, other.root.Position, 110) then
					CombatService.dealDamage(c, other, { damage = 14, poise = 34, guard = 20, unblockable = false, unparryable = false }, false)
					if (m.state :: string) == "Staggered" then
						break -- parried
					end
				end
			end
		end
	end))
end

function DummyService.Init()
	local spawnPad = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	origin = if spawnPad then spawnPad.Position else Vector3.zero
end

function DummyService.Start()
	spawnDummy("Straw Sentinel", origin + Vector3.new(-9, 0, -20), Color3.fromRGB(190, 160, 110), false)
	spawnDummy("Ashen Duelist", origin + Vector3.new(11, 0, -24), Color3.fromRGB(150, 60, 45), true)
end

return DummyService
