--!strict
-- Optional first journey. World milestones come from the normal profile, practice stays local.
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Janitor = require(Shared.Util.Janitor)
local Bridge = require(Shared.Network.NetworkBridge)
local Types = require(Shared.Types.GameTypes)
local Compass = require(script.Parent.CompassController)
local Kit = require(script.Parent.StoryKit)
local Profile = require(script.Parent.Parent.ProfileController)
local Character = require(script.Parent.Parent.CharacterController)

local FirstSteps = {}
local player = Players.LocalPlayer
local janitor = Janitor.new()
local gui: ScreenGui
local card: Frame
local title: TextLabel
local hint: TextLabel
local hidden=false
local striderUntil = 0
local Journey=require(Shared.Data.Journey)
local function instruction(key: string, touch: string, pad: string): string
	if Input.PreferredInput == Enum.PreferredInput.Gamepad then
		return pad
	elseif Input.PreferredInput == Enum.PreferredInput.Touch or (not Input.PreferredInput and Input.TouchEnabled) then
		return touch
	end
	return key
end

local function nextStep(data: Types.ProfileData): (string, string, Vector3?)
	if data.Quest.flags.Journey19 and not data.Quest.flags.LeftTomb then
		local z=player.Character and player.Character:GetPivot().Position.Z or 143
		if z>129 then return "Sepulchre of Forgotten Names",instruction("WASD · look with mouse · E by the bell","Move · drag to look · touch the bell prompt","Left stick · look with right · X at bell"),nil end
		if z>116 then return "Watch the husk",instruction("Q lock · Click light · R heavy","LOCK · HIT · HEAVY","R3 lock · RB light · RT heavy"),nil end
		if z>97 then return "Leave stamina to escape",instruction("RMB guard · tap to parry · X roll","GUARD · tap to parry · ROLL","LB guard · tap to parry · B roll"),nil end
		if z>82 then return "Break posture, then punish","Heavy strikes break stance. A side aisle hides a name.",nil end
		if z>70 then return "Find a safe moment",instruction("G vial · I equipment","VIAL · GEAR","Y vial · D-pad right equipment"),nil end
		local tip=({Hunter="Try your alternate bow from cover.",Wizard="Watch mana when casting bolts.",Knight="Release guard between blows to recover.",Cleric="Try the catalyst in your pack."})[data.ClassId]
		return "Beyond the seal",tip or "Follow daylight.",nil
	end
	if os.clock() < striderUntil then
			return "Sand-Strider", instruction("Jump with Space, then press X", "Tap JUMP, then DASH", "Jump with A, then press B"), nil
	end
	local marker = data.DeathMarker
	if marker.Exists and marker.LostEssenceAmount > 0 and data.Quest.deaths == 1 then
		return "Reclaim your essence", instruction("E", "Retrieve", "X") .. " before you die again",
			Release.recovery(marker.Position[1], 0, marker.Position[3])
	end
	local heading,detail=Journey.route(data)
	return heading,detail,nil
end

local G = require(script.Parent.Gilt)
local function update()
	local snapshot, l = Profile.get(), Character.get()
	local camera = workspace.CurrentCamera
	local data = snapshot and snapshot.data
	if hidden or not camera or not l or not data or l.humanoid.Health <= 0
		or data.ChapterCompleted
		or player:GetAttribute("OZ_Cinematic") or player:GetAttribute("OZ_Arena") or player:GetAttribute("OZ_Encounter")
		or player:GetAttribute("OZ_Resting") then
		gui.Enabled = false
		Compass.guideTo(nil)
		return
	end
	for _, name in { "OzGear", "OzMenu", "PoemJournal", "OzWorldMap", "OzDialogue", "OzLore", "OzInspect","OzPartyPrompt","OzCharacters" } do
		local menu = player.PlayerGui:FindFirstChild(name)
		if menu and menu:IsA("ScreenGui") and menu.Enabled then
			gui.Enabled = false
			Compass.guideTo(nil)
			return
		end
	end
	local heading, detail, target = nextStep(data)
	Compass.guideTo(target)
	title.Text, hint.Text = heading, detail
	local width = G.lane(gui)
	local small = G.small(gui)
	local narrow = width < 168
	card.Size = UDim2.fromOffset(if narrow then math.min(210,gui.AbsoluteSize.X*.5) else math.min(width,if small then 240 else 316),44)
	card.Position = UDim2.new(.5,0,0,if narrow then 55 else 41)
	local titles = player.PlayerGui:FindFirstChild("OzTitleCard")
	local arrival = titles and titles:FindFirstChild("Arrival")
	if (small and G.drawer~="") or (arrival and arrival:IsA("CanvasGroup") and arrival.Visible) then
		gui.Enabled=false
		return
	end
	gui.Enabled = true
end

function FirstSteps.Init()
	gui = janitor:Add(Kit.screen("OzFirstSteps", 2))
	gui.IgnoreGuiInset = false
	card = Kit.frame(gui, UDim2.new(), UDim2.new(), Kit.PANEL, 0.22)
	card.AnchorPoint = Vector2.new(0.5, 0)
	G.round(card,8)
	G.rim(card)
	title = Kit.text(card, UDim2.new(1, -46, 0, 22), UDim2.fromOffset(7, 0), 18)
	title.Name = "Objective"
	title.TextColor3 = Kit.GOLD
	hint = Kit.text(card, UDim2.new(1, -46, 0, 22), UDim2.fromOffset(7, 20), 15)
	for _, label in { title, hint } do
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = label.TextSize
		limit.Parent = label
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Left
	end
	card.Name = "Guide"
	local skip = Kit.button(card, "×", UDim2.fromOffset(40, 40), UDim2.new(1, -41, 0, 2), 22)
	skip.Name = "Dismiss"
	janitor:Add(skip.Activated:Connect(function()
		hidden = true
		update()
	end))
	gui.Parent = player:WaitForChild("PlayerGui")
end

function FirstSteps.Start()
	janitor:Add(player:GetAttributeChangedSignal("OZ_SlotEpoch"):Connect(function()
		hidden, striderUntil = false, 0
		Compass.guideTo(nil)
	end))
	janitor:Add(Bridge.onEncounter(function(event)
		if event.kind == "Felled" and event.boss == "khem_ra" then
			striderUntil = os.clock() + 20
		end
	end))
	local elapsed = 0
	janitor:Add(RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= 0.08 and not hidden then
			elapsed = 0
			update()
		end
	end))
end

function FirstSteps.Destroy()
	Compass.guideTo(nil)
	janitor:Cleanup()
end

return FirstSteps
