--!strict
local Players=game:GetService("Players")
local Input=game:GetService("UserInputService")
local Shared=game:GetService("ReplicatedStorage").Ozymandian.Shared
local Bridge=require(Shared.Network.NetworkBridge)
local Skills=require(Shared.Data.Skills)
local Mastery=require(Shared.Stats.Mastery)
local Profile=require(script.Parent.Parent.ProfileController)
local Character=require(script.Parent.Parent.CharacterController)
local player=Players.LocalPlayer
local Palette={}
local G = require(script.Parent.Gilt)

function Palette.mount(janitor:any)
	local gui=janitor:Add(Instance.new("ScreenGui"))
	gui.Name="OzSkills"
	gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets
	gui.ResetOnSpawn=false
	gui.DisplayOrder=4
	gui.Enabled=false
	local parent=player:WaitForChild("PlayerGui")
	gui.Parent=parent
	local function button(x:number,y:number,width:number):TextButton
		local b=Instance.new("TextButton")
		b.Position=UDim2.new(1,x,0,y)
		b.Size=UDim2.fromOffset(width,50)
		b.BackgroundColor3=Color3.fromRGB(34,28,24)
		b.TextColor3=Color3.fromRGB(255,224,169)
		b.Font=Enum.Font.GothamMedium
		b.TextSize=12
		b.TextWrapped=true
		G.fit(b,12,9)
		b.Selectable=false
		b.Parent=gui
		G.button(b,10)
		b.BackgroundTransparency=.16
		return b
	end
	local toggle=button(-185,4,58)
	local trigger=button(-123,4,119)
	local selected,busy=1,false
	local function expand(value:boolean)
		if value then G.drawer="Skills" elseif G.drawer=="Skills" then G.drawer="" end
	end
	local uid,epoch="",0
	local choices={} :: {TextButton}
	local message,untilAt="",0
	local function available():boolean
		local l=Character.get()
		if G.blocked(parent) or not l or l.humanoid.Health<=0 or player:GetAttribute("OZ_Cinematic") or player:GetAttribute("OZ_Resting")
			or not player:GetAttribute("OZ_SlotEpoch") or Input:GetFocusedTextBox() then return false end
		return true
	end
	local function use(index:number)
		if busy or not available() then return end
		local snapshot=Profile.get()
		if not snapshot or snapshot.epoch~=epoch then return end
		local _,item=Mastery.equipped(snapshot.data)
		if not item or item.uid~=uid then return end
		selected=index expand(false)
		if not Mastery.allowed(snapshot.data,item.itemId,index) or not snapshot.derived.weaponMet then
			message,untilAt="Locked / inspect gear",os.clock()+1
			return
		end
		busy=true
		local result=Bridge.call("Cast",{uid=uid,weapon=item.itemId,index=index})
		busy=false
		if not result.ok then message,untilAt=result.error or "Unavailable",os.clock()+1 end
	end
	for i=1,4 do
		local b=button(-250+((i-1)%2)*125,58+math.floor((i-1)/2)*54,121)
		b.Visible=false
		choices[i]=b
		b.Activated:Connect(function() selected=i expand(false) end)
	end
	local function layout()
		G.nav(gui,toggle,1,0)
		G.nav(gui,trigger,0,0)
		local short = gui.AbsoluteSize.Y < 315
		local w = math.clamp(math.floor(gui.AbsoluteSize.X*(if short then .148 else .16)),84,134)
		local top = if G.small(gui) then 55 else 98
		for i,b in choices do
			b.AnchorPoint=Vector2.new(1,0)
			b.Size=UDim2.fromOffset(w,44)
			local col = if short then 4-i else i%2
			local row = if short then 0 else math.floor((i-1)/2)
			b.Position=UDim2.new(1,-7-col*(w+5),0,top+row*48)
			b.BackgroundTransparency=.04
		end
	end
	layout()
	janitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	janitor:Add(Input:GetPropertyChangedSignal("PreferredInput"):Connect(layout))
	toggle.Activated:Connect(function() expand(G.drawer~="Skills") end)
	trigger.Activated:Connect(function() use(selected) end)
	local keys={Enum.KeyCode.One,Enum.KeyCode.Two,Enum.KeyCode.Three,Enum.KeyCode.Four}
	local pad={Enum.KeyCode.ButtonA,Enum.KeyCode.ButtonB,Enum.KeyCode.ButtonX,Enum.KeyCode.ButtonY}
	local modified,used=false,false
	local cas=game:GetService("ContextActionService")
	cas:BindActionAtPriority("OzSkillChord",function(_,state,input)
		if input.KeyCode==Enum.KeyCode.ButtonL2 then
			if state==Enum.UserInputState.Begin and available() then modified,used=true,false expand(true)
			elseif state==Enum.UserInputState.End or state==Enum.UserInputState.Cancel then
				if modified and not used and available() and state==Enum.UserInputState.End then Character.send("Art") end
				modified=false expand(false)
			end
			return Enum.ContextActionResult.Sink
		end
		if not modified then return Enum.ContextActionResult.Pass end
		local i=table.find(pad,input.KeyCode)
		if i and state==Enum.UserInputState.Begin then used=true task.spawn(use,i) end
		return Enum.ContextActionResult.Sink
	end,false,3500,Enum.KeyCode.ButtonL2,table.unpack(pad))
	janitor:Add(function() cas:UnbindAction("OzSkillChord") end)
	janitor:Add(Input.InputBegan:Connect(function(input,processed)
		local i=table.find(keys,input.KeyCode)
		if i and not processed then use(i) end
	end))
	janitor:Add(Input.WindowFocusReleased:Connect(function() modified=false expand(false) end))
	local elapsed=0
	janitor:Add(game:GetService("RunService").Heartbeat:Connect(function(dt)
		elapsed+=dt
		if elapsed<0.1 then return end
		elapsed=0
		local l,snap=Character.get(),Profile.get()
		if not l or not snap or not available() or snap.epoch~=player:GetAttribute("OZ_SlotEpoch") then
			gui.Enabled,modified=false,false expand(false)
			return
		end
		local family,item=Mastery.equipped(snap.data)
		if not family or not item then gui.Enabled=false expand(false) return end
		if uid~=item.uid or epoch~=snap.epoch then
			uid,epoch,selected,untilAt=item.uid,snap.epoch,1,0
			expand(false)
		end
		gui.Enabled=true
		local expanded=G.drawer=="Skills"
		toggle.Text=if expanded then "CLOSE" elseif Input.PreferredInput==Enum.PreferredInput.Gamepad then "LT + ABXY" else "SKILLS"
		for i,b in choices do
			local move=Skills.get(family,item.itemId,i)
			if not move then b.Visible=false continue end
			local cd=(l.character:GetAttribute("OZ_CD_"..move.id) or 0)-workspace:GetServerTimeNow()
			local mp=math.round(move.mana*snap.derived.manaRate)
			local ready=Mastery.allowed(snap.data,item.itemId,i)
			local hint=if not ready then `LOCK {10*i}{if i==4 then " +" else ""}` elseif not snap.derived.weaponMet then "Unmet stats"
				elseif cd>0 then string.format("%.1fs",cd) else `{move.stamina} STA  {mp} MP`
			local enough=l.machine.stamina>=move.stamina and (player:GetAttribute("OZ_Mana") or 0)>=mp
			b.TextColor3=if not ready or cd>0 then Color3.fromRGB(177,165,143) elseif not enough then Color3.fromRGB(247,131,105) elseif i==4 then Color3.fromRGB(255,197,80) else Color3.fromRGB(252,232,190)
			b.Visible=expanded
			b.Active=expanded
			local prefix=if modified then ({"A","B","X","Y"})[i] else tostring(i)
			b.Text=`{prefix} {move.name}\n{hint}`
			b.BackgroundColor3 = if selected==i then Color3.fromRGB(93,61,29) else G.ink
			if selected==i then
				trigger.TextColor3=b.TextColor3
				trigger.Text=if os.clock()<untilAt then message elseif l.machine.state=="Casting" then
					`Casting {math.clamp(math.floor((os.clock()-l.machine.enteredAt)/math.max(0.1,l.machine.startup)*100),0,100)}%`
					else `CAST {i}\n{if cd>0 or not ready then hint else move.name}`
			end
		end
	end))
end
return Palette
