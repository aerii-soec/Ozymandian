--!strict
-- Layout engine for the HUD: one place that says where every element lives on desktop and on touch,
-- and how much to scale for the viewport. Thumbs own the bottom corners on touch screens.
local HUDLayout = {}

export type Place = { anchor: { number }, position: { number }, size: { number } } -- position: sx, ox, sy, oy

local desktop: { [string]: Place } = {
	Vitals = { anchor = {0,0}, position = {0,14,0,8}, size = {232,62} },
	Essence = { anchor = {1,1}, position = {1,-16,1,-14}, size = {146,28} },
	Equipment = { anchor = {0,1}, position = {0,14,1,-14}, size = {220,220} },
	Boss = { anchor = {.5,1}, position = {.5,0,1,-12}, size = {550,60} },
	Posture = { anchor = {.5,1}, position = {.5,0,1,-82}, size = {190,4} },
}

local touch: { [string]: Place } = {
	Vitals = { anchor = {0,0}, position = {0,7,0,6}, size = {232,62} },
	Essence = { anchor = {0,0}, position = {0,7,0,59}, size = {146,25} },
	Equipment = desktop.Equipment,
	Boss = { anchor = {.5,0}, position = {.5,0,0,4}, size = {310,60} },
	Posture = { anchor = {.5,0}, position = {.5,0,0,56}, size = {132,4} },
}

function HUDLayout.place(name: string, isTouch: boolean): Place
	return if isTouch then touch[name] else desktop[name]
end

-- Designed at 1280 x 720; shrinks on small screens and grows modestly on large ones.
function HUDLayout.scale(width: number, height: number, isTouch: boolean): number
	local fit = math.min(width / 1280, height / 720)
	return if isTouch then math.clamp(width / 975, .62, .84) else math.clamp(fit, .86, 1.25)
end

-- Positions an element and returns the UIScale that keeps it proportionate.
function HUDLayout.position(element: GuiObject, name: string, isTouch: boolean)
	local spot = HUDLayout.place(name, isTouch)
	element.AnchorPoint = Vector2.new(spot.anchor[1], spot.anchor[2])
	element.Position = UDim2.new(spot.position[1], spot.position[2], spot.position[3], spot.position[4])
	element.Size = UDim2.fromOffset(spot.size[1], spot.size[2])
end

function HUDLayout.apply(element: GuiObject, name: string, isTouch: boolean): UIScale
	HUDLayout.position(element,name,isTouch)
	local scale = Instance.new("UIScale")
	scale.Parent = element
	return scale
end

return HUDLayout
