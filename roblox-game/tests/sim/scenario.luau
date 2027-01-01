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
	char.PrimaryPart = root
	return char, h, root
end

local player = Instance.new("Player"); player.Name = "Tester"
player.CharacterAdded = SIM.signal(); player.CharacterRemoving = SIM.signal()
local char, humanoid, root = makeCharacter()
char.Parent = workspace; player.Character = char; table.insert(SIM.players, player)

BOOT()
run(0.5)
local Combat = LOAD("CombatService")
local action = game:GetService("ReplicatedStorage").Events.CombatAction
local seq = 0
local function send(intent, dir) seq += 1; action.OnServerEvent:Fire(player, intent, dir, seq) end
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
print(`{checks} server scenario checks passed`)
