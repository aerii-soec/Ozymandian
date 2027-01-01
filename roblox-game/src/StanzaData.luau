--!strict
-- Percy Bysshe Shelley, "Ozymandias" (1818, public domain), split across the five monuments.
-- Mapped to ReplicatedStorage.StanzaData. `id` is the monument key; list order is poem order.

export type Stanza = { id: string, title: string, lines: string }

local StanzaData: { Stanza } = {
	{
		id = "Legs",
		title = "The Trunkless Legs of Stone",
		lines = "I met a traveller from an antique land,\nWho said: \"Two vast and trunkless legs of stone\nStand in the desert.",
	},
	{
		id = "Visage",
		title = "The Half-Sunk Shattered Visage",
		lines = "Near them, on the sand,\nHalf sunk a shattered visage lies, whose frown,\nAnd wrinkled lip, and sneer of cold command,",
	},
	{
		id = "Colonnade",
		title = "The Collapsed Colonnade",
		lines = "Tell that its sculptor well those passions read\nWhich yet survive, stamped on these lifeless things,\nThe hand that mocked them, and the heart that fed;",
	},
	{
		id = "Pedestal",
		title = "The Pedestal with Inscription",
		lines = "And on the pedestal, these words appear:\nMy name is Ozymandias, King of Kings;\nLook on my Works, ye Mighty, and despair!",
	},
	{
		id = "Obelisk",
		title = "The Sunk Obelisk",
		lines = "Nothing beside remains. Round the decay\nOf that colossal Wreck, boundless and bare\nThe lone and level sands stretch far away.\"",
	},
}

return StanzaData
