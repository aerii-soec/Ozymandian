--!strict
-- ANKH-VOR, Scourge of the Dune-Sea: a many-winged vulture chimera. It owns the sky but must come
-- down to kill, and every time it lands it stays a moment too long.
local CollectionService = game:GetService("CollectionService")

local Server = script.Parent.Parent.Parent
local AI = Server.AI
local BossBase = require(AI.BossBase)
local Types = require(AI.BossTypes)
local Rig = require(AI.VoxelRig)

type Boss = Types.Boss

local FEATHER = Color3.fromRGB(90, 52, 45)
local FEATHER_DARK = Color3.fromRGB(46, 28, 27)
local FEATHER_EDGE = Color3.fromRGB(162, 74, 44)
local HIDE = Color3.fromRGB(106, 49, 39)
local BONE = Color3.fromRGB(216, 202, 168)
local GOLD = Color3.fromRGB(196, 150, 60)
local GLOW = Color3.fromRGB(255, 181, 49)

local DIVES = 3
local DIVE_EVERY = 2.2
local DIVE_RADIUS = 9
local SKY = 30
local FEATHER_SPEED = 55
local VORTEX_RADIUS = 5
local SCREECH_RANGE = 70
local LAG_SECONDS = 2.2

local v = Vector3.new

-- `side` is -1 or 1; `span` scales the whole wing; `drop` angles it toward the ground.
local function wing(name: string, side: number, root: Vector3, span: number, drop: number): Rig.BoneSpec
	local function out(x: number, y: number, z: number): Vector3
		return root + v(side * x * span, (y - x * drop) * span, z * span)
	end
	local details: { Rig.Detail } = {}
	local elbow = out(9, 7.7, -1.6)
	local tip = out(20, 3.6, 0.3)
	local solids = {
		Rig.limb(root, elbow, 1.6, 1.2, FEATHER_DARK),
		Rig.limb(elbow, tip, 1.2, 0.65, HIDE),
	}
	local cloth, metal = Enum.Material.Fabric, Enum.Material.Metal
	-- A curved leading edge and overlapping rows of flight feathers. All
	-- three layers follow the existing wing bone, including during dives.
	for i = 0, 12 do
		local x = 1.5 + i * 1.48
		local y = if x < 9 then x * 0.85 else 7.7 - (x - 9) * 0.38
		local z = -1.6 + math.abs(x - 9) * 0.17
		local rag = (i * 7 % 5) * 0.5
		local start = out(x, y, z)
		local finish = out(x * 1.26 + 0.5, y - 5.8 - rag - 3*math.sin(i*0.25), z + 3.8 + rag)
		local tone = if i%3 == 1 then FEATHER else (if i%3 == 2 then FEATHER_EDGE else HIDE)
		table.insert(details, Rig.strip(start, finish, 2.46*span, 0.93*span, tone, cloth, true))
		local mid = start:Lerp(finish, 0.64)
		table.insert(details, Rig.strip(mid, finish + v(side*0.6,-0.8,0.4), 1.32*span, 0.54*span, FEATHER_DARK, cloth, true))
		table.insert(details, Rig.strip(out(x, y+0.28, z-0.54), out(x+1.8, y-2.5-rag*0.42, z+0.38),
			2*span, 1.16*span, if i%2 == 1 then FEATHER else FEATHER_DARK, cloth, true))
		if i%3 == 1 then
			table.insert(details, Rig.strip(out(x, y+0.25, z-1.22), out(x+0.6, y-1.7, z-0.92), 0.22, 0.26, GOLD, metal))
		end
	end
	table.insert(details, Rig.strip(elbow, out(10.6, 9.7, -2.2), 0.9, 1.3, BONE, Enum.Material.Marble, true))
	return { name = name, pivot = root, solids = solids, details = details }
end

local function build(home: CFrame, health: number): Rig.Rig
	local box, ball, limb, detail = Rig.box, Rig.ball, Rig.limb, Rig.detail
	local metal, ivory, cloth = Enum.Material.Metal, Enum.Material.Marble, Enum.Material.Fabric
	local crest: { Rig.Detail } = {}
	local mantle: { Rig.Detail } = {}
	local feet: { Rig.Detail } = {}
	local function sun(angle: number, radius: number): Vector3
		return v(math.cos(angle)*radius, 15+math.sin(angle)*radius, -4.5)
	end
	-- The broken solar reliquary sits behind the neck, attached to the hump.
	for i = 0, 13 do
		local a, b = i * math.pi/14, (i+1) * math.pi/14
		table.insert(mantle, Rig.strip(sun(a, 5), sun(b, 5), 0.26, 0.26, GOLD, metal))
		table.insert(mantle, Rig.strip(sun(a, 3.3), sun(b, 3.3), 0.19, 0.19, GOLD, metal))
		table.insert(mantle, Rig.strip(sun(a, 3.2), sun(a, if i%2 == 1 then 7.2 else 5.8), 0.25, 0.38, GOLD, metal, true))
	end
	for _, sign in { -1, 1 } do
		local eye = CFrame.new(sign*1.75, 15.9, -12.27) * CFrame.Angles(0,-sign*0.82,0)
		table.insert(crest, detail(v(1.72, 1.55, 0.53), eye, FEATHER_DARK, ivory))
		local pupil = detail(v(0.66, 0.67, 0.55), eye * CFrame.new(0,0,-0.32), GLOW)
		pupil.shape = Enum.PartType.Ball
		table.insert(crest, pupil)
		table.insert(crest, detail(v(2.18,0.51,0.84), eye * CFrame.new(0,0.81,0) * CFrame.Angles(0,0,sign*0.2), BONE, ivory))
		for i = 0, 5 do
			local x = sign * (1.2 + (i%3)*0.53)
			table.insert(crest, Rig.strip(v(x, 10.5+i*0.8, -4.7-i*0.71), v(x*1.5, 13.6+i*0.8, -1.9-i*0.8),
				1.38, 1.46, if i%2 == 0 then FEATHER else HIDE, cloth, true))
			table.insert(mantle, Rig.strip(v(sign*(i*0.54), 9.9, -5.2+i*0.27), v(sign*(i*0.85), 4.3+i*0.7, -5.6+i*0.14),
				1.16, 1.47, if i%2 == 0 then FEATHER_DARK else FEATHER, cloth, true))
		end
		-- Two draped chains, with an ankh suspended below.
		for j = 0, 1 do
			local last = v(0, 6.6+j*1.3, -6.4)
			for i = 1, 5 do
				local nextLink = v(sign*i*0.69, 6.6+j*1.3+0.128*i*i, -6.4+0.07*i*i)
				table.insert(mantle, Rig.strip(last, nextLink, 0.2, 0.24, GOLD, metal))
				table.insert(mantle, detail(v(0.37,0.42,0.31), CFrame.new(nextLink)*CFrame.Angles(0,0,0.78), GOLD, metal))
				last = nextLink
			end
		end
		for i = -1, 1 do
			local endToe = v(3.1*sign+i*1.56,0.95,-4.9+math.abs(i))
			table.insert(feet, Rig.strip(v(3*sign, 1.1, -0.5), endToe, 0.75, 0.74, GOLD, metal))
			table.insert(feet, Rig.strip(endToe, endToe+v(0,-0.87,-1.2), 0.47, 0.9, BONE, ivory, true))
		end
	end
	table.insert(mantle, detail(v(0.42,2.78,0.34), CFrame.new(0,5.33,-6.41), GOLD, metal))
	table.insert(mantle, detail(v(2.04,0.42,0.34), CFrame.new(0,5.77,-6.41), GOLD, metal))
	table.insert(mantle, detail(v(1.1,1.1,0.45), CFrame.new(0,6.92,-6.43)*CFrame.Angles(0,0,0.78), GOLD, metal))
	local beak = Color3.fromRGB(169, 125, 82)
	table.insert(crest, Rig.strip(v(0,15.6,-12),v(0,15.2,-15.45),2.28,1.6,beak,ivory))
	table.insert(crest, Rig.strip(v(0,15.54,-15.15),v(0,13.67,-16.1),1.38,1.64,beak,ivory,true))
	table.insert(crest, Rig.strip(v(0,14.43,-12),v(0,12.38,-14.82),1.64,0.75,FEATHER_DARK,ivory))
	table.insert(crest, Rig.strip(v(0,14.61,-12.44),v(0,12.97,-14.68),1.26,0.5,HIDE,cloth))
	local specs: { Rig.BoneSpec } = {
		{
			name = "Body", pivot = v(0, 8, 0),
			solids = {
				ball(v(0, 8, 0), v(8, 7, 11), FEATHER),
				ball(v(0, 10, -1.5), v(7, 5, 7), FEATHER_DARK), -- hunch
				ball(v(0, 7, -3.5), v(5.5, 5, 4), HIDE),
				box(v(0, 9.5, 2), v(1.4, 4, 8), BONE),
			},
			details = mantle,
		},
		{
			name = "Head", pivot = v(0, 10, -4),
			solids = {
				limb(v(0, 10, -4), v(0, 15, -7), 2, 1.3, HIDE),
				limb(v(0, 15, -7), v(0, 15.5, -10), 1.3, 1.5, HIDE),
				ball(v(0, 10.8, -4.6), v(6, 4, 4), FEATHER_DARK),
				ball(v(0, 16, -11), v(4, 3.9, 4.5), BONE),
			},
			details = crest,
		},
		wing("WingUL", -1, v(-3, 11, -1), 1, -0.12),
		wing("WingUR", 1, v(3, 11, -1), 1, -0.12),
		wing("WingLL", -1, v(-3, 8, 1), 0.78, 0.25),
		wing("WingLR", 1, v(3, 8, 1), 0.78, 0.25),
		{
			name = "Tail", pivot = v(0, 8, 5), details = {},
			solids = {
				limb(v(0, 8, 4), v(0, 6, 13), 1.8, 0.8, FEATHER_DARK),
				box(v(0, 6, 13), v(6, 1, 5), FEATHER),
				box(v(0, 6, 16), v(2, 1, 3), FEATHER_EDGE),
				box(v(-2.8, 6, 15), v(1.4, 1, 3), FEATHER_EDGE),
				box(v(2.8, 6, 15), v(1.4, 1, 3), FEATHER_EDGE),
			},
		},
		{
			name = "Legs", pivot = v(0, 6, 0), details = feet,
			solids = {
				limb(v(-2.5, 6, 0), v(-3, 3, 1), 1.4, 0.9, HIDE),
				limb(v(-3, 3, 1), v(-3, 0.8, -0.5), 0.8, 0.8, GOLD),
				limb(v(2.5, 6, 0), v(3, 3, 1), 1.4, 0.9, HIDE),
				limb(v(3, 3, 1), v(3, 0.8, -0.5), 0.8, 0.8, GOLD),
				limb(v(-3, 0.8, -0.5), v(-4.5, 0.4, -3.5), 0.7, 0.4, BONE),
				limb(v(-3, 0.8, -0.5), v(-1.8, 0.4, -3.5), 0.7, 0.4, BONE),
				limb(v(3, 0.8, -0.5), v(4.5, 0.4, -3.5), 0.7, 0.4, BONE),
				limb(v(3, 0.8, -0.5), v(1.8, 0.4, -3.5), 0.7, 0.4, BONE),
			},
		},
	}
	return Rig.build("ANKH-VOR", home, 1.1, v(0, 7, -3), specs, health)
end

---------------------------------------------------------------- posing

local function pose(boss: Boss, now: number): { [string]: CFrame }
	local airborne = boss.altitude > 2
	local beat = math.sin(now * (if airborne then 7 else 1.6))
	local flap = if airborne then beat * 0.5 else beat * 0.05
	local fold = 0 -- wings swept back
	local raise = 0
	local neck = 0
	local cast = boss.cast
	if boss.state == "Dormant" then
		flap, fold, neck = -0.35, 0.9, -0.5
	elseif boss.state == "Intro" or boss.state == "Transition" then
		local u=math.clamp((now-boss.since)/(boss.memory.length or 10),0,1)
		local open=if boss.state=="Intro" then math.clamp((u-.45)*3,0,1) else u
		local t=math.sin(open*math.pi)
		fold,raise,neck=1.1*(1-open),.92*t,.61*t-.42*(1-open)
		flap+=.16*math.sin(4*math.pi*u)*open
	elseif boss.state=="Dying" then
		local release=math.clamp((now-boss.since)/3,0,1)
		raise,fold,neck=math.sin(release*math.pi)*.6,release,-.8*release
	elseif boss.state == "Staggered" then
		flap, neck = -0.45, -0.8
	end
	if cast then
		local elapsed = now - cast.since
		local name = cast.move.name
		if name == "DiveChain" then
			local u = elapsed % DIVE_EVERY
			if elapsed < DIVES * DIVE_EVERY and u > 1.75 then
				flap, fold, neck = 0.2, 1.1, -0.3
			end
		elseif name == "FeatherFan" then
			raise = if elapsed < 0.9 then elapsed else (if elapsed % 0.9 < 0.25 then -0.4 else 0.5)
		elseif name == "Talon" then
			raise, neck = if elapsed < 0.8 then elapsed else -0.5, if elapsed < 0.8 then 0.4 else -0.5
		elseif name == "Screech" then
			neck = if elapsed < 1 then 0.7 else 0.2 + math.sin(now * 40) * 0.08
			raise = math.min(0.7, elapsed)
		elseif name == "LowRake" and elapsed > 1.1 and elapsed < 2.4 then
			flap, neck = 0.1 + beat * 0.15, -0.4
		end
	end
	local function wingPose(side: number, lower: boolean): CFrame
		local lift = if lower then -flap * 0.7 + raise * 0.5 else flap + raise
		return CFrame.Angles(0, -side * fold, side * lift)
	end
	return {
		WingUL = wingPose(-1, false),
		WingUR = wingPose(1, false),
		WingLL = wingPose(-1, true),
		WingLR = wingPose(1, true),
		Head = CFrame.Angles(neck, math.sin(now * 0.9) * (if cast then 0.1 else 0.34), 0),
		Tail = CFrame.Angles(beat * 0.08, math.sin(now * 1.1) * 0.1, 0),
		Legs = CFrame.Angles(if airborne then -0.7 else 0, 0, 0),
		Body = CFrame.Angles(if boss.state == "Staggered" then -0.2 else 0, 0, 0),
	}
end

---------------------------------------------------------------- flight

-- Moves drive `goal` and `height`; this eases the body there.
local function fly(boss: Boss, dt: number, speed: number)
	local goal = boss.memory.goal :: Vector3?
	if goal then
		BossBase.moveToward(boss, goal, speed, dt)
	end
	local height = (boss.memory.height or 0) :: number
	local climb = (boss.memory.climb or 45) :: number
	local delta = height - boss.altitude
	boss.altitude += math.sign(delta) * math.min(math.abs(delta), climb * dt)
end

local diveChain: Types.Move = {
	name = "DiveChain", cooldown = 11, weight = 5, minRange = 0, maxRange = 140,
	duration = DIVES * DIVE_EVERY + 2.4, -- the long landing is the punish window
	start = function(boss)
		boss.memory.goal, boss.memory.height, boss.memory.climb = nil, SKY, 55
		for i = 0, DIVES - 1 do
			local from = i * DIVE_EVERY
			BossBase.after(boss, from, function()
				boss.memory.height, boss.memory.climb, boss.memory.mark = SKY, 60, nil
			end)
			-- the shadow hunts the target...
			BossBase.after(boss, from + 0.5, function()
				local target = BossBase.nearest(boss)
				if target then
					boss.memory.prey = target
					BossBase.show(boss, { kind = "Shadow", target = target.model, radius = DIVE_RADIUS, duration = 0.9 })
				end
			end)
			-- ...then stops, and that is when to move
			BossBase.after(boss, from + 1.4, function()
				local prey = boss.memory.prey
				local at = if prey then prey.root.Position else boss.position
				local mark = BossBase.contain(boss, Vector3.new(at.X, boss.arena.center.Y, at.Z), 6)
				boss.memory.mark = mark
				BossBase.show(boss, { kind = "Circle", position = mark, radius = DIVE_RADIUS, duration = 0.7 })
			end)
			BossBase.after(boss, from + 1.75, function()
				boss.memory.height, boss.memory.climb = 0, SKY / 0.35
			end)
			BossBase.after(boss, from + 2.1, function()
				local mark = boss.memory.mark :: Vector3?
				if mark then
					boss.position = mark
					BossBase.strike(boss, { kind = "Circle", origin = mark, radius = DIVE_RADIUS }, { damage = 30, poise = 70, unblockable = true })
					BossBase.show(boss, { kind = "Slam", position = mark, radius = DIVE_RADIUS })
				end
			end)
		end
	end,
	tick = function(boss, _elapsed, dt)
		local mark = boss.memory.mark :: Vector3?
		local prey = boss.memory.prey
		boss.memory.goal = mark or (if prey and boss.altitude > 8 then prey.root.Position else nil)
		if prey then
			BossBase.face(boss, prey.root.Position, dt * 4)
		end
		fly(boss, dt, if mark then 140 else 60)
	end,
}

local function volley(boss: Boss)
	local target = BossBase.nearest(boss)
	if not target then
		return
	end
	local origin = boss.position + boss.facing * 6 + Vector3.new(0, 4, 0)
	local aim = BossBase.flat(target.root.Position - origin)
	local heading = if aim.Magnitude > 0.1 then aim.Unit else boss.facing
	local directions: { Vector3 } = {}
	local feathers = (boss.memory.feathers or {}) :: { any }
	local once: { [Model]: boolean } = {} -- one feather per volley may wound each player
	for i = -4, 4 do
		local direction = CFrame.Angles(0, math.rad(i * 9), 0):VectorToWorldSpace(heading)
		table.insert(directions, direction)
		table.insert(feathers, { at = origin, direction = direction, life = 1.3, once = once })
	end
	boss.memory.feathers = feathers
	BossBase.show(boss, { kind = "Feathers", position = origin, points = directions, speed = FEATHER_SPEED, duration = 1.3 })
end

local featherFan: Types.Move = {
	name = "FeatherFan", cooldown = 5, weight = 4, minRange = 10, maxRange = 100, duration = 3.4,
	start = function(boss)
		boss.memory.goal, boss.memory.height = nil, 0
		BossBase.show(boss, {
			kind = "Arc", position = boss.position, cframe = CFrame.lookAt(boss.position, boss.position + boss.facing),
			radius = 30, angle = 80, duration = 0.9,
		})
		BossBase.after(boss, 0.9, function()
			volley(boss)
		end)
		BossBase.after(boss, 1.9, function()
			volley(boss)
		end)
	end,
	tick = function(boss, elapsed, dt)
		local target = BossBase.nearest(boss)
		if target and elapsed < 1.9 then
			BossBase.face(boss, target.root.Position, dt * 3)
		end
		fly(boss, dt, 0)
	end,
}

local talon: Types.Move = {
	name = "Talon", cooldown = 3, weight = 6, minRange = 0, maxRange = 14, duration = 2.4,
	start = function(boss)
		boss.memory.goal, boss.memory.height = nil, 0
		local mark = boss.position + boss.facing * 7
		BossBase.show(boss, { kind = "Circle", position = mark, radius = 10, duration = 0.8 })
		BossBase.after(boss, 0.8, function()
			BossBase.strike(boss, { kind = "Circle", origin = mark, radius = 10 }, { damage = 24, poise = 50 })
		end)
	end,
}

local screech: Types.Move = {
	name = "Screech", cooldown = 6, weight = 4, minRange = 0, maxRange = SCREECH_RANGE, duration = 2.6,
	start = function(boss)
		boss.memory.goal, boss.memory.height = nil, 0
		BossBase.show(boss, { kind = "Circle", position = boss.position, radius = 22, duration = 1 }) -- it draws breath
		BossBase.after(boss, 1, function()
			local now = workspace:GetServerTimeNow()
			for _, c in boss.arena.participants() do
				local player = c.player
				if player and BossBase.flat(c.root.Position - boss.position).Magnitude <= SCREECH_RANGE then
					player:SetAttribute("OZ_InputLagUntil", now + LAG_SECONDS)
				end
			end
			BossBase.strike(boss, { kind = "Circle", origin = boss.position, radius = 22 }, { magic = true, damage = 8, poise = 40, unblockable = true })
			BossBase.show(boss, { kind = "Screech", position = boss.position, radius = SCREECH_RANGE, duration = LAG_SECONDS })
		end)
	end,
}

local lowRake: Types.Move = {
	name = "LowRake", cooldown = 7, weight = 5, minRange = 8, maxRange = 140, duration = 5,
	start = function(boss)
		boss.memory.raked = {}
		boss.memory.from, boss.memory.to = nil, nil
		local target = BossBase.nearest(boss)
		if not target then
			return
		end
		local through = BossBase.flat(target.root.Position - boss.position)
		local heading = if through.Magnitude > 0.1 then through.Unit else boss.facing
		boss.facing = heading
		local from = boss.position
		local finish = BossBase.contain(boss, from + heading * (through.Magnitude + 26), 10)
		BossBase.show(boss, { kind = "Line", position = from, points = { from, finish }, width = 12, duration = 1.1 })
		boss.memory.from, boss.memory.to = from, finish
	end,
	tick = function(boss, elapsed, dt)
		local from, finish = boss.memory.from :: Vector3?, boss.memory.to :: Vector3?
		if not from or not finish then
			return
		end
		if elapsed < 1.1 then
			boss.altitude = math.min(10, boss.altitude + 10 * dt)
		elseif elapsed < 2.4 then
			boss.altitude = math.max(1, boss.altitude - 30 * dt)
			boss.position = from:Lerp(finish, (elapsed - 1.1) / 1.3)
			BossBase.strike(boss, { kind = "Circle", origin = boss.position, radius = 7 }, { damage = 28, poise = 60 }, boss.memory.raked)
		else
			boss.altitude = math.max(0, boss.altitude - 20 * dt) -- it skids to earth and must recover
		end
	end,
}

---------------------------------------------------------------- vortexes

type Vortex = { model: Model, parts: { BasePart }, orbit: number, angle: number, speed: number, at: Vector3 }

local function makeVortex(boss: Boss, orbit: number, angle: number, speed: number): Vortex
	local model = Instance.new("Model")
	model.Name = "OzVortex"
	local parts: { BasePart } = {}
	for i = 1, 6 do
		local disc = Instance.new("Part")
		disc.Name = "Band"
		disc.Shape = Enum.PartType.Cylinder
		disc.Anchored = true
		disc.CanCollide = false
		disc.CanQuery = false
		disc.CanTouch = false
		disc.Material = Enum.Material.Sand
		disc.Color = Color3.fromRGB(198, 164, 110)
		disc.Transparency = 0.45
		disc.Size = Vector3.new(1.4, 3 + i * 1.5, 3 + i * 1.5)
		disc.Parent = model
		table.insert(parts, disc)
	end
	model.PrimaryPart = parts[1]
	CollectionService:AddTag(model, "OZ_Vortex")
	model.Parent = workspace
	return { model = model, parts = parts, orbit = orbit, angle = angle, speed = speed, at = boss.arena.center }
end

local function clearHazards(boss: Boss)
	for _, vortex in (boss.memory.vortexes or {}) :: { Vortex } do
		vortex.model:Destroy()
	end
	boss.memory.vortexes = nil
	boss.memory.feathers = nil
	for _, c in boss.arena.participants() do
		if c.player then
			c.player:SetAttribute("OZ_InputLagUntil", nil)
		end
	end
end

local function ambient(boss: Boss, now: number, dt: number)
	local vortexes = boss.memory.vortexes :: { Vortex }?
	if vortexes then
		local bite = now >= (boss.memory.vortexTick or 0)
		if bite then
			boss.memory.vortexTick = now + 0.6
		end
		for _, vortex in vortexes do
			vortex.angle += vortex.speed * dt
			local wobble = math.sin(now * 0.7 + vortex.orbit) * 7
			vortex.at = boss.arena.center + Vector3.new(math.cos(vortex.angle), 0, math.sin(vortex.angle)) * (vortex.orbit + wobble)
			for i, disc in vortex.parts do
				local sway = Vector3.new(math.sin(now * 5 + i), 0, math.cos(now * 5 + i)) * 0.6
				disc.CFrame = CFrame.new(vortex.at + sway + Vector3.new(0, i * 1.9 - 1, 0))
					* CFrame.Angles(0, now * (7 - i * 0.6), math.rad(90))
			end
			if bite then
				BossBase.strike(boss, { kind = "Circle", origin = vortex.at, radius = VORTEX_RADIUS }, { magic = true, damage = 10, poise = 25, unblockable = true })
			end
		end
	end
	local feathers = boss.memory.feathers :: { any }?
	if feathers then
		local combatant = boss.combatant
		for i = #feathers, 1, -1 do
			local feather = feathers[i]
			local from: Vector3 = feather.at
			local to = from + feather.direction * FEATHER_SPEED * dt
			feather.at = to
			feather.life -= dt
			local spent = feather.life <= 0 or boss.arena.blocked(from, to) -- bones stop feathers
			if not spent and combatant then
				for _, c in boss.arena.participants() do
					if BossBase.flat(c.root.Position - to).Magnitude < 3 then
						BossBase.strike(boss, { kind = "Circle", origin = to, radius = 3 }, { damage = 14, poise = 20 }, feather.once)
						spent = true
						break
					end
				end
			end
			if spent then
				table.remove(feathers, i)
			end
		end
	end
end

local function idle(boss: Boss, now: number, dt: number)
	local target, distance = BossBase.nearest(boss)
	if not target then
		return
	end
	BossBase.face(boss, target.root.Position, dt * 2.5)
	boss.memory.height, boss.memory.climb = 1 + math.sin(now * 2), 30
	boss.memory.goal = if distance > 16 then target.root.Position else nil
	fly(boss, dt, if boss.machine.index == 1 then 15 else 19)
end

local phaseOne: Types.Phase = { threshold = 1, gap = 1.2, moveset = { diveChain, featherFan, talon } }
local phaseTwo: Types.Phase = {
	threshold = 0.7, gap = 0.9, moveset = { diveChain, featherFan, screech, lowRake, talon },
	onEnter = function(boss)
		boss.memory.vortexes = {
			makeVortex(boss, 24, 0, 0.55),
			makeVortex(boss, 42, math.pi, -0.4),
		}
	end,
}

local AnkhVor: Types.Script = {
	id = "ankh_vor",
	phases = { phaseOne, phaseTwo },
	build = build,
	idle = idle,
	pose = pose,
	ambient = ambient,
	onReset = clearHazards,
}

return AnkhVor
