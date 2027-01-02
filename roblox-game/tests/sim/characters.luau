-- Phase 15 lifecycle using the session-locked in-memory fixture.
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
Players.LocalPlayer = alice
BOOT()
run(0.5)
local Data = LOAD("DataService")
local Monolith = LOAD("MonolithService")
local Combat = LOAD("CombatService")
local initial = ROSTER(alice,{action="List"})
check(initial.ok and #initial.cards == 0 and not Data.peek(alice) and not alice.Character, "no auto-grant or spawn")
local creation = {action="Create",slot=2,class="Wizard",color="Indigo",revision=initial.revision}
check(ROSTER(alice,creation).ok and SIM.saves.Player_1.Slots["2"].StarterGranted, "saved before activation")
run(0.6)
local epoch = alice:GetAttribute("OZ_SlotEpoch")
check(not ROSTER(alice,creation).ok and Data.peek(alice).ClassId == "Wizard", "replay rejected")
check(alice:GetAttribute("OZ_Mana") == 90 and Combat.combatantOf(alice), "wizard spawned with mana")
local mix=LOADSHARED("Config/ChapterSound")
local _,key,volume=mix.mix("Bone Dunes","ankh_vorIntro/full/1",true)
check(volume==0 and key=="ankh_vorIntro","wind falls silent")
local profiles=0
for name,row in mix.districts do
	assert(LOADSHARED("Config/AssetIds").Sounds[row[3]],name)
	profiles+=1
end
check(profiles==9,"nine district and tomb cues")
local films = LOADSHARED("Data/Films")
local total = 0
for _,row in films.Opening do total += row[1] end
check(#films.Opening==9 and total>=75 and total<=90,"opening duration")
local token = alice:GetAttribute("OZ_Film")
local function finish(id)
	return game:GetService("ReplicatedStorage").Ozymandian.Remotes.EndCue.OnServerInvoke(alice,{name="EndCue",seq=1,epoch=epoch,sentAt=SIM.time,payload={id=id}})
end
check(token and alice.Character.PrimaryPart.Anchored and not Data.peek(alice).IntroCompleted,"opening protected")
check(not finish("Opening").ok and finish(token).ok and not finish(token).ok,"one valid finish")
check(Data.peek(alice).IntroCompleted and not alice.Character.PrimaryPart.Anchored,"movement restored")
check(alice.Character.PrimaryPart.Position.Z==143,"tomb spawn")
alice.Character:PivotTo(CFrame.new(-18,4,134))
check(LOAD("InteractionService").trigger(alice,"Tomb:Bell") and Data.peek(alice).Essence==50,"first memory")
run(.6)
LOAD("InteractionService").trigger(alice,"Tomb:Bell")
check(Data.peek(alice).Essence==50,"no duplicate")
alice.Character:PivotTo(CFrame.new(16,4,10))
run(1)
check(Data.peek(alice).Quest.flags.LeftTomb,"public exit")
local journey=LOADSHARED("Data/Journey")
local d=SERVER("Data/ProfileSchema").clone(Data.peek(alice))
check(journey.route(d)=="A place to return to","camp before bosses")
d.Progression.bossesDefeated.ankh_vor=true
check(journey.route(d)=="The other oath","reverse order")
d.Progression.bossesDefeated.khem_ra=true
check(journey.route(d)=="A promise downstream","both lead west")
local q,interact=LOAD("QuestService"),LOAD("InteractionService")
local function visit(id)
	local part=assert(interact.part(id),id)
	alice.Character:PivotTo(part.CFrame)
	run(.7)
	check(interact.trigger(alice,id),id)
end
for id,w in LOADSHARED("Data/Witnesses") do
	local who=if id=="Traveller" then "Talk:Traveller" else "Npc:"..id..":1"
	visit(who)
	check(q.choose(alice,"ask").ok,"ask "..id)
	q.close(alice)
	visit("Witness:"..id..":found")
	visit(who)
	check(q.choose(alice,"give").ok and not q.choose(alice,"give").ok,"return "..id)
	q.close(alice)
end
local _,notes=journey.notes(Data.peek(alice))
check(string.find(notes,"Returned")~=nil,"journal catches up")
check(Data.peek(alice).Essence==4550,"five rewards once")
alice.Character:PivotTo(CFrame.new(16,4,10))
run(1)
check(Monolith.rest(alice,"Threshold"), "rest")
local returned = ROSTER(alice,{action="Return",revision=Data.revision(alice)})
check(returned.ok and not Data.peek(alice) and not Combat.combatantOf(alice), "release active slot")
run(1)
check(ROSTER(alice,{action="Create",slot=1,class="Hunter",color="Wine",revision=returned.revision}).ok, "new slot")
run(1)
local remotes = game:GetService("ReplicatedStorage").Ozymandian.Remotes
local rejected = remotes.EquipItem.OnServerInvoke(alice,{name="EquipItem",seq=1,epoch=epoch,sentAt=SIM.time,payload={uid="i1"}})
check(rejected.error == "StaleCharacter" and Data.peek(alice).ClassId == "Hunter", "old actions cannot affect the new slot")
Players.PlayerRemoving:Fire(alice)
run(0.4)
Players.PlayerAdded:Fire(alice)
run(0.5)
local roster = ROSTER(alice,{action="List"})
check(#roster.cards == 2 and not Data.peek(alice), "rejoin resumes at selection")
local verify = ROSTER(alice,{action="Delete",slot=1,revision=roster.revision})
check(verify.confirm and not ROSTER(alice,{action="Confirm",slot=2,revision=roster.revision,confirm=verify.confirm}).ok, "confirmation bound to one slot")
print("Character checks", checks)
