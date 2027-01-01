--!strict
-- Plaques, obelisks and weathered tablets placed in the world. Server builds them; client reads them out.

export type Kind = "Obelisk" | "Plaque" | "Tablet"

export type Inscription = {
	id: string,
	kind: Kind,
	title: string,
	x: number,
	z: number,
	lines: { string }, -- one page each
}

local list: { Inscription } = {
	{
		id = "threshold", kind = "Tablet", title = "Tablet at the Threshold", x = -14, z = 14,
		lines = {
			"TRAVELLER. You stand where the processional road began.",
			"Bow your head, for the King of Kings does not end, and neither does his noon.",
			"(Below, scratched with a nail:) It ended. Keep walking.",
		},
	},
	{
		id = "court", kind = "Plaque", title = "Plaque of the Fallen Court", x = 26, z = -52,
		lines = {
			"OZYMANDIAS, who raised nine Colossi that the sky might have something to lean upon.",
			"His word is law on the day it is spoken and on every day after.",
			"There shall be no day after.",
		},
	},
	{
		id = "legs", kind = "Plaque", title = "Plinth of the Two Legs", x = -148, z = -22,
		lines = {
			"My name is Ozymandias, King of Kings.",
			"Look on my Works, ye Mighty, and despair!",
			"Nineteen hundred haulers gave their backs to this figure. Their names were not required.",
		},
	},
	{
		id = "visage", kind = "Tablet", title = "Tablet of the Half-Sunk Face", x = -130, z = 136,
		lines = {
			"The sculptor writes: I was told to carve him kind.",
			"I carved what sat before me. The frown, the wrinkled lip, the cold command.",
			"He was pleased. He thought it was how kindness looks.",
		},
	},
	{
		id = "colonnade", kind = "Obelisk", title = "Obelisk of the Sun Altar", x = 188, z = -118,
		lines = {
			"Here the Sunwright Ankhet lit the second sun.",
			"Let each district give its devotion on the appointed day, that the light not falter.",
			"Devotion is not optional. Bring the children; they burn longest.",
		},
	},
	{
		id = "pedestal", kind = "Tablet", title = "Weathered Tablet", x = 84, z = 62,
		lines = {
			"To whoever reads: I am a hauler and I cannot write well.",
			"The sky made a noise today like a cup.",
			"The overseer says it is the sound of glory. He has gone to stand under a table.",
		},
	},
	{
		id = "observatory", kind = "Obelisk", title = "Obelisk of the Glass Observatory", x = 20, z = 248,
		lines = {
			"MEASUREMENT OF THE ROYAL SUN, by the Magister Ilsabet and her students.",
			"Conclusion, page one: His Majesty's light is magnificent.",
			"Conclusion, page four hundred: (this page has been cut out).",
		},
	},
	{
		id = "gate", kind = "Plaque", title = "Plaque of the Sunken Gate", x = 134, z = -108,
		lines = {
			"NINE STAND HERE until the King bids them rest.",
			"Let no sentinel step from his place, not for fire, not for flood, not for the crying of any child.",
			"The eighth name is worn away. The ninth has been struck through, carefully, by its owner.",
		},
	},
	{
		id = "silence", kind = "Tablet", title = "Crier's Tablet", x = 152, z = -128,
		lines = {
			"First hour. All is well.",
			"Second hour. All is well. Is anyone there?",
			"Ten thousandth hour. I will assume that all is well.",
		},
	},
	{
		id = "throne", kind = "Obelisk", title = "Stele before the Sunken Throne", x = 16, z = -212,
		lines = {
			"WHOEVER SITS HERE holds the noon.",
			"He may keep it burning. He may let it go out.",
			"The third thing is not written, for the king could not imagine another man in his chair.",
		},
	},
}

local InscriptionData = {}
InscriptionData.List = list

function InscriptionData.get(id: string): Inscription?
	for _, inscription in list do
		if inscription.id == id then
			return inscription
		end
	end
	return nil
end

return InscriptionData
