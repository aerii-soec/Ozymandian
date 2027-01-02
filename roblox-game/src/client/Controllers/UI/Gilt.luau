--!strict
-- Shared palette, ornaments and input-aware safe-area rules for the Wastes.
local Input = game:GetService("UserInputService")
local Gilt = {}
local rgb = Color3.fromRGB
Gilt.ink = rgb(24,20,18)
Gilt.bronze = rgb(160,116,61)
Gilt.gold = rgb(240,189,104)
Gilt.ivory = rgb(255,235,199)

function Gilt.touch(): boolean
	return Input.PreferredInput == Enum.PreferredInput.Touch or (not Input.PreferredInput and Input.TouchEnabled)
end

function Gilt.small(gui: ScreenGui): boolean
	return Gilt.touch() or gui.AbsoluteSize.X < 1000 or gui.AbsoluteSize.Y < 485
end

-- The two drawers share a single owner so they never cover one another.
Gilt.drawer = ""
function Gilt.nav(gui: ScreenGui, b: TextButton, col: number, row: number)
	local small = Gilt.small(gui)
	local unit = if small then math.clamp(math.floor(gui.AbsoluteSize.X*.086),48,66) else 96
	local extra = if small then 16 else 24
	local h = if small then 44 else 40
	b.AnchorPoint = Vector2.new(1,0)
	b.Size = UDim2.fromOffset(unit-5+(if col==0 then extra else 0),h)
	b.Position = UDim2.new(1,-7-unit*col-(if col==0 then 0 else extra),0,6+row*(h+5))
	b.TextSize = if small then 11 else 13
	b.TextWrapped = false
end

function Gilt.lane(gui: ScreenGui): number
	local w = gui.AbsoluteSize.X
	local right = if Gilt.small(gui) then math.clamp(math.floor(w*.086),48,66)*3+23 else 319
	return math.clamp(w-2*(right+8),0,math.min(546, w*.36))
end

local pages = {"OzCharacters","OzMenu","OzGear","OzInspect","OzDialogue","OzLore","OzWorldMap","PoemJournal"}
function Gilt.blocked(parent: Instance): boolean
	for _, name in pages do
		local page = parent:FindFirstChild(name)
		if page and page:IsA("ScreenGui") and page.Enabled then return true end
	end
	return false
end

function Gilt.shape(parent: Instance, pos: UDim2, size: UDim2, color: Color3, angle: number?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5,0.5)
	f.Position, f.Size = pos, size
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Rotation = angle or 0
	f.Parent = parent
	return f
end

function Gilt.round(obj: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0,radius)
	corner.Parent = obj
end

function Gilt.gradient(obj: Instance, a: Color3, b: Color3, c: Color3, angle: number?): UIGradient
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0,a), ColorSequenceKeypoint.new(0.5,b), ColorSequenceKeypoint.new(1,c),
	})
	grad.Rotation = angle or 90
	grad.Parent = obj
	return grad
end

function Gilt.rim(obj: GuiObject, color: Color3?, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color,stroke.Thickness = color or Gilt.gold, thickness or 1
	stroke.Parent = obj
	Gilt.gradient(stroke, rgb(255,245,213),rgb(151,114,82),rgb(255,219,148),74)
	return stroke
end

function Gilt.button(b: TextButton, radius: number?, tint: Color3?): UIStroke
	b.BorderSizePixel = 0
	b.BackgroundColor3 = tint or rgb(53,41,32)
	b.TextColor3 = Gilt.ivory
	b.AutoButtonColor = false
	Gilt.round(b,radius or 8)
	local stroke = Gilt.rim(b)
	local base = b.BackgroundColor3
	local function focus(on: boolean)
		stroke.Thickness = if on then 2 else 1
		stroke.Color = if on then rgb(255,244,167) else Gilt.gold
		b.BackgroundColor3 = if on then base:Lerp(Gilt.gold,0.24) else base
	end
	b.MouseEnter:Connect(function() focus(true) end)
	b.MouseLeave:Connect(function() focus(false) end)
	b.SelectionGained:Connect(function() focus(true) end)
	b.SelectionLost:Connect(function() focus(false) end)
	return stroke
end

function Gilt.fit(obj: TextLabel | TextButton, high: number, low: number?)
	obj.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MinTextSize,cap.MaxTextSize = low or 10,high
	cap.Parent = obj
end

function Gilt.rule(parent: Instance, y: number, width: number)
	local line = Gilt.shape(parent,UDim2.fromScale(0.5,y),UDim2.new(width,0,0,1),Gilt.gold)
	local fade = Gilt.gradient(line,Gilt.bronze,Color3.new(1,1,1),Gilt.bronze,0)
	fade.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.5,0),NumberSequenceKeypoint.new(1,1)})
	for j=-1,1 do
		local d = if j==0 then 8 else 4
		local gem = Gilt.shape(line,UDim2.new(0.5,j*12,0.5,0),UDim2.fromOffset(d,d),Gilt.gold,45)
		if j==0 then gem.BackgroundColor3 = Gilt.ink Gilt.rim(gem) end
	end
end

function Gilt.scrim(gui: ScreenGui)
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local shade = Gilt.shape(gui,UDim2.fromScale(0.5,0.5),UDim2.fromScale(1,1),Gilt.ink)
	shade.BackgroundTransparency,shade.Active,shade.ZIndex = 0.36,true,0
end

-- Line art in a square, drawn in normalized coordinates so the emblems scale with their cards.
function Gilt.seal(parent: Instance, kind: string, x: number, fraction: number): Frame
	local icon = Gilt.shape(parent,UDim2.fromScale(x,0.5),UDim2.fromScale(fraction,fraction),Gilt.ink)
	icon.BackgroundTransparency = 1
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio,aspect.DominantAxis,aspect.Parent = 1,Enum.DominantAxis.Height,icon
	local color = if kind=="Wizard" then rgb(200,167,255) else Gilt.gold
	local function line(a:number,b:number,u:number,v:number)
		Gilt.shape(icon,UDim2.fromScale((a+u)/2,(b+v)/2),UDim2.new(math.sqrt((a-u)^2+(b-v)^2),0,0,2),color,math.deg(math.atan2(v-b,u-a)))
	end
	local medallion = Gilt.shape(icon,UDim2.fromScale(0.5,0.5),UDim2.fromScale(0.73,0.73),Gilt.ink,45)
	medallion.BackgroundTransparency = 0.48
	Gilt.rim(medallion,color)
	if kind=="Slot" then return icon end
	Gilt.round(medallion,5)
	local circle = Gilt.shape(icon,UDim2.fromScale(0.5,0.5),UDim2.fromScale(0.93,0.93),Gilt.ink)
	circle.BackgroundTransparency = 1
	Gilt.round(circle,100)
	Gilt.rim(circle,color)
	if kind=="Knight" then
		line(.26,.23,.74,.23) line(.26,.23,.30,.65) line(.74,.23,.70,.65)
		line(.30,.65,.5,.82) line(.70,.65,.5,.82) line(.5,.13,.5,.72) line(.35,.36,.65,.36)
	elseif kind=="Hunter" then
		line(.19,.22,.78,.81) line(.19,.22,.54,.21) line(.54,.21,.79,.46)
		line(.79,.46,.78,.81) line(.18,.82,.84,.16) line(.84,.16,.69,.18) line(.84,.16,.82,.31)
	elseif kind=="Cleric" then
		line(.5,.14,.5,.85) line(.19,.43,.81,.43) line(.29,.22,.71,.65) line(.29,.65,.71,.22)
		Gilt.shape(icon,UDim2.fromScale(.5,.43),UDim2.fromScale(.16,.16),Gilt.ivory,45)
	else
		for i=0,7 do
			local a = i*math.pi/4
			line(.5+.38*math.cos(a),.5+.38*math.sin(a),.5+.38*math.cos(a+math.pi*.75),.5+.38*math.sin(a+math.pi*.75))
		end
	end
	return icon
end
return Gilt
