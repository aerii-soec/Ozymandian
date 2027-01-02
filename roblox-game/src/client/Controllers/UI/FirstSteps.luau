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
local World = require(Shared.Config.WorldConfig)
local Objects = require(Shared.Config.WorldObjectConfig)
local Progression = require(Shared.Config.ProgressionConfig)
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
local hidden, struck, rolled, guarded = false, false, false, false
local striderUntil = 0
local threshold = Progression.monolith("Threshold")
local function find(sites: { any }, id: string): Vector3
	for _, site in sites do
		if site.id == id then
			return Vector3.new(site.x, 0, site.z)
		end
	end
	error("Missing opening landmark " .. id)
end

local shrine = Vector3.new(threshold.x, 0, threshold.z)
local dummy = Vector3.new(-9, 0, -20)
local tablet = find(World.Sites, "Pedestal")
local spear = find(Objects.Loot, "spear")
local function entrance(id: string): Vector3
	local arena = World.BossArenas[id]
	local point = Vector3.new(arena.x, 0, arena.z)
	return point - point.Unit * arena.radius
end
local gate = entrance("GatesOfDustArena")
local dunes = entrance("BoneDunesArena")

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
		if striderUntil - os.clock() > 10 or data.Progression.bossesDefeated.ankh_vor then
			return "Sand-Strider", instruction("Jump with Space, then press X", "Tap JUMP, then DASH", "Jump with A, then press B"), nil
		end
		return "Beyond the Bone Dunes", "Ankh-Vor guards the canal", dunes
	end
	local seen = data.DiscoveredLocations
	local marker = data.DeathMarker
	if marker.Exists and marker.LostEssenceAmount > 0 and data.Quest.deaths == 1 then
		return "Reclaim your essence", instruction("E", "Retrieve", "X") .. " before you die again",
			Release.recovery(marker.Position[1], 0, marker.Position[3])
	end
	if data.Progression.bossesDefeated.khem_ra then
		return "Beyond the Bone Dunes", "Ankh-Vor guards the canal", dunes
	elseif data.Progression.bossesDefeated.ankh_vor then
		return "The Gates of Dust", "Defeat Khem-Ra to learn the air dash", gate
	end
	local kindled=false
	for _,site in Progression.Monoliths do
		if Release.monolith(site.id) and seen["Monolith:"..site.id] then kindled=true break end
	end
	if not kindled then
		return "Kindle the Threshold", "Follow ★ and hold " .. instruction("E", "REST", "X"), shrine
	end
	if not seen.Pedestal and not seen["Loot:spear"] and (player:GetAttribute("OzStanzas") or 0) == 0 then
		if not struck then
			local class = player.Character and player.Character:GetAttribute("OZ_WeaponClass")
			if class=="Bow" or class=="Staff" or class=="Catalyst" then
				return "Aim at the Straw Sentinel", instruction("Q lock · Click to fire",if class=="Bow" then "LOCK · SHOOT" else "LOCK · BOLT","R3 lock · RB fire"), dummy
			end
			return "Approach the Straw Sentinel", instruction("Q lock · Click to strike", "LOCK · HIT up close", "R3 lock · RB strike"), dummy
		elseif not guarded then
			return "Practice your guard", instruction("Hold right click", "Hold GUARD", "Hold LB") .. " to guard", dummy
		elseif not rolled then
			return "Evade a blow", "Move and press " .. instruction("X", "ROLL", "B"), dummy
		end
		return "Read the Pedestal", "Hold " .. instruction("E", "EXAMINE", "X") .. " to collect a verse", tablet
	end
	if not seen["Loot:spear"] then
		return "Find the Pilgrim's Spear", instruction("E to loot · I for gear", "TAKE, then open GEAR", "X to loot · D-pad right for gear"), spear
	end
	return "The Gates of Dust", "Defeat Khem-Ra to learn the air dash", gate
end

local G = require(script.Parent.Gilt)
local function update()
	local snapshot, l = Profile.get(), Character.get()
	local camera = workspace.CurrentCamera
	local data = snapshot and snapshot.data
	if hidden or not camera or not l or not data or l.humanoid.Health <= 0
		or (data.Progression.bossesDefeated.ankh_vor and data.Progression.bossesDefeated.khem_ra and os.clock() >= striderUntil)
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
	local class=l.character:GetAttribute("OZ_WeaponClass")
	local practiceRange = if class=="Bow" or class=="Staff" or class=="Catalyst" then 85 else 15
	if (l.root.Position - dummy).Magnitude < practiceRange then
		local state = l.machine.state
		struck = struck or state == "LightAttacking" or state == "HeavyAttacking"
		guarded = guarded or state == "Parrying" or state == "Blocking"
		rolled = rolled or (state == "Dodging" and l.machine.action == "Roll")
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
		hidden, struck, rolled, guarded, striderUntil = false, false, false, false, 0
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
