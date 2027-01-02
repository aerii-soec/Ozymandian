--!strict
local Quality = {}
local scales = {Low = 0.25, Medium = 0.5, High = 0.75, Ultra = 1}
function Quality.burst(count: number, tier: string, essential: boolean): number
 local scale = if essential then 1 else (scales[tier] or 0.5)
 return math.max(0, math.floor(count * scale + 0.5))
end
function Quality.visible(distance: number, maxDistance: number, essential: boolean): boolean
 return essential or distance <= maxDistance
end
return Quality
