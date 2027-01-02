local DT = 1 / 60
local checks = 0
local function check(c, name) if not c then error("FAILED: " .. name, 2) end checks += 1 print("  ok  " .. name) end
local function run(seconds, each) for _ = 1, math.floor(seconds / DT) do if each then each() end SIM.frame(DT) end end

local Players = game:GetService("Players")
local spawnPad = Instance.new("SpawnLocation"); spawnPad.CFrame = CFrame.new(0, 0.5, 0); spawnPad.Parent = workspace

local function makeCharacter()
	local char = Instance.new("Model")
	local function part(name, offset)
		local p = Instance.new("Part"); p.Name = name; p.Size = Vector3.new(1, 1, 1); p.CFrame = CFrame.new(offset); p.Parent = char; return p
	end
	local root = part("HumanoidRootPart", Vector3.new(0, 3, 0)); root.Size = Vector3.new(2, 2, 1)
	part("RightHand", Vector3.new(1.5, 2.5, 0)); part("LeftLowerArm", Vector3.new(-1.5, 3, 0))
	local h = Instance.new("Humanoid"); h.RigType = Enum.HumanoidRigType.R15; h.Parent = char
	h.SeatPart = true -- seated humanoids skip the anti-teleport check; the test jumps around a lot
	char.PrimaryPart = root
	return char, h, root
end

local player = Instance.new("Player"); player.Name = "Tester"
player.CharacterAdded = SIM.signal(); player.CharacterRemoving = SIM.signal()
player.UserId = 1; player.Parent = Players
local char, humanoid, root = makeCharacter()
char.Parent = workspace; player.Character = char; table.insert(SIM.players, player)

SIM.spawner = function(p)
	if p.Character then p.CharacterRemoving:Fire(p.Character); p.Character:Destroy() end
	char, humanoid, root = makeCharacter()
	char.Parent = workspace; p.Character = char; p.CharacterAdded:Fire(char)
end

SEED_LEGACY(player)
BOOT()
run(0.1)
SELECT_SLOT(player)
run(0.5)
local Combat = LOAD("CombatService")
local remotes = game:GetService("ReplicatedStorage").Ozymandian.Remotes
local action = remotes.CombatAction
local seq = 0
local function packet(name, payload) seq += 1; return { name = name, epoch = player:GetAttribute("OZ_SlotEpoch"), seq = seq, sentAt = SIM.time, payload = payload } end
local function send(intent, dir) action.OnServerEvent:Fire(player, packet("CombatAction", { intent = intent, dir = dir })) end
local function find(name) return workspace:FindFirstChild(name) end
local function count(remote, key, value)
	local n = 0
	for _, e in SIM.log do if e.remote == remote and e.data[key] == value then n += 1 end end
	return n
end
local function place(position, lookAt) char:PivotTo(CFrame.lookAt(position, Vector3.new(lookAt.X, position.Y, lookAt.Z))) end

check(char:FindFirstChild("OzWeapon") ~= nil and #Combat.alivePlayers() == 1, "player equipped and registered")
local boss = find("OZYMANDIAS")
check(boss ~= nil and find("Straw Sentinel") ~= nil, "boss and dummies spawned")

-- Remote validation: junk must be ignored without errors.
action.OnServerEvent:Fire(player, 5, "x", {})
action.OnServerEvent:Fire(player, "GodMode", Vector3.new(0/0, 0, 0), -1)

-- Player sweep hits a dummy exactly once per swing.
local dummy = find("Straw Sentinel")
local dh = dummy:FindFirstChildOfClass("Humanoid")
place(dummy.PrimaryPart.Position + Vector3.new(0, 0, 4), dummy.PrimaryPart.Position)
run(0.6)
send("Light"); run(1)
check(dh.Health == 300 - 20, "one swing = one registration (20 damage)")
send("Light"); run(0.55); send("Light"); run(0.6); send("Light"); run(1.3)
check(dh.Health < 300 - 20 - 20, "combo keeps hitting")

-- Enter the arena.
local bh = boss:FindFirstChildOfClass("Humanoid")
local broot = boss.PrimaryPart
local function keepAlive() humanoid.Health = 100 end
place(broot.Position * Vector3.new(1, 0, 1) + Vector3.new(0, 3, 30), broot.Position)
run(0.2)
check(boss:GetAttribute("OZ_BossState") == "DetectTarget", "boss detects a challenger")
local states = {}
local function observe() keepAlive(); states[boss:GetAttribute("OZ_BossState")] = true end
run(40, observe)
check(states.ClosingDistance and states.TelegraphedAttack and states.AoESlam, "phase one closes distance, telegraphs and slams")
check(count("BossStateSync", "type", "Telegraph") > 3 and count("BossStateSync", "type", "Strike") > 3, "telegraphs precede strikes")
check(count("HitReplicate", "kind", "Hit") > 0, "boss attacks land on a passive player")

-- Attack the boss.
local function frontOfBoss()
	local look = broot.CFrame.LookVector
	place(Vector3.new(broot.Position.X, 3, broot.Position.Z) + look * 5, broot.Position)
end
local before = bh.Health
for _ = 1, 8 do -- the boss may stagger us mid-swing, so allow retries
	if bh.Health < before then break end
	frontOfBoss(); send("Light"); run(1.1, keepAlive)
end
check(bh.Health < before, "sweep volume reaches the Colossus")

-- Parry a telegraphed blow.
local parried = false
local parries = count("HitReplicate", "kind", "Parry")
for _ = 1, 60 * 40 do
	keepAlive()
	local move = boss:GetAttribute("OZ_BossPose")
	local windup = boss:GetAttribute("OZ_BossWindup")
	local t = SIM.time - boss:GetAttribute("OZ_BossStart")
	if boss:GetAttribute("OZ_BossState") == "TelegraphedAttack" and (move == "Sweep" or move == "Overhead") and t >= windup - 0.08 and t < windup - 0.05 then
		frontOfBoss(); send("BlockStart")
		run(0.2, keepAlive); send("BlockEnd")
		if count("HitReplicate", "kind", "Parry") > parries then parried = true break end
	end
	SIM.frame(DT)
end
check(parried, "parry window deflects a boss attack")

-- Break posture.
local combatant
local stunned = false
run(3, keepAlive)
for _ = 1, 40 do
	if boss:GetAttribute("OZ_BossState") == "VulnerableStun" then stunned = true break end
	frontOfBoss(); send("HeavyStart"); send("HeavyRelease"); run(1.45, keepAlive)
	LOAD("CombatService") -- stamina refills below
	run(0.6, keepAlive)
end
check(stunned, "sustained pressure breaks posture into VulnerableStun")

-- Phase two.
run(5, keepAlive)
bh.Health = 705
for _ = 1, 10 do
	if boss:GetAttribute("OZ_BossState") == "PhaseTransition" then break end
	frontOfBoss(); send("Light"); run(1.2, keepAlive)
end
check(boss:GetAttribute("OZ_BossState") == "PhaseTransition", "phase transition at half health")
local dust = 0
for _, d in workspace.OzArena:GetDescendants() do if d.ClassName == "ParticleEmitter" and d.Enabled then dust += 1 end end
check(dust == 5, "sandstorm enabled")
local held = bh.Health
frontOfBoss(); send("Light"); run(0.6, keepAlive)
check(bh.Health == held, "invulnerable while transitioning")
states = {}
place(Vector3.new(broot.Position.X, 3, broot.Position.Z + 25), broot.Position)
local poses = {}
run(90, function() observe(); poses[boss:GetAttribute("OZ_BossPose")] = true end)
check(poses.Backhand and poses.Raise, "phase two uses new patterns")
check(count("BossStateSync", "type", "Shockwave") > 0, "phase two slam sends a shockwave")

-- Leaving the arena resets the encounter.
place(Vector3.new(0, 3, 0), Vector3.new(0, 3, -10))
run(8)
boss = find("OZYMANDIAS")
bh = boss:FindFirstChildOfClass("Humanoid")
check(bh.Health == bh.MaxHealth and boss:GetAttribute("OZ_BossState") == "Idle", "empty arena resets the boss")

-- Kill and respawn.
broot = boss.PrimaryPart
frontOfBoss(); run(0.2)
bh.Health = 705; frontOfBoss(); send("Light"); run(1, keepAlive); run(5, keepAlive)
bh.Health = 5
for _ = 1, 10 do
	if count("BossStateSync", "type", "Defeated") > 0 then break end
	frontOfBoss(); send("Light"); run(1.2, keepAlive)
end
check(count("BossStateSync", "type", "Defeated") == 1, "boss can be defeated")
place(Vector3.new(0, 3, 0), Vector3.new(0, 3, -10))
run(32)
check(find("OZYMANDIAS"):FindFirstChildOfClass("Humanoid").Health == 1400, "boss respawns")

-- Player death.
humanoid:TakeDamage(1000); run(0.5)
local last
for _, e in SIM.log do if e.remote == "StateSync" then last = e.data end end
check(last.state == "Dead", "death is synced to the owner")

---------------------------------------------------------------- Phase 1: data, death, equipment, security
local Data = LOAD("DataService")
local function data() return Data.peek(player) end
local function invoke(name, payload) return remotes:FindFirstChild(name).OnServerInvoke(player, packet(name, payload)) end
local function uidOf(itemId) for _, slot in data().Inventory do if slot.itemId == itemId then return slot.uid end end end

check(SIM.groups.OzPlayers.OzEnemies == false and SIM.groups.OzPlayers.OzPhantoms == false, "players cannot shove enemies or phantoms")
check(root.CollisionGroup == "OzPlayers" and find("OZYMANDIAS").PrimaryPart.CollisionGroup == "OzEnemies", "collision groups assigned")
check(uidOf("rem_colossus") ~= nil and uidOf("star_metal") ~= nil and data().Quest.kills.colossus, "the felled Colossus left his remembrance")
check(#data().Inventory == 5 + 2 and data().Equipment.MainHand ~= nil, "starter kit granted once")

-- The boss kill paid out, and that death (with essence in hand) left it all in a marker.
check(data().DeathMarker.Exists and data().DeathMarker.LostEssenceAmount == 2000 and data().Essence == 0, "death drops the boss reward into the marker")
local dead = char
run(4.5)
check(player.Character ~= dead and humanoid.Health == 100 and #Combat.alivePlayers() == 1, "respawns after death")
check((root.Position - Vector3.new(16, 4, 16)).Magnitude < 0.5, "respawns at the current monolith")

-- Dying again with nothing keeps the old marker.
local Interactions = LOAD("InteractionService")
local function interact(id) remotes.Interact.OnServerEvent:Fire(player, packet("Interact", { id = id })) run(0.4) end
check(find("OzBloodstain") ~= nil, "a bloodstain model marks the spot")
local at = data().DeathMarker.Position
char:PivotTo(CFrame.lookAt(Vector3.new(at[1] + 30, at[2], at[3]), Vector3.new(at[1], at[2], at[3]))); interact("Blood:1")
check(data().Essence == 0, "no pickup from 30 studs")
char:PivotTo(CFrame.lookAt(Vector3.new(at[1] + 5, at[2], at[3]), Vector3.new(at[1] + 10, at[2], at[3]))); interact("Blood:1")
check(data().Essence == 0, "no pickup with your back to it")
char:PivotTo(CFrame.lookAt(Vector3.new(at[1] + 5, at[2], at[3]), Vector3.new(at[1], at[2], at[3]))); interact("Blood:1")
check(data().Essence == 2000 and not data().DeathMarker.Exists and find("OzBloodstain") == nil, "retrieving it recovers the essence")

humanoid:TakeDamage(1000); run(4.5)
check(data().DeathMarker.LostEssenceAmount == 2000 and data().Essence == 0, "dying again drops it again")
humanoid:TakeDamage(1000); run(4.5)
check(not data().DeathMarker.Exists and data().Essence == 0 and find("OzBloodstain") == nil, "a second death destroys the bloodstain for good")
data().Essence = 2000

-- Equipment and weight tiers.
char:PivotTo(CFrame.new(40, 3, 40)); run(6)
check(player:GetAttribute("OZ_Tier") == "Medium", "starter load is Medium")
check(invoke("EquipItem", { uid = uidOf("colossus_plate") }).ok and player:GetAttribute("OZ_Tier") == "Overloaded", "plate overloads")
check(invoke("EquipItem", { uid = uidOf("legion_mail") }).ok and player:GetAttribute("OZ_Tier") == "Heavy", "mail is Heavy")
check(invoke("UnequipItem", { slot = "Chest" }).ok and invoke("UnequipItem", { slot = "OffHand" }).ok, "unequip armor and shield")
check(player:GetAttribute("OZ_Tier") == "Light" and char:FindFirstChild("OzShield") == nil, "bare load is Light, shield removed")
check(invoke("UnequipItem", { slot = "MainHand" }).error == "Required", "cannot go unarmed")
check(invoke("EquipItem", { uid = "i999" }).error == "NotOwned", "cannot equip what you do not own")
local mine = Combat.combatantOf(player)
send("Dodge", Vector3.new(1, 0, 0)); run(0.05)
check(mine.machine.state == "Dodging" and mine.machine.tier == "Light" and mine.machine.stamina == 82, "light roll costs 18")
check(invoke("EquipItem", { uid = uidOf("wanderer_wraps") }).error == "InCombat", "no gear changes mid-action")
run(2)

-- Spatial feasibility and hostile packets.
char:PivotTo(CFrame.new(40, 80, 40)); send("Dodge", Vector3.new(1, 0, 0)); run(0.05)
check(mine.machine.state ~= "Dodging", "no dodging in mid-air")
char:PivotTo(CFrame.new(40, 3, 40)); run(3)
local stamina = mine.machine.stamina
action.OnServerEvent:Fire(player, packet("CombatAction", { intent = "Dodge", dir = Vector3.new(0/0, 0, 0) }))
action.OnServerEvent:Fire(player, packet("CombatAction", { intent = "Dodge", dir = Vector3.new(9e9, 0, 0) }))
action.OnServerEvent:Fire(player, packet("CombatAction", { intent = "Dodge", extra = true }))
action.OnServerEvent:Fire(player, packet("CombatAction", { intent = "GodMode" }))
action.OnServerEvent:Fire(player, { name = "CombatAction", payload = { intent = "Dodge" } })
action.OnServerEvent:Fire(player, packet("CombatAction", { intent = "Dodge" }), "extra")
action.OnServerEvent:Fire(player, "Dodge")
run(0.05)
check(mine.machine.state == "Idle" and mine.machine.stamina == stamina, "malformed packets change nothing")
local limited = 0
for _ = 1, 40 do if invoke("GetProfile", {}).error == "RateLimited" then limited += 1 end end
check(limited >= 30 and player.kicked == nil, "floods are throttled")
for _ = 1, 200 do invoke("GetProfile", {}) end
check(player.kicked ~= nil, "sustained abuse is removed")

-- Speed hack: two impossible windows in a row snap the character back.
char:PivotTo(CFrame.new(40, 3, 40)); run(1.2)
humanoid.SeatPart = nil
for i = 1, 4 do char:PivotTo(CFrame.new(40 + i * 120, 3, 40)); run(0.55) end
check(root.Position.X < 400, "server rejects impossible movement")
humanoid.SeatPart = true
run(2)
-- Resting, persistence.
player.kicked = nil
run(12)
char:PivotTo(CFrame.new(180, 3, -66)); run(0.1)
local Monoliths = LOAD("MonolithService")
humanoid.Health = 10
Monoliths.rest(player, "CourtGate")
check(data().CurrentMonolith == "Threshold", "cannot rest at a distant monolith")
Monoliths.rest(player, "Pilgrim")
check(data().CurrentMonolith == "Pilgrim" and humanoid.Health == 100 and data().DiscoveredLocations["Monolith:Pilgrim"], "resting sets respawn and heals")
data().DiscoveredLocations.Legs = true
Players.PlayerRemoving:Fire(player)
check(SIM.saves.Player_1.Slots["1"].Essence == 2000 and SIM.profiles.Player_1:IsActive() == false, "profile saved and released on leave")
player:SetAttribute("OzStanzas", 0)
Players.PlayerAdded:Fire(player); run(0.1); SELECT_SLOT(player); run(0.5)
check(data().CurrentMonolith == "Pilgrim" and #data().Inventory == 5 + 2 and player:GetAttribute("OzStanzas") == 1, "rejoin restores progress without duplicating gear")
check((root.Position - Vector3.new(180, 4, -64)).Magnitude < 0.5, "spawns at the saved monolith")

Players.PlayerRemoving:Fire(player)
SIM.failLoad = true
Players.PlayerAdded:Fire(player); run(0.2)
check(player.kicked ~= nil and data() == nil and SIM.saves.Player_1.Slots["1"].Essence == 2000, "a failed load never overwrites the save")
print(`{checks} server scenario checks passed`)
