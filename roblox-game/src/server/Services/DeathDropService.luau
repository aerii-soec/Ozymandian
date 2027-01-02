--!strict
-- The bloodstain: dropped on death at the spot (or the nearest safe ground), recovered by using it,
-- destroyed for good by dying again first. The profile is the source of truth; the model mirrors it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local ProfileSchema = require(script.Parent.Parent.Data.ProfileSchema)
local DataService = require(script.Parent.DataService)
local CombatService = require(script.Parent.CombatService)
local InteractionService = require(script.Parent.InteractionService)

local VOID = -40

local janitor = Janitor.new()
local markers: { [Player]: Janitor.Janitor } = {}

local DeathDropService = {}

-- Ground under the death position, else the last place the player stood.
function DeathDropService.groundAt(position: Vector3, safe: Vector3?): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = CombatService.allModels()
	params.RespectCanCollide = true
	if position.Y > VOID then
		local hit = workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -60, 0), params)
		if hit then
			return Vector3.new(position.X, hit.Position.Y + 1.5, position.Z)
		end
	end
	return safe or Vector3.new(position.X, math.max(position.Y, 3), position.Z)
end

function DeathDropService.remove(player: Player)
	local marker = markers[player]
	if marker then
		markers[player] = nil
		marker:Destroy()
	end
end

function DeathDropService.recover(player: Player): number
	local amount = 0
	DataService.update(player, function(draft)
		amount = ProfileSchema.recover(draft)
		return amount > 0
	end)
	if amount > 0 then
		DeathDropService.remove(player)
		Bridge.notify(player, { kind = "Recovered", message = `{amount} essence recovered`, amount = amount })
	end
	return amount
end

local function piece(model: Model, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Parent = model
	return part
end

-- Rebuilds the model from the profile. Everyone gets the instance; clients only show their own.
function DeathDropService.refresh(player: Player)
	DeathDropService.remove(player)
	local data = DataService.peek(player)
	if not data or not data.DeathMarker.Exists then
		return
	end
	local p = data.DeathMarker.Position
	local at = Release.recovery(p[1], p[2], p[3])
	local trove = Janitor.new()
	markers[player] = trove

	local model = Instance.new("Model")
	model.Name = "OzBloodstain"
	model:SetAttribute("OZ_Owner", player.UserId)
	local pool = piece(model, "Pool", Vector3.new(0.12, 5, 5), CFrame.new(at - Vector3.new(0, 1.35, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(110, 22, 18), Enum.Material.Slate)
	pool.Shape = Enum.PartType.Cylinder
	local orb = piece(model, "Orb", Vector3.new(1.2, 1.2, 1.2), CFrame.new(at), Color3.fromRGB(240, 204, 120), Enum.Material.Neon)
	orb.Shape = Enum.PartType.Ball
	orb.Transparency = 0.2
	local light = Instance.new("PointLight")
	light.Color = orb.Color
	light.Range = 20
	light.Brightness = 2
	light.Parent = orb
	model.PrimaryPart = orb
	model.Parent = workspace
	trove:Add(model)

	trove:Add(InteractionService.register(orb, {
		id = `Blood:{player.UserId}`, kind = "Bloodstain", action = "Retrieve", title = "Lost Essence",
		range = 9, owner = player.UserId,
		handler = function(who)
			DeathDropService.recover(who)
		end,
	}))
end

-- Called once per death. The previous bloodstain is overwritten whether or not there is anything new.
function DeathDropService.drop(player: Player, position: Vector3, safe: Vector3?)
	local at = DeathDropService.groundAt(position, safe)
	local lost, destroyed = 0, 0
	DataService.update(player, function(data)
		lost, destroyed = ProfileSchema.die(data, at.X, at.Y, at.Z)
		return lost > 0 or destroyed > 0
	end)
	DeathDropService.refresh(player)
	if lost > 0 then
		Bridge.notify(player, { kind = "EssenceLost", message = `{lost} essence left where you fell`, amount = lost })
	elseif destroyed > 0 then
		Bridge.notify(player, { kind = "EssenceLost", message = `{destroyed} essence is lost forever`, amount = destroyed })
	end
end

function DeathDropService.Start()
	janitor:Add(DataService.onLoaded(DeathDropService.refresh))
	janitor:Add(DataService.onReleasing(DeathDropService.remove))
	janitor:Add(Players.PlayerRemoving:Connect(DeathDropService.remove))
end

function DeathDropService.Destroy()
	for player in table.clone(markers) do
		DeathDropService.remove(player)
	end
	janitor:Cleanup()
end

return DeathDropService
