--!strict
-- The top-bar compass. World positions are projected to bearings relative to the camera and laid on
-- a 180-degree strip. Also owns the player's beacons and which quest NPCs are tracked.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Regions = require(Shared.Data.RegionDatabase)
local NPCs = require(Shared.Data.NPCDatabase)
local Progression = require(Shared.Config.ProgressionConfig)
local SpatialMath = require(Shared.World.SpatialMath)
local Janitor = require(Shared.Util.Janitor)
local ProfileController = require(script.Parent.Parent.ProfileController)

export type Poi = { key: string, kind: "Monolith" | "Beacon" | "NPC", title: string, x: number, z: number, id: string }

local HALF_FIELD = 90 -- degrees either side of the camera
local MAX_BEACONS = 5
local PARCHMENT = Color3.fromRGB(232, 216, 180)
local TRIM = Color3.fromRGB(168, 138, 84)
local ICON = {
	Monolith = { glyph = "◆", color = Color3.fromRGB(255, 196, 96) },
	Beacon = { glyph = "▼", color = Color3.fromRGB(120, 210, 255) },
	NPC = { glyph = "●", color = Color3.fromRGB(150, 230, 150) },
}
local HEADINGS = {
	{ "N", 0, 20 }, { "·", 45, 16 }, { "E", 90, 20 }, { "·", 135, 16 },
	{ "S", 180, 20 }, { "·", 225, 16 }, { "W", 270, 20 }, { "·", 315, 16 },
}

local player = Players.LocalPlayer
local janitor = Janitor.new()
local strip: Frame
local headings: { TextLabel } = {}
local markers: { [string]: { label: TextLabel, x: number } } = {}
local beacons: { { x: number, z: number, id: string } } = {}
local untracked: { [string]: boolean } = {}
local beaconSerial = 0

local G = require(script.Parent.Gilt)
local CompassController = {}
local guide: Vector3? = nil

function CompassController.guideTo(point: Vector3?)
	guide = point
end

function CompassController.discovered(regionId: string): boolean
	if not Release.region(regionId) then
		return false
	end
	local snapshot = ProfileController.get()
	if regionId == player:GetAttribute("OZ_Region") or regionId == Regions.Default then
		return true
	end
	return snapshot ~= nil and snapshot.data.DiscoveredLocations["Region:" .. regionId] == true
end

function CompassController.beacons(): { { x: number, z: number, id: string } }
	return beacons
end

function CompassController.addBeacon(x: number, z: number)
	if not Release.contains(x, z) then
		return
	end
	beaconSerial += 1
	table.insert(beacons, { x = x, z = z, id = tostring(beaconSerial) })
	if #beacons > MAX_BEACONS then
		table.remove(beacons, 1)
	end
end

function CompassController.removeBeacon(id: string)
	for index, beacon in beacons do
		if beacon.id == id then
			table.remove(beacons, index)
			return
		end
	end
end

function CompassController.isTracked(npc: string): boolean
	return not untracked[npc]
end

function CompassController.toggleTracked(npc: string)
	untracked[npc] = if untracked[npc] then nil else true
end

-- Everything worth pointing at, limited to regions the player has discovered.
function CompassController.points(includeUntracked: boolean?): { Poi }
	local list: { Poi } = {}
	local function add(kind: "Monolith" | "Beacon" | "NPC", id: string, title: string, x: number, z: number)
		local region = Regions.at(x, z)
		if kind == "Beacon" or (region and CompassController.discovered(region.id)) then
			table.insert(list, { key = kind .. ":" .. id, kind = kind, id = id, title = title, x = x, z = z })
		end
	end
	local snapshot = ProfileController.get()
	if snapshot then
		for _, monolith in Progression.Monoliths do
			if snapshot.data.DiscoveredLocations["Monolith:" .. monolith.id] then
				add("Monolith", monolith.id, monolith.title, monolith.x, monolith.z)
			end
		end
	end
	for _, beacon in beacons do
		add("Beacon", beacon.id, "Beacon", beacon.x, beacon.z)
	end
	for id, profile in NPCs.Profiles do
		local index = player:GetAttribute("OZ_Npc_" .. id)
		local spot = if type(index) == "number" then profile.spots[index] else nil
		if spot and (includeUntracked or not untracked[id]) then
			add("NPC", id, profile.name, spot.x, spot.z)
		end
	end
	return list
end

-- Places a beacon where the camera looks, or clears the one you are standing beside.
function CompassController.mark()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if not root or not root:IsA("BasePart") or not camera then
		return
	end
	for _, beacon in beacons do
		if (beacon.x - root.Position.X) ^ 2 + (beacon.z - root.Position.Z) ^ 2 < 25 * 25 then
			CompassController.removeBeacon(beacon.id)
			return
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character :: Instance }
	local hit = workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * 500, params)
	local point = if hit then hit.Position else root.Position + camera.CFrame.LookVector * 120
	CompassController.addBeacon(point.X, point.Z)
end

local function update(dt: number)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not camera or not root or not root:IsA("BasePart") or player:GetAttribute("OZ_Encounter") or strip.AbsoluteSize.X<108 then
		strip.Visible = false
		return
	end
	strip.Visible = true
	local look = camera.CFrame.LookVector
	local heading = SpatialMath.bearing(look.X, look.Z)
	for index, entry in HEADINGS do
		local offset = SpatialMath.relative(entry[2] :: number, heading)
		local label = headings[index]
		label.Visible = math.abs(offset) <= HALF_FIELD
		label.Position = UDim2.fromScale(0.5 + offset / (HALF_FIELD * 2), 0.27)
	end

	local smoothing = 1 - math.exp(-14 * dt)
	local seen: { [string]: boolean } = {}
	local points = CompassController.points()
	if guide then
		table.insert(points, 1, { key = "Guide", kind = "Beacon", title = "", x = guide.X, z = guide.Z, id = "Guide" })
	end
	local occupied: {number} = {}
	for _, poi in points do
		seen[poi.key] = true
		local dx, dz = poi.x - root.Position.X, poi.z - root.Position.Z
		local offset = SpatialMath.relative(SpatialMath.bearing(dx, dz), heading)
		local target = 0.5 + math.clamp(offset, -HALF_FIELD, HALF_FIELD) / (HALF_FIELD * 2)
		local marker = markers[poi.key]
		if not marker then
			local label = Instance.new("TextLabel")
			label.Name = poi.key
			label.AnchorPoint = Vector2.new(0.5, 0)
			label.Size = UDim2.fromOffset(47, 14)
			label.BackgroundTransparency = 1
			label.Font = Enum.Font.GothamMedium
			label.TextSize = 10
			label.TextColor3 = ICON[poi.kind].color
			label.TextStrokeTransparency = 0.4
			label.ZIndex = if poi.key == "Guide" then 3 else 2
			if poi.key == "Guide" then
				label.TextColor3 = Color3.fromRGB(255, 219, 115)
			end
			label.Parent = strip
			marker = { label = label, x = target }
			markers[poi.key] = marker
		end
		marker.x += (target - marker.x) * smoothing
		local distance = math.floor(math.sqrt(dx*dx+dz*dz))
		local guideMarker = poi.key=="Guide"
		local width = strip.AbsoluteSize.X
		local pixel = math.clamp(marker.x*width,21,width-21)
		local free = guideMarker or math.abs(offset)<=HALF_FIELD
		for _,other in occupied do
			if math.abs(other-pixel)<40 then free=false break end
		end
		marker.label.Visible = free
		if not free then continue end
		table.insert(occupied,pixel)
		marker.label.Position = UDim2.fromOffset(pixel,14)
		local glyph = if poi.key == "Guide" then "★" else ICON[poi.kind].glyph
		marker.label.Text = `{glyph} {distance}`
		-- things behind you linger faintly at the edge
		marker.label.TextTransparency = if math.abs(offset) > HALF_FIELD then 0.23 else 0
	end
	for key, marker in markers do
		if not seen[key] then
			marker.label:Destroy()
			markers[key] = nil
		end
	end
end

function CompassController.Init()
	local gui = janitor:Add(Instance.new("ScreenGui"))
	gui.Name = "OzCompass"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	strip = Instance.new("Frame")
	strip.Name = "Strip"
	strip.AnchorPoint = Vector2.new(0.5, 0)
	strip.Position = UDim2.new(.5,0,0,5)
	strip.BackgroundColor3,strip.BackgroundTransparency = G.ink,.32
	strip.BorderSizePixel = 0
	strip.ClipsDescendants = true
	strip.Parent = gui
	G.round(strip,11)
	G.rim(strip)
	local function layout()
		strip.Size = UDim2.fromOffset(G.lane(gui),30)
	end
	janitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	janitor:Add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout))
	table.clear(headings)
	for _, entry in HEADINGS do
		local label = Instance.new("TextLabel")
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Size = UDim2.fromOffset(24, 24)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.Garamond
		label.Text = entry[1] :: string
		label.TextSize = 15
		label.TextColor3 = PARCHMENT
		label.TextTransparency = 0.15
		label.Parent = strip
		table.insert(headings, label)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	layout()
end

function CompassController.Start()
	janitor:Add(player:GetAttributeChangedSignal("OZ_SlotEpoch"):Connect(function()
		table.clear(beacons)
		table.clear(untracked)
		guide = nil
	end))
	janitor:Add(RunService.RenderStepped:Connect(update))
	janitor:Add(UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.B then
			CompassController.mark()
		end
	end))
end

function CompassController.Destroy()
	janitor:Cleanup()
	table.clear(markers)
	table.clear(beacons)
	table.clear(untracked)
	table.clear(headings)
end

return CompassController
