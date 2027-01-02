--!strict
-- The stanza journal: opens on examine, J, DPad Up or the JOURNAL button.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local LockMath = require(Shared.LockOn.LockMath)
local Janitor = require(Shared.Util.Janitor)
local StanzaData = require(ReplicatedStorage.StanzaData)
local JournalGui = require(script.Parent.JournalGui)
local SoundController = require(script.Parent.SoundController)
local HudController = require(script.Parent.UI.HUDController)
local BiomeClientController = require(script.Parent.OpenWorld.BiomeClientController)

local ACTION = "OzJournal"

local player = Players.LocalPlayer
local janitor = Janitor.new()
local journal: JournalGui.Journal
local open = false
local known = 0

local DiscoveryController = {}

local function mask(): number
	return (player:GetAttribute("OzStanzas") :: number?) or 0
end

-- "150 studs north-west" for a ruin not yet examined.
local function whereabouts(id: string): string
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		for _, focus in CollectionService:GetTagged("OzLandmark") do
			if focus:IsA("BasePart") and focus:GetAttribute("OzId") == id then
				local flat = (focus.Position - root.Position) * Vector3.new(1, 0, 1)
				local distance = math.floor(flat.Magnitude / 10 + 0.5) * 10
				return `It lies about {distance} studs to the {LockMath.bearing(root.Position, focus.Position)}.`
			end
		end
	end
	return "Somewhere out in the sands."
end

local function refresh()
	local snapshot=require(script.Parent.ProfileController).get()
	local page=journal.entries[#StanzaData+1]
	page.frame.LayoutOrder=0
	page.title.Text,page.body.Text="The Wastes","Listen to the wind."
	if snapshot and snapshot.data then page.title.Text,page.body.Text=require(Shared.Data.Journey).notes(snapshot.data) end
	local have = mask()
	local total = 0
	for i, stanza in StanzaData do
		local entry = journal.entries[i]
		local found = bit32.btest(have, bit32.lshift(1, i - 1))
		if found then
			total += 1
		end
		entry.title.Text = if found then string.upper(stanza.title) else "UNREAD INSCRIPTION"
		entry.body.Text = if found then stanza.lines else whereabouts(stanza.id)
		entry.body.TextTransparency = if found then 0 else 0.45
	end
	journal.counter.Text = `{total} / {#StanzaData}`
end

function DiscoveryController.setOpen(value: boolean)
	if value then
		refresh()
	end
	if value == open then
		return
	end
	open = value
	SoundController.play("Journal")
	local panel = journal.panel
	if value then
		journal.gui.Enabled = true
		panel.Position = UDim2.fromScale(0.5, 0.56)
	end
	local tween = TweenService:Create(panel, TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		GroupTransparency = if value then 0 else 1,
		Position = UDim2.fromScale(0.5, if value then 0.5 else 0.56),
	})
	tween.Completed:Once(function()
		if not open then
			journal.gui.Enabled = false
		end
	end)
	tween:Play()
end

local G = require(script.Parent.UI.Gilt)
function DiscoveryController.toggle()
	if not open and (not player:GetAttribute("OZ_SlotEpoch") or G.blocked(player.PlayerGui)) then return end
	DiscoveryController.setOpen(not open)
end

-- "OzExamined" is "<stanza index>:<time>".
local function examined()
	local value = player:GetAttribute("OzExamined")
	local index = if type(value) == "string" then tonumber(string.match(value, "^%d+")) else nil
	if not index then
		return
	end
	local have = mask()
	local fresh = have ~= known
	known = have
	DiscoveryController.setOpen(true)
	-- bring the entry just examined into view
	local entry = journal.entries[index]
	task.defer(function()
		local y = entry.frame.AbsolutePosition.Y - journal.scroll.AbsolutePosition.Y + journal.scroll.CanvasPosition.Y
		journal.scroll.CanvasPosition = Vector2.new(0, math.max(0, y - 14))
	end)
	if not fresh then
		return
	end
	SoundController.play("Discover")
	if have == bit32.lshift(1, #StanzaData) - 1 then
		HudController.banner("BOUNDLESS AND BARE", Color3.fromRGB(245, 205, 130), 6)
		BiomeClientController.climax()
	end
end

function DiscoveryController.Init()
	journal = JournalGui.build(player:WaitForChild("PlayerGui"), #StanzaData+1)
	janitor:Add(journal.gui)
end

function DiscoveryController.Start()
	known = mask()
	janitor:Add(journal.close.Activated:Connect(function()
		DiscoveryController.setOpen(false)
	end))
	-- A saved journal can arrive after this controller starts.
	janitor:Add(player:GetAttributeChangedSignal("OzStanzas"):Connect(function()
		if player:GetAttribute("OzExamined") == nil then
			known = mask()
		end
	end))
	-- The server sets the mask just before "OzExamined", so one listener is enough.
	janitor:Add(player:GetAttributeChangedSignal("OzExamined"):Connect(examined))
	ContextActionService:BindAction(ACTION, function(_, state)
		if state ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass
		end
		DiscoveryController.toggle()
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.J, Enum.KeyCode.DPadUp)
end

function DiscoveryController.Destroy()
	ContextActionService:UnbindAction(ACTION)
	janitor:Cleanup()
end

return DiscoveryController
