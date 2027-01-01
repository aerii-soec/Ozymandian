--!strict
-- The four endings: narration, camera keyframes (offsets from the Sunken Throne), title cards, epilogues.
-- The throne faces +Z, toward the court.

export type EndingId = "GoldenMirage" | "DustAndDespair" | "NewSovereign" | "FiveDawns"

-- A cubic Bezier camera move from p0 to p3; `look` slides from the first point to the second.
export type Keyframe = {
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	lookFrom: Vector3,
	lookTo: Vector3,
	duration: number,
	fov: number,
	title: string?,
	narration: string,
	voice: string,
}

export type Ending = {
	id: EndingId,
	letter: string,
	name: string,
	choice: string, -- the line offered at the throne
	tint: { number }, -- colour grade
	clockTime: number, -- world time the shot fades to (client only)
	shots: { Keyframe },
	epilogue: { string }, -- shown above the credits
	-- Appended to the epilogue when the flag is set.
	codas: { { flag: string, text: string } },
}

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function shot(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, lookFrom: Vector3, lookTo: Vector3,
	duration: number, fov: number, voice: string, narration: string, title: string?): Keyframe
	return {
		p0 = p0, p1 = p1, p2 = p2, p3 = p3, lookFrom = lookFrom, lookTo = lookTo,
		duration = duration, fov = fov, voice = voice, narration = narration, title = title,
	}
end

local mirage: Ending = {
	id = "GoldenMirage", letter = "A", name = "The Golden Mirage",
	choice = "Rekindle the Sun Core",
	tint = { 255, 214, 130 }, clockTime = 12,
	shots = {
		shot(v(14, 5, 16), v(10, 6, 10), v(6, 7, 9), v(0, 7, 12), v(0, 5, 0), v(0, 6, 0), 8, 55, "VO_EndA_1",
			"You set your palms to the Core and give it what you carried: all those borrowed years."),
		shot(v(0, 7, 12), v(-20, 14, 24), v(-30, 32, 40), v(0, 48, 56), v(0, 6, 0), v(0, 24, 70), 9, 70, "VO_EndA_2",
			"Noon returns, whole and unflickering. Across the dunes the statues knit themselves, knuckle to wrist.", "THE GOLDEN MIRAGE"),
		shot(v(0, 48, 56), v(40, 55, 90), v(60, 40, 130), v(30, 22, 160), v(0, 10, 100), v(0, 4, 200), 9, 70, "VO_EndA_3",
			"The husks stand up straight and remember their names, every one of them the name they had on the same single day."),
		shot(v(6, 4, 14), v(5, 4, 12), v(4, 4, 11), v(3, 4, 9), v(0, 4, 0), v(0, 4, 0), 8, 40, "VO_EndA_4",
			"It is a very fine day. It will be a very fine day tomorrow, which is to say, today."),
	},
	epilogue = {
		"The empire is restored, to the precise hour before anyone thought to doubt it.",
		"Somewhere a scholar climbs a stair, rehearsing bad news, and finds the king in a good humour.",
		"She will tell him tomorrow.",
	},
	codas = {
		{ flag = "maiden_truth", text = "In the vault a girl of seven listens for her father's step. This time she hears it begin, and begin, and begin." },
		{ flag = "kaelen_rewarded", text = "Eight sentinels stand at the gate again, whole, and wait for an order." },
		{ flag = "mika_truth", text = "Only a blind woman notices that the sun never goes behind a cloud." },
	},
}

local dust: Ending = {
	id = "DustAndDespair", letter = "B", name = "Dust and Despair",
	choice = "Extinguish the Altar",
	tint = { 130, 140, 185 }, clockTime = 18.4,
	shots = {
		shot(v(-12, 6, 14), v(-8, 6, 12), v(-4, 6, 11), v(0, 6, 11), v(0, 5, 0), v(0, 5, 0), 8, 50, "VO_EndB_1",
			"You sit, and you give it nothing. It asks in a thousand voices. Then it asks in one. Then it does not ask."),
		shot(v(0, 6, 11), v(4, 18, 22), v(8, 30, 40), v(12, 38, 70), v(0, 6, 0), v(-30, 10, 120), 9, 70, "VO_EndB_2",
			"For the first time in nine hundred years the shadows grow long. Nobody living has a word for the colour.", "DUST AND DESPAIR"),
		shot(v(12, 38, 70), v(-30, 30, 100), v(-60, 20, 130), v(-60, 8, 170), v(-100, 10, 150), v(-110, 6, 160), 9, 65, "VO_EndB_3",
			"The sand comes in without hurry. It fills the court, then the lap of the throne, then the wrinkled lip."),
		shot(v(0, 60, 100), v(0, 70, 100), v(0, 85, 100), v(0, 100, 100), v(0, 0, 40), v(0, 0, 40), 9, 70, "VO_EndB_4",
			"Nothing beside remains. The lone and level sands stretch far away."),
	},
	epilogue = {
		"No monument stands. No list of names survives.",
		"The night is cold and entirely real, and it is followed by a morning that no one arranged.",
		"It is difficult to call this a kindness. It is harder to call it anything else.",
	},
	codas = {
		{ flag = "maiden_truth", text = "Amunet sees one sunset. She does not see it end; she is asleep by then, at last." },
		{ flag = "kaelen_oath", text = "You gave the order. Kaelen sat down to hear it." },
		{ flag = "mika_truth", text = "Mika turns her face upward and reads, by feel of the cold, that the stars are where she left them." },
	},
}

local sovereign: Ending = {
	id = "NewSovereign", letter = "C", name = "The New Sovereign",
	choice = "Consume the four Remembrances and take the throne",
	tint = { 190, 120, 255 }, clockTime = 0,
	shots = {
		shot(v(0, 3, 18), v(0, 3, 14), v(0, 4, 11), v(0, 5, 9), v(0, 5, 0), v(0, 6, 0), 8, 45, "VO_EndC_1",
			"Four memories go down like stones. A king's fear. A scholar's delay. A priest's love. A crier's loneliness."),
		shot(v(0, 5, 9), v(16, 4, 10), v(18, 12, -4), v(8, 16, -10), v(0, 6, 0), v(0, 5, 2), 8, 60, "VO_EndC_2",
			"The chair fits. That is the first thing you notice, and you will spend a long while wishing you had not.", "THE NEW SOVEREIGN"),
		shot(v(8, 16, -10), v(30, 40, 20), v(20, 60, 70), v(0, 50, 100), v(0, 6, 0), v(0, 0, 60), 9, 70, "VO_EndC_3",
			"Across the waste every husk turns toward you, and kneels, because kneeling is something they still remember."),
		shot(v(5, 8, 12), v(3, 7, 10), v(2, 6, 9), v(0, 6, 8), v(0, 6, 0), v(0, 6, 0), 8, 35, "VO_EndC_4",
			"There is much to build. You will want something large, so that no one can forget who saved them."),
	},
	epilogue = {
		"Long live the Hollowed King.",
		"He is wiser than the last one. He says so himself, and no one contradicts him.",
		"The masons are summoned. They would like to know how tall.",
	},
	codas = {
		{ flag = "maiden_truth", text = "Amunet bows, as she was taught, and does not ask when you are coming to fetch her." },
		{ flag = "kaelen_oath", text = "Kaelen waits for the order. You have been meaning to give it." },
		{ flag = "vael_spared", text = "A scavenger spins a toy wheel in the dark and does not come to kneel." },
	},
}

local dawns: Ending = {
	id = "FiveDawns", letter = "D", name = "Five Dawns",
	choice = "Divide the sun among the five roads",
	tint = { 255, 206, 150 }, clockTime = 6.4,
	shots = {
		shot(v(0, 4, 16), v(-6, 5, 13), v(-7, 6, 8), v(-4, 8, 6), v(0, 5, 0), v(0, 10, -3), 7, 49, "VO_EndD_1",
			"You lay a hand on the sun. Under your palm, five small fires answer."),
		shot(v(-4, 8, 6), v(0, 14, 9), v(8, 19, 6), v(10, 25, -8), v(0, 10, -3), v(0, 6, 4), 8, 58, "VO_EndD_2",
			"The first light goes down the canal. A gardener wakes and sees the shadow of her own hand move.", "FIVE DAWNS"),
		shot(v(10, 25, -8), v(8, 32, -22), v(0, 44, -36), v(0, 54, -54), v(0, 6, 4), v(0, 10, 124), 8, 68, "VO_EndD_3",
			"By the time the last ember leaves the throne, the road home is bright enough to walk."),
	},
	epilogue = {
		"From the Wastes to the Necropolis, each keeper received a flame.",
		"At the end of the first day, five villages stayed up to watch the stars.",
	},
	codas = { { flag = "mika_truth", text = "Mika marked the date in the margin of her oldest chart." } },
}

local EndingCutscenes = {}
EndingCutscenes.List = { mirage, dust, sovereign, dawns }
EndingCutscenes.VoiceAssets = {} :: { [string]: string } -- voice key -> rbxassetid://

function EndingCutscenes.get(id: string): Ending?
	for _, ending in EndingCutscenes.List do
		if ending.id == id then
			return ending
		end
	end
	return nil
end

return EndingCutscenes
