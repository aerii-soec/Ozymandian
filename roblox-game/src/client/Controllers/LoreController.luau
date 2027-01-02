--!strict
-- Reading an inscription: the camera leans in, the text crawls out in an old hand, stone scrapes softly.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Inscriptions = require(Shared.Data.InscriptionData)
local Types = require(Shared.Types.DialogueTypes)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local StoryKit = require(script.Parent.UI.StoryKit)
local CinematicController = require(script.Parent.CinematicController)
local SoundController = require(script.Parent.SoundController)

local ADVANCE = "OzLoreAdvance"

local player = Players.LocalPlayer
local janitor = Janitor.new()
local typing = Janitor.new()
local gui: ScreenGui
local heading: TextLabel
local body: TextLabel
local hint: TextLabel
local nextButton: TextButton
local closeButton: TextButton
local reading: Inscriptions.Inscription? = nil
local page = 0
local where = Vector3.zero
local finishLine: (() -> ())? = nil
local typed = false
local health = 0

local LoreController = {}

function LoreController.isOpen(): boolean
	return reading ~= nil
end

function LoreController.close()
	if not reading then
		return
	end
	reading = nil
	typing:Cleanup()
	gui.Enabled = false
	ContextActionService:UnbindAction(ADVANCE)
	CinematicController.release("lore")
end

local function showPage()
	local inscription = reading
	if not inscription then
		return
	end
	typing:Cleanup()
	typed = false
	hint.Text = `{page} / {#inscription.lines}`
	nextButton.Text = if page >= #inscription.lines then "Done" else "Continue"
	SoundController.play("Inscribe")
	finishLine = StoryKit.typewriter(typing, body, inscription.lines[page], 34, function()
		SoundController.play("Murmur", nil, 0.7)
	end, function()
		typed = true
	end)
end

function LoreController.advance()
	local inscription = reading
	if not inscription then
		return
	end
	if not typed and finishLine then
		finishLine()
	elseif page < #inscription.lines then
		page += 1
		showPage()
	else
		LoreController.close()
	end
end

function LoreController.open(id: string, focus: Vector3)
	local inscription = Inscriptions.get(id)
	if not inscription then
		return
	end
	LoreController.close()
	reading, page, where = inscription, 1, focus
	local own = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	health = if own then own.Health else 0
	heading.Text = string.upper(inscription.title)
	gui.Enabled = true
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local from = if root and root:IsA("BasePart") then root.Position else focus + Vector3.new(0, 0, 8)
	CinematicController.hold("lore", CinematicController.framing(focus + Vector3.new(0, 0.5, 0), from, 9, 2.5))
	ContextActionService:BindActionAtPriority(ADVANCE, function(_, state, input)
		if state == Enum.UserInputState.Begin then
			if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.ButtonB then
				LoreController.close()
			else
				LoreController.advance()
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 30,
		Enum.KeyCode.E, Enum.KeyCode.Space, Enum.KeyCode.Return, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB,
		Enum.KeyCode.ButtonA)
	showPage()
end

local function onStory(payload: Types.StoryPayload)
	if payload.kind == "Lore" and payload.id and payload.focus then
		LoreController.open(payload.id, payload.focus)
	elseif payload.kind == "Dialogue" or payload.kind == "Ending" then
		LoreController.close()
	end
end

function LoreController.Init()
	gui = janitor:Add(StoryKit.screen("OzLore", 9))
	gui:SetAttribute("OZ_Story", true)
	local G = require(script.Parent.UI.Gilt)
	G.scrim(gui)
	local panel = StoryKit.frame(gui,UDim2.fromScale(.88,.78),UDim2.fromScale(.5,.95),StoryKit.PANEL,.08)
	panel.AnchorPoint=Vector2.new(.5,1)
	local bounds = Instance.new("UISizeConstraint")
	bounds.MaxSize,bounds.Parent = Vector2.new(720,312),panel
	StoryKit.stroke(panel)
	heading = StoryKit.text(panel, UDim2.new(1, -32, 0, 28), UDim2.fromOffset(16, 10), 22)
	heading.TextColor3 = StoryKit.GOLD
	body = StoryKit.text(panel, UDim2.new(1, -48, 1, -100), UDim2.fromOffset(24, 46), 24, Enum.Font.Fondamento)
	G.fit(body,24,11)
	hint = StoryKit.text(panel, UDim2.fromOffset(60, 30), UDim2.new(0, 16, 1, -40), 15)
	nextButton = StoryKit.button(panel, "Continue", UDim2.fromOffset(120, 44), UDim2.new(1, -136, 1, -50))
	closeButton = StoryKit.button(panel, "×", UDim2.fromOffset(44, 44), UDim2.new(1, -50, 0, 4), 16)
	gui.Parent = player:WaitForChild("PlayerGui")
	janitor:Add(typing)
end

function LoreController.Start()
	janitor:Add(Bridge.onStory(onStory))
	janitor:Add(nextButton.Activated:Connect(LoreController.advance))
	janitor:Add(closeButton.Activated:Connect(LoreController.close))
	janitor:Add(player.CharacterAdded:Connect(LoreController.close))
	janitor:Add(RunService.Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if reading and (not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0
			or (root.Position - where).Magnitude > 20 or humanoid.Health < health) then
			LoreController.close() -- a blow ends the reading and gives the controls back
		elseif humanoid then
			health = humanoid.Health
		end
	end))
end

function LoreController.Destroy()
	LoreController.close()
	janitor:Cleanup()
end

return LoreController
