--!strict
-- Layout engine for the HUD: one place that says where every element lives on desktop and on touch,
-- and how much to scale for the viewport. Thumbs own the bottom corners on touch screens.
local HUDLayout = {}

export type Place = { anchor: { number }, position: { number }, size: { number } } -- position: sx, ox, sy, oy

local desktop: { [string]: Place } = {
	Vitals = { anchor = { 0, 0 }, position = { 0, 20, 0, 16 }, size = { 340, 96 } },
	Essence = { anchor = { 1, 1 }, position = { 1, -20, 1, -20 }, size = { 210, 40 } },
	Equipment = { anchor = { 0, 1 }, position = { 0, 20, 1, -20 }, size = { 210, 186 } },
	Boss = { anchor = { 0.5, 1 }, position = { 0.5, 0, 1, -18 }, size = { 560, 64 } },
	Posture = { anchor = { 0.5, 1 }, position = { 0.5, 0, 1, -96 }, size = { 240, 6 } },
}

local touch: { [string]: Place } = {
	Vitals = { anchor = { 0, 0 }, position = { 0, 12, 0, 10 }, size = { 340, 96 } },
	Essence = { anchor = { 0, 0 }, position = { 0, 4, 0, 88 }, size = { 210, 40 } },
	Equipment = { anchor = { 0, 0 }, position = { 0, 12, 0, 104 }, size = { 210, 186 } },
	Boss = { anchor = { 0.5, 0 }, position = { 0.5, 0, 0, 108 }, size = { 390, 64 } },
	Posture = { anchor = { 0.5, 0 }, position = { 0.5, 0, 0, 118 }, size = { 240, 6 } },
}

function HUDLayout.place(name: string, isTouch: boolean): Place
	return if isTouch then touch[name] else desktop[name]
end

-- Designed at 1280 x 720; shrinks on small screens and grows modestly on large ones.
function HUDLayout.scale(width: number, height: number, isTouch: boolean): number
	local fit = math.min(width / 1280, height / 720)
	return if isTouch then math.clamp(fit * 1.25, 0.55, 1) else math.clamp(fit, 0.7, 1.35)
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
