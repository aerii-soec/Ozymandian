-- Phases 4 and 5 end to end: monoliths, levelling, storage, death loop, world objects, multiplayer,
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
local hud = alice.PlayerGui.OzHud
local menu = alice.PlayerGui.OzMenu
local Menu = CLIENT("UI/MenuController")

---------------------------------------------------------------- monoliths
check(invoke(alice, "LevelUp", { stat = "Vigor" }).error == "NotResting", "no levelling away from a monolith")
local Enemies = LOAD("EnemyBase")
local husk
for _, e in Enemies.all() do if e.spec.name == "Sand Husk" then husk = e end end
local firstHusk = husk.model
husk.combatant.humanoid:TakeDamage(1000); run(5)
check(husk.model == nil, "a slain husk stays dead")
local dummyHealth = workspace:FindFirstChild("Straw Sentinel"):FindFirstChildOfClass("Humanoid")
dummyHealth.Health = 40

place(alice, Vector3.new(16, 3, 16), Vector3.new(16, 3, 10))
hum().Health = 30
Combat.combatantOf(alice).machine.flask = 0
data().FlaskCharges = 0
interact(alice, "Monolith:Threshold")
check(alice:GetAttribute("OZ_Resting") == "Threshold", "the monolith prompt rests")
check(hum().Health == hum().MaxHealth and data().FlaskCharges == 3, "health and vials restored")
check(data().DiscoveredLocations["Monolith:Threshold"] == true, "discovery persisted")
check(husk.model ~= nil and husk.model ~= firstHusk and husk.combatant.humanoid.Health == 120, "resting respawns the husk at home")
check(workspace:FindFirstChild("Straw Sentinel"):FindFirstChildOfClass("Humanoid").Health == 300, "and restores every enemy")
run(0.2)
check(menu.Enabled and Menu.mode() == "Level", "the monolith menu opens on level up")

---------------------------------------------------------------- levelling, storage, travel
data().Essence = 100
local result = invoke(alice, "LevelUp", { stat = "Vigor" })
check(result.ok and data().Level == 2 and data().Essence == 50 and hum().MaxHealth == 108, "levelling spends essence and raises health")
check(invoke(alice, "LevelUp", { stat = "Vigor" }).error == "NotEnoughEssence", "the price rises with level")
check(invoke(alice, "LevelUp", { stat = "Luck" }).error == "InvalidPayload", "unknown stats are rejected by schema")
local mail = uidOf("legion_mail")
check(invoke(alice, "Deposit", { uid = mail }).ok and #data().Storage == 1 and uidOf("legion_mail") == nil, "deposit to storage")
Menu.open("Storage"); run(0.1)
check(menu.Enabled, "storage tab renders")
check(invoke(alice, "Withdraw", { uid = mail }).ok and #data().Storage == 0, "withdraw")
check(invoke(alice, "Travel", { id = "Pilgrim" }).error == "Undiscovered", "cannot travel to an unkindled monolith")
data().DiscoveredLocations["Monolith:Pilgrim"] = true
Menu.open("Travel"); run(0.1)
result = invoke(alice, "Travel", { id = "Pilgrim" })
check(result.ok and (root().Position - Vector3.new(180, 4, -64)).Magnitude < 1 and data().CurrentMonolith == "Pilgrim", "fast travel")
check(alice:GetAttribute("OZ_Resting") == nil and not menu.Enabled, "travelling ends the rest and closes the menu")
place(alice, Vector3.new(16, 3, 16), Vector3.new(16, 3, 10))
interact(alice, "Monolith:Threshold")
place(alice, Vector3.new(60, 3, 60), Vector3.new(60, 3, 50)); run(0.2)
check(alice:GetAttribute("OZ_Resting") == nil, "walking away ends the rest")

---------------------------------------------------------------- vial
run(6)
hum().Health = 20
act(alice, "Heal"); run(0.3)
check(alice.Character:GetAttribute("OZ_State") == "Drinking" and hum().Health == 20 and data().FlaskCharges == 2, "drinking spends a vial, healing comes later")
run(0.6)
check(math.abs(hum().Health - (20 + hum().MaxHealth * 0.45)) < 0.5, "then heals")
run(1)

---------------------------------------------------------------- loot, dialogue, requirements
place(alice, Vector3.new(-147, 3, -55), Vector3.new(-147, 3, -61)); run(0.3)
local Interaction = CLIENT("InteractionController")
check(Interaction.current() == "Take", "the client offers the corpse you face")
Interaction.beginHold(); run(0.4)
check(uidOf("colossus_greatsword") ~= nil and data().DiscoveredLocations["Loot:greatsword"], "item taken from the corpse")
local count = #data().Inventory
interact(alice, "Loot:greatsword")
check(#data().Inventory == count, "a corpse gives only once")
check(workspace.OzWorldObjects.Corpse_greatsword.Glint.Transparency == 1, "and stops glinting for you")
run(6)
check(invoke(alice, "EquipItem", { uid = uidOf("colossus_greatsword") }).ok, "equip without the stats")
local mine = Combat.combatantOf(alice)
check(mine.impact == 0.2 and mine.machine.speed < 0.6, "unmet: 80% weaker and slower")
check(alice.Character:GetAttribute("OZ_WeaponClass") == "Great", "weapon model swapped")
data().Stats.Strength, data().Stats.Dexterity = 14, 6
LOAD("InventoryService").recalculate(alice)
check(mine.impact == 1 and mine.damageMultiplier > 2, "met: full greatsword damage")
data().Stats.Strength, data().Stats.Dexterity = 0, 0
invoke(alice, "EquipItem", { uid = uidOf("ruin_sword") })
place(alice, Vector3.new(-14, 3, 14), Vector3.new(-14, 3, 9))
interact(alice, "Talk:Traveller"); run(0.1)
local spoken = false
for _, d in alice.PlayerGui.OzInteract:GetDescendants() do spoken = spoken or (type(d.Text) == "string" and string.find(d.Text, "Traveller") ~= nil and d.Visible) end
check(spoken, "dialogue is shown")

---------------------------------------------------------------- shortcut and fog gate
local gate = workspace.OzWorldObjects.Gate
local closed = gate.CFrame.Position.Y
place(alice, Vector3.new(137, 3, -70), Vector3.new(142, 3, -70))
interact(alice, "Door:SunkenGate")
check(gate.CFrame.Position.Y == closed and not data().DiscoveredLocations["Door:SunkenGate"], "the gate will not open from the far side")
place(alice, Vector3.new(147, 3, -70), Vector3.new(142, 3, -70))
interact(alice, "Door:SunkenGate")
check(gate.CFrame.Position.Y < closed and not gate.CanCollide and data().DiscoveredLocations["Door:SunkenGate"], "shortcut opens and persists")

place(alice, Vector3.new(0, 3, -55), Vector3.new(0, 3, -124))
interact(alice, "Fog:Court")
check(alice:GetAttribute("OZ_PassedFog") == true and root().Position.Z < -60, "passed the fog into the court")
run(1, function() hum().Health = hum().MaxHealth end)
local boss = hud:FindFirstChildOfClass("CanvasGroup")
check(boss.Visible and boss.GroupTransparency == 0, "boss bar fades in")

---------------------------------------------------------------- death loop
data().Essence = 777
place(alice, Vector3.new(0, 3, -90), Vector3.new(0, 3, -124))
hum():TakeDamage(1000); run(4.5)
local marker = data().DeathMarker
check(marker.Exists and marker.LostEssenceAmount == 777 and math.abs(marker.Position[3] + 90) < 1, "bloodstain at the exact spot")
check(alice:GetAttribute("OZ_PassedFog") == nil and data().FlaskCharges == 3, "respawn clears the fog pass and refills vials")

---------------------------------------------------------------- multiplayer
local bob = makePlayer(2, "Bob")
SEED_LEGACY(bob); Players.PlayerAdded:Fire(bob); run(0.1); SELECT_SLOT(bob); run(1)
local eve = makePlayer(3, "Eve")
SEED_LEGACY(eve); Players.PlayerAdded:Fire(eve); run(0.1); SELECT_SLOT(eve); run(1)
local Multi = LOAD("MultiplayerService")
check(bob.Character ~= nil and eve.Character ~= nil and #Combat.alivePlayers() == 3, "three players in the server")
place(alice, Vector3.new(50, 3, 40), Vector3.new(50, 3, 30))
place(bob, Vector3.new(54, 3, 40), Vector3.new(50, 3, 40))
place(eve, Vector3.new(-40, 3, 90), Vector3.new(-40, 3, 80))
check(invoke(eve, "Multiplayer", { action = "Invade" }).error == "NoWorlds", "solo, closed worlds cannot be invaded")
check(invoke(bob, "Multiplayer", { action = "PlaceSign" }).ok and workspace:FindFirstChild("OzSummonSign") ~= nil, "summon sign placed")
interact(bob, "Sign:2")
check(Multi.role(bob) == "Solo", "you cannot summon yourself")
place(alice, Vector3.new(50, 3, 40), root(bob).Position)
interact(alice, "Sign:2")
check(Multi.role(alice) == "Host" and Multi.role(bob) == "CoOpPhantom" and workspace:FindFirstChild("OzSummonSign") == nil, "summoned as a phantom")
check(bob.Character:FindFirstChild("OzPhantom") ~= nil and root(bob):FindFirstChild("OzNameTag") ~= nil, "phantom tint and name tag")
check(not Combat.canDamage(Combat.combatantOf(bob), Combat.combatantOf(alice)), "phantom cannot harm the host")
check(invoke(eve, "Multiplayer", { action = "Invade" }).ok and Multi.role(eve) == "Invader", "the host with company is invaded")
check((root(eve).Position - root(alice).Position).Magnitude > 20, "invader arrives at a distance")
local sentinel
for _, e in Enemies.all() do if e.spec.name == "Straw Sentinel" then sentinel = e end end
check(not Combat.canDamage(Combat.combatantOf(eve), sentinel.combatant) and Combat.canDamage(Combat.combatantOf(bob), sentinel.combatant), "invader neutral to world enemies")
check(invoke(alice, "Multiplayer", { action = "Invade" }).error == "Unavailable", "a host cannot invade")
place(alice, Vector3.new(16, 3, 16), Vector3.new(16, 3, 10))
interact(alice, "Monolith:Threshold")
check(alice:GetAttribute("OZ_Resting") == nil, "monoliths are closed while worlds are joined")

-- Lag compensated PvP: the swing lands on where the target was on the attacker's screen.
run(6)
place(alice, Vector3.new(80, 3, 40), Vector3.new(80, 3, 30))
place(eve, Vector3.new(80, 3, 35), Vector3.new(80, 3, 40))
place(bob, Vector3.new(81, 3, 36), Vector3.new(81, 3, 20))
run(0.5)
local aliceBefore, eveBefore, bobBefore = hum(alice).Health, hum(eve).Health, hum(bob).Health
act(alice, "Light"); run(0.9)
check(hum(eve).Health < eveBefore, "host's swing hits the invader")
check(hum(bob).Health == bobBefore and hum(alice).Health == aliceBefore, "and passes through the phantom")
run(1)
eveBefore = hum(eve).Health
act(alice, "Light"); run(0.22)
place(eve, Vector3.new(80, 3, 60), Vector3.new(80, 3, 40)) -- moves out just before the blade is live
run(0.08)
check(hum(eve).Health < eveBefore, "rewound to the attacker's view within the ping window")
run(2)
eveBefore = hum(eve).Health
act(alice, "Light"); run(0.9)
check(hum(eve).Health == eveBefore, "no hit on a target that left long ago")

-- The invader falls: host and phantom are rewarded, capacity frees up.
local before = data(bob).Essence
hum(eve):TakeDamage(1000); run(0.3)
check(Multi.role(eve) == "Solo" and data(bob).Essence > before, "repelling the invader pays")
run(4.5)
check(invoke(bob, "Multiplayer", { action = "Leave" }).ok and Multi.role(bob) == "Solo" and Multi.role(alice) == "Solo", "phantom goes home")
check(bob.Character:FindFirstChild("OzPhantom") == nil and root(bob):FindFirstChild("OzNameTag") == nil, "visuals removed")
Menu.open("Worlds"); run(0.1)
check(menu.Enabled, "worlds menu renders")
Menu.close(); run(0.1)

---------------------------------------------------------------- weapon art, client side
run(6)
local Character = CLIENT("CharacterController")
UIS.InputBegan:Fire({ KeyCode = Enum.KeyCode.F, UserInputType = Enum.UserInputType.Keyboard }, false); run(0.1)
check(Character.get().machine.action == "ArtCleave" and alice.Character:GetAttribute("OZ_Action") == "ArtCleave", "weapon art predicted and confirmed")
run(2)
UIS.InputBegan:Fire({ KeyCode = Enum.KeyCode.G, UserInputType = Enum.UserInputType.Keyboard }, false); run(0.1)
check(Character.get().machine.state == "Drinking" and alice.Character:GetAttribute("OZ_State") == "Drinking", "vial from the keyboard")
run(2)

---------------------------------------------------------------- world object placement
local world = workspace.OzWorldObjects
local blocked = {}
local monuments = workspace:FindFirstChild("Monuments")
for _, model in world:GetChildren() do
	if string.sub(model.Name, 1, 7) == "Corpse_" and monuments then
		local at = model.Torso.Position
		for _, part in monuments:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then
				local l, half = part.CFrame:PointToObjectSpace(Vector3.new(at.X, 1, at.Z)), part.Size / 2
				if math.abs(l.X) <= half.X + 1 and math.abs(l.Y) <= half.Y and math.abs(l.Z) <= half.Z + 1 then
					blocked[model.Name] = true
				end
			end
		end
	end
end
local Objects = LOADSHARED("Config/WorldObjectConfig")
for _, spot in { Objects.Traveller, table.unpack(Objects.Husks) } do
	for _, part in monuments:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide then
			local l, half = part.CFrame:PointToObjectSpace(Vector3.new(spot.x, 2, spot.z)), part.Size / 2
			if math.abs(l.X) <= half.X + 1 and math.abs(l.Y) <= half.Y and math.abs(l.Z) <= half.Z + 1 then blocked[spot.name or "Traveller"] = true end
		end
	end
end
for name in blocked do print("      inside a monument: " .. name) end
check(monuments ~= nil and next(blocked) == nil, "no corpse, husk or traveller is buried inside a monument")

---------------------------------------------------------------- anti-cheat
local Guard = SECURITY("AntiExploitGuard")
hum(bob).SeatPart = nil
place(bob, Vector3.new(100, 3, 100), Vector3.new(100, 3, 90)); Guard.allowTeleport(bob); run(1.6)
place(bob, Vector3.new(400, 3, 100), Vector3.new(400, 3, 90)); run(0.7)
check(Guard.flagCount(bob, "Teleport") == 1 and math.abs(root(bob).Position.X - 100) < 1, "teleport hack snapped back")
for i = 1, 12 do place(bob, Vector3.new(100 + i * 0.01, 60 + i * 0.1, 100), Vector3.new(100, 60, 90)); run(0.5) end
check(Guard.flagCount(bob, "Fly") >= 1 and root(bob).Position.Y < 10, "flight detected and grounded")
for _ = 1, 20 do act(bob, "Light"); run(0.05) end
check(Guard.flagCount(bob, "AttackFlood") >= 1, "attack rapid-fire flagged")
run(3)
local theirs = Combat.combatantOf(bob)
LOADSHARED("Combat/CharacterStateMachine").stagger(theirs.machine, SIM.time, 1)
act(bob, "Dodge")
check(theirs.machine.buffer == nil, "packets during stagger are dropped, not buffered")

-- No-clip: stepping straight through the Sunken Gate's wall.
hum(bob).SeatPart = nil
local cast = workspace.Raycast
place(bob, Vector3.new(139, 3, -85), Vector3.new(150, 3, -85)); Guard.allowTeleport(bob); run(1.6)
workspace.Raycast = function(w, origin, direction, params)
	if direction.Y == 0 and origin.X < 142 and origin.X + direction.X > 142 then return { Position = origin, Instance = workspace } end
	return cast(w, origin, direction, params)
end
place(bob, Vector3.new(145, 3, -85), Vector3.new(150, 3, -85)); run(0.3)
check(Guard.flagCount(bob, "NoClip") == 1 and root(bob).Position.X < 142, "walking through a wall is reversed")
workspace.Raycast = cast
hum(bob).SeatPart = true

---------------------------------------------------------------- teardown
Players.PlayerRemoving:Fire(bob); Players.PlayerRemoving:Fire(eve); run(0.2)
alice.CharacterAdded = alice.CharacterAdded
SCRIPT("client"):Destroy()
SCRIPT("server"):Destroy()
run(6)
local remaining = SIM.connections() - baseline
if remaining ~= 0 then
	print("      leaked connections: " .. remaining)
	for s in SIM.signals do
		if #s.list > 0 then
			for _, f in s.list do print("      ", debug.info(f, "sl")) end
		end
	end
end
check(remaining == 0, "teardown leaves no connection behind")
check(next(SIM.bound) == nil and next(SIM.actions) == nil, "no render-step or input bindings remain")
check(data(alice) == nil and SIM.saves.Player_1 ~= nil, "profiles were saved and released")
print(`{checks} progression and multiplayer checks passed`)
