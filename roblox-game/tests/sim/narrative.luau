-- Phases 6-8 end to end: lore, dialogue, quests, bosses, endings, New Game+.
-- (header shared with progression): monoliths, levelling, storage, death loop, world objects, multiplayer,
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


local QS, ES, LS, Inv, Ward = LOAD("QuestService"), LOAD("EndingService"), LOAD("LoreService"), LOAD("InventoryService"), LOAD("WardenService")
local Items, Lore = LOADSHARED("Data/ItemDatabase"), LOADSHARED("Data/ItemLoreDatabase")
local NPCs, Ins = LOADSHARED("Data/NPCDatabase"), LOADSHARED("Data/InscriptionData")
local Story, Schema = LOADSHARED("Config/StoryConfig"), nil
local Cine, Dialog, Inspect, Reader, Credits = CLIENT("CinematicController"), CLIENT("UI/DialogueUIController"), CLIENT("UI/ItemInspectUI"), CLIENT("LoreController"), CLIENT("UI/CreditsRollUI")
local Enemies = LOAD("EnemyBase")
local function safe(p) (p or alice).Character:SetAttribute("OZ_SafeUntil", SIM.time + 1e6) end
local function count(id) local n = 0 for _, s in data().Inventory do if s.itemId == id then n += 1 end end return n end
local function grant(id, n) for _ = 1, n or 1 do Data.update(alice, function(d) table.insert(d.Inventory, { uid = "i" .. d.NextUid, itemId = id, quantity = 1, upgradeLevel = 0 }) d.NextUid += 1 return true end) end end
local function story(action, id, option) run(0.4) return invoke(alice, "StoryAction", { action = action, id = id, option = option }) end
local function stand(x, z) place(alice, Vector3.new(x, 3, z + 5), Vector3.new(x, 3, z)) safe() run(0.2) end
local lastView
local tap = remotes.Story.OnClientEvent:Connect(function(p) if p.view then lastView = p.view elseif p.kind == "DialogueEnd" then lastView = nil end end)
local function talk(npc)
	local spot = alice:GetAttribute("OZ_Npc_" .. npc)
	local s = NPCs.Profiles[npc].spots[spot]
	stand(s.x, s.z)
	lastView = nil
	interact(alice, `Npc:{npc}:{spot}`)
	return lastView
end
local function has(id) if not lastView then return nil end for _, c in lastView.choices do if c.id == id then return c end end return nil end
local function pick(id) assert(has(id), "no choice " .. id .. " in: " .. (lastView and lastView.text or "nothing")) return story("Choose", id) end

---------------------------------------------------------------- data integrity
check(#Lore.Entries >= 25, `{#Lore.Entries} lore entries`)
local categories = {}
for _, e in Lore.Entries do
	categories[e.category] = (categories[e.category] or 0) + 1
	assert(#e.summary > 10 and #e.lore > 300, "thin entry " .. e.id)
end
check(categories.Weapon == 8 and categories.Remembrance == 4 and categories.ArmorSet >= 4 and categories.Consumable + categories.Talisman == 7, "required category counts")
for id, item in Items.Items do
	local entry = Lore.forItem(id)
	assert(entry, "item without lore: " .. id)
	local a, b = item.requirements or {}, entry.requirements
	assert(a.Strength == b.Strength and a.Dexterity == b.Dexterity, "requirements disagree: " .. id)
end
check(true, "every item has lore, and its stated requirements match the game")
for _, e in Lore.Entries do
	if not e.pieces then assert(Items.get(e.id), "lore for a missing item " .. e.id) end
	for _, p in e.pieces or {} do assert(Items.get(p), "missing piece " .. p) end
	for _, t in e.transpose or {} do for _, i in t.items do assert(Items.get(i), "transpose gives unknown " .. i) end end
end
local lines = 0
for id, profile in NPCs.Profiles do
	for _, stage in NPCs.Stages do
		local tree = assert(profile.trees[stage], id .. " lacks " .. stage)
		local reach = {}
		local function walk(n)
			if reach[n] then return end
			local node = assert(tree.nodes[n], `{id}/{stage}: missing node {n}`)
			reach[n] = true
			lines += 1
			if node.next then walk(node.next) end
			for _, c in node.choices or {} do
				if c.next then walk(c.next) end
				for _, a in c.actions or {} do if a.kind == "give" or a.kind == "giveOnce" or a.kind == "take" then assert(Items.get(a.key), "unknown item " .. a.key) end end
			end
		end
		for _, b in tree.entry do walk(b.node) end
		for n in tree.nodes do assert(reach[n], `{id}/{stage}: unreachable node {n}`) end
		assert(#profile.spots == 4, "spots")
	end
end
check(true, `4 NPCs x 5 stages: every link resolves and every node is reachable ({lines} lines)`)

---------------------------------------------------------------- placement
local points = {}
for id, p in NPCs.Profiles do for i, s in p.spots do points[`{id}{i}`] = s end end
for _, i in Ins.List do points["lore_" .. i.id] = i end
for _, w in Story.Wardens do points["boss_" .. w.id] = w end
for i, b in Story.Brethren do points["brother" .. i] = b end
points.throne = Story.Throne
local bad = {}
for _, folder in { "OzMonuments", "OzArena", "Monoliths", "OzWorldObjects" } do
	local f = workspace:FindFirstChild(folder)
	if f then
		for _, part in f:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide and part.Name ~= "Floor" then
				for name, s in points do
					local l, half = part.CFrame:PointToObjectSpace(Vector3.new(s.x, 2, s.z)), part.Size / 2
					if math.abs(l.X) <= half.X + 0.5 and math.abs(l.Y) <= half.Y and math.abs(l.Z) <= half.Z + 0.5 then bad[name] = part.Name end
				end
			end
		end
	end
end
for name, what in bad do print("      " .. name .. " is inside " .. what) end
check(next(bad) == nil, "no NPC, inscription, boss or throne is buried in scenery")

---------------------------------------------------------------- inscriptions
safe()
stand(-14, 14)
interact(alice, "Lore:threshold")
check(Reader.isOpen() and data().DiscoveredLocations["Lore:threshold"], "reading a tablet opens the crawl and is remembered")
check(alice:GetAttribute("OZ_Cinematic") == true and workspace.CurrentCamera.CameraType == Enum.CameraType.Scriptable, "the camera is held")
for _ = 1, 8 do Reader.advance() end
check(not Reader.isOpen() and alice:GetAttribute("OZ_Cinematic") == nil and workspace.CurrentCamera.CameraType == Enum.CameraType.Custom, "closing returns camera and control")

---------------------------------------------------------------- the inspect card
local blade = uidOf("ruin_sword")
Inspect.open(blade)
check(Inspect.isOpen() and Inspect.view() == "Stats", "inspect opens on the stats side")
check(string.find(Inspect.statsText(Items.get("colossus_greatsword"), data()), "NOT MET") ~= nil, "unmet requirements are called out")
Inspect.switchView(); run(0.1)
check(Inspect.view() == "Lore", "switch view turns the card to its history")
Inspect.close()

---------------------------------------------------------------- the Maiden
check(talk("Maiden") ~= nil and lastView.speaker == "The Maiden", "the Maiden speaks")
run(12)
check(Dialog.isOpen() and alice:GetAttribute("OZ_Cinematic") == true, "letterboxed conversation holds the camera")
pick("__next"); pick("__next")
check(data().Quest.flags.maiden_met and has("level") ~= nil and not has("level").locked and has("shard") == nil, "levelling offered; no shard choice without a shard")
check(story("Choose", "shard").error == "Locked", "a choice that was never offered is refused")
pick("level")
check(alice:GetAttribute("OZ_Resting") == "Threshold", "'Guide my strength' rests at the monolith")
run(5)

---------------------------------------------------------------- Mika
talk("Mika"); pick("__next"); pick("real")
check(data().Quest.flags.mika_sun_real == true, "the answer about the sun is recorded")
talk("Mika")
check(has("give") and has("give").locked, "turn-in is visible but locked without three remnants")
grant("star_metal", 3)
talk("Mika"); pick("give")
check(count("star_metal") == 0 and count("glass_eyed_remnant") == 1, "three remnants traded for the lens")
pick("__next")
talk("Mika")
check(has("give") == nil, "cannot be paid twice")

---------------------------------------------------------------- Vael
Data.update(alice, function(d) d.Essence = 5000 return true end)
talk("Vael")
check(has("prime").locked, "the prime treasure is not offered at first")
pick("tears"); pick("more"); pick("ember"); pick("more2")
check(data().Quest.counters.vael_buys == 2 and data().Essence == 5000 - 1050 and count("tears_sunken_altar") == 1, "purchases spend essence and wear on him")
check(string.find(lastView.text, "counting") ~= nil, "he starts to fray")
pick("shard")
check(count("glass_shard") == 1, "the glass shard is for sale")

---------------------------------------------------------------- items in use
local c = Combat.combatantOf(alice)
c.machine.lastCombat = -100
Data.update(alice, function(d) d.FlaskCharges = 0 return true end); c.machine.flask = 0
check(story("UseItem", uidOf("tears_sunken_altar")).ok and data().FlaskCharges == 3, "Tears refill the vials")
local before = data().Essence
check(story("UseItem", uidOf("ember_zenith")).ok and data().Essence == before + 900 and count("ember_zenith") == 0, "an ember is consumed for essence")
check(story("UseItem", uidOf("ruin_sword")).error == "NotUsable", "a sword cannot be drunk")

---------------------------------------------------------------- the shard
talk("Maiden"); pick("shard")
check(count("glass_shard") == 0 and count("shard_desolation") == 1, "handing over the shard pays out")

---------------------------------------------------------------- the robbery
talk("Vael"); pick("prime"); pick("take"); run(5)
check(count("vael_sunwheel") == 1 and data().Quest.flags.vael_hostile and alice:GetAttribute("OZ_Npc_Vael") == 0, "taking the Sunwheel empties his stall")
local vael
for _, e in Enemies.all() do if e.spec.name == "Vael the Hollow" then vael = e end end
check(vael ~= nil and vael.combatant.humanoid.MaxHealth == 420, "he invades")
vael.combatant.contributors[alice] = true
vael.combatant.humanoid:TakeDamage(9999); run(1)
check(data().Quest.flags.vael_slain and count("ash_chest") == 1, "putting him down yields the Ash-Bound set")

---------------------------------------------------------------- Kaelen
talk("Kaelen"); pick("__next"); pick("__next"); pick("accept")
for _, name in { "Petrified Brother Ammon", "Petrified Brother Teth" } do
	for _, e in Enemies.all() do
		if e.spec.name == name then e.combatant.contributors[alice] = true; e.combatant.humanoid:TakeDamage(9999) end
	end
end
run(0.5)
check(data().Quest.flags.brethren_1 and data().Quest.flags.brethren_2, "both mercy kills are tracked")
talk("Kaelen"); pick("report")
check(count("gate_halberd") == 1 and count("sentinel_chest") == 1, "Kaelen hands over halberd and plate")

---------------------------------------------------------------- bosses
local Throne = Story.Throne
stand(Throne.x, Throne.z)
lastView = nil
interact(alice, "Throne"); run(0.2)
check(lastView and has("GoldenMirage").locked and has("DustAndDespair").locked and has("NewSovereign").locked, "the throne refuses everyone while the Colossus lives")
check(story("Choose", "GoldenMirage").error == "Locked" and not ES.choose(alice, "GoldenMirage"), "and cannot be forced")

for _, w in Story.Wardens do
	local model = workspace:FindFirstChild(w.name)
	assert(model, "boss not spawned " .. w.name)
end
check(true, "three lesser bosses stand in the world")

local magister = workspace:FindFirstChild("Ilsabet")
place(alice, magister.HumanoidRootPart.Position + Vector3.new(0, -2, 10), magister.HumanoidRootPart.Position); safe()
run(1)
check(magister:GetAttribute("OZ_WardenState") == "Intro" and Cine.isPlaying(), "arriving plays an introduction and the boss waits")
check(alice.PlayerGui.OzHud ~= nil, "hud exists")
run(6)
check(magister:GetAttribute("OZ_WardenState") ~= "Intro" and not Cine.isPlaying(), "then the fight begins")
alice.Character:SetAttribute("OZ_SafeUntil", 0)
local hp = hum().Health
for _ = 1, 600 do run(0.05) if hum().Health < hp then break end end
check(hum().Health < hp, "the boss's telegraphed attacks land")
hum().Health = hum().MaxHealth

-- swing real weapons at them: walk the server's own combatant list through a sweep
local function kill(name)
	local model = workspace:FindFirstChild(name)
	local root = model.HumanoidRootPart
	local h = model:FindFirstChildOfClass("Humanoid")
	safe()
	h.Health = 1
	for _ = 1, 40 do
		if not model.Parent or h.Health <= 0 then break end
		place(alice, root.Position + Vector3.new(0, 0, 4.5), root.Position); safe()
		local m = Combat.combatantOf(alice).machine
		m.stamina = m.maxStamina
		act(alice, "Light"); run(0.9)
	end
	run(4)
	return h.Health <= 0
end
check(kill("Ilsabet") and data().Quest.kills.magister and count("rem_magister") == 1, "the Magister falls and leaves a Remembrance")
check(alice:GetAttribute("OZ_Npc_Maiden") == 2 and QS.stage(data()) == "PostBoss1", "NPCs move on after the first boss")
check(talk("Maiden") and string.find(lastView.text, "court") ~= nil, "and speak differently")
pick("name"); story("Close")
check(kill("Ankhet") and kill("Nahum") and count("rem_hierophant") == 1 and count("rem_warden") == 1, "two more fall")
check(QS.stage(data()) == "PostBoss2", "stage advances")
talk("Maiden"); pick("daughter"); pick("__next")
check(data().Quest.flags.maiden_truth and data().Quest.flags.knows_extinguish, "the Maiden remembers who she is")
story("Close")
run(1)
check(kill("OZYMANDIAS") and data().Quest.kills.colossus and count("rem_colossus") == 1, "the Colossus falls")
check(alice:GetAttribute("OZ_Npc_Maiden") == 4 and QS.stage(data()) == "Endgame", "endgame")

---------------------------------------------------------------- transpose
Data.update(alice, function(d) d.Essence = 100 return true end)
run(4)
Combat.combatantOf(alice).machine.lastCombat = -100
check(story("Transpose", uidOf("rem_warden"), "essence").error == "NotResting", "transposing needs a monolith")
stand(16, 10); interact(alice, "Monolith:Threshold")
check(story("Transpose", uidOf("rem_warden"), "khopesh").error == "NotUsable", "only that remembrance's own rewards")
run(1)
local function pressTrade(text)
	for _, b in alice.PlayerGui.OzInspect:GetDescendants() do
		if b:IsA("TextButton") and b.Text == text then
			b.Activated:Fire()
			return
		end
	end
	error("Missing trade button " .. text)
end
Inspect.open(uidOf("rem_warden"))
pressTrade("Transpose: 9000 essence")
pressTrade("Keep")
pressTrade("Transpose: 9000 essence")
local back = SIM.actions.OzInspectBack.f("OzInspectBack", Enum.UserInputState.Begin)
check(back == Enum.ContextActionResult.Sink and Inspect.isOpen(), "gamepad back cancels the trade without dodging")
pressTrade("Sacrifice") -- stale activation after cancellation must do nothing
check(data().Essence == 100 and count("rem_warden") == 1, "Keep preserves the memory and ending")
pressTrade("Transpose: 9000 essence")
pressTrade("Sacrifice")
run(0.6)
check(data().Essence == 9100 and count("rem_warden") == 0, "confirmed trade grants its reward once")

---------------------------------------------------------------- the endings
stand(Throne.x, Throne.z); run(1)
interact(alice, "Throne"); run(0.2)
check(not has("GoldenMirage").locked and not has("DustAndDespair").locked and has("NewSovereign").locked, "A and B open; C needs all four")
story("Close")
grant("rem_warden")
local stored = SERVER("Data/ProfileSchema").clone(data())
local savedMemory = uidOf("rem_warden")
check(SERVER("Data/ProfileSchema").deposit(stored, savedMemory) and ES.evaluate(stored, "NewSovereign"), "stored Remembrances still count at the throne")
local function weaken()
	local m = Combat.combatantOf(alice)
	local dummy = workspace:FindFirstChild("Straw Sentinel"):FindFirstChildOfClass("Humanoid")
	dummy.Health = dummy.MaxHealth
	local root = dummy.Parent.HumanoidRootPart
	place(alice, root.Position + Vector3.new(0, 0, 4.5), root.Position); safe()
	m.machine.stamina = m.machine.maxStamina
	m.machine.lastCombat = -100
	act(alice, "Light"); run(0.9)
	return dummy.MaxHealth - dummy.Health
end
local baseDamage = weaken()
run(6)
Data.update(alice, function(d) d.Essence = 4321 return true end)
local level = data().Level
stand(Throne.x, Throne.z); run(1)
interact(alice, "Throne"); run(0.2)
pick("NewSovereign")
run(0.5)
check(data().Quest.endings.NewSovereign and data().Quest.cycle == 1 and next(data().Quest.kills) == nil, "ending C commits New Game+ at once")
check(count("rem_colossus") == 0 and count("gate_halberd") == 1 and data().Level == level and data().Essence == 4321, "remembrances consumed; build kept")
check(data().DiscoveredLocations["Lore:threshold"] and not data().DiscoveredLocations["Monolith:Threshold"], "the journey resets, lore read stays")
check(alice:GetAttribute("OZ_Cycle") == 1 and Cine.isPlaying(), "the cutscene plays")
check(story("Continue").ok, "continue is accepted")
check(story("Continue").ok == false, "and only once")
run(1)
check(Dialog.isOpen() == false and alice:GetAttribute("OZ_Cinematic") == nil, "resume clears the screen")

---------------------------------------------------------------- NG+ scaling
run(3)
local scaled = weaken()
print(`      light hit: {baseDamage} -> {scaled}`)
check(scaled > 0 and scaled == math.floor(baseDamage / 1.4) or math.abs(scaled - baseDamage / 1.4) <= 1, "enemies are 40% tougher in NG+1")

---------------------------------------------------------------- ending B, played through to the credits
Data.update(alice, function(d) d.Quest.kills.colossus = true d.Quest.flags.knows_extinguish = true return true end)
stand(Throne.x, Throne.z); run(1)
interact(alice, "Throne"); run(0.2)
pick("DustAndDespair")
run(40)
check(Credits.isOpen() and not Cine.isPlaying(), "credits follow the cutscene")
local body = alice.Character
run(5); Credits.proceed(); run(1.5)
check(not Credits.isOpen() and data().Quest.cycle == 2 and alice.Character ~= body and alice:GetAttribute("OZ_Cinematic") == nil, "NG+2 respawn after the credits")

---------------------------------------------------------------- regional ending
Data.update(alice, function(d)
	d.Quest.kills.colossus = true
	d.Progression.bossesDefeated.ankh_vor = true
	for _, id in { "CourtGate", "Pilgrim", "Aethelgard", "Forges", "Orrery" } do
		d.DiscoveredLocations["Monolith:" .. id] = true
	end
	return true
end)
check(ES.evaluate(data(), "GoldenMirage") and not ES.evaluate(data(), "FiveDawns"), "early ending preserved, Khem-Ra still required")
Data.update(alice, function(d) d.Progression.bossesDefeated.khem_ra = true return true end)
local ready, why = ES.evaluate(data(), "FiveDawns")
check(not ready and string.find(why, "4/5"), "two Wastes shrines cannot replace a missing region")
Data.update(alice, function(d) d.DiscoveredLocations["Monolith:Necropolis"] = true return true end)
stand(Throne.x, Throne.z); run(1)
interact(alice, "Throne"); run(0.2)
check(not has("FiveDawns").locked, "both bosses and five regions unlock the fourth ending")
pick("FiveDawns"); run(35)
check(data().Quest.endings.FiveDawns and Credits.isOpen() and not ES.evaluate(data(), "FiveDawns"), "Five Dawns reaches credits and resets its requirements")
Credits.proceed(); run(1.5)

---------------------------------------------------------------- migration
check(data().Version == 3, "profiles are version 3")

---------------------------------------------------------------- teardown
tap:Disconnect()
SCRIPT("client"):Destroy()
SCRIPT("server"):Destroy()
run(6)
local remaining = SIM.connections() - baseline
if remaining ~= 0 then
	print("      leaked connections: " .. remaining)
	for s in SIM.signals do for _, f in s.list do print("      ", debug.info(f, "sl")) end end
end
check(remaining == 0, "teardown leaves no connection behind")
check(next(SIM.bound) == nil and next(SIM.actions) == nil, "no bindings remain")
print(`{checks} narrative checks passed`)
