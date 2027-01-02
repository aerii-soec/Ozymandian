--!strict
local Players=game:GetService("Players")
local player=Players.LocalPlayer
local Bridge=require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Network.NetworkBridge)
local Gui=game:GetService("GuiService")
local Input=game:GetService("UserInputService")
local Prompt={}
local G=require(script.Parent.Gilt)
function Prompt.mount(janitor:any)
	local gui=janitor:Add(Instance.new("ScreenGui"))
	gui.ResetOnSpawn=false
	gui.Name="OzPartyPrompt"
	gui.DisplayOrder=16
	gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets
	gui.Enabled=false
	local panel=Instance.new("Frame")
	panel.AnchorPoint=Vector2.new(0.5,0)
	panel.Position=UDim2.new(0.5,0,0,5)
	panel.Size=UDim2.new(0.94,0,0,106)
	panel.BackgroundColor3=Color3.fromRGB(37,29,22)
	panel.Active=true
	panel.Parent=gui
	G.rim(panel)
	G.round(panel,10)
	local limit=Instance.new("UISizeConstraint")
	limit.MaxSize=Vector2.new(390,106)
	limit.Parent=panel
	local title=Instance.new("TextLabel")
	title.BackgroundTransparency=1
	title.TextWrapped=true
	title.Size=UDim2.new(1,-12,0,46)
	title.Position=UDim2.fromOffset(6,0)
	title.TextColor3=Color3.fromRGB(246,224,184)
	title.Font=Enum.Font.GothamMedium
	title.TextSize=15
	G.fit(title,15)
	title.Parent=panel
	local pending:{[string]:any}={}
	local current:any=nil
	local function option(yes:boolean)
		local b=Instance.new("TextButton")
		b.Size=UDim2.new(0.5,-12,0,49)
		b.Position=UDim2.new(if yes then 0 else 0.5,6,0,49)
		b.Font=Enum.Font.GothamBold
		b.TextSize=14
		b.BackgroundColor3=if yes then Color3.fromRGB(227,183,111) else Color3.fromRGB(93,73,53)
		b.TextColor3=if yes then Color3.fromRGB(41,30,22) else Color3.new(1,1,1)
		b.Text=if yes then "ACCEPT" else "DECLINE"
		b.Parent=panel
		G.round(b,8)
		G.rim(b)
		b.Activated:Connect(function()
			local q=current
			if not q then return end
			pending[q.kind]=nil
			current=nil
			gui.Enabled=false
			if Gui.SelectedObject==b then Gui.SelectedObject=nil end
			local token=tonumber(q.id)
			if q.kind=="Ready" then Bridge.call("Ready",{token=token,answer=if yes then "Yes" else "No"})
			else Bridge.call("Party",{action=if yes then "Accept" else "Decline",target=0,token=token}) end
		end)
		return b
	end
	local accept=option(true)
	option(false)
	gui.Parent=player:WaitForChild("PlayerGui")
	janitor:Add(Bridge.onWorld(function(q)
		if q.kind=="Ready" or q.kind=="Invite" then pending[q.kind]=q
		elseif q.kind=="ReadyEnd" then pending.Ready=nil
		elseif q.kind=="InviteEnd" then pending.Invite=nil end
	end))
	janitor:Add(player:GetAttributeChangedSignal("OZ_SlotEpoch"):Connect(function() table.clear(pending) end))
	local elapsed=0
	janitor:Add(game:GetService("RunService").Heartbeat:Connect(function(dt)
		elapsed+=dt
		if elapsed<0.15 then return end
		elapsed=0
		local now=workspace:GetServerTimeNow()
		for k,q in pending do if now>=q.expires then pending[k]=nil end end
		local q=pending.Ready or pending.Invite
		if player:GetAttribute("OZ_Arena") or player:GetAttribute("OZ_Cinematic") or (player:GetAttribute("OZ_Forming") and not pending.Ready) then q=nil end
		gui.Enabled=q~=nil
		if q then
			title.Text=q.title.."  /  "..math.ceil(q.expires-now).."s"
			if q~=current and Input.PreferredInput==Enum.PreferredInput.Gamepad then Gui.SelectedObject=accept end
		elseif Gui.SelectedObject and Gui.SelectedObject:IsDescendantOf(panel) then Gui.SelectedObject=nil end
		current=q
	end))
end
return Prompt
