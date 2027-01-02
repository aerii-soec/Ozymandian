-- One personal scene or one locked encounter roster. Never trust a client with the clock.
local Data = require(script.Parent.DataService)
local Scenes = {}
local active, serial = {}, 0

local function release(p, seat)
	if active[p] ~= seat then return end
	active[p] = nil
	if seat.root.Parent then seat.root.Anchored = seat.anchored end
	for _, key in {"OZ_Film","OZ_Focus","OZ_Cue","OZ_CueDeadline"} do p:SetAttribute(key,nil) end
end

local function settle(group)
	for _, seat in group.seats do if not seat.done then return end end
	if group.finished then return end
	group.finished = true
	for p, seat in group.seats do release(p,seat) end
end

function Scenes.leave(p)
	local seat = active[p]
	if seat then
		seat.done = true
		release(p,seat)
		settle(seat.group)
	end
end

function Scenes.ack(p, token)
	local seat = active[p]
	if not seat or seat.token ~= token or seat.done then return false end
	local group = seat.group
	if not Data.update(p,function(d)
		d.Quest.flags["Seen:"..group.id] = true
		if group.id == "Opening" then d.IntroCompleted = true end
		if group.id == "Canal" then
			local b=d.Progression.bossesDefeated
			if not b.khem_ra or not b.ankh_vor then return false end
			d.ChapterCompleted=true
		end
		return true
	end) then return false end
	seat.done = true
	settle(group)
	return true
end

function Scenes.begin(players,id,seconds,focus,replay)
	local short = replay == true
	for _,p in players do
		local d = Data.peek(p)
		if not d or not d.Quest.flags["Seen:"..id] then short = false end
	end
	serial += 1
	local token = id..(short and "/short/" or "/full/")..serial
	local group = {id=id,seats={},finished=false,short=short}
	local duration = if short then 2.5 else seconds
	for _,p in players do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if root and Data.peek(p) then
			Scenes.leave(p)
			local seat = {root=root,anchored=root.Anchored,token=token,group=group}
			active[p],group.seats[p] = seat,seat
			root.Anchored = true
			p:SetAttribute("OZ_Cue",token)
			p:SetAttribute("OZ_Focus",focus or root.Position)
			p:SetAttribute("OZ_Film",token)
		end
	end
	task.delay(duration + (short and 0.5 or 5),function()
		for p,seat in group.seats do
			if active[p] == seat and not seat.done then
				if not Scenes.ack(p,token) then Scenes.leave(p) end
			end
		end
	end)
	settle(group)
	return group
end
return Scenes
