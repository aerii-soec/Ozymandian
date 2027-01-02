--!strict
local Pathfinding=game:GetService("PathfindingService")
local Nav={}
local flat=Vector3.new(1,0,1)
local up=Vector3.yAxis
local window,issued,running=0,0,0

function Nav.params(model:Model):RaycastParams
	local params=RaycastParams.new()
	params.RespectCanCollide=true
	params.FilterDescendantsInstances={model}
	params.CollisionGroup="OzEnemies"
	return params
end

function Nav.clear(b:any,a:Vector3,z:Vector3):boolean
	return workspace:Raycast(a,z-a,b.params)==nil
end

function Nav.floor(b:any,p:Vector3):Vector3?
	-- Never begin a cast above the vault ceiling when the hidden stalker drops.
	local start=p+up*4
	if b.c.model:GetAttribute("OZ_Layer")=="Vault" and p.Y<0 then
		start=Vector3.new(p.X,math.min(start.Y,-1),p.Z)
	end
	local hit=workspace:Raycast(start,-up*26,b.params)
	if hit and hit.Normal.Y>0.58 then return hit.Position+up*3 end
	return nil
end

function Nav.turn(b:any,goal:Vector3,dt:number):boolean
	local root=b.c.root
	local dir=(goal-root.Position)*flat
	if dir.Magnitude<0.05 then return true end
	local look=root.CFrame.LookVector
	local angle=math.atan2(look:Cross(dir.Unit).Y,look:Dot(dir.Unit))
	local limit=math.rad(b.def.strategy.turn)*dt
	root.CFrame*=CFrame.Angles(0,math.clamp(angle,-limit,limit),0)
	return math.abs(angle)<limit+0.18
end

local function request(b:any,goal:Vector3,now:number)
	if b.pending or now<b.retry or running>=2 then return end
	if now-window>=1 then issued,window=0,now end
	if issued>=5 then return end
	local start=b.c.root.Position
	local generation=b.generation
	b.retry,b.pending=now+1.2,true
	issued+=1
	running+=1
	task.spawn(function()
		local path=Pathfinding:CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=false,WaypointSpacing=5})
		local ok=pcall(function() path:ComputeAsync(start,goal) end)
		if ok and generation==b.generation and path.Status==Enum.PathStatus.Success then
			b.path,b.index,b.expires=path:GetWaypoints(),2,os.clock()+3
		end
		path:Destroy()
		b.pending=false
		running-=1
	end)
end

-- One swept move. No steering during a committed charge.
function Nav.move(b:any,goal:Vector3,maxStep:number,altitude:number,now:number,committed:boolean?):boolean
	local root=b.c.root
	local p=root.Position
	local dest=goal
	if not committed and b.path and now<b.expires then
		local point=b.path[b.index]
		if point and ((point.Position-p)*flat).Magnitude<2 then b.index+=1 point=b.path[b.index] end
		if point then dest=point.Position else b.path=nil end
	end
	local delta=(dest-p)*flat
	local nextPos=p+delta/math.max(0.01,delta.Magnitude)*math.min(maxStep,delta.Magnitude)
	local ground=Nav.floor(b,nextPos)
	if ground and (ground-b.enemy.home.Position).Magnitude<77 then
		local dy=ground.Y+altitude-p.Y
		if math.abs(dy)<3 or altitude>0 or b.def.strategy.altitude>0 then
			local step=nextPos+up*math.clamp(dy,-maxStep,maxStep)-p
			if step.Magnitude<0.02 then b.blocked=nil return true end
			if not workspace:Blockcast(root.CFrame,b.volume,step,b.params) then
				root.CFrame+=step
				b.blocked=nil
				return true
			end
		end
	end
	if not committed then
		b.blocked=b.blocked or now
		request(b,goal,now)
	end
	return false
end
return Nav
