--!strict
-- After an ending: the epilogue, what this journey cost, the credits, then the door to New Game+.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Endings = require(Shared.Data.EndingCutscenes)
local StoryConfig = require(Shared.Config.StoryConfig)
local Types = require(Shared.Types.DialogueTypes)
local Janitor = require(Shared.Util.Janitor)
local StoryKit = require(script.Parent.StoryKit)

local SCROLL_SECONDS = 38
local HEIGHT = 1320

local player = Players.LocalPlayer
local janitor = Janitor.new()
local rows = Janitor.new()
local gui: ScreenGui
local roll: Frame
local button: TextButton
local continue: (() -> ())? = nil

local CreditsRollUI = {}

function CreditsRollUI.isOpen(): boolean
	return gui.Enabled
end

-- The statistics block, as label / value pairs.
function CreditsRollUI.statLines(stats: Types.EndingStats): { string }
	return {
		`Total Deaths    {stats.deaths}`,
		`Bosses Slain    {stats.bossesThisCycle} this journey  ({stats.bossesTotal} in all)`,
		`Essence Collected    {stats.essenceCollected}`,
		`Remembrances Held    {stats.remembrances}`,
		"",
		`Level {stats.level}`,
		`Vigor {stats.vigor}   Endurance {stats.endurance}`,
		`Strength {stats.strength}   Dexterity {stats.dexterity}   Resonance {stats.resonance}`,
		`{stats.weapon}`,
		`{stats.armor}`,
	}
end

function CreditsRollUI.hide()
	gui.Enabled = false
	continue = nil
	janitor:Remove("reveal")
	rows:Cleanup()
end

function CreditsRollUI.show(endingId: string, stats: Types.EndingStats, flags: { [string]: boolean }, onContinue: () -> ())
	local ending = Endings.get(endingId)
	if not ending then
		onContinue()
		return
	end
	CreditsRollUI.hide()
	continue = onContinue
	gui.Enabled = true

	local y = 0
	local function add(text: string, size: number, color: Color3?, gap: number?)
		local height = math.max(size + 8, math.ceil(#text / 46) * (size + 5))
		local label = rows:Add(StoryKit.text(roll, UDim2.new(1, 0, 0, height), UDim2.fromOffset(0, y), size))
		label.Text = text
		label.TextColor3 = color or StoryKit.PARCHMENT
		y += height + (gap or 6)
	end
	add(`ENDING {ending.letter}`, 18, StoryKit.FADED)
	add(string.upper(ending.name), 40, StoryKit.GOLD, 30)
	for _, paragraph in ending.epilogue do
		add(paragraph, 20, nil, 18)
	end
	for _, coda in ending.codas do
		if flags[coda.flag] then
			add(coda.text, 18, StoryKit.FADED, 18)
		end
	end
	y += 30
	add("THE ACCOUNTING", 26, StoryKit.GOLD, 16)
	for _, text in CreditsRollUI.statLines(stats) do
		add(text, 19)
	end
	y += 40
	add("O Z Y M A N D I A N", 34, StoryKit.GOLD, 24)
	add("After the sonnet by Percy Bysshe Shelley, 1818", 17, StoryKit.FADED, 24)
	add("The Blind Astrologer  ·  The Shattered Sentinel", 18)
	add("The Desert Scavenger  ·  The Maiden of the Withered Monolith", 18, nil, 24)
	add("ProfileService by loleris (Apache 2.0)", 16, StoryKit.FADED, 24)
	add("\"Nothing beside remains. Round the decay of that colossal wreck, boundless and bare, the lone and level sands stretch far away.\"", 18, nil, 30)
	add(`Journey {stats.nextCycle + 1} awaits. Enemies grow {math.floor((StoryConfig.cycleMultiplier(stats.nextCycle) - 1) * 100 + 0.5)}% stronger.`, 20, StoryKit.WARNING)

	roll.Size = UDim2.new(0.84, 0, 0, math.max(HEIGHT, y))
	roll.Position = UDim2.fromScale(0.08, 0.85)
	TweenService:Create(roll, TweenInfo.new(SCROLL_SECONDS, Enum.EasingStyle.Linear), {
		-- comes to rest with the last lines on screen
		Position = UDim2.new(0.08, 0, 0.7, -y),
	}):Play()
	button.Text = `Begin New Journey (NG+{stats.nextCycle})`
	button.Visible = false
	janitor:Add(task.delay(4, function()
		button.Visible = true
	end), nil, "reveal")
end

function CreditsRollUI.proceed()
	local handler = continue
	if handler then
		CreditsRollUI.hide()
		handler()
	end
end

function CreditsRollUI.Init()
	gui = janitor:Add(StoryKit.screen("OzCredits", 20))
	gui:SetAttribute("OZ_Story", true)
	local backdrop = StoryKit.frame(gui, UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(8, 6, 4), 0.06)
	backdrop.Active = true
	backdrop.ClipsDescendants = true
	roll = StoryKit.frame(backdrop, UDim2.new(0.84, 0, 0, HEIGHT), UDim2.fromScale(0.08, 1), StoryKit.PANEL, 1)
	button = StoryKit.button(gui, "Begin New Journey", UDim2.fromOffset(280, 42), UDim2.new(0.5, -140, 1, -62), 20)
	gui.Parent = player:WaitForChild("PlayerGui")
	janitor:Add(rows)
end

function CreditsRollUI.Start()
	janitor:Add(button.Activated:Connect(CreditsRollUI.proceed))
end

function CreditsRollUI.Destroy()
	CreditsRollUI.hide()
	janitor:Cleanup()
end

return CreditsRollUI
