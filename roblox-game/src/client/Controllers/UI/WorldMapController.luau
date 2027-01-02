--!strict
-- Region 1 parchment. Projection and beacon inversion share the release extent.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Regions = require(Shared.Data.RegionDatabase)
local Release = require(Shared.Config.ReleaseContent)
local Routes = require(Shared.World.WastesRoutes)
local extent = require(Shared.Config.WorldConfig).Terrain.half
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local SpatialMath = require(Shared.World.SpatialMath)
local Compass = require(script.Parent.CompassController)
local SoundController = require(script.Parent.Parent.SoundController)

local PAPER = Color3.fromRGB(214, 190, 140)
local INK = Color3.fromRGB(62, 42, 24)
local FOG = Color3.fromRGB(176, 156, 118)
local REASONS: { [string]: string } = {
	Undiscovered = "Kindle that monolith first.", InCombat = "Not while in combat.",
	Joined = "Monoliths sleep while worlds are joined.", RateLimited = "Slow down.",
}

local player = Players.LocalPlayer
local janitor = Janitor.new()
local markers = Janitor.new()
local gui: ScreenGui
local map: Frame
local arrow: TextLabel
local status: TextLabel
local prompt: Frame
local promptText: TextLabel
local fogs: { [string]: Frame } = {}
local unveiled: { [string]: boolean } = {}
local destination: string? = nil
local busy = false
local elapsed = 0

local WorldMapController = {}
local G = require(script.Parent.Gilt)
local destinations: ScrollingFrame
local pointKey: string? = nil
local pinOrder = 0

-- World (x, z) to map scale, north (-Z) up.
function WorldMapController.project(x: number, z: number): (number, number)
	local span = extent * 2
	return (x + extent) / span, (z + extent) / span
end

local function frame(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, rotation: number?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Rotation = rotation or 0
	f.Parent = parent
	return f
end

local function round(f: Frame, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(radius, 0)
	corner.Parent = f
end

local function ring(parent: Instance, x: number, y: number, size: number, color: Color3, thickness: number)
	local f = frame(parent, x, y, size, size, color)
	f.BackgroundTransparency = 1
	round(f, 0.5)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = f
end

local function text(parent: Instance, value: string, x: number, y: number, w: number, h: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(x, y)
	t.Size = UDim2.fromScale(w, h)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Garamond
	t.TextScaled = true
	t.TextWrapped = true
	t.TextColor3 = color
	t.Text = value
	t.Parent = parent
	return t
end

-- The five plates are drawn from shapes, so they need no uploaded images.
local art: { [string]: (Frame) -> () } = {
	Region1_Desolation = function(plate)
		for _,route in Routes.lines do
			for i=2,#route-2,2 do
				local x,z,dx,dz=route[i],route[i+1],route[i+2]-route[i],route[i+3]-route[i+1]
				local u,w=WorldMapController.project(x+dx/2,z+dz/2)
				local path=frame(plate,u,w,(math.sqrt(dx*dx+dz*dz)+3)/(extent*2),route[1]/1650,
					Color3.fromRGB(120,78,52),math.deg(math.atan2(dz,dx)))
				path.BackgroundTransparency=if route[1]<7 then 0.64 else 0.28
			end
		end
		for _,point in {{-210,-99,"Colossi"},{-365,142,"Bones"},{-430,-64,"Canal"},{0,-277,"Court"},
			{262,-22,"Gates"},{34,87,"Camp"},{-75,325,"Sanctum"},{220,293,"Glass"}} do
			local u,w=WorldMapController.project(point[1] :: number,point[2] :: number)
			text(plate,point[3] :: string,u,w,0.16,0.042,INK)
		end
		for _,arena in require(Shared.Config.WorldConfig).BossArenas do
			local u,w=WorldMapController.project(arena.x,arena.z)
			local ring=frame(plate,u,w,arena.radius/extent,arena.radius/extent,Color3.fromRGB(150,77,48))
			ring.BackgroundTransparency=0.68
			round(ring,0.5)
		end
	end,
	Region2_Gardens = function(plate)
		for i = 0, 11 do
			local x, y = 0.12 + (i * 0.31) % 0.78, 0.18 + (i * 0.23) % 0.68
			local pool = frame(plate, x, y, 0.13, 0.13, Color3.fromRGB(58, 118, 98))
			round(pool, 0.5)
			pool.BackgroundTransparency = 0.25
			ring(plate, x, y, 0.07, Color3.fromRGB(130, 210, 170), 1)
		end
	end,
	Region3_Forges = function(plate)
		for i = 0, 6 do
			local x, y = 0.15 + (i * 0.29) % 0.72, 0.28 + (i * 0.19) % 0.56
			frame(plate, x, y, 0.07, 0.2, Color3.fromRGB(86, 74, 70))
			frame(plate, x, y - 0.11, 0.09, 0.03, Color3.fromRGB(226, 104, 36))
		end
	end,
	Region4_Orrery = function(plate)
		for i, size in { 0.72, 0.52, 0.32 } do
			ring(plate, 0.5, 0.52, size, Color3.fromRGB(196, 160, 86), 2)
			local angle = i * 2.1
			local orb = frame(plate, 0.5 + math.cos(angle) * size / 2, 0.52 + math.sin(angle) * size / 2, 0.055, 0.055, Color3.fromRGB(232, 200, 120))
			round(orb, 0.5)
		end
		round(frame(plate, 0.5, 0.52, 0.1, 0.1, Color3.fromRGB(150, 140, 240)), 0.5)
	end,
	Region5_Necropolis = function(plate)
		local gold = Color3.fromRGB(220, 172, 60)
		local disc = frame(plate, 0.5, 0.42, 0.34, 0.34, Color3.fromRGB(12, 10, 8))
		round(disc, 0.5)
		ring(plate, 0.5, 0.42, 0.36, gold, 3)
		for i = 0, 6 do
			local x = 0.14 + i * 0.12
			frame(plate, x, 0.8, 0.035, 0.14 + (i % 3) * 0.05, gold)
		end
	end,
}

local PLATE_COLOR: { [string]: Color3 } = {
	Region1_Desolation = Color3.fromRGB(208, 170, 108), Region2_Gardens = Color3.fromRGB(94, 132, 104),
	Region3_Forges = Color3.fromRGB(144, 128, 120), Region4_Orrery = Color3.fromRGB(58, 52, 100),
	Region5_Necropolis = Color3.fromRGB(44, 36, 26),
}

local function hidePrompt()
	prompt.Visible = false
	destination = nil
end

local function pin(x: number, z: number, glyph: string, caption: string, color: Color3, activate: () -> ())
	local u, v = WorldMapController.project(x, z)
	local button = markers:Add(Instance.new("TextButton"))
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(u, v)
	button.Size = UDim2.fromOffset(24,24)
	button.BackgroundTransparency = 1
	button.Font = Enum.Font.Garamond
	button.Text = glyph
	button.TextSize = 17
	button.TextColor3 = color
	button.TextStrokeTransparency = 0.2
	button.ZIndex = 6
	button.Parent = map
	local function choose()
		if not prompt.Visible and not busy then activate() end
	end
	markers:Add(button.Activated:Connect(choose))
	pinOrder += 1
	local row = markers:Add(Instance.new("TextButton"))
	row.LayoutOrder = pinOrder
	row.Size = UDim2.new(1,-12,0,44)
	row.Text = ""
	G.button(row,6)
	local symbol = text(row,glyph,.10,.5,.14,.54,color)
	symbol.Font = Enum.Font.GothamBold
	local verb = if glyph=="◆" then "Travel" elseif glyph=="▼" then "Remove" elseif glyph=="●" then "Untrack" else "Track"
	local name = text(row,if caption=="" then "Beacon" else caption,.58,.31,.78,.48,G.ivory)
	name.TextXAlignment = Enum.TextXAlignment.Left
	G.fit(name,16)
	local action = text(row,verb,.58,.743,.78,.34,G.gold)
	action.TextXAlignment = Enum.TextXAlignment.Left
	G.fit(action,13)
	row.Parent = destinations
	markers:Add(row.Activated:Connect(choose))
end

function WorldMapController.refresh()
	local points = Compass.points(true)
	local signature = {}
	for _,poi in points do
		table.insert(signature,poi.key .. ":" .. poi.x .. ":" .. poi.z .. tostring(Compass.isTracked(poi.id)))
	end
	local key = table.concat(signature,"|")
	if pointKey == key then return end
	pointKey = key
	pinOrder = 0
	markers:Cleanup()
	for _, region in Regions.List do
		if not Release.region(region.id) then continue end
		local fog = fogs[region.id]
		local known = Compass.discovered(region.id)
		if known and not unveiled[region.id] then
			unveiled[region.id] = true
			TweenService:Create(fog, TweenInfo.new(1.6, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
			for _, child in fog:GetChildren() do
				if child:IsA("TextLabel") then
					TweenService:Create(child, TweenInfo.new(0.8), { TextTransparency = 1 }):Play()
				end
			end
		elseif not known then
			unveiled[region.id] = nil
			fog.BackgroundTransparency = 0.02
			for _, child in fog:GetChildren() do
				if child:IsA("TextLabel") then
					child.TextTransparency = 0
				end
			end
		end
	end
	for _, poi in points do
		if poi.kind == "Monolith" then
			pin(poi.x, poi.z, "◆", poi.title, Color3.fromRGB(255, 190, 80), function()
				destination = poi.id
				promptText.Text = `Travel to {poi.title}?\nYou will rest on arrival.`
				prompt.Visible = true
			end)
		elseif poi.kind == "Beacon" then
			pin(poi.x, poi.z, "▼", "", Color3.fromRGB(100, 200, 255), function()
				Compass.removeBeacon(poi.id)
				WorldMapController.refresh()
			end)
		else
			local tracked = Compass.isTracked(poi.id)
			pin(poi.x, poi.z, if tracked then "●" else "○", poi.title, Color3.fromRGB(150, 235, 150), function()
				Compass.toggleTracked(poi.id)
				WorldMapController.refresh()
			end)
		end
	end
end

function WorldMapController.isOpen(): boolean
	return gui.Enabled
end

function WorldMapController.open(value: boolean)
	if value and (not player:GetAttribute("OZ_SlotEpoch") or player:GetAttribute("OZ_Encounter")) then return end
	gui.Enabled = value
	hidePrompt()
	status.Text = "Select a trail to mark it."
	if value then
		WorldMapController.refresh()
		SoundController.play("Journal")
	else
		pointKey = nil
		markers:Cleanup()
	end
end

function WorldMapController.toggle()
	if not gui.Enabled and G.blocked(player.PlayerGui) then return end
	WorldMapController.open(not gui.Enabled)
end

-- Confirms the pending fast travel.
function WorldMapController.travel()
	local id = destination
	if not id or busy then
		return
	end
	busy = true
	hidePrompt()
	janitor:Add(task.spawn(function()
		local result = Bridge.call("MapTravel", { id = id })
		busy = false
		if result.ok then
			WorldMapController.open(false)
		else
			status.Text = REASONS[result.error or ""] or "That did not work."
		end
	end), nil, "travel")
end

local function update(dt: number)
	if not gui.Enabled then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if root and root:IsA("BasePart") and camera then
		local u, v = WorldMapController.project(root.Position.X, root.Position.Z)
		arrow.Position = UDim2.fromScale(u, v)
		local look = camera.CFrame.LookVector
		arrow.Rotation = SpatialMath.bearing(look.X, look.Z)
	end
	elapsed += dt
	if elapsed > 2 then
		elapsed = 0
		WorldMapController.refresh()
	end
end

local function button(parent: Instance, caption: string, position: UDim2, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = position
	b.Size = size
	b.BackgroundColor3 = INK
	b.BorderSizePixel = 0
	b.Font = Enum.Font.Garamond
	b.Text = caption
	b.TextSize = 16
	G.button(b,7)
	b.TextColor3 = G.ivory
	b.Parent = parent
	return b
end

function WorldMapController.Init()
	gui = janitor:Add(Instance.new("ScreenGui"))
	gui.Name = "OzWorldMap"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.Enabled = false

	local backdrop = frame(gui, 0.5, 0.5, 1, 1, INK)
	backdrop.BackgroundColor3=G.ink
	backdrop.BackgroundTransparency = .08
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	backdrop.Active = true

	local sheet = Instance.new("Frame")
	sheet.AnchorPoint = Vector2.new(0.5, 0.5)
	sheet.Position = UDim2.fromScale(0.5, 0.5)
	sheet.Size = UDim2.fromScale(0.94, 0.94)
	sheet.BackgroundColor3 = PAPER
	sheet.Active = true
	sheet.Parent = gui
	local side = frame(gui,.5,.5,.3,.94,G.ink)
	G.round(side,10)
	G.rim(side)
	local title = text(side,"Atlas",.27,.5,.5,.2,G.gold)
	title.Position = UDim2.new(.24,0,0,26)
	title.Size = UDim2.new(.48,0,0,32)
	G.fit(title,24)
	destinations = Instance.new("ScrollingFrame")
	destinations.Position = UDim2.fromOffset(7,54)
	destinations.Size = UDim2.new(1,-12,1,-100)
	destinations.AutomaticCanvasSize = Enum.AutomaticSize.Y
	destinations.CanvasSize = UDim2.new()
	destinations.BackgroundTransparency = 1
	destinations.BorderSizePixel = 0
	destinations.ScrollBarThickness = 4
	destinations.ScrollBarImageColor3 = G.gold
	destinations.Parent = side
	local stack = Instance.new("UIListLayout")
	stack.Padding,stack.HorizontalAlignment = UDim.new(0,6),Enum.HorizontalAlignment.Center
	stack.SortOrder,stack.Parent = Enum.SortOrder.LayoutOrder,destinations
	local function layout()
		local area = gui.AbsoluteSize
		local ledger = math.clamp(area.X*.30,156,288)
		local dim = math.max(1,math.min(area.Y-20,area.X-ledger-38,774))
		local height = math.max(1,math.min(area.Y-16,math.max(dim,244)))
		sheet.Size = UDim2.fromOffset(dim,dim)
		sheet.Position = UDim2.new(.5,-(ledger+14)/2,.5,0)
		side.Size = UDim2.fromOffset(ledger,height)
		side.Position = UDim2.new(.5,(dim+14)/2,.5,0)
	end
	janitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	local border = Instance.new("UIStroke")
	border.Color = INK
	border.Thickness = 4
	border.Parent = sheet

	map = frame(sheet, 0.5, 0.5, 0.9, 0.9, PAPER)
	map.BackgroundTransparency = 1
	table.clear(fogs)
	table.clear(unveiled)
	for _, region in Regions.List do
		if not Release.region(region.id) then continue end
		local u0, v0 = WorldMapController.project(region.minX, region.minZ)
		local u1, v1 = WorldMapController.project(region.maxX, region.maxZ)
		local plate = frame(map, (u0 + u1) / 2, (v0 + v1) / 2, u1 - u0, v1 - v0, PLATE_COLOR[region.id])
		plate.ClipsDescendants = true
		local edge = Instance.new("UIStroke")
		edge.Color = INK
		edge.Thickness = 2
		edge.Parent = plate
		art[region.id](plate)
		text(plate, region.displayName, 0.5, 0.05, 0.55, 0.05, INK)
		local fog = frame(plate, 0.5, 0.5, 1, 1, FOG)
		fog.ZIndex = 4
		text(fog, "UNCHARTED", 0.5, 0.5, 0.8, 0.12, INK).ZIndex = 5
		fogs[region.id] = fog
	end
	text(sheet, "N\n▲", 0.9, 0.13, 0.08, 0.1, INK)
	local help = text(side,"Select a trail to mark it.",.5,.5,.92,.1,G.ivory)
	help.Position,help.Size = UDim2.new(.5,0,1,-22), UDim2.new(.92,0,0,36)
	G.fit(help,15)

	arrow = text(map, "▲", 0.5, 0.5, 0.035, 0.035, Color3.fromRGB(255, 255, 255))
	local arrowLimit = Instance.new("UISizeConstraint")
	arrowLimit.MinSize,arrowLimit.Parent = Vector2.new(15,15),arrow
	arrow.TextStrokeTransparency = 0
	arrow.ZIndex = 7

	status = help
	local close = button(side,"Close",UDim2.new(1,-43,0,27),UDim2.fromOffset(72,44))
	janitor:Add(close.Activated:Connect(function()
		WorldMapController.open(false)
	end))
	close.Modal = true -- frees the mouse while the map is up

	-- a transparent sheet under the pins catches clicks for beacons
	local ground = Instance.new("TextButton")
	ground.Size = UDim2.fromScale(1, 1)
	ground.BackgroundTransparency = 1
	ground.Text = ""
	ground.ZIndex = 5
	ground.Parent = map
	janitor:Add(ground.Activated:Connect(function(input: InputObject)
		if prompt.Visible then
			hidePrompt()
			return
		end
		-- InputObject positions share the coordinate space of AbsolutePosition (mouse and touch alike)
		local point = input.Position
		local size = map.AbsoluteSize
		local u = (point.X - map.AbsolutePosition.X) / size.X
		local v = (point.Y - map.AbsolutePosition.Y) / size.Y
		local x, z = (u * 2 - 1) * extent, (v * 2 - 1) * extent
		if Release.contains(x,z) then
			Compass.addBeacon(x, z)
			WorldMapController.refresh()
		end
	end))

	prompt = frame(gui, 0.5, 0.5, 0.4, 0.3, Color3.fromRGB(232, 214, 170))
	local readable = Instance.new("UISizeConstraint")
	readable.MinSize = Vector2.new(268,170)
	readable.MaxSize = Vector2.new(420,210)
	readable.Parent = prompt
	prompt.ZIndex = 10
	prompt.Active = true
	prompt.Visible = false
	local outline = Instance.new("UIStroke")
	outline.Color = INK
	outline.Thickness = 3
	outline.Parent = prompt
	promptText = text(prompt, "", 0.5, 0.33, 0.9, 0.42, INK)
	promptText.ZIndex = 11
	local yes = button(prompt, "TRAVEL", UDim2.fromScale(0.32, 0.76), UDim2.fromScale(0.28, 0.26))
	local no = button(prompt, "STAY", UDim2.fromScale(0.68, 0.76), UDim2.fromScale(0.28, 0.26))
	yes.ZIndex, no.ZIndex = 11, 11
	janitor:Add(yes.Activated:Connect(WorldMapController.travel))
	janitor:Add(no.Activated:Connect(hidePrompt))
	gui.Parent = player:WaitForChild("PlayerGui")
	layout()

end

function WorldMapController.Start()
	janitor:Add(player:GetAttributeChangedSignal("OZ_SlotEpoch"):Connect(function()
		WorldMapController.open(false)
	end))
	janitor:Add(RunService.Heartbeat:Connect(update))
	janitor:Add(UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if gui.Enabled and input.KeyCode == Enum.KeyCode.ButtonB then
			if prompt.Visible then hidePrompt() else WorldMapController.open(false) end
		elseif input.KeyCode == Enum.KeyCode.ButtonSelect or (not processed and input.KeyCode == Enum.KeyCode.N) then
			WorldMapController.toggle()
		end
	end))
end

function WorldMapController.Destroy()
	markers:Cleanup()
	janitor:Cleanup()
	table.clear(fogs)
	table.clear(unveiled)
end

return WorldMapController
