-- Exploration: world build, lock-on, discovery journal and touch HUD against the mock engine.
local DT = 1 / 60
local checks = 0
local function check(c, name) if not c then error("FAILED: " .. name, 2) end checks += 1 print("  ok  " .. name) end
local function run(seconds, each) for _ = 1, math.floor(seconds / DT) do if each then each() end SIM.frame(DT) end end

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local spawnPad = Instance.new("SpawnLocation"); spawnPad.CFrame = CFrame.new(0, 0.5, 0); spawnPad.Parent = workspace

local char = Instance.new("Model"); char.Name = "Tester"
local function part(name, offset)
	local p = Instance.new("Part"); p.Name = name; p.CFrame = CFrame.new(offset); p.Parent = char; return p
end
local root = part("HumanoidRootPart", Vector3.new(0, 3, 0)); root.Size = Vector3.new(2, 2, 1)
part("RightHand", Vector3.new(1.5, 2.5, 0)); part("LeftLowerArm", Vector3.new(-1.5, 3, 0))
local upper = part("RightUpperArm", Vector3.new(1.5, 3.5, 0))
local motor = Instance.new("Motor6D"); motor.Part1 = upper; motor.Parent = upper
local humanoid = Instance.new("Humanoid"); humanoid.RigType = Enum.HumanoidRigType.R15; humanoid.Parent = char
humanoid.MoveDirection = Vector3.zero; humanoid.HipHeight = 2; humanoid.FloorMaterial = Enum.Material.Sand
local animator = Instance.new("Animator"); animator.Parent = humanoid
char.PrimaryPart = root; char.Parent = workspace

local player = Instance.new("Player"); player.Name = "Tester"
player.CharacterAdded = SIM.signal(); player.CharacterRemoving = SIM.signal(); player.Character = char
player.UserId = 1; player.Parent = Players
local gui = Instance.new("PlayerGui"); gui.Parent = player
table.insert(SIM.players, player); Players.LocalPlayer = player

SEED_LEGACY(player)
BOOT()
run(0.1)
SELECT_SLOT(player)
run(0.5)
BOOT_CLIENT()
run(0.5)
local character = CLIENT("CharacterController")
local l = character.get()
check(l ~= nil and l.trace ~= nil, "client boots and finds its weapon")

local function key(code, down)
	local input = { KeyCode = code, UserInputType = Enum.UserInputType.Keyboard }
	if down then UIS.InputBegan:Fire(input, false) else UIS.InputEnded:Fire(input) end
end
local function click(button, down)
	local input = { KeyCode = Enum.KeyCode.Unknown, UserInputType = button }
	if down then UIS.InputBegan:Fire(input, false) else UIS.InputEnded:Fire(input) end
end
local server = function() return char:GetAttribute("OZ_State") end

local Collection = game:GetService("CollectionService")
local lock = CLIENT("LockOnController")
local discovery = CLIENT("DiscoveryController")
local state = CLIENT("LockState")

run(2) -- one outer chunk is written per frame
check(SIM.chunks == 80, "all 80 terrain chunks written (five regions)")
local monuments = workspace:FindFirstChild("Monuments")
local count, parts = 0, 0
for _, d in monuments:GetDescendants() do
	if d.ClassName == "Model" then count += 1 elseif d.ClassName == "Part" then parts += 1 end
end
check(count == 5 and #Collection:GetTagged("OzLandmark") == 5, "five monuments, five lock points")
print(`      ({parts} monument parts)`)
check(parts < 900, "monument part budget")

local function focus(id)
	for _, f in Collection:GetTagged("OzLandmark") do if f:GetAttribute("OzId") == id then return f end end
	error("no focus " .. id)
end
local function stand(id, distance)
	local f = focus(id)
	local back = (Vector3.zero - f.Position) * Vector3.new(1, 0, 1)
	local at = Vector3.new(f.Position.X, 3, f.Position.Z) + back.Unit * distance
	char:PivotTo(CFrame.new(at)); run(0.1)
end
local function press(name)
	return SIM.actions[name].f(name, Enum.UserInputState.Begin)
end
local camera = workspace.CurrentCamera
humanoid.SeatPart = true -- exempt from the server anti-teleport check while the test jumps around
-- Lock-on only takes what is near the middle of the screen, so point the camera first.
local function aim(point)
	local flat = (point - root.Position) * Vector3.new(1, 0, 1)
	local eye = root.Position - flat.Unit * 12 + Vector3.new(0, 5, 0)
	camera.CFrame = CFrame.lookAt(eye, Vector3.new(point.X, eye.Y, point.Z))
end

stand("Legs", -95); aim(focus("Legs").Position); press("OzLockOn")
check(not lock.isLocked(), "nothing beyond 80 studs")
stand("Legs", -60); aim(Vector3.new(0, 3, 400)); press("OzLockOn")
check(not lock.isLocked(), "nothing behind the camera is taken")
stand("Legs", -60); aim(focus("Legs").Position); press("OzLockOn"); run(1)
check(lock.isLocked() and state.target == focus("Legs"), "Q locks the nearest monument")
check(camera.CameraType == Enum.CameraType.Scriptable and humanoid.AutoRotate == false, "camera taken, auto-rotate off")
local toTarget = (focus("Legs").Position - root.Position) * Vector3.new(1, 0, 1)
check(root.CFrame.LookVector:Dot(toTarget.Unit) > 0.99, "character faces the target")
check((camera.CFrame.Position - root.Position):Dot(toTarget.Unit) < 0, "camera sits behind the player")
stand("Legs", -95); run(0.3)
check(lock.isLocked(), "lock holds between 80 and 100")
stand("Legs", -105); run(0.3)
check(not lock.isLocked() and camera.CameraType == Enum.CameraType.Custom, "breaks beyond 100")

stand("Visage", 30); aim(focus("Visage").Position); press("OzLockOn"); run(0.2)
workspace.Raycast = function() return { Position = Vector3.zero, Instance = workspace } end
run(0.4); check(lock.isLocked(), "brief occlusion is tolerated")
run(0.8); check(not lock.isLocked(), "lost line of sight breaks the lock")
press("OzLockOn"); check(not lock.isLocked(), "cannot acquire through a wall")

-- tap a ruin
local visagePart = monuments:FindFirstChild("Visage"):FindFirstChild("Face")
workspace.Raycast = function(_, origin, direction)
	return if direction.Magnitude > 390 then { Instance = visagePart, Position = Vector3.zero } else nil
end
UIS.TouchTapInWorld:Fire({ X = 10, Y = 10 }, false)
check(state.target == focus("Visage"), "tapping a monument locks it")
UIS.TouchTapInWorld:Fire({ X = 10, Y = 10 }, false)
check(not lock.isLocked(), "tapping it again releases")
workspace.Raycast = SIM.raycast

-- touch buttons
local touch = player.PlayerGui.OzTouch
local function button(name)
	for _, d in touch:GetDescendants() do if d.Name == name then return d end end
	error("no button " .. name)
end
local function finger(b, seconds)
	local input = { UserInputType = Enum.UserInputType.Touch, UserInputState = Enum.UserInputState.Begin, KeyCode = Enum.KeyCode.Unknown }
	b.InputBegan:Fire(input); run(seconds)
	return input
end
local function lift(input) UIS.InputEnded:Fire(input); run(0.1) end

stand("Pedestal", 20)
aim(focus("Pedestal").Position)
check(button("Jump").Visible and button("Roll").Visible and not button("Attack").Visible, "combat buttons hidden out in the desert")
lift(finger(button("Lock"), 0.05)); check(lock.isLocked(), "LOCK button locks")
lift(finger(button("Lock"), 0.05)); check(not lock.isLocked(), "LOCK button releases")
humanoid.MoveDirection = Vector3.new(0, 0, 1)
lift(finger(button("Sprint"), 0.2))
check(humanoid.WalkSpeed == 28, "SPRINT raises WalkSpeed to 28")
lift(finger(button("Sprint"), 0.2))
check(humanoid.WalkSpeed == 16, "SPRINT toggles back to 16")
humanoid.MoveDirection = Vector3.zero

-- examine
local function point(id)
	return monuments:FindFirstChild(id):FindFirstChild("PromptPoint")
end
local function visit(id)
	char:PivotTo(CFrame.new(point(id).Position)); run(0.4)
	lift(finger(button("Examine"), 0.8))
end
stand("Pedestal", 60)
check(not LOAD("InteractionService").trigger(player, "Read:Pedestal") and (player:GetAttribute("OzStanzas") or 0) == 0, "server rejects a distant examine")
char:PivotTo(CFrame.new(point("Pedestal").Position)); run(0.4)
check(button("Examine").Visible, "the examine button appears beside an inscription")
lift(finger(button("Examine"), 0.2))
check((player:GetAttribute("OzStanzas") or 0) == 0, "a short tap does not complete the hold")
visit("Pedestal")
local journal = player.PlayerGui.PoemJournal
check(player:GetAttribute("OzStanzas") == 8 and journal.Enabled, "examining unlocks stanza 4 and opens the journal")
press("OzJournal"); run(0.1)
check(not journal.Enabled, "J closes it")
for _, id in { "Legs", "Visage", "Colonnade", "Obelisk" } do visit(id) end
check(player:GetAttribute("OzStanzas") == 31, "all five stanzas collected")
run(1)
check(game:GetService("Lighting") ~= nil and journal.Enabled, "climax runs with the journal open")

-- enemies are lockable, and the court swaps the HUD to combat
char:PivotTo(CFrame.new(-9, 3, -10)); run(0.2)
check(button("Attack").Visible and button("Jump").Visible and button("Roll").Visible, "combat buttons appear beside an enemy")
local dummies = {}
for _, name in { "Straw Sentinel", "Ashen Duelist" } do dummies[name] = workspace:FindFirstChild(name).PrimaryPart end
aim(dummies["Straw Sentinel"].Position); press("OzLockOn")
check(state.target == dummies["Straw Sentinel"], "screen alignment picks the dummy in view")
run(0.4); lock.switch(1); run(0.1)
check(state.target == dummies["Ashen Duelist"], "flick right switches target")
run(0.4); lock.switch(-1); run(0.1)
check(state.target == dummies["Straw Sentinel"], "flick left switches back")
check(lock.isLocked() and state.target.Name == "HumanoidRootPart", "enemies can be locked too")
local dummy = state.target.Parent
dummy:FindFirstChildOfClass("Humanoid").Health = 0; run(0.1)
check(state.target == dummy.PrimaryPart, "holds the kill briefly")
run(0.3)
check(state.target == dummies["Ashen Duelist"], "auto re-targets the next enemy when the target dies")
workspace:FindFirstChild("Ashen Duelist"):FindFirstChildOfClass("Humanoid").Health = 0; run(0.4)
check(not lock.isLocked(), "lock drops when nothing is left to re-target")

-- the Colossus: tagged OZ_Boss only, and further from the court entrance than normal lock range
local colossus = workspace:FindFirstChild("OZYMANDIAS")
local aim_ = colossus.PrimaryPart
check(Collection:HasTag(colossus, "OZ_Boss") and not Collection:HasTag(colossus, "OZ_Combatant"), "boss carries only its own tag")
humanoid.SeatPart = true -- exempt from the server anti-teleport check while the test jumps around
local function from(distance) char:PivotTo(CFrame.new(aim_.Position.X, 3, aim_.Position.Z + distance)); run(0.1) end
char:PivotTo(CFrame.new(0, 3, -70)); run(0.1); aim(aim_.Position); press("OzLockOn")
check(state.target == aim_, "from the court entrance the boss beats a nearer dummy outside")
press("OzLockOn")
for _, m in Collection:GetTagged("OZ_Combatant") do
	if m ~= char then Collection:RemoveTag(m, "OZ_Combatant") end -- dummies out of the way for the range checks
end
from(125); aim(aim_.Position); press("OzLockOn")
check(not lock.isLocked(), "boss not lockable beyond 120 studs")
from(100); aim(aim_.Position); press("OzLockOn"); run(0.2)
check(lock.isLocked() and state.target == aim_, "Q locks the boss")
from(130); run(0.2)
check(lock.isLocked(), "boss lock holds between 120 and 135")
from(140); run(0.2)
check(not lock.isLocked(), "boss lock breaks beyond 135")
from(100)
local limb = colossus:FindFirstChild("Torso")
local tapCollideOnly
workspace.Raycast = function(_, origin, direction, params)
	if direction.Magnitude < 390 then return nil end
	tapCollideOnly = params.RespectCanCollide
	return { Instance = limb, Position = limb.Position }
end
UIS.TouchTapInWorld:Fire({ X = 10, Y = 10 }, false)
check(state.target == aim_ and tapCollideOnly == false, "tapping a non-collidable boss limb locks it")
workspace.Raycast = SIM.raycast
colossus:FindFirstChildOfClass("Humanoid").Health = 0; run(0.1)
run(0.4)
check(not lock.isLocked(), "lock drops when the boss dies")
humanoid.SeatPart = nil
run(160) -- one full storm cycle
humanoid:TakeDamage(1000); run(0.5)
local shared = game:GetService("ReplicatedStorage").Ozymandian.Shared
local function need(folder, name) return LOADSHARED(folder .. "/" .. name) end
local Layout, LockMath, Dunes, World = need("UI", "TouchLayout"), need("LockOn", "LockMath"), need("World", "DuneMath"), need("Config", "WorldConfig")

local overlap = false
for i, a in Layout.Spots do
	for j, b in Layout.Spots do
		if i < j and math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) < (a.size + b.size) / 2 then overlap = true; print(a.id, b.id) end
	end
end
check(not overlap, "no two touch buttons overlap")
for _, screen in { { 667, 317 }, { 844, 332 }, { 1180, 760 } } do
	local scale = Layout.scale(screen[1], screen[2])
	for _, spot in Layout.Spots do
		assert((-spot.y + spot.size / 2) * scale < screen[2] - 80, "runs into the journal button: " .. spot.id)
		assert((-spot.x + spot.size / 2) * scale < screen[1] * 0.6, "reaches the thumbstick: " .. spot.id)
	end
end
check(true, "button cluster fits small phones to tablets")

local worst = 0
for distance = 8, 100, 4 do
	for _, height in { 0, 10, 24 } do
		local me, target = Vector3.new(0, 3, 0), Vector3.new(0, 3 + height, -distance)
		local frame = LockMath.frame(me, target)
		local forward = (frame.lookAt - frame.position).Unit
		for _, point in { me, target } do
			worst = math.max(worst, math.deg(math.acos(forward:Dot((point - frame.position).Unit))))
		end
	end
end
check(worst < 35, `player and target stay within the 70 degree view (worst {math.floor(worst)})`)

-- Roblox renders a top cell at (underside + 2 + 4 * occupancy); the writer must compensate.
local function rendered(height)
	local top
	for bottom = World.Terrain.floor, World.Terrain.ceiling - 4, 4 do
		local fill = Dunes.occupancy(height, bottom)
		if fill > 0 then top = bottom + 2 + 4 * fill end
	end
	return top
end
for _, height in { -0.5, 0, 1, 2.5, 7.3, 22 } do
	assert(math.abs(rendered(height) - height) < 1e-6, "terrain renders at the wrong height for " .. height)
end
check(rendered(Dunes.ground(World.Arena.x, World.Arena.z)) < 0, "sand stays under the court floor and telegraphs")
local level, tallest = true, 0
for _, f in World.flats() do
	for a = 0, 6.2, 0.3 do
		if Dunes.height(f[1] + math.cos(a) * f[3] * 0.95, f[2] + math.sin(a) * f[3] * 0.95) > 0.001 then level = false end
	end
end
for x = -500, 500, 10 do for z = -500, 500, 10 do tallest = math.max(tallest, Dunes.height(x, z)) end end
check(level, "spawn, court and monument sites are level")
check(tallest > 10 and tallest < World.Terrain.ceiling, `dunes rise {math.floor(tallest)} studs`)
check(Dunes.storm(0) == 0 and Dunes.storm(120) == 1, "storm cycle has calm and full phases")
print(`{checks} exploration checks passed`)
