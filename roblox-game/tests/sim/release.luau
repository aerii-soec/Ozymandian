-- Phase 14. Seed a real load through DataService before booting the server.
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

local alice = makePlayer(1, "Alice")
local bob = makePlayer(2, "Bob")
Players.LocalPlayer = alice
SERVER("Vendor/ProfileService")
local Schema = SERVER("Data/ProfileSchema")
local old = Schema.template()
Schema.grantStarter(old)
old.Version = 3
old.CurrentMonolith = "Forges"
old.Quest.kills.colossus = true
old.Quest.bossesSlain = 4
old.DeathMarker = { Exists = true, Position = { 640, 2, 5 }, LostEssenceAmount = 177 }
local sealed = {
	Aethelgard = "Region2_Gardens", Forges = "Region3_Forges",
	Orrery = "Region4_Orrery", Necropolis = "Region5_Necropolis",
}
for i = 2, 5 do old.Progression.regionsUnlocked["Region" .. i] = true end
for site, region in sealed do
	old.DiscoveredLocations["Monolith:" .. site] = true
	old.DiscoveredLocations["Region:" .. region] = true
end
SIM.saves.Player_1 = old
workspace:SetAttribute("OZ_UnlockAllRegions", true)
workspace:SetAttribute("OZ_OpenUnbuiltRegions", true)
BOOT()
run(0.1)
SELECT_SLOT(alice)
SELECT_SLOT(bob)
run(1.6)

local Release = LOADSHARED("Config/ReleaseContent")
local Data, Quests = LOAD("DataService"), LOAD("QuestService")
local Monoliths, Endings = LOAD("MonolithService"), LOAD("EndingService")
local Arenas = SERVER("Services/Combat/ArenaService")
local Progress = SERVER("Services/Progression/ProgressionService")
local Grid = SERVER("Services/OpenWorld/SpatialGridService")
local tags = game:GetService("CollectionService")
local function data() return Data.peek(alice) end
local function root() return alice.Character.HumanoidRootPart.Position end
local expected = { khem_ra = "GatesOfDustArena", ankh_vor = "BoneDunesArena" }
for _, def in LOADSHARED("Data/BossDatabase").List do
	local live = expected[def.id] ~= nil
	check(Release.boss(def.id) == live and def.implemented == live, "catalog eligibility " .. def.id)
	check((Arenas.get(def.arenaId) ~= nil) == live, "arena registration " .. def.arenaId)
end
check(not Release.boss("khem_ra", "BoneDunesArena") and not Release.boss("colossus"), "no aliases")
local bosses = tags:GetTagged("OZ_StoryBoss")
check(#bosses == 2, "exactly two story rigs")
for _, model in bosses do
	local id = model:GetAttribute("OZ_StoryBoss")
	check(expected[id] and Arenas.boss(expected[id]).definition.id == id, "unique story boss " .. id)
	expected[id] = nil
end
check(next(expected) == nil, "both IDs present")
check(#tags:GetTagged("OZ_Boss") == 0 and not LOAD("BossAIService").isAlive(), "no court or wardens")
check(not workspace:FindFirstChild("OzThrone") and not workspace.OzWorldObjects:FindFirstChild("FogGate"), "no throne or court fog")
check(not Endings.choose(alice, "GoldenMirage") and not Endings.continue(alice), "no ending or NG+")
check(not LOAD("MultiplayerService").invade(alice).ok, "invasions unavailable")
check(data().Quest.kills.colossus and not data().Progression.bossesDefeated.ozymandias, "legacy history grants no final kill")
check(Quests.stage(data()) == "Early" and not Progress:DefeatBoss("ozymandias", alice), "old kills do not advance quests")
check(data().CurrentMonolith == "Forges" and root().X == 16 and root().Z == 16, "fallback spawn retains checkpoint")
check(workspace.OzBloodstain.Orb.Position.X == 10 and data().DeathMarker.Position[1] == 640, "reachable bloodstain retains original coordinates")
check(Grid:IsRegionUnlocked("Region1_Desolation") and Release.monolith("Pilgrim"), "Wastes still active")
check(not Release.monolith("unknown") and not Release.contains(512, 0) and not Release.contains(0, -513), "reject unknown and outside")
check(Monoliths.rest(alice, "Threshold"), "returning player can rest in the Wastes")
for site in sealed do
	check(Monoliths.travel(alice, site).error == "RegionSealed", "rest menu rejects " .. site)
end
Monoliths.leave(alice)
for site, region in sealed do
	check(not Grid:IsRegionUnlocked(region), "release ignores both preview flags and old unlock " .. region)
	Grid:SetRegionUnlocked(region, true)
	check(not Grid:IsRegionUnlocked(region) and not Progress:UnlockRegion(region, bob), "reject direct unlock " .. region)
	check(Monoliths.mapTravel(alice, site).error == "RegionSealed", "reject travel " .. site)
	local point = LOADSHARED("Config/ProgressionConfig").monolith(site)
	alice.Character:PivotTo(CFrame.new(point.x, 4, point.z))
	check(not Monoliths.rest(alice, site), "reject remote rest " .. site)
	run(0.1)
	check(Release.contains(root().X, root().Z), "return across sealed border " .. region)
end
check(Progress:DefeatBoss("ankh_vor", bob) and Quests.stage(Data.peek(bob)) == "PostBoss1", "Ankh-Vor first")
check(Data.peek(bob).Progression.regionsUnlocked.Region2 and not Grid:IsRegionUnlocked("Region2_Gardens"), "eligibility only")
check(Progress:DefeatBoss("khem_ra", bob) and Quests.stage(Data.peek(bob)) == "PostBoss2", "both story victories")
check(Data.peek(bob).Progression.movementUnlocks.airDashUnlocked and Quests.stage(data()) == "Early", "rewards are personal")
check(not Progress:DefeatBoss("khem_ra", bob) and Data.peek(bob).Progression.endingChosen == "", "idempotent and no ending")
-- Late introductions and older dialogue flags must not make any hand-in impossible.
local npcs = LOADSHARED("Data/NPCDatabase")
local function talk(npc)
	local spot = npcs.Profiles[npc].spots[3]
	bob.Character:PivotTo(CFrame.new(spot.x, 4, spot.z))
	check(Quests.talk(bob, npc), "late conversation " .. npc)
end
Data.update(bob, function(draft)
	draft.Quest.flags.knows_extinguish = true
	draft.Quest.flags.vael_slain = true
	for _ = 1, 3 do Schema.addItem(draft, "star_metal") end
	return true
end)
talk("Mika")
check(Quests.choose(bob, "give").ok and Data.peek(bob).Quest.flags.mika_paid, "Mika still accepts metal")
Quests.close(bob)
talk("Kaelen")
check(Quests.choose(bob, "accept").ok and Data.peek(bob).Quest.flags.kaelen_accepted, "late watch accepted")
Quests.close(bob)
talk("Maiden")
check(Quests.choose(bob, "pack").ok, "recover glass after losing the merchant")
Quests.close(bob)
talk("Maiden")
check(Quests.choose(bob, "shard").ok and Data.peek(bob).Quest.flags.maiden_shard, "glass turn-in")
Quests.close(bob)
for _, def in LOADSHARED("Data/FieldBossDatabase").List do
	if Release.region(def.regionId) then
		alice.Character:PivotTo(CFrame.new(def.anchor[1], 4, def.anchor[2]))
		Grid.update()
		check(not Grid.fieldBoss(def.id), "field spawn denied " .. def.id)
	end
end
check(#tags:GetTagged("OZ_FieldBoss") == 0, "zero field bosses")
for _, flag in { "OZ_UnlockAllRegions", "OZ_OpenUnbuiltRegions" } do
	workspace:SetAttribute(flag, false)
	Progress.refreshRegions()
	workspace:SetAttribute(flag, true)
	Progress.refreshRegions()
end
local doors = 0
for _, part in workspace.OzRegionGates:GetChildren() do
	if part.Name == "SealedDoor" and part.CanCollide then doors += 1 end
end
check(doors == 4, "all four doors remain sealed")
print("Release checks", checks)
