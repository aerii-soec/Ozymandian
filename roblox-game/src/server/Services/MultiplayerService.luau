--!strict
-- Joined worlds inside one server: a Host (world owner), up to two CoOp phantoms and one Invader.
-- Summon signs bring allies; invasions target hosts with company, or anyone who opened their world.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Factions = require(Shared.Multiplayer.Factions)
local Bridge = require(Shared.Network.NetworkBridge)
local Types = require(Shared.Types.GameTypes)
local Janitor = require(Shared.Util.Janitor)
local ProfileSchema = require(script.Parent.Parent.Data.ProfileSchema)
local Guard = require(script.Parent.Parent.Security.AntiExploitGuard)
local DataService = require(script.Parent.DataService)
local CombatService = require(script.Parent.CombatService)
local CharacterService = require(script.Parent.CharacterService)
local InventoryService = require(script.Parent.InventoryService)
local InteractionService = require(script.Parent.InteractionService)
local MonolithService = require(script.Parent.MonolithService)

type Role = Factions.Role
type Member = { role: Role, returnTo: CFrame?, visuals: Janitor.Janitor }
type Session = { id: string, host: Player, members: { [Player]: Member } }

local STYLE = {
	CoOpPhantom = { color = Color3.fromRGB(255, 208, 104), outline = Color3.fromRGB(255, 248, 214), tag = "Summoned" },
	Invader = { color = Color3.fromRGB(196, 24, 44), outline = Color3.fromRGB(255, 90, 160), tag = "Invader" },
}

local janitor = Janitor.new()
local sessions: { [Player]: Session } = {} -- every member -> its session
local signs: { [Player]: () -> () } = {}
local opened: { [Player]: boolean } = {}
local counter = 0

local MultiplayerService = {}

function MultiplayerService.role(player: Player): Role
	local session = sessions[player]
	local member = session and session.members[player]
	return if member then member.role else "Solo"
end

local function roles(session: Session): { Role }
	local list: { Role } = {}
	for _, member in session.members do
		table.insert(list, member.role)
	end
	return list
end

local function alive(player: Player): CombatService.Combatant?
	local c = CombatService.combatantOf(player)
	return if c and c.humanoid.Health > 0 then c else nil
end

local function publish(player: Player)
	local session = sessions[player]
	local role = MultiplayerService.role(player)
	player:SetAttribute("OZ_Role", role)
	player:SetAttribute("OZ_Session", if session then session.id else nil)
	local c = CombatService.combatantOf(player)
	if c then
		c.role, c.session = role, if session then session.id else nil
		c.model:SetAttribute("OZ_Role", role)
		c.model:SetAttribute("OZ_Session", c.session)
	end
	local members = {}
	if session then
		for other, member in session.members do
			table.insert(members, { name = other.Name, role = member.role })
		end
	end
	Bridge.world(player, { kind = "Session", role = role, members = members, open = opened[player] == true })
end

local function publishAll(session: Session)
	for player in session.members do
		publish(player)
	end
end

-- Translucent gold for summons, iridescent red for invaders, plus a name tag. Fully reversible.
local function dress(player: Player, character: Model, role: Role, trove: Janitor.Janitor)
	local style = (STYLE :: any)[role]
	if not style then
		return
	end
	local function paint(instance: Instance)
		if instance:IsA("BasePart") and instance.Transparency < 1 then
			local color, material, transparency = instance.Color, instance.Material, instance.Transparency
			instance.Color = style.color
			instance.Material = Enum.Material.ForceField
			instance.Transparency = math.max(transparency, if role == "Invader" then 0.1 else 0.25)
			trove:Add(function()
				instance.Color, instance.Material, instance.Transparency = color, material, transparency
			end)
		end
	end
	for _, descendant in character:GetDescendants() do
		paint(descendant)
	end
	local highlight = Instance.new("Highlight")
	highlight.Name = "OzPhantom"
	highlight.FillColor = style.color
	highlight.OutlineColor = style.outline
	highlight.FillTransparency = 0.6
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = character
	trove:Add(highlight)

	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local board = Instance.new("BillboardGui")
		board.Name = "OzNameTag"
		board.Size = UDim2.fromOffset(220, 36)
		board.StudsOffset = Vector3.new(0, 3.8, 0)
		board.MaxDistance = 90
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.Antique
		label.TextSize = 18
		label.TextColor3 = style.outline
		label.TextStrokeTransparency = 0.3
		label.Text = `{style.tag} · {player.Name}`
		label.Parent = board
		board.Parent = root
		trove:Add(board)
	end
end

local function move(player: Player, to: CFrame)
	if not Release.contains(to.Position.X, to.Position.Z) then
		return
	end
	local c = alive(player)
	if c then
		Guard.allowTeleport(player)
		c.model:PivotTo(to)
		table.clear(c.history)
	end
end

local function removeSign(player: Player)
	local remove = signs[player]
	if remove then
		signs[player] = nil
		remove()
	end
end

-- Removes one member; `send` returns it to where it came from.
local function dismiss(session: Session, player: Player, send: boolean)
	local member = session.members[player]
	if not member then
		return
	end
	session.members[player] = nil
	sessions[player] = nil
	member.visuals:Destroy()
	if send and member.returnTo then
		move(player, member.returnTo)
	end
	publish(player)
end

local function endSession(session: Session, sendGuests: boolean)
	for player, member in table.clone(session.members) do
		dismiss(session, player, sendGuests and member.role ~= "Host")
	end
end

-- A session with nobody but its host is over.
local function settle(session: Session)
	local count = 0
	for _ in session.members do
		count += 1
	end
	if count <= 1 then
		endSession(session, false)
	else
		publishAll(session)
	end
end

local function sessionFor(host: Player): Session
	local existing = sessions[host]
	if existing then
		return existing
	end
	counter += 1
	local session: Session = { id = `w{counter}`, host = host, members = {} }
	session.members[host] = { role = "Host", returnTo = nil, visuals = Janitor.new() }
	sessions[host] = session
	return session
end

local function join(host: Player, guest: Player, role: Role, distance: number): boolean
	local hostC, guestC = alive(host), alive(guest)
	if not hostC or not guestC or host == guest or sessions[guest] then
		return false
	end
	local existing = sessions[host]
	if existing and existing.host ~= host then
		return false -- a guest cannot host
	end
	if existing and not Factions.hasRoom(roles(existing), role) then
		return false
	end
	local offset = hostC.root.CFrame.RightVector * distance
	local spot = hostC.root.Position + Vector3.new(offset.X, 1, offset.Z)
	if not Release.contains(hostC.root.Position.X, hostC.root.Position.Z)
		or not Release.contains(guestC.root.Position.X, guestC.root.Position.Z)
		or not Release.contains(spot.X, spot.Z) then
		return false
	end
	local session = sessionFor(host)
	removeSign(guest)
	removeSign(host)
	MonolithService.leave(guest)
	MonolithService.leave(host)
	local member: Member = { role = role, returnTo = guestC.root.CFrame, visuals = Janitor.new() }
	session.members[guest] = member
	sessions[guest] = session
	move(guest, CFrame.lookAt(spot, Vector3.new(hostC.root.Position.X, spot.Y, hostC.root.Position.Z)))
	dress(guest, guestC.model, role, member.visuals)
	publishAll(session)
	local who = if role == "Invader" then `{guest.Name} has invaded your world` else `{guest.Name} answers your call`
	Bridge.notify(host, { kind = if role == "Invader" then "Invaded" else "Summoned", message = who })
	Bridge.notify(guest, {
		kind = "Summoned",
		message = if role == "Invader" then `You invade the world of {host.Name}` else `You enter the world of {host.Name}`,
	})
	return true
end

function MultiplayerService.summon(host: Player, signer: Player): boolean
	if not signs[signer] then
		return false
	end
	return join(host, signer, "CoOpPhantom", 5)
end

function MultiplayerService.placeSign(player: Player): Types.RequestResult
	local c = alive(player)
	if not c or sessions[player] then
		return { ok = false, error = "Unavailable" }
	end
	removeSign(player)
	MonolithService.leave(player)
	local sign = Instance.new("Part")
	sign.Name = "OzSummonSign"
	sign.Anchored = true
	sign.CanCollide = false
	sign.CanQuery = false
	sign.Shape = Enum.PartType.Cylinder
	sign.Size = Vector3.new(0.1, 4, 4)
	sign.CFrame = CFrame.new(c.root.Position - Vector3.new(0, 2.8, 0)) * CFrame.Angles(0, 0, math.rad(90))
	sign.Color = STYLE.CoOpPhantom.color
	sign.Material = Enum.Material.Neon
	sign.Transparency = 0.35
	sign.Parent = workspace
	local unregister = InteractionService.register(sign, {
		id = `Sign:{player.UserId}`, kind = "Sign", action = "Summon", title = `{player.Name}'s sign`, range = 8, hold = 0.6,
		except = player.UserId,
		handler = function(host)
			MultiplayerService.summon(host, player)
		end,
	})
	signs[player] = function()
		unregister()
		sign:Destroy()
	end
	Bridge.notify(player, { kind = "Summoned", message = "Your sign is written in the sand" })
	return { ok = true }
end

local function invadable(invader: Player): Player?
	local fallback: Player? = nil
	for _, host in Players:GetPlayers() do
		if host == invader or not alive(host) then
			continue
		end
		local session = sessions[host]
		if session then
			if session.host == host and Factions.hasRoom(roles(session), "Invader") then
				return host -- hosts with company come first
			end
		elseif opened[host] then
			fallback = host
		end
	end
	return fallback
end

function MultiplayerService.invade(player: Player): Types.RequestResult
	if not Release.invasions then
		return { ok = false, error = "Unavailable" }
	end
	if not alive(player) or sessions[player] then
		return { ok = false, error = "Unavailable" }
	end
	local host = invadable(player)
	if not host then
		return { ok = false, error = "NoWorlds" }
	end
	opened[player] = nil
	return if join(host, player, "Invader", 34) then { ok = true } else { ok = false, error = "Unavailable" }
end

function MultiplayerService.leave(player: Player): Types.RequestResult
	removeSign(player)
	local session = sessions[player]
	if not session then
		return { ok = false, error = "NotJoined" }
	end
	if session.host == player then
		endSession(session, true)
	else
		dismiss(session, player, true)
		settle(session)
	end
	return { ok = true }
end

local function award(player: Player, amount: number, message: string)
	if DataService.update(player, function(data)
		ProfileSchema.addEssence(data, amount)
		return true
	end) then
		Bridge.notify(player, { kind = "Essence", message = `{message} (+{amount} essence)`, amount = amount })
	end
end

local function levelOf(player: Player): number
	local data = DataService.peek(player)
	return if data then data.Level else 1
end

local function onDeath(player: Player)
	removeSign(player)
	local session = sessions[player]
	if not session then
		return
	end
	local role = MultiplayerService.role(player)
	if role == "Host" then
		for other, member in session.members do
			if member.role == "Invader" then
				award(other, 300 + 50 * levelOf(player), "Host slain")
			end
		end
		endSession(session, true)
	else
		if role == "Invader" then
			for other in session.members do
				if other ~= player then
					award(other, 200 + 50 * levelOf(player), "Invader repelled")
				end
			end
		end
		dismiss(session, player, false)
		settle(session)
	end
	InventoryService.recalculate(player)
end

local ACTIONS: { [string]: (Player) -> Types.RequestResult } = {
	PlaceSign = MultiplayerService.placeSign,
	RemoveSign = function(player)
		removeSign(player)
		return { ok = true }
	end,
	Invade = MultiplayerService.invade,
	Open = function(player)
		if not Release.invasions then return { ok = false, error = "Unavailable" } end
		opened[player] = not opened[player] or nil
		publish(player)
		return { ok = true }
	end,
	Leave = MultiplayerService.leave,
}

function MultiplayerService.Start()
	Bridge.handle("Multiplayer", function(player: Player, payload: any)
		return ACTIONS[payload.action](player)
	end)
	janitor:Add(DataService.onReleasing(removeSign))
	janitor:Add(CharacterService.onDeath(onDeath))
	janitor:Add(Players.PlayerRemoving:Connect(function(player)
		MultiplayerService.leave(player)
		removeSign(player)
		opened[player] = nil
	end))
end

function MultiplayerService.Destroy()
	for player in table.clone(signs) do
		removeSign(player)
	end
	for _, session in table.clone(sessions) do
		endSession(session, false)
	end
	janitor:Cleanup()
	table.clear(opened)
end

return MultiplayerService
