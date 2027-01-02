--!strict
-- World prompts: the nearest thing you are facing and can see. E / X / the touch button uses it
-- (hold where asked). Also shows dialogue. The server re-validates every use.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local Targeting = require(Shared.Interaction.Targeting)

local ACTION = "OzInteract"
local PANEL = Color3.fromRGB(16, 13, 10)
local PARCHMENT = Color3.fromRGB(236, 220, 186)

local player = Players.LocalPlayer
local janitor = Janitor.new()
local gui: ScreenGui
local prompt: TextLabel
local fill: Frame
local dialogue: TextLabel
local target: BasePart? = nil
local holding: { part: BasePart, since: number }? = nil
local taken: { [string]: boolean } = {}
local dialogueToken = 0

local InteractionController = {}

-- The current target, as (verb, title), or nil.
function InteractionController.current(): (string?, string?)
	local part = target
	if not part then
		return nil, nil
	end
	return part:GetAttribute("OZ_Action") :: string, part:GetAttribute("OZ_Title") :: string
end

local function usable(part: BasePart): boolean
	local owner = part:GetAttribute("OZ_Owner")
	local id = part:GetAttribute("OZ_Id")
	-- NPCs have a figure at every place they will ever stand; only the current one answers.
	local npc = part:GetAttribute("OZ_Npc")
	if type(npc) == "string" and player:GetAttribute("OZ_Npc_" .. npc) ~= part:GetAttribute("OZ_Spot") then
		return false
	end
	return part:IsDescendantOf(workspace)
		and (owner == nil or owner == player.UserId)
		and part:GetAttribute("OZ_Except") ~= player.UserId
		and not (type(id) == "string" and taken[id])
end

local function visible(root: BasePart, part: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { root.Parent :: Instance, part }
	params.RespectCanCollide = true
	local origin = root.Position + Vector3.new(0, 1.5, 0)
	local hit = workspace:Raycast(origin, part.Position - origin, params)
	-- Hitting the rest of the same object (a monolith's plinth) still counts as seeing it.
	return hit == nil or (part.Parent ~= workspace and hit.Instance.Parent == part.Parent)
end

local function find(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local look = root.CFrame.LookVector
	local best: BasePart? = nil
	local bestScore = math.huge
	for _, part in CollectionService:GetTagged("OZ_Interact") do
		if not part:IsA("BasePart") or not usable(part :: BasePart) then
			continue
		end
		local candidate = part :: BasePart
		local delta = candidate.Position - root.Position
		if math.abs(delta.Y) > 12 then
			continue
		end
		local score = Targeting.score(delta.X, delta.Z, look.X, look.Z, (candidate:GetAttribute("OZ_Range") :: number?) or 10)
		if score and score < bestScore and visible(root, candidate) then
			best, bestScore = candidate, score
		end
	end
	return best
end

local function use(part: BasePart)
	local id = part:GetAttribute("OZ_Id")
	if type(id) == "string" then
		Bridge.sendInteract(id)
	end
end

function InteractionController.beginHold()
	local part = target
	if not part then
		return
	end
	local hold = (part:GetAttribute("OZ_Hold") :: number?) or 0
	if hold <= 0 then
		use(part)
	else
		holding = { part = part, since = os.clock() }
	end
end

function InteractionController.endHold()
	holding = nil
end

local G = require(script.Parent.UI.Gilt)
local function step()
	target = if player:GetAttribute("OZ_Cinematic") or G.blocked(player.PlayerGui) then nil else find()
	local part = target
	local active = holding
	local progress = 0
	if active then
		if not part or part ~= active.part then
			holding = nil
		else
			local hold = (part:GetAttribute("OZ_Hold") :: number?) or 0.5
			progress = math.clamp((os.clock() - active.since) / hold, 0, 1)
			if progress >= 1 then
				holding = nil
				progress = 0
				use(part)
			end
		end
	end
	local verb, title = InteractionController.current()
	prompt.Visible = verb ~= nil and not dialogue.Visible
	if verb then
		local key = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "[X]  "
			elseif UserInputService.TouchEnabled and UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse then ""
			else "[E]  "
		prompt.Text = `{key}{verb}  ·  {title}`
	end
	fill.Size = UDim2.new(progress, 0, 0, 3)
end

local function onWorld(payload: Bridge.WorldPayload)
	if payload.kind == "Dialogue" then
		dialogueToken += 1
		local token = dialogueToken
		dialogue.Text = `{payload.title}\n"{payload.text}"`
		dialogue.Visible = true
		janitor:Add(task.delay(7, function()
			if token == dialogueToken then
				dialogue.Visible = false
			end
		end), nil, "dialogue")
	end
end

-- Looted corpses disappear for you alone; other players still find theirs.
local function hideLooted(snapshot: any)
	-- New Game+ puts the belongings back: forget anything the profile no longer lists.
	for key in taken do
		if not snapshot.data.DiscoveredLocations[key] then
			taken[key] = nil
			local folder = workspace:FindFirstChild("OzWorldObjects")
			local corpse = folder and folder:FindFirstChild("Corpse_" .. string.sub(key, 6))
			local glint = corpse and corpse:FindFirstChild("Glint")
			if glint and glint:IsA("BasePart") then
				glint.Transparency = 0
			end
		end
	end
	for key in snapshot.data.DiscoveredLocations do
		local id = string.match(key, "^Loot:(.+)$")
		if id and not taken[key] then
			taken[key] = true
			local folder = workspace:FindFirstChild("OzWorldObjects")
			local corpse = folder and folder:FindFirstChild("Corpse_" .. id)
			local glint = corpse and corpse:FindFirstChild("Glint")
			if glint and glint:IsA("BasePart") then
				glint.Transparency = 1
			end
		end
	end
end

-- Other players' bloodstains exist on the server but are not yours to see.
local function hideForeign(instance: Instance)
	if instance.Name == "OzBloodstain" and instance:GetAttribute("OZ_Owner") ~= player.UserId then
		for _, d in instance:GetDescendants() do
			if d:IsA("BasePart") then
				d.Transparency = 1
			elseif d:IsA("PointLight") then
				d.Enabled = false
			end
		end
	end
end

local function label(parent: Instance, size: UDim2, position: UDim2, textSize: number): TextLabel
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Size = size
	l.Position = position
	l.BackgroundColor3 = PANEL
	l.BackgroundTransparency = 0.25
	l.BorderSizePixel = 0
	l.Font = Enum.Font.Antique
	l.TextSize = textSize
	l.TextColor3 = PARCHMENT
	l.TextWrapped = true
	l.Visible = false
	l.Parent = parent
	return l
end

function InteractionController.Init()
	gui = janitor:Add(Instance.new("ScreenGui"))
	gui.Name = "OzInteract"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	prompt = label(gui, UDim2.fromOffset(330, 34), UDim2.fromScale(0.5, 0.68), 19)
	fill = Instance.new("Frame")
	fill.Position = UDim2.new(0, 0, 1, -3)
	fill.Size = UDim2.new(0, 0, 0, 3)
	fill.BackgroundColor3 = Color3.fromRGB(240, 204, 120)
	fill.BorderSizePixel = 0
	fill.Parent = prompt
	dialogue = label(gui, UDim2.new(0.6, 0, 0, 96), UDim2.fromScale(0.5, 0.8), 19)
	G.round(prompt,9)
	G.rim(prompt)
	G.fit(prompt,18)
	G.round(dialogue,9)
	G.rim(dialogue)
	G.fit(dialogue,19)
	local function layout()
		local small = G.small(gui)
		local w = gui.AbsoluteSize.X
		local width = if small then math.clamp(w*.30,135,258) else 356
		local mid = if G.touch() then math.min(w*.5, w-220-width*.5) else w*.5
		mid = math.max(width*.5+4,mid)
		prompt.Size = UDim2.fromOffset(width,if small then 33 else 38)
		prompt.Position = UDim2.new(0,mid,1,if small then -34 else -82)
		dialogue.Size = UDim2.fromOffset(if small then width else math.min(580,w*.52),if small then 68 else 88)
		dialogue.Position = UDim2.new(0,mid,1,if small then -50 else -94)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	layout()
	janitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	janitor:Add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout))
end

function InteractionController.Start()
	janitor:Add(RunService.RenderStepped:Connect(step))
	janitor:Add(Bridge.onWorld(onWorld))
	janitor:Add(Bridge.onProfile(hideLooted))
	janitor:Add(task.spawn(function()
		local snapshot = Bridge.getProfile()
		if snapshot then
			hideLooted(snapshot)
		end
	end))
	janitor:Add(workspace.ChildAdded:Connect(hideForeign))
	-- Under streaming a looted corpse can arrive after the profile that says it was looted.
	janitor:Add(task.spawn(function()
		while true do
			task.wait(2)
			local folder = workspace:FindFirstChild("OzWorldObjects")
			for key in taken do
				local corpse = folder and folder:FindFirstChild("Corpse_" .. string.sub(key, 6))
				local glint = corpse and corpse:FindFirstChild("Glint")
				if glint and glint:IsA("BasePart") then
					glint.Transparency = 1
				end
			end
		end
	end))
	for _, child in workspace:GetChildren() do
		hideForeign(child)
	end
	ContextActionService:BindAction(ACTION, function(_, state)
		if UserInputService:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			InteractionController.beginHold()
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			InteractionController.endHold()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	janitor:Add(function()
		ContextActionService:UnbindAction(ACTION)
	end)
end

function InteractionController.Destroy()
	holding, target = nil, nil
	janitor:Cleanup()
end

return InteractionController
