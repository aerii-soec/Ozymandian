--!strict
local Players=game:GetService("Players")
local Shared=game:GetService("ReplicatedStorage").Ozymandian.Shared
local Bridge=require(Shared.Network.NetworkBridge)
local Data=require(script.Parent.DataService)
local janitor=require(Shared.Util.Janitor).new()
type Group={id:number, revision:number, leader:Player, members:{Player}}
type Invite={group:Group,from:Player,expires:number,nonce:number,epoch:number}
local groups:{[Player]:Group}={}
local invites:{[Player]:Invite}={}
local serial=0
local Party={}
local function nextId():number
	serial+=1
	return serial
end
local function publish(g:Group)
	g.revision=nextId()
	for _,p in g.members do
		p:SetAttribute("OZ_Party",g.id)
		p:SetAttribute("OZ_Leader",g.leader.UserId)
		p:SetAttribute("OZ_PartyRevision",g.revision)
	end
end
local function cancel(p:Player)
	if invites[p] then
		invites[p]=nil
		if p.Parent==Players then Bridge.world(p,{kind="InviteEnd"}) end
	end
end
local function detach(p:Player)
	local g=groups[p]
	if not g then return end
	groups[p]=nil
	p:SetAttribute("OZ_Party",nil)
	p:SetAttribute("OZ_Leader",nil)
	p:SetAttribute("OZ_PartyRevision",nil)
	table.remove(g.members,table.find(g.members,p) :: number)
	if p==g.leader then
		for target,inv in invites do if inv.group==g then cancel(target) end end
		if #g.members>0 then g.leader=g.members[1] end
	end
	publish(g)
end
local function leave(p:Player)
	cancel(p)
	detach(p)
end
function Party.members(p:Player):{Player}
	local g=groups[p]
	return if g then table.clone(g.members) else {p}
end
function Party.leader(p:Player):boolean
	return not groups[p] or groups[p].leader==p
end
local function command(p:Player,q:any)
	local g=groups[p]
	local a=q.action
	if not Data.peek(p) or p:GetAttribute("OZ_Arena") or p:GetAttribute("OZ_Forming") then return "Busy" end
	if a=="Accept" or a=="Decline" then
		local inv=invites[p]
		if not inv or inv.nonce~=q.token then return "Invite expired" end
		cancel(p)
		if a=="Decline" then return nil end
		local team=inv.group
		if g or inv.expires<os.clock() or team.leader~=inv.from or groups[inv.from]~=team or #team.members>=4
			or inv.epoch~=p:GetAttribute("OZ_SlotEpoch") then return "Party unavailable" end
		groups[p]=team
		table.insert(team.members,p)
		publish(team)
		return nil
	end
	if q.token~=(if g then g.revision else 0) then return "Roster changed" end
	if a=="Leave" and g then detach(p) return nil end
	if not Party.leader(p) then return "Leader only" end
	if a=="Disband" and g then
		for _,who in table.clone(g.members) do detach(who) end
		return nil
	end
	local target=Players:GetPlayerByUserId(q.target)
	if not target or target==p or not Data.peek(target) or target:GetAttribute("OZ_Arena") or target:GetAttribute("OZ_Forming") then return "Unavailable" end
	if a=="Invite" then
		if groups[target] or invites[target] or (g and #g.members>=4) then return "Player busy or party full" end
		if not g then
			cancel(p)
			g={id=nextId(),leader=p,members={p},revision=0}
			groups[p]=g
			publish(g)
		end
		local nonce=nextId()
		invites[target]={group=g,from=p,nonce=nonce,expires=os.clock()+30,epoch=target:GetAttribute("OZ_SlotEpoch")}
		Bridge.world(target,{kind="Invite",id=tostring(nonce),title=p.Name.." invited you",expires=workspace:GetServerTimeNow()+30})
		Bridge.notify(p,{kind="Party",message="Invitation sent to "..target.Name})
		return nil
	end
	if not g or groups[target]~=g then return "Not in party" end
	if a=="Kick" then detach(target)
	elseif a=="Promote" then
		for who,inv in invites do if inv.group==g then cancel(who) end end
		g.leader=target
		publish(g)
	else return "Unavailable" end
	return nil
end
function Party.Start()
	Bridge.handle("Party",function(p,q)
		local reason=command(p,q)
		return {ok=reason==nil,error=reason}
	end)
	janitor:Add(Players.PlayerRemoving:Connect(leave))
	janitor:Add(Data.onReleasing(leave))
	local elapsed=0
	janitor:Add(game:GetService("RunService").Heartbeat:Connect(function(dt)
		elapsed+=dt
		if elapsed<1 then return end
		elapsed=0
		for player,invite in invites do if os.clock()>=invite.expires then cancel(player) end end
		for _,p in Players:GetPlayers() do
			local h=p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			local hp=if h then math.ceil(100*h.Health/math.max(1,h.MaxHealth)) else 0
			if hp~=p:GetAttribute("OZ_PartyHP") then p:SetAttribute("OZ_PartyHP",hp) end
		end
	end))
end
function Party.Destroy()
	janitor:Cleanup()
	for p in groups do leave(p) end
	table.clear(invites)
end
return Party
