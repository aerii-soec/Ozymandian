--!strict
-- The few widgets the story screens share.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage.Ozymandian.Shared.Util.Janitor)

local StoryKit = {}

StoryKit.PANEL = Color3.fromRGB(16, 12, 9)
StoryKit.ROW = Color3.fromRGB(38, 30, 22)
StoryKit.TRIM = Color3.fromRGB(168, 138, 84)
StoryKit.PARCHMENT = Color3.fromRGB(236, 220, 186)
StoryKit.GOLD = Color3.fromRGB(240, 204, 120)
StoryKit.FADED = Color3.fromRGB(140, 128, 108)
StoryKit.WARNING = Color3.fromRGB(224, 110, 80)

function StoryKit.screen(name: string, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	return gui
end

function StoryKit.frame(parent: Instance, size: UDim2, position: UDim2, color: Color3, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = position
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

function StoryKit.text(parent: Instance, size: UDim2, position: UDim2, textSize: number, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = size
	l.Position = position
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.Antique
	l.TextSize = textSize
	l.TextColor3 = StoryKit.PARCHMENT
	l.TextWrapped = true
	l.Text = ""
	l.Parent = parent
	return l
end

function StoryKit.button(parent: Instance, text: string, size: UDim2, position: UDim2, textSize: number?): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = position
	b.BackgroundColor3 = StoryKit.ROW
	b.BorderSizePixel = 0
	b.Font = Enum.Font.Antique
	b.TextSize = textSize or 18
	b.TextColor3 = StoryKit.PARCHMENT
	b.TextWrapped = true
	b.Text = text
	b.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = StoryKit.TRIM
	stroke.Parent = b
	return b
end

function StoryKit.stroke(parent: Instance)
	local stroke = Instance.new("UIStroke")
	stroke.Color = StoryKit.TRIM
	stroke.Parent = parent
end

function StoryKit.list(parent: Instance, padding: number)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, padding)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
end

function StoryKit.scroll(parent: Instance, size: UDim2, position: UDim2): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Size = size
	s.Position = position
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 5
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.Parent = parent
	return s
end

-- Reveals `message` a few characters at a time. `onChar` is called now and then (voice murmur).
-- Returns a function that finishes the line at once.
function StoryKit.typewriter(janitor: Janitor.Janitor, label: TextLabel, message: string, perSecond: number,
	onChar: (() -> ())?, done: (() -> ())?): () -> ()
	local finished = false
	local function finish()
		if finished then
			return
		end
		finished = true
		label.Text = message
		label.MaxVisibleGraphemes = -1
		local callback = done
		if callback then
			callback()
		end
	end
	label.Text = message
	label.MaxVisibleGraphemes = 0
	local total = utf8.len(message) or #message
	janitor:Add(task.spawn(function()
		local shown = 0
		while not finished and shown < total do
			task.wait(1 / 30)
			if finished then
				return
			end
			local before = math.floor(shown)
			shown += perSecond / 30
			label.MaxVisibleGraphemes = math.floor(shown)
			local tick = onChar
			if tick and math.floor(before / 6) ~= math.floor(shown / 6) then
				tick()
			end
		end
		finish()
	end), nil, "typewriter")
	return finish
end

return StoryKit
