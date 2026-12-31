--!strict
--[[
	PredictedEffects.luau
	Client presentation for:
	  1. Reversible predicted contact sparks keyed by (atkSeq, enemyId) — withdrawn on rejection/rollback,
	     promoted once on server confirmation (T-03, T-05).
	  2. Outlined Sweeper telegraph ground cues + Fracture crack visuals (T-06, Performance and Mobile.md).
	Strictly read-only presentation; never authorizes damage or gameplay state.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local HitDetectionMath = require(ReplicatedStorage.Shared.Combat.HitDetectionMath)

local PredictedEffects = {}

type PendingVfx = {
	Part: Part,
	CreatedAt: number,
	AtkSeq: number,
	EnemyId: string,
}

local pendingByKey: { [string]: PendingVfx } = {}
local confirmedKeys: { [string]: number } = {}
local lastPredictedSeqSent: number = 0

local telegraphPart: Part? = nil
local telegraphLabel: BillboardGui? = nil

local function spawnSpark(pos: Vector3, color: Color3, size: number, duration: number): Part
	local p = Instance.new("Part")
	p.Name = "OzHitSpark"
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = Vector3.new(size, size, size)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = CFrame.new(pos)
	p.Parent = workspace

	task.delay(duration, function()
		if p.Parent then
			p:Destroy()
		end
	end)
	return p
end

local function withdrawPendingForSeq(atkSeq: number)
	for key, entry in pendingByKey do
		if entry.AtkSeq == atkSeq then
			if entry.Part.Parent then
				entry.Part:Destroy()
			end
			pendingByKey[key] = nil
		end
	end
end

local function ensureTelegraphRing(): (Part, BillboardGui)
	if telegraphPart and telegraphPart.Parent and telegraphLabel then
		return telegraphPart, telegraphLabel
	end

	local ring = Instance.new("Part")
	ring.Name = "SweeperTelegraphRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 165, 65)
	ring.Transparency = 0.65
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Size = Vector3.new(0.25, 16, 16)
	ring.Parent = workspace

	local bb = Instance.new("BillboardGui")
	bb.Name = "TelegraphCue"
	bb.Size = UDim2.fromOffset(160, 32)
	bb.StudsOffset = Vector3.new(0, 6.2, 0)
	bb.AlwaysOnTop = true

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(25, 20, 16)
	lbl.BackgroundTransparency = 0.3
	lbl.TextColor3 = Color3.fromRGB(255, 225, 150)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Text = ""
	lbl.Parent = bb

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 180, 75)
	stroke.Thickness = 1.5
	stroke.Parent = lbl

	telegraphPart = ring
	telegraphLabel = bb
	return ring, bb
end

function PredictedEffects.Initialize()
	local player = Players.LocalPlayer
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local feedbackRemote = remotes:WaitForChild("CombatFeedbackRemote") :: RemoteEvent

	feedbackRemote.OnClientEvent:Connect(function(msg: any)
		if type(msg) ~= "table" then
			return
		end
		if msg.Type == "HitConfirmed" then
			local key = tostring(msg.AttackerUserId) .. ":" .. tostring(msg.AtkSeq) .. ":" .. tostring(msg.EnemyId)
			if confirmedKeys[key] then
				return -- Never duplicate confirmed VFX
			end
			confirmedKeys[key] = os.clock()

			local localKey = tostring(msg.AtkSeq) .. ":" .. tostring(msg.EnemyId)
			local pending = pendingByKey[localKey]
			if pending then
				if pending.Part.Parent then
					pending.Part:Destroy()
				end
				pendingByKey[localKey] = nil
			end

			if typeof(msg.HitPos) == "Vector3" then
				local color = if msg.Critical
					then Color3.fromRGB(255, 235, 90)
					else Color3.fromRGB(255, 120, 55)
				local size = if msg.Critical then 3.2 else 1.8
				spawnSpark(msg.HitPos, color, size, 0.25)
			end
			if msg.Break and typeof(msg.HitPos) == "Vector3" then
				spawnSpark(msg.HitPos + Vector3.new(0, 1.5, 0), Color3.fromRGB(255, 245, 180), 4.5, 0.45)
			end
		elseif msg.Type == "HitRejected" then
			local localKey = tostring(msg.AtkSeq) .. ":" .. tostring(msg.EnemyId)
			local pending = pendingByKey[localKey]
			if pending then
				if pending.Part.Parent then
					pending.Part:Destroy()
				end
				pendingByKey[localKey] = nil
			end
		elseif msg.Type == "PlayerDamaged" then
			if typeof(msg.HitPos) == "Vector3" then
				local col = if msg.Outcome == "Blocked"
					then Color3.fromRGB(115, 195, 255)
					elseif msg.Outcome == "Dodged" then Color3.fromRGB(180, 255, 180)
					else Color3.fromRGB(235, 70, 70)
				spawnSpark(msg.HitPos + Vector3.new(0, 1.0, 0), col, 2.0, 0.22)
			end
		end
	end)

	RunService.RenderStepped:Connect(function(_dt: number)
		-- 1. Clean stale unconfirmed predicted sparks (> 0.35s)
		local now = os.clock()
		for key, entry in pendingByKey do
			if now - entry.CreatedAt > 0.35 then
				if entry.Part.Parent then
					entry.Part:Destroy()
				end
				pendingByKey[key] = nil
			end
		end

		for key, confirmedAt in confirmedKeys do
			if now - confirmedAt > 5 then
				confirmedKeys[key] = nil
			end
		end

		-- 2. Reversible local predicted contact spark on local AtkActive
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if char and root and root:IsA("BasePart") then
			local st = (root:GetAttribute("OzState") :: string) or "Free"
			local atkSeq = (root:GetAttribute("OzAtkSeq") :: number) or 0
			if st == "Stagger" or st == "Downed" or st == "Dead" then
				withdrawPendingForSeq(atkSeq)
			elseif st == "AtkActive" and atkSeq > lastPredictedSeqSent then
				local weaponId = ((root:GetAttribute("OzWeapon") :: any) or "Sword")
				local weapon = CombatConfig.Weapons[weaponId] or CombatConfig.Weapons.Sword
				local facing = (root:GetAttribute("OzFacing") :: Vector3) or root.CFrame.LookVector
				local enemiesFolder = workspace:FindFirstChild("M0_Enemies")
				if enemiesFolder then
					for _, enemy in enemiesFolder:GetChildren() do
						if enemy:IsA("Model") and enemy.PrimaryPart and enemy:GetAttribute("Dead") ~= true then
							local cap = if enemy.Name == "Sweeper_M0" then CombatConfig.TargetGeometry.Sweeper else CombatConfig.TargetGeometry.TestNpc
							local res = HitDetectionMath.evaluateSweptArc({
								AttackerPosStart = root.Position,
								AttackerPosEnd = root.Position,
								FacingDir = facing,
								ReachStuds = weapon.ReachStuds,
								ArcDeg = weapon.ArcDeg,
								TargetPosStart = enemy.PrimaryPart.Position,
								TargetPosEnd = enemy.PrimaryPart.Position,
								TargetCapsule = cap,
								Substeps = 1,
							})
							if res.Hit then
								local enemyId = (enemy:GetAttribute("EnemyId") :: string) or enemy.Name
								local localKey = tostring(atkSeq) .. ":" .. enemyId
								if not pendingByKey[localKey] then
									local spark = spawnSpark(res.ClosestPointOnTarget, Color3.fromRGB(220, 220, 220), 1.1, 0.35)
									pendingByKey[localKey] = {
										Part = spark,
										CreatedAt = now,
										AtkSeq = atkSeq,
										EnemyId = enemyId,
									}
								end
							end
						end
					end
				end
				lastPredictedSeqSent = atkSeq
			end
		end

		-- 3. Render Sweeper replicated telegraph & Fracture visual cracks
		local enemiesFolder = workspace:FindFirstChild("M0_Enemies")
		local sweeper = enemiesFolder and enemiesFolder:FindFirstChild("Sweeper_M0")
		if sweeper and sweeper:IsA("Model") and sweeper.PrimaryPart then
			local ring, bb = ensureTelegraphRing()
			local phase = (sweeper:GetAttribute("SweeperPhase") :: string) or "Idle"
			local sRoot = sweeper.PrimaryPart
			local torso = sweeper:FindFirstChild("StoneTorso")

			-- Fracture crack tint/color shift on StoneTorso
			if torso and torso:IsA("BasePart") then
				local frac = (sweeper:GetAttribute("Fracture") :: number) or 0
				local maxFrac = math.max(1, (sweeper:GetAttribute("MaxFracture") :: number) or 60)
				local ratio = math.clamp(frac / maxFrac, 0, 1)
				torso.Color = Color3.fromRGB(150, 130, 105):Lerp(Color3.fromRGB(235, 175, 85), ratio)
			end

			bb.Adornee = sRoot
			bb.Parent = player:FindFirstChildOfClass("PlayerGui")
			local lbl = bb:FindFirstChild("Label") :: TextLabel?

			local reach = CombatConfig.Sweeper.ReachStuds * 2
			if phase == "Windup" then
				ring.Transparency = 0.45
				ring.Color = Color3.fromRGB(255, 175, 65)
				ring.Size = Vector3.new(0.25, reach, reach)
				ring.CFrame = CFrame.new(sRoot.Position.X, 0.2, sRoot.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
				if lbl then
					lbl.Text = "!! SWEEP WINDUP !!"
				end
				bb.Enabled = true
			elseif phase == "Active" then
				ring.Transparency = 0.15
				ring.Color = Color3.fromRGB(255, 75, 55)
				ring.Size = Vector3.new(0.35, reach, reach)
				ring.CFrame = CFrame.new(sRoot.Position.X, 0.25, sRoot.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
				if lbl then
					lbl.Text = ">> SWEEP ACTIVE <<"
				end
				bb.Enabled = true
			elseif phase == "Kneel" then
				ring.Transparency = 0.35
				ring.Color = Color3.fromRGB(255, 240, 120)
				ring.Size = Vector3.new(0.25, 10, 10)
				ring.CFrame = CFrame.new(sRoot.Position.X, 0.2, sRoot.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
				if lbl then
					lbl.Text = "[ KNEEL - HEAVY CRIT ]"
				end
				bb.Enabled = true
			else
				ring.Transparency = 1.0
				bb.Enabled = false
			end
		end
	end)
end

return PredictedEffects
