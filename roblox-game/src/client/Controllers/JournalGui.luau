--!strict
-- Layout of the PoemJournal ScreenGui. Behaviour lives in DiscoveryController.
local G = require(script.Parent.UI.Gilt)
local INK = G.ivory
local PAPER = G.ink
local PANEL = Color3.fromRGB(34, 26, 18)

export type Entry = { frame: Frame, title: TextLabel, body: TextLabel }
export type Journal = {
	gui: ScreenGui,
	panel: CanvasGroup,
	scroll: ScrollingFrame,
	counter: TextLabel,
	close: TextButton,
	entries: { Entry },
}

local JournalGui = {}

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(parent: Instance, font: Enum.Font, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, 0)
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.Font = font
	l.TextSize = size
	l.TextColor3 = color
	l.TextWrapped = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

function JournalGui.build(parent: Instance, count: number): Journal
	local gui = Instance.new("ScreenGui")
	gui.Name = "PoemJournal"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Enabled = false

	G.scrim(gui)
	local panel = Instance.new("CanvasGroup")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.92, 0.9)
	panel.BackgroundColor3 = PAPER
	panel.BorderSizePixel = 0
	panel.GroupTransparency = 1
	panel.Active = true -- clicks on the page must not swing the sword
	panel.Parent = gui
	corner(panel, 10)
	G.rim(panel)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 660)
	limit.Parent = panel

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 52)
	header.BackgroundColor3 = PANEL
	header.BorderSizePixel = 0
	header.Parent = panel

	local title = label(header, Enum.Font.Antique, 30, G.gold)
	title.Size = UDim2.new(1, -140, 1, 0)
	title.AutomaticSize = Enum.AutomaticSize.None
	title.Position = UDim2.fromOffset(16, 0)
	title.Text = "Ozymandias"
	G.fit(title,27)

	local counter = label(header, Enum.Font.Antique, 20, G.ivory)
	counter.Size = UDim2.new(0, 60, 1, 0)
	counter.AutomaticSize = Enum.AutomaticSize.None
	counter.Position = UDim2.new(1, -120, 0, 0)

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -6, 0.5, 0)
	close.Size = UDim2.fromOffset(44, 44)
	close.BackgroundTransparency = 1
	close.Font = Enum.Font.GothamBold
	close.Text = "X"
	close.TextSize = 22
	close.TextColor3 = G.gold
	close.Parent = header

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(0, 52)
	scroll.Size = UDim2.new(1, 0, 1, -52)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = G.bronze
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Parent = panel

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 16)
	list.Parent = scroll
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 14)
	padding.PaddingBottom = UDim.new(0, 14)
	padding.PaddingLeft = UDim.new(0, 20)
	padding.PaddingRight = UDim.new(0, 20)
	padding.Parent = scroll

	local entries: { Entry } = {}
	for i = 1, count do
		local frame = Instance.new("Frame")
		frame.LayoutOrder = i
		frame.Size = UDim2.new(1, 0, 0, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		frame.BackgroundTransparency = 1
		frame.Parent = scroll
		local stack = Instance.new("UIListLayout")
		stack.SortOrder = Enum.SortOrder.LayoutOrder
		stack.Padding = UDim.new(0, 4)
		stack.Parent = frame
		local heading = label(frame, Enum.Font.GothamBold, 13, G.gold)
		heading.LayoutOrder = 1
		local body = label(frame, Enum.Font.Antique, 21, INK)
		body.LayoutOrder = 2
		entries[i] = { frame = frame, title = heading, body = body }
	end

	gui.Parent = parent
	return { gui = gui, panel = panel, scroll = scroll, counter = counter, close = close, entries = entries }
end

return JournalGui
