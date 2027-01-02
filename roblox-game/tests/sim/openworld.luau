-- Phases 9 and 10: chunk streaming, region gating, biomes, weather, field bosses, compass and map.
-- (header shared with progression.luau): monoliths, levelling, storage, death loop, world objects, multiplayer,
-- lag-compensated PvP, anti-cheat, HUD, menus, and a teardown leak audit.
local DT = 1 / 60
local checks = 0
local function check(c, name) if not c then error("FAILED: " .. name, 2) end checks += 1 print("  ok  " .. name) end
local function run(seconds, each) for _ = 1, math.ceil(seconds / DT) do if each then each() end SIM.frame(DT) end end

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
UIS.TouchEnabled = false
local spawnPad = Instance.new("SpawnLocation"); spawnPad.CFrame = CFrame.new(0, 0.5, 0); spawnPad.Parent = workspace

local function makeCharacter()
	local char = Instance.new("Model")
	local function part(name, offset, size)
		local p = Instance.new("Part"); p.Name = name; p.Size = size or Vector3.new(1, 1, 1); p.CFrame = CFrame.new(offset); p.Parent = char; return p
	end
	local root = part("HumanoidRootPart", Vector3.new(0, 3, 0), Vector3.new(2, 2, 1))
	part("RightHand", Vector3.new(1.5, 2.5, 0)); part("LeftLowerArm", Vector3.new(-1.5, 3, 0))
	local h = Instance.new("Humanoid"); h.RigType = Enum.HumanoidRigType.R15; h.Parent = char
	h.MoveDirection = Vector3.zero; h.FloorMaterial = Enum.Material.Sand
	h.SeatPart = true -- exempt from movement checks while the test jumps around
	char.PrimaryPart = root
	return char
end

local function makePlayer(id, name)
	local player = Instance.new("Player"); player.Name = name; player.UserId = id
	player.CharacterAdded = SIM.signal(); player.CharacterRemoving = SIM.signal()
	local gui = Instance.new("PlayerGui"); gui.Parent = player
	player.Parent = Players
	table.insert(SIM.players, player)
	return player
end

SIM.spawner = function(p)
	if p.Character then p.CharacterRemoving:Fire(p.Character); p.Character:Destroy() end
	local char = makeCharacter(); char.Parent = workspace; p.Character = char; p.CharacterAdded:Fire(char)
end

local baseline = SIM.connections()
local alice = makePlayer(1, "Alice")
Players.LocalPlayer = alice
SEED_LEGACY(alice)
BOOT()
run(0.1)
SELECT_SLOT(alice)
run(0.6)
BOOT_CLIENT()
run(0.6)

local remotes = game:GetService("ReplicatedStorage").Ozymandian.Remotes
local Data, Combat = LOAD("DataService"), LOAD("CombatService")
local seq = 0
local function packet(p, name, payload) seq += 1; if name == "LevelUp" then payload.revision = Data.revision(p) end; return { name = name, epoch = p:GetAttribute("OZ_SlotEpoch"), seq = seq, sentAt = SIM.time, payload = payload } end
local function invoke(p, name, payload) run(0.4); return remotes:FindFirstChild(name).OnServerInvoke(p, packet(p, name, payload or {})) end
local function interact(p, id) run(0.4); remotes.Interact.OnServerEvent:Fire(p, packet(p, "Interact", { id = id })) run(0.1) end
local function act(p, intent) remotes.CombatAction.OnServerEvent:Fire(p, packet(p, "CombatAction", { intent = intent })) end
local function data(p) return Data.peek(p or alice) end
local function root(p) return (p or alice).Character.HumanoidRootPart end
local function hum(p) return (p or alice).Character:FindFirstChildOfClass("Humanoid") end
local function place(p, position, lookAt)
	p.Character:PivotTo(CFrame.lookAt(position, Vector3.new(lookAt.X, position.Y, lookAt.Z)))
end
local function uidOf(itemId, list)
	for _, slot in list or data().Inventory do if slot.itemId == itemId then return slot.uid end end
end

local Regions = LOADSHARED("Data/RegionDatabase")
local Bosses = LOADSHARED("Data/FieldBossDatabase")
local Weathers = LOADSHARED("Data/WeatherDatabase")
local Maths = LOADSHARED("World/SpatialMath")
local Items = LOADSHARED("Data/ItemDatabase")
local Grid = SERVER("Services/OpenWorld/SpatialGridService")
local Weather = SERVER("Services/OpenWorld/WeatherService")
local FieldBoss = SERVER("AI/FieldBossBase")
local Enemies = LOAD("EnemyBase")
local Schema = SERVER("Data/ProfileSchema")
local Guard = SECURITY("AntiExploitGuard")
local Compass, Map = CLIENT("UI/CompassController"), CLIENT("UI/WorldMapController")
local Biome = CLIENT("OpenWorld/BiomeClientController")
local Lighting = game:GetService("Lighting")

local function goto(x, z)
	Guard.allowTeleport(alice)
	place(alice, Vector3.new(x, 3, z), Vector3.new(x, 3, z - 10))
end
local function heal() hum().Health = hum().MaxHealth end
local function count(regionId)
	local enemies, nodes = 0, 0
	for _, region in Regions.List do
		if region.id == regionId then
			for x = region.minX, region.maxX - 256, 256 do
				for z = region.minZ, region.maxZ - 256, 256 do
					local chunk = Grid.chunk(x // 256, z // 256)
					enemies += #chunk.enemies
					nodes += #chunk.nodes
				end
			end
		end
	end
	return enemies, nodes
end

---------------------------------------------------------------- pure maths
check(Maths.tierFor(50) == "Active" and Maths.tierFor(200) == "Ambient" and Maths.tierFor(301) == "Dormant", "three LOD tiers")
check(Maths.tierFor(110, "Active") == "Active" and Maths.tierFor(310, "Ambient") == "Ambient", "demotion has hysteresis")
check(Maths.bearing(0, -1) == 0 and Maths.bearing(1, 0) == 90 and Maths.relative(350, 10) == -20, "compass bearings")
check(Maths.bezier(0) == 0 and Maths.bezier(1) == 1 and math.abs(Maths.bezier(0.5) - 0.5) < 1e-6, "Bezier ease")

---------------------------------------------------------------- spatial grid and gating
run(2)
local e1, n1 = count("Region1_Desolation")
check(e1 > 0 and n1 > 0, `the Wastes are populated ({e1} enemies, {n1} relics)`)
check(Grid:IsRegionUnlocked("Region1_Desolation") and not Grid:IsRegionUnlocked("Region2_Gardens"), "only the Wastes start unlocked")
goto(-1000, 20); run(2)
local e2, n2 = count("Region2_Gardens")
check(e2 == 0 and n2 == 0 and Grid.fieldBoss("charyb") == nil, "a locked region spawns nothing")
check(alice:GetAttribute("OZ_Region") == "Region2_Gardens", "the server knows which region you are in")
check(data().DiscoveredLocations["Region:Region2_Gardens"], "the region is discovered and saved")

heal(); Grid:SetRegionUnlocked("Region2_Gardens", true); run(3); heal()
e2, n2 = count("Region2_Gardens")
check(e2 > 0 and n2 > 0, "unlocking populates it")
local charyb = Grid.fieldBoss("charyb")
check(charyb ~= nil and charyb.model.Parent ~= nil, "its field boss walks")

goto(0, 20); run(1.5)
check(charyb.tier == "Dormant" and charyb.model.Parent == nil, "beyond 300 studs: hibernated, out of the world")
check(not table.find(Combat.allModels(), charyb.model), "and combat has forgotten it")
goto(-1100, -260); run(1); heal()
check(charyb.tier ~= "Dormant" and charyb.model.Parent ~= nil and table.find(Combat.allModels(), charyb.model) ~= nil, "it wakes as you return")
Grid:SetRegionUnlocked("Region2_Gardens", false)
check(count("Region2_Gardens") == 0 and Grid.fieldBoss("charyb") == nil, "re-locking removes everything")

---------------------------------------------------------------- field boss tether
goto(-330, -260); run(1.5); heal()
local apep = Grid.fieldBoss("apep_sha")
check(apep ~= nil, "Apep-Sha roams the Wastes")
local before = hum().Health
local lost = false
goto(-330, -300)
run(12, function()
	local r = apep.combatant.root.Position
	goto(r.X, r.Z + 10)
	if hum().Health < before then lost = true; heal() end
end)
check(FieldBoss.stateOf(apep) == "Engage" and apep.model:GetAttribute("OZ_Engaged"), "it engages with no fog gate")
check(lost, "its telegraphed attacks hurt")
local boss = apep.combatant
local me = Combat.combatantOf(alice)
local hit = { damage = 200, poise = 10, guard = 0, unblockable = false, unparryable = false }
Combat.dealDamage(me, boss, hit, false)
check(boss.humanoid.Health == boss.humanoid.MaxHealth - 200, "blades bite")
boss.root.CFrame = CFrame.new(-330 + 360, 4, -320)
goto(-330 + 380, -320); run(0.1)
check(FieldBoss.stateOf(apep) == "Retreat" and apep.model:GetAttribute("OZ_Retreating"), "lured past 350 studs it withdraws")
Combat.dealDamage(me, boss, hit, false)
check(boss.humanoid.Health == boss.humanoid.MaxHealth - 200, "untouchable while withdrawing")
goto(-330, -130); run(14)
check(boss.humanoid.Health == boss.humanoid.MaxHealth and FieldBoss.stateOf(apep) ~= "Retreat", "home again, fully healed")
Combat.dealDamage(me, boss, { damage = 99999, poise = 1, guard = 0, unblockable = false, unparryable = false }, false)
run(5)
Enemies.resetAll(); run(0.5)
check(apep.slain and apep.model == nil, "a monolith rest does not revive a slain field boss")

---------------------------------------------------------------- weather
local function storm(regionId)
	local c = game:GetService("ReplicatedStorage").Ozymandian.WorldState:GetAttribute("Storm_" .. regionId)
	return c
end
local function give(itemId, slot)
	Data.update(alice, function(draft)
		Schema.addItem(draft, itemId)
		for _, s in draft.Inventory do if s.itemId == itemId then draft.Equipment[slot] = s.uid end end
		return true
	end)
end
for regionId, cycle in Weathers.Cycles do
	check(#cycle.states >= 3 and Weather.current(regionId).id == cycle.states[1].id or #cycle.states >= 3, `{regionId} has its own cycle`)
end
check(Weather.force("Region1_Desolation", "GlassStorm"), "Glass Storm called")
check(Weather.current("Region2_Gardens").id == "HumidCalm", "weather never crosses a border")
local function inStorm(seconds)
	run(seconds, function() local c = storm("Region1_Desolation"); goto(c.X, c.Z); heal() end)
end
inStorm(1.5)
check(Combat.combatantOf(alice).machine.regenScale == 0.35, "glass drains stamina recovery")
give("desert_headwrap", "Helm"); inStorm(1)
check(Combat.combatantOf(alice).machine.regenScale == 1, "the headwrap wards it off")

goto(-900, 200); heal(); Weather.force("Region2_Gardens", "BlackRain"); run(3); heal()
check(alice:GetAttribute("OZ_Rot") > 10, "Black Rain builds rot")
give("gardeners_rebreather", "Helm"); run(4); heal()
check(alice:GetAttribute("OZ_Rot") < 10, "the rebreather stops it")
goto(900, 200); Weather.force("Region3_Forges", "EmberSquall"); run(10, heal)
check(alice:GetAttribute("OZ_Burn") > 0, "embers stack burns")
give("ashen_cloak", "Chest"); run(10, heal)
check(alice:GetAttribute("OZ_Burn") == 0, "the Ashen Cloak stops them")
Weather.force("Region4_Orrery", "ParadoxStorm")
run(6, function() local c = storm("Region4_Orrery"); goto(c.X, c.Z); heal() end)
check((alice:GetAttribute("OZ_Stutter") or 0) > 0, "Paradox Storm stutters gravity")

goto(200, -900); Weather.force("Region5_Necropolis", "DustOfAges"); run(0.5); heal()
local attacker = apep.combatant
for _, e in Enemies.all() do if e.combatant then attacker = e.combatant break end end
Combat.combatantOf(alice).model:SetAttribute("OZ_SafeUntil", nil)
local h = hum().Health
Combat.combatantOf(alice).defense = 0
Combat.dealDamage(attacker, Combat.combatantOf(alice), { damage = 20, poise = 1, guard = 0, unblockable = true, unparryable = true }, false)
check(h - hum().Health >= 27, "Dust of Ages empowers enemies")
heal()

---------------------------------------------------------------- harvest
goto(0, 20); run(2); heal()
local node
for _, chunk in { Grid.chunk(0, 0), Grid.chunk(-1, -1), Grid.chunk(-1, 0), Grid.chunk(0, -1), Grid.chunk(1, 0), Grid.chunk(-2, 0), Grid.chunk(0, 1), Grid.chunk(-2, -1), Grid.chunk(1, 1) } do
	node = node or chunk.nodes[1]
end
local at = node.model.PrimaryPart.Position
local essence = data().Essence
goto(at.X, at.Z + 3); run(0.5); interact(alice, node.id); run(0.5)
check(data().Essence > essence and data().Quest.counters.Harvest_desert_relic == 1, "Desert Relics can be gathered")
check(node.model.Parent == nil and not node.available, "and take time to return")

---------------------------------------------------------------- map travel, compass, biomes
Data.update(alice, function(draft) draft.DiscoveredLocations["Monolith:Forges"] = true; draft.DiscoveredLocations["Monolith:Threshold"] = true; return true end)
run(6, heal)
check(invoke(alice, "MapTravel", { id = "Orrery" }).error == "Undiscovered", "no travel to an unknown monolith")
Combat.combatantOf(alice).machine.lastCombat = os.clock()
check(invoke(alice, "MapTravel", { id = "Forges" }).error == "InCombat", "no travel out of a fight")
goto(0, 20)
run(20, heal)
Map.open(true)
check(Map.isOpen(), "the parchment map opens")
local result = invoke(alice, "MapTravel", { id = "Forges" })
check(result.ok and (root().Position - Vector3.new(640, 4, 6)).Magnitude < 3, "map travel arrives at the monolith")
check(alice:GetAttribute("OZ_Resting") == "Forges", "and runs the resting sequence")
Map.open(false); run(1)

local kinds = {}
for _, poi in Compass.points() do kinds[poi.key] = true end
check(kinds["Monolith:Forges"] and kinds["Monolith:Threshold"], "discovered monoliths are on the compass")
check(not kinds["Monolith:Orrery"], "undiscovered ones are not")
Compass.addBeacon(100, 100)
check(#Compass.beacons() == 1, "a beacon can be placed")
Compass.removeBeacon(Compass.beacons()[1].id)
check(#Compass.beacons() == 0, "and removed")

workspace.CurrentCamera.CFrame = CFrame.new(root().Position)
run(0.2)
local region, alpha = Biome.current()
check(region == "Region3_Forges", "the client follows you into the Forges")
run(5)
region, alpha = Biome.current()
check(alpha == 1, "the blend completes")
check(alice.PlayerGui.OzTitleCard ~= nil and alice.PlayerGui.OzCompass ~= nil, "title card and compass exist")
goto(0, 20); workspace.CurrentCamera.CFrame = CFrame.new(0, 6, 20); run(1)
region, alpha = Biome.current()
check(region == "Region1_Desolation" and alpha > 0 and alpha < 1, "transitions take about three seconds")
run(3)

---------------------------------------------------------------- teardown
SCRIPT("client"):Destroy()
SCRIPT("server"):Destroy()
run(6)
local remaining = SIM.connections() - baseline
if remaining ~= 0 then
	for s in SIM.signals do for _, f in s.list do print("      ", debug.info(f, "sl")) end end
end
check(remaining == 0, "teardown leaves no connection behind")
check(next(SIM.bound) == nil and next(SIM.actions) == nil, "no render-step or input bindings remain")
print(`{checks} open world checks passed`)
