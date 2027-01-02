-- Phases 11 and 12: progression, the boss framework, fog gates, Khem-Ra and Ankh-Vor.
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


local Grid = SERVER("Services/OpenWorld/SpatialGridService")
local Arenas = SERVER("Services/Combat/ArenaService")
local Progress = SERVER("Services/Progression/ProgressionService")
local BossBase = SERVER("AI/BossBase")
local Schema = SERVER("Data/ProfileSchema")
local Flags = LOADSHARED("Data/ProgressionFlags")
local BossDB = LOADSHARED("Data/BossDatabase")
local Guard = SECURITY("AntiExploitGuard")
local HUD = CLIENT("UI/BossHUDController")

local function heal() if hum().Health > 0 then hum().Health = hum().MaxHealth end end
local function goto(x, z) Guard.allowTeleport(alice); place(alice, Vector3.new(x, 3, z), Vector3.new(x, 3, z - 10)) end
local function encounters(kind)
	local n = 0
	for _, e in SIM.log do if e.remote == "BossEncounter" and e.data.kind == kind then n += 1 end end
	return n
end
local function me() return Combat.combatantOf(alice) end
local function hit(boss, damage, poise)
	Combat.dealDamage(me(), boss.combatant, { damage = damage, poise = poise or 0, guard = 0, unblockable = false, unparryable = false }, false)
end
local function fraction(boss) return boss.combatant.humanoid.Health / boss.combatant.humanoid.MaxHealth end

-- schema
check(#BossDB.List == 11 and #Flags.BossIds == 11, "eleven bosses are defined")
for _, id in Flags.BossIds do assert(BossDB.get(id), id) end
local repaired = Flags.sanitize({ bossesDefeated = { thalor = true, nonsense = true }, endingChosen = 5 })
check(repaired.regionsUnlocked.Region3 and repaired.bossesDefeated.nonsense == nil and repaired.endingChosen == "", "sanitize enforces the unlock graph")
check(data().Progression.bossesDefeated.khem_ra == false, "new profiles start with no kills")

run(1)
local khem = Arenas.boss("GatesOfDustArena")
local ankh = Arenas.boss("BoneDunesArena")
check(khem and ankh and khem.state == "Dormant", "both bosses stand dormant")
check(Arenas.get("GatesOfDustArena").gate.Parent ~= nil, "the fog gate is up")
check(not Grid:IsRegionUnlocked("Region2_Gardens"), "the gardens start sealed")
local cubes = #khem.rig.cubes
print("      khem parts: " .. cubes .. "   ankh parts: " .. #ankh.rig.cubes)
check(cubes > 100 and cubes < 1500 and #ankh.rig.cubes < 1500, "boss rigs stay within a sane part budget")

local function named(folder, name)
	local n = 0
	for _, p in folder:GetDescendants() do
		if p.Name == name then n += 1 end
	end
	return n
end
check(named(workspace, "SunStandard") == 2 and named(workspace, "Fang") >= 12, "arch and leviathan frame the arenas")
local feathers = 0
for _, part in ankh.rig.cubes do
	if part.Shape == Enum.PartType.Wedge then
		assert(not part.CanQuery and not part.CanCollide)
		feathers += 1
	end
end
check(feathers >= 140, "layered feathers do not change hit queries")
local function enter(id)
	local record = Arenas.get(id)
	local d = record.definition
	local outside = d.center + d.entrance * (d.radius + 5)
	goto(outside.X, outside.Z)
	place(alice, Vector3.new(outside.X, 3, outside.Z), d.center)
	run(0.5)
	interact(alice, "FogGate:" .. id)
end

-- walking in without using the fog gate is refused
goto(300, 150) run(0.5)
check((root().Position - Vector3.new(300, 3, 150)).Magnitude > 40, "nobody slips past the fog")

enter("GatesOfDustArena")
check(alice:GetAttribute("OZ_Arena") == "GatesOfDustArena" and khem.state == "Intro", "traversing the fog starts the intro")
check(encounters("Intro") >= 1, "the title card is sent")
check(BossDB.title("khem_ra") == "KHEM-RA — The Boundless Sentry", "title text")
hit(khem, 100)
check(fraction(khem) == 1, "the intro is invulnerable")
run(5, heal)
check(khem.state == "Fighting", "the fight begins")

local function exercise(boss, label)
	for _, move in boss.machine.phases[boss.machine.index].moveset do
		boss.timers = {}
		boss.cast = { move = move, since = os.clock() }
		move.start(boss, me())
		local t = 0
		local placed = false
		run(move.duration + 0.1, function()
			heal()
			if not placed then
				placed = true
				local p = boss.position + boss.facing * 14
				goto(p.X, p.Z)
			end
		end)
		print("      ran " .. label .. " " .. move.name)
	end
end

-- damage lands: a standing player is hurt by a sweep
local sweep = khem.machine.phases[1].moveset[1]
heal()
goto(khem.position.X, khem.position.Z + 12) run(0.3)
khem.facing = Vector3.new(0, 0, 1)
khem.timers = {}
khem.cast = { move = sweep, since = os.clock() }
sweep.start(khem, me())
local lowest = hum().Health
run(2, function() lowest = math.min(lowest, hum().Health) end)
check(lowest < hum().MaxHealth, "the sweep hurts")
heal() run(3, heal)

exercise(khem, "p1")
check(encounters("Geyser") > 0, "slams raise geysers with a warning")
run(15, heal)

local max = khem.combatant.humanoid.MaxHealth
hit(khem, max)
check(khem.state == "Transition" and math.abs(fraction(khem) - 0.6) < 1e-4, "one huge blow stops at the phase threshold")
hit(khem, 100)
check(math.abs(fraction(khem) - 0.6) < 1e-4, "phase transition is invulnerable")
run(3.5, heal)
check(khem.state == "Fighting" and khem.machine.index == 2, "phase two")
check(encounters("Storm") > 0, "the sandstorm ring closes in")
exercise(khem, "p2")
hit(khem, 1, khem.definition.posture)
check(khem.state == "Staggered", "posture breaks")
run(4.5, heal)

-- death resets
hum():TakeDamage(1e9)
run(0.5)
check(khem.state == "Dormant" and alice:GetAttribute("OZ_Arena") == nil, "player death resets the boss")
check(fraction(khem) == 1 and khem.machine.index == 1, "full health, first phase")
run(8)
check(hum().Health > 0, "respawned")
khem = Arenas.boss("GatesOfDustArena")

enter("GatesOfDustArena")
run(5, heal)
for _ = 1, 40 do
	if khem.state == "Dying" then break end
	if khem.state == "Fighting" or khem.state == "Staggered" then hit(khem, 400) end
	run(0.5, heal)
end
check(khem.state == "Dying", "the sentry falls")
check(not data().Progression.bossesDefeated.khem_ra, "rewards wait for the dissolve")
local essence = data().Essence
run(6, heal)
check(data().Progression.bossesDefeated.khem_ra, "the kill is recorded")
local guide = alice.PlayerGui.OzFirstSteps
check(guide.Enabled and guide.Guide.Objective.Text == "Sand-Strider", "victory teaches the air dash")
check(data().Progression.movementUnlocks.dashUnlocked and alice:GetAttribute("OZ_Unlock_dash") == true, "Sand-Strider is granted")
check(Progress:HasFlag("movementUnlocks.dashUnlocked") and Progress:HasFlag("bossesDefeated.khem_ra", alice), "HasFlag")
check(Arenas.boss("GatesOfDustArena") == nil and Arenas.get("GatesOfDustArena").gate.Parent == nil, "gates open, boss gone")
run(40, heal)
check(Arenas.boss("GatesOfDustArena") == nil, "story bosses never respawn")

-- Ankh-Vor
enter("BoneDunesArena")
check(ankh.state == "Intro", "the scourge wakes")
run(5, heal)
exercise(ankh, "p1")
run(12, heal)
check(encounters("Shadow") > 0 and encounters("Feathers") > 0, "dives cast shadows and feathers fly")
hit(ankh, ankh.combatant.humanoid.MaxHealth)
check(math.abs(fraction(ankh) - 0.7) < 1e-4, "seventy percent threshold")
run(3.5, heal)
check(ankh.memory.vortexes and #ankh.memory.vortexes == 2, "two vortexes patrol")
exercise(ankh, "p2")
check(encounters("Screech") > 0 and alice:GetAttribute("OZ_InputLagUntil") ~= nil, "the screech delays input")
run(10, heal)
for _ = 1, 40 do
	if ankh.state == "Dying" then break end
	if ankh.state == "Fighting" or ankh.state == "Staggered" then hit(ankh, 500) end
	run(0.5, heal)
end
run(6, heal)
check(data().Progression.bossesDefeated.ankh_vor and data().Progression.regionsUnlocked.Region2, "future canal eligibility is recorded")
check(not Grid:IsRegionUnlocked("Region2_Gardens"), "both victories leave Region 2 sealed")
check(workspace:FindFirstChild("OzRegionGates") ~= nil, "gates exist")
local vortex = 0
for _, child in workspace:GetChildren() do if child.Name == "OzVortex" then vortex += 1 end end
check(vortex == 0, "vortexes are cleared away")
check(data().Quest.bossesSlain == 2, "both kills counted once")

-- an older save keeps remote shrine history without opening the region
Data.update(alice, function(draft) draft.DiscoveredLocations["Monolith:Forges"] = true; return true end)
run(0.5)
check(data().Progression.regionsUnlocked.Region3, "a kindled shrine retains historical eligibility")
check(not Grid:IsRegionUnlocked("Region3_Forges"), "the Forges remain sealed")

-- the record survives a save round trip
local copy = Schema.clone(data()); Schema.sanitize(copy)
check(copy.Progression.bossesDefeated.ankh_vor and copy.Progression.movementUnlocks.dashUnlocked, "sanitize keeps progression")
copy.Progression.movementUnlocks = {}
Schema.sanitize(copy)
check(copy.Progression.movementUnlocks.dashUnlocked and copy.Progression.movementUnlocks.airDashUnlocked, "older victories restore both movement rewards")
Flags.newJourney(copy.Progression)
check(not copy.Progression.bossesDefeated.khem_ra and copy.Progression.movementUnlocks.dashUnlocked, "NG+ keeps the dash")

SCRIPT("client"):Destroy()
SCRIPT("server"):Destroy()
run(6)
local remaining = SIM.connections() - baseline
if remaining > 0 then
	for s in SIM.signals do for _, f in s.list do print("      left:", debug.info(f, "sl")) end end
end
check(remaining <= 0, "teardown releases connections: " .. remaining)
check(next(SIM.bound) == nil and next(SIM.actions) == nil, "intro camera and controller bindings released")
print(checks .. " boss checks passed")
