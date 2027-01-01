-- End to end: real client controllers talking to the real server through the mock remotes.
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
local gui = Instance.new("PlayerGui"); gui.Parent = player
table.insert(SIM.players, player); Players.LocalPlayer = player

BOOT()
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

click(Enum.UserInputType.MouseButton1, true); run(0.05)
check(l.machine.state == "LightAttackCombo" and server() == "LightAttackCombo", "click predicts and server agrees")
run(0.5); click(Enum.UserInputType.MouseButton1, true); run(0.3)
check(l.machine.action == "Light2" and char:GetAttribute("OZ_Action") == "Light2", "combo stays in step")
run(1.2)
key(Enum.KeyCode.Space, true); run(0.1)
check(l.machine.state ~= "DodgeRoll", "Space away from enemies is left to jumping")
key(Enum.KeyCode.Space, false)
char:PivotTo(CFrame.new(-9, 3, -12)); run(0.1) -- beside the straw dummy
key(Enum.KeyCode.Space, true); run(0.1)
check(l.machine.state == "DodgeRoll" and l.dash.Enabled and server() == "DodgeRoll", "dodge roll moves the character")
check(l.machine.stamina <= 80, "stamina spent and synced")
run(1)
click(Enum.UserInputType.MouseButton2, true); run(0.5)
check(l.machine.state == "Block" and server() == "Block", "held guard")
click(Enum.UserInputType.MouseButton2, false); run(0.1)
check(l.machine.state == "Idle" and server() == "Idle", "guard released")
key(Enum.KeyCode.R, true); run(0.9); key(Enum.KeyCode.R, false); run(0.1)
check(l.machine.action == "Heavy" and l.machine.motion > 1.9, "charged heavy")
run(2)

-- Walk into the arena and survive a while with everything rendering.
humanoid.MoveDirection = Vector3.zero
local boss = workspace:FindFirstChild("OZYMANDIAS")
char:PivotTo(CFrame.new(boss.PrimaryPart.Position.X, 3, boss.PrimaryPart.Position.Z + 14))
local hud = player.PlayerGui.OzHud
run(20, function() humanoid.Health = 100 end)
local group = hud:FindFirstChildOfClass("CanvasGroup")
check(group.Visible and group.GroupTransparency == 0, "boss bar tweens in inside the arena")
local function count(remote, key2, value)
	local n = 0
	for _, e in SIM.log do if e.remote == remote and e.data[key2] == value then n += 1 end end
	return n
end
check(count("BossStateSync", "type", "Telegraph") > 0, "telegraphs sent")
local rendered = workspace:FindFirstChild("OzTelegraphs")
-- Returns how many indicator parts one zone builds, and the lowest of their centres.
local function draw()
	rendered:Destroy()
	rendered.Parent = workspace
	game:GetService("ReplicatedStorage").Events.BossStateSync.OnClientEvent:Fire({
		type = "Telegraph", shape = "Arc", cframe = CFrame.new(0, 0.25, -124), radius = 18, angle = 150, duration = 1,
	})
	local total, lowest = 0, math.huge
	for _, d in rendered:GetDescendants() do
		if d:IsA("BasePart") then total += 1; lowest = math.min(lowest, d.CFrame.Position.Y) end
	end
	return total, lowest
end
local total, lowest = draw()
check(total > 0 and lowest > 0.1, "telegraph parts sit above the court floor")
local raycast = workspace.Raycast
workspace.Raycast = function() return { Position = Vector3.new(0, 2, -124) } end
total, lowest = draw()
check(total > 0 and lowest > 2, "telegraph rides on top of raised ground")
workspace.Raycast = raycast
local bh = boss:FindFirstChildOfClass("Humanoid")
bh.Health = 705
for _ = 1, 10 do
	if boss:GetAttribute("OZ_BossState") == "PhaseTransition" then break end
	char:PivotTo(CFrame.lookAt(Vector3.new(boss.PrimaryPart.Position.X, 3, boss.PrimaryPart.Position.Z + 5), Vector3.new(boss.PrimaryPart.Position.X, 3, boss.PrimaryPart.Position.Z)))
	click(Enum.UserInputType.MouseButton1, true); run(1.2, function() humanoid.Health = 100 end)
end
run(60, function() humanoid.Health = 100 end)
check(count("BossStateSync", "type", "Shockwave") > 0, "phase two effects render")
humanoid:TakeDamage(1000); run(1)
check(l.machine.state == "Dead", "client shows death")
print(`{checks} client/server checks passed ({SIM.sent} inputs sent)`)
