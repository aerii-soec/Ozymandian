--!strict
-- KHEM-RA, the Boundless Sentry: half a stone colossus, dragging itself on with a broken greatsword.
-- The first skill check. Every blow is slow, marked on the ground and leaves a long opening.
local Server = script.Parent.Parent.Parent
local AI = Server.AI
local BossBase = require(AI.BossBase)
local Types = require(AI.BossTypes)
local Rig = require(AI.VoxelRig)

type Boss = Types.Boss

local STONE = Color3.fromRGB(176, 140, 96)
local DARK = Color3.fromRGB(112, 88, 66)
local LIGHT = Color3.fromRGB(208, 180, 134)
local BRONZE = Color3.fromRGB(150, 104, 52)
local CLOTH = Color3.fromRGB(62, 42, 34)
local IRON = Color3.fromRGB(82, 66, 54)
local GLOW = Color3.fromRGB(255, 186, 66)

local SWEEP_REACH = 29
local CLEAVE_REACH = 34
local SLAM_RADIUS = 13
local GEYSER_RADIUS = 5
local GEYSER_WARNING = 1.2
local STORM_RADIUS = 38
local STORM_SHRINK = 6

local v = Vector3.new

local function build(home: CFrame, health: number): Rig.Rig
	local box, ball, limb, detail = Rig.box, Rig.ball, Rig.limb, Rig.detail

	local stone, bronze, cloth = Enum.Material.Sandstone, Enum.Material.Metal, Enum.Material.Fabric
	local blade: { Rig.Detail } = {}
	local along = CFrame.lookAt(v(11, 8, -9), v(21, 3.25, -22.6))
	local function slab(size: Vector3, x: number, y: number, z: number, color: Color3)
		table.insert(blade, detail(size, along * CFrame.new(x, y, z), color, stone))
	end
	slab(v(1.6, 5.5, 17), 0, 0, -10, IRON)
	slab(v(1.25, 0.58, 17.2), 0, -2.65, -10, DARK)
	slab(v(1.45, 3.5, 2.4), 0, 0.88, -19.6, IRON)
	slab(v(1.35, 1.9, 1.2), 0, -1.82, -19, IRON)
	slab(v(2.4, 8.2, 1.3), 0, 0, -1.5, BRONZE)
	slab(v(2.7, 3, 2), 0, 0, -1, DARK)
	slab(v(1.35, 1.35, 6), 0, 0, 2, CLOTH)
	-- Lightning seams on both broad faces of the broken slab.
	for _, side in { -1, 1 } do
		for i = 0, 3 do
			local z = -4 - i * 4.15
			local slope = if i % 2 == 0 then 1 else -1
			local function point(y: number, offset: number): Vector3
				return along:PointToWorldSpace(v(side * 0.81, y, z + offset * slope))
			end
			local joint = point(0.25, 0.6)
			for _, pair in { {point(2.72, -1), joint}, {joint, point(-0.6, 0)},
				{point(-0.6, 0), point(-2.7, 1.1)}, {joint, point(1, 1.65)} } do
				table.insert(blade, Rig.strip(pair[1], pair[2], 0.105, 0.105, GLOW, Enum.Material.Neon))
			end
		end
	end

	local face: { Rig.Detail } = {}
	local plates: { Rig.Detail } = {}
	local function plate(list: { Rig.Detail }, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?)
		table.insert(list, detail(size, frame, color, material or stone))
	end
	-- A broken ring of upright stone teeth with an inset solar seal.
	for i = 0, 9 do
		local yaw = (i + 0.5) * math.pi / 5
		local band = CFrame.new(0, 23.25, -3.6) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -3.55)
		local height = 3 + ((i * 5) % 4) * 0.55
		plate(face, v(2.42, 1.45, 0.84), band, BRONZE, bronze)
		plate(face, v(0.94, height, 1.04), band * CFrame.Angles(-0.11, 0, 0) * CFrame.new(0, height/2 + 0.46, 0), DARK)
		plate(face, v(1.05, 0.26, 1.15), band * CFrame.new(0, 1.45, -0.15), BRONZE, bronze)
	end
	local seal = CFrame.new(0, 23.35, -7.55) * CFrame.Angles(0, 0, math.pi/4)
	plate(face, v(1.7, 1.7, 0.52), seal, IRON)
	plate(face, v(1.18, 1.18, 0.55), seal * CFrame.new(0, 0, -0.15), BRONZE, bronze)
	plate(face, v(0.78, 3.5, 0.7), CFrame.new(0, 20.8, -6.99), DARK)
	plate(face, v(2.24, 1, 0.7), CFrame.new(0, 18.52, -6.85), DARK)
	for _, sign in { -1, 1 } do
		local eye = CFrame.new(sign * 1.52, 21.65, -7) * CFrame.Angles(0, 0, sign * 0.29)
		plate(face, v(2.6, 1.3, 0.54), eye, CLOTH)
		plate(face, v(1.73, 0.49, 0.3), eye * CFrame.new(0, 0, -0.31), GLOW, Enum.Material.Neon)
		plate(face, v(1.55, 2.9, 0.9), CFrame.new(sign*2.06, 19.63, -6.8), DARK)
		plate(face, v(0.13, 2.46, 0.25), CFrame.new(sign*1.17, 19.61, -7.18), GLOW, Enum.Material.Neon)
		plate(face, v(0.91, 4.38, 3), CFrame.new(sign*3.04, 20.6, -4.95), BRONZE, bronze)
		-- A cracked cuirass and layers of cloth hanging over the leading edge.
		local breast = CFrame.new(sign*3.5, 12.6, -4.85) * CFrame.Angles(0, -sign*0.17, sign*0.16)
		plate(plates, v(6.76, 5.1, 1.92), breast, STONE)
		plate(plates, v(6.83, 0.37, 2), breast * CFrame.new(0, 2.18, 0), LIGHT)
		for j = 0, 2 do
			plate(plates, v(4.15 - j*0.55, 1.27, 1.8), CFrame.new(sign*(2.14-j*0.26), 9-j*1.42, -4.16+j*0.58)
				* CFrame.Angles(0, 0, sign*0.19), if j == 1 then DARK else STONE)
		end
		plate(plates, v(2.75, 1.15, 8.2), CFrame.new(sign*8, 17.37, -0.32), CLOTH, cloth)
		for j = 0, 4 do
			local x = sign*(6.9+j*0.58)
			local length = 7 + ((j*3 + sign) % 5) * 1.5
			plate(plates, v(0.78, length, 0.55), CFrame.new(x, 17.65-length/2, -4.7+0.16*j)
				* CFrame.Angles(-0.07, 0, sign*0.05), if j%2 == 1 then IRON else CLOTH, cloth)
		end
	end
	local crack = { v(0,15,-6.4), v(0.32,13.4,-6.5), v(-0.18,12.5,-6.45), v(0.24,10,-6.2), v(0,9,-5.1), v(0.2,7,-4.6) }
	for j = 2, #crack do
		table.insert(plates, Rig.strip(crack[j-1], crack[j], 0.15, 0.15, GLOW, Enum.Material.Neon))
	end
	local fingers: { Rig.Detail } = {}
	for j = 0, 3 do
		local x = -14.58 + j*1.74
		local reach = -14.3 - math.sin(j)*1.1
		plate(fingers, v(1.51, 1.9, 4.4), CFrame.new(x, 2.72, reach+1.7) * CFrame.Angles(-0.24, 0, 0), STONE)
		plate(fingers, v(1.46, 2.6, 1.8), CFrame.new(x, 1.21, reach-0.68), LIGHT)
	end
	local specs: { Rig.BoneSpec } = {
		{
			name = "Base", pivot = v(0, 1, 0), details = {},
			solids = {
				ball(v(0, 0.5, 1), v(20, 5, 16), DARK), -- drift of sand and rubble
				box(v(0, 3.5, 0), v(9, 4, 6), DARK), -- broken waist
				box(v(-3, 1.5, 6), v(4, 3, 4), STONE),
				box(v(5, 1, 7), v(3, 2, 3), LIGHT),
				limb(v(1, 4, 3), v(3, 0.5, 11), 1.2, 0.6, BRONZE), -- torn spine
			},
		},
		{
			name = "Torso", pivot = v(0, 5, 0),
			solids = {
				box(v(0, 7, 0), v(9, 5, 7), STONE),
				ball(v(0, 12, 0), v(17, 11, 10), STONE),
				box(v(0, 16, 0), v(13, 2, 8), BRONZE), -- broad collar
				box(v(0, 16, -3.5), v(9, 2, 2), DARK),
				ball(v(-8.5, 14.5, 0), v(7, 6, 7), LIGHT),
				ball(v(8.5, 14.5, 0), v(7, 6, 7), LIGHT),
				box(v(0, 11, -4.5), v(5, 5, 1.5), BRONZE),
				box(v(0, 10, 4.5), v(3, 10, 2), DARK),
			},
			details = plates,
		},
		{
			name = "Head", pivot = v(0, 17, -1), details = face,
			solids = {
				box(v(0, 18, -1.8), v(4, 4, 5), DARK),
				box(v(0, 21, -3.6), v(6.2, 6.1, 5.9), IRON),
			},
		},
		{
			name = "ArmL", pivot = v(-9.5, 14, 0), details = fingers,
			solids = {
				limb(v(-10, 14, 0), v(-13.5, 8, -2), 2.4, 2, STONE),
				ball(v(-13.5, 8, -2), v(4.5, 4.5, 4.5), DARK),
				limb(v(-13.5, 8, -2), v(-12, 2.5, -9), 2.2, 2.8, STONE),
				limb(v(-12.8, 5.5, -5), v(-12.4, 4, -7), 3, 3, BRONZE),
				box(v(-12, 2, -11), v(6, 4, 5), LIGHT), -- the hand it drags itself with
			},
		},
		{
			name = "ArmR", pivot = v(9.5, 14, 0), details = blade,
			solids = {
				limb(v(10, 14, 0), v(13.5, 10, -2), 2.4, 2, STONE),
				ball(v(13.5, 10, -2), v(4.5, 4.5, 4.5), DARK),
				limb(v(13.5, 10, -2), v(11, 8, -8), 2.2, 2.6, STONE),
				limb(v(12.6, 9.2, -4), v(11.8, 8.6, -6), 2.9, 2.9, BRONZE),
				box(v(11, 8, -9), v(4, 4, 3.5), LIGHT),
			},
		},
	}
	for _, arm in { specs[4], specs[5] } do
		local sign = if arm.name == "ArmL" then -1 else 1
		for j = 0, 2 do
			local band = CFrame.new(sign*(10.7+j*1.3), 15.1-j*1.65, -0.73-j*0.51) * CFrame.Angles(0.25, 0, sign*0.65)
			plate(arm.details, v(6.3-j*0.42, 1.9, 6.6-j*0.5), band, if j == 1 then DARK else STONE)
		end
	end
	return Rig.build("KHEM-RA", home, 1.4, v(0, 4, -5), specs, health)
end

---------------------------------------------------------------- posing

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- 0 while resting, rising through the wind-up, snapping to 1 at the blow, easing back after it.
local function swing(elapsed: number, windup: number): (number, number)
	local raise = ease(elapsed / (windup * 0.8))
	local fall = ease((elapsed - (windup - 0.2)) / 0.2)
	local settle = 1 - ease((elapsed - windup - 0.8) / 0.7)
	return raise * settle, fall * settle
end

local function windupOf(boss: Boss, name: string): number
	if name == "Sweep" then
		return if boss.machine.index == 1 then 1.5 else 1.2
	elseif name == "Cleave" then
		return 1.4
	end
	return 1.3
end

local function pose(boss: Boss, now: number): { [string]: CFrame }
	local breathe = math.sin(now * 1.3)
	local poses: { [string]: CFrame } = {
		Torso = CFrame.Angles(breathe * 0.02, 0, 0),
		Head = CFrame.new(0, breathe * 0.15, 0) * CFrame.Angles(-0.16, -0.06, 0.09),
	}
	if boss.state == "Dormant" then
		poses.Head = CFrame.new(0, -1, -0.5) * CFrame.Angles(-0.45, 0, 0)
		poses.Torso = CFrame.Angles(-0.08, 0, 0)
	elseif boss.state == "Intro" then
		local u=(now-boss.since)/(boss.memory.length or 30)
		local t=ease((u-.27)/.39)
		poses.Torso=CFrame.new(0,-4*(1-t),-1.4*(1-t))*CFrame.Angles(-.5*(1-t),-.13*(1-t),0)
		poses.ArmL=CFrame.Angles(.88*(1-t),0,-.22)
		poses.Head = CFrame.Angles(-0.45 + 0.29 * t, -0.06 * t, 0.09 * t)
		poses.ArmR = CFrame.Angles(1.2 * ease((u-.45)/.18) * (1-ease((u-.78)/.2)), 0, 0)
	elseif boss.state == "Transition" then
		local roar = math.sin(math.clamp((now - boss.since) / (boss.memory.length or 10), 0, 1) * math.pi)
		poses.Head = CFrame.Angles(0.5 * roar, math.sin(now * 25) * 0.05 * roar, 0)
		poses.ArmL = CFrame.Angles(0.7 * roar, 0, -0.7 * roar)
		poses.ArmR = CFrame.Angles(0.7 * roar, 0, 0.7 * roar)
	elseif boss.state == "Dying" then
		local fall=ease((now-boss.since)/2.7)
		poses.Head=CFrame.Angles(-.8*fall,0,.2*fall)
		poses.Torso=CFrame.Angles(-.56*fall,0,0)
		poses.ArmR=CFrame.Angles(-.5*fall,0,.35*fall)
	elseif boss.state == "Staggered" then
		poses.Torso = CFrame.new(0, -1.5, -1) * CFrame.Angles(-0.3, 0, 0)
		poses.Head = CFrame.new(0, -3, -4) * CFrame.Angles(-0.5, 0, 0)
		poses.ArmR = CFrame.Angles(-0.25, -0.2, 0)
	end
	local cast = boss.cast
	if not cast then
		if boss.memory.moving then
			local drag = math.sin(now * 2.2)
			poses.ArmL = CFrame.Angles(math.max(0, drag) * 0.4, 0, 0)
			poses.Torso = CFrame.Angles(-math.max(0, drag) * 0.08, 0, drag * 0.03)
		end
		return poses
	end
	local elapsed = now - cast.since
	local name = cast.move.name
	if name == "Sweep" then
		local raise, fall = swing(elapsed, windupOf(boss, name))
		poses.ArmR = CFrame.Angles(0, -1.5 * raise + 3.4 * fall, 0) * CFrame.Angles(0.15 * raise - 0.35 * fall, 0, 0)
		poses.Torso = CFrame.Angles(0, -0.35 * raise + 0.7 * fall, 0)
	elseif name == "Cleave" then
		local raise, fall = swing(elapsed, 1.4)
		poses.ArmR = CFrame.Angles(2.1 * raise - 2.35 * fall, 0.4 * raise, 0)
		poses.Head = CFrame.Angles(0.2 * raise - 0.4 * fall, 0, 0)
	elseif name == "Slam" or name == "DoubleSlam" then
		local t = if name == "DoubleSlam" and elapsed > 2 then elapsed - 1.4 else elapsed
		local raise, fall = swing(t, 1.3)
		local arms = 2 * raise - 2.25 * fall
		poses.ArmL = CFrame.Angles(arms, 0, -0.2 * raise)
		poses.ArmR = CFrame.Angles(arms, 0, 0.2 * raise)
		poses.Torso = CFrame.Angles(0.2 * raise - 0.45 * fall, 0, 0)
		poses.Head = CFrame.new(0, -2 * fall, -2 * fall)
	elseif name == "CrawlCharge" then
		local lean = ease(elapsed / 0.9) * (1 - ease((elapsed - 2.6) / 0.6))
		local claw = if elapsed > 1.1 and elapsed < 2.4 then math.sin(elapsed * 14) else 0
		poses.Torso = CFrame.new(0, -2 * lean, -2 * lean) * CFrame.Angles(-0.45 * lean, 0, 0)
		poses.Head = CFrame.new(0, -4 * lean, -6 * lean)
		poses.ArmL = CFrame.Angles(0.9 * lean + claw * 0.4, 0, 0)
		poses.ArmR = CFrame.Angles(-0.2 * lean - claw * 0.3, -0.7 * lean, 0)
	end
	return poses
end

---------------------------------------------------------------- moves

local function geysers(boss: Boss, origin: Vector3, ringRadius: number, count: number, turn: number)
	local points: { Vector3 } = {}
	for i = 1, count do
		local angle = i / count * math.pi * 2 + turn
		local point = origin + Vector3.new(math.cos(angle), 0, math.sin(angle)) * ringRadius
		if (point - boss.arena.center).Magnitude < boss.arena.radius - 2 then
			table.insert(points, point)
		end
	end
	-- glowing cracks first, then the eruption
	BossBase.show(boss, { kind = "Geyser", points = points, radius = GEYSER_RADIUS, duration = GEYSER_WARNING })
	BossBase.after(boss, GEYSER_WARNING, function()
		local once: { [Model]: boolean } = {}
		for _, point in points do
			BossBase.strike(boss, { kind = "Circle", origin = point, radius = GEYSER_RADIUS }, { damage = 22, poise = 30, unblockable = true }, once)
		end
	end)
end

local function track(boss: Boss, target: Vector3, dt: number)
	BossBase.face(boss, target, dt * 2.5)
end

-- The wind-up follows the target for its first half, then commits: that is the tell.
local function tracking(until_: number): (Boss, number, number) -> ()
	return function(boss, elapsed, dt)
		if elapsed < until_ then
			local target = BossBase.nearest(boss)
			if target then
				track(boss, target.root.Position, dt)
			end
		end
	end
end

local function sweepMove(windup: number): Types.Move
	return {
		name = "Sweep", cooldown = 2, weight = 5, minRange = 0, maxRange = SWEEP_REACH + 2, duration = windup + 1.7,
		start = function(boss)
			BossBase.after(boss, windup * 0.5, function()
				BossBase.show(boss, {
					kind = "Arc", position = boss.position, cframe = CFrame.lookAt(boss.position, boss.position + boss.facing),
					radius = SWEEP_REACH, angle = 180, duration = windup * 0.5,
				})
			end)
			BossBase.after(boss, windup, function()
				BossBase.strike(boss, { kind = "Arc", origin = boss.position, radius = SWEEP_REACH, forward = boss.facing, angle = 180 },
					{ damage = 34, poise = 60 })
				boss.arena.smash(boss.position + boss.facing * 18, 10)
			end)
		end,
		tick = tracking(windup * 0.5),
	}
end

local cleave: Types.Move = {
	name = "Cleave", cooldown = 5, weight = 3, minRange = 12, maxRange = CLEAVE_REACH, duration = 3.4,
	start = function(boss)
		BossBase.after(boss, 0.8, function()
			local finish = boss.position + boss.facing * CLEAVE_REACH
			BossBase.show(boss, { kind = "Line", position = boss.position, points = { boss.position, finish }, width = 8, duration = 0.6 })
		end)
		BossBase.after(boss, 1.4, function()
			local finish = boss.position + boss.facing * CLEAVE_REACH
			BossBase.strike(boss, { kind = "Line", origin = boss.position, finish = finish, radius = 4 }, { damage = 42, poise = 70 })
			for i = 1, 4 do
				boss.arena.smash(boss.position + boss.facing * (i * 8), 5)
			end
			BossBase.show(boss, { kind = "Slam", position = finish, radius = 6 })
		end)
	end,
	tick = tracking(0.8),
}

local function slam(boss: Boss, turn: number)
	BossBase.show(boss, { kind = "Circle", position = boss.position, radius = SLAM_RADIUS, duration = 1.3 })
	BossBase.after(boss, 1.3, function()
		BossBase.strike(boss, { kind = "Circle", origin = boss.position, radius = SLAM_RADIUS }, { damage = 30, poise = 80, unblockable = true })
		BossBase.show(boss, { kind = "Slam", position = boss.position, radius = SLAM_RADIUS })
		boss.arena.smash(boss.position, SLAM_RADIUS + 4)
		geysers(boss, boss.position, 21, 8, turn)
		BossBase.after(boss, 0.6, function()
			geysers(boss, boss.position, 33, 10, turn + 0.31)
		end)
	end)
end

local slamMove: Types.Move = {
	name = "Slam", cooldown = 7, weight = 3, minRange = 0, maxRange = 36, duration = 4.4,
	start = function(boss)
		slam(boss, math.random() * math.pi)
	end,
}

local doubleSlam: Types.Move = {
	name = "DoubleSlam", cooldown = 10, weight = 3, minRange = 0, maxRange = 36, duration = 5.8,
	start = function(boss)
		local turn = math.random() * math.pi
		slam(boss, turn)
		BossBase.after(boss, 1.4, function()
			slam(boss, turn + math.pi / 8) -- the second ring fills the gaps of the first
		end)
	end,
}

local crawlCharge: Types.Move = {
	name = "CrawlCharge", cooldown = 9, weight = 4, minRange = 16, maxRange = 90, duration = 3.8,
	start = function(boss)
		boss.memory.charged = {}
		BossBase.after(boss, 0.5, function()
			local finish = BossBase.contain(boss, boss.position + boss.facing * 44, 10)
			boss.memory.from, boss.memory.to = boss.position, finish
			BossBase.show(boss, { kind = "Line", position = boss.position, points = { boss.position, finish }, width = 14, duration = 0.6 })
		end)
	end,
	tick = function(boss, elapsed, dt)
		if elapsed < 0.5 then
			local target = BossBase.nearest(boss)
			if target then
				BossBase.face(boss, target.root.Position, dt * 5)
			end
		elseif elapsed >= 1.1 and boss.memory.from and boss.memory.to then
			local t = math.clamp((elapsed - 1.1) / 1.3, 0, 1)
			boss.position = (boss.memory.from :: Vector3):Lerp(boss.memory.to :: Vector3, t)
			if t < 1 then
				BossBase.strike(boss, { kind = "Circle", origin = boss.position + boss.facing * 7, radius = 8 },
					{ damage = 36, poise = 90, unblockable = true }, boss.memory.charged)
				boss.arena.smash(boss.position, 10)
			end
		end
	end,
}

---------------------------------------------------------------- phases and script

local function idle(boss: Boss, now: number, dt: number)
	local target, distance = BossBase.nearest(boss)
	boss.memory.moving = false
	if not target then
		return
	end
	BossBase.face(boss, target.root.Position, dt * 1.8)
	if distance > 18 then
		-- it hauls itself forward in lurches
		local lurch = 0.25 + math.max(0, math.sin(now * 2.2)) * 1.4
		BossBase.moveToward(boss, target.root.Position, (if boss.machine.index == 1 then 7 else 10) * lurch, dt)
		boss.memory.moving = true
	end
end

local function stormRadius(boss: Boss, now: number): number
	local since = boss.memory.storm :: number?
	if not since then
		return boss.arena.radius
	end
	local t = math.clamp((now - since) / STORM_SHRINK, 0, 1)
	return boss.arena.radius + (STORM_RADIUS - boss.arena.radius) * t
end

local function ambient(boss: Boss, now: number, _dt: number)
	if not boss.memory.storm then
		return
	end
	if now >= (boss.memory.stormTick or 0) then
		boss.memory.stormTick = now + 0.8
		BossBase.strike(boss, { kind = "Outside", origin = boss.arena.center, radius = stormRadius(boss, now) },
			{ damage = 7, poise = 0, unblockable = true })
		BossBase.show(boss, { kind = "Storm", position = boss.arena.center, radius = stormRadius(boss, now), length = boss.arena.radius })
	end
end

local phaseOne: Types.Phase = { threshold = 1, gap = 1.3, moveset = { sweepMove(1.5), cleave, slamMove } }
local phaseTwo: Types.Phase = {
	threshold = 0.6, gap = 0.8, moveset = { sweepMove(1.2), cleave, doubleSlam, crawlCharge },
	onEnter = function(boss)
		boss.memory.storm = os.clock() + BossBase.TransitionSeconds -- Boundless Wrath
		BossBase.show(boss, { kind = "Storm", position = boss.arena.center, radius = STORM_RADIUS, length = boss.arena.radius })
	end,
}

local KhemRa: Types.Script = {
	id = "khem_ra",
	phases = { phaseOne, phaseTwo },
	build = build,
	idle = idle,
	pose = pose,
	ambient = ambient,
}

return KhemRa
