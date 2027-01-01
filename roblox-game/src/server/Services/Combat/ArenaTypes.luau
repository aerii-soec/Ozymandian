--!strict
-- What an arena module returns. Types only, so arenas and ArenaService do not require each other.
local Types = require(script.Parent.Parent.Parent.AI.BossTypes)

export type Dressing = {
	restore: () -> (), -- puts destructible scenery back
	smash: (point: Vector3, radius: number) -> (),
	blocked: (from: Vector3, to: Vector3) -> boolean,
}

export type Definition = {
	id: string,
	script: Types.Script,
	center: Vector3,
	radius: number,
	entrance: Vector3, -- flat unit direction from the centre to the fog gate
	rim: (folder: Instance, at: CFrame, index: number) -> (), -- one wall segment, facing the centre
	dress: (folder: Instance, center: Vector3) -> Dressing,
	rumour: string, -- told to players who have not yet beaten it
}

return nil
