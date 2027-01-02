-- seconds, camera start, end, subject, narration, marker, title
local v = Vector3.new
return {
	ankh_vorIntro={
		{8,v(16,4,41),v(-12,3,37),v(0,2,8),nil,"Whisper"},
		{8,v(-22,14,31),v(-8,23,18),v(0,0,0),nil,"Inscribe"},
		{11,v(6,3,29),v(16,11,33),v(0,10,0),nil,"Roar"},
		{7,v(2,6,34),v(-8,8,43),v(0,10,0),nil,"Slam","ANKH-VOR  •  Scourge of the Dune-Sea"},
	},
	ankh_vorPhase={
		{4,v(-18,5,20),v(-7,10,24),v(0,8,0),nil,"Inscribe"},
		{6,v(9,7,32),v(0,12,40),v(0,9,0),nil,"Roar","THE SCREAMING SKY"},
	},
	ankh_vorDefeat={{4,v(7,6,27),v(-9,18,34),v(0,6,0),"The wind belongs to no one.","Whisper"}},
	khem_raIntro={
		{7,v(19,4,37),v(7,8,31),v(0,5,0),nil,"Slam"},
		{9,v(-14,5,22),v(-10,11,25),v(0,10,0),"The gates remain sealed.","Whisper"},
		{9,v(10,14,24),v(1,19,23),v(0,17,0),"By decree of the Eternal King. No soul shall pass.","Inscribe"},
		{5,v(0,6,32),v(-4,8,41),v(0,11,0),nil,"Roar","KHEM-RA  •  The Boundless Sentry"},
	},
	khem_raPhase={
		{5,v(12,9,23),v(2,14,26),v(0,13,0),"I have not abandoned my post.","Slam"},
		{5,v(-9,4,29),v(0,7,37),v(0,12,0),"I will not abandon it now.","Roar","BOUNDLESS WRATH"},
	},
	khem_raDefeat={{4,v(-15,10,27),v(4,6,31),v(0,8,0),"My king... is the watch finally ended?","Chime"}},
	Canal={
		{6,v(6,3,8),v(2,2,6),v(0,1,0),"The Maiden  •  You have silenced the suffering of this land.","Chime"},
		{5,v(2,2,6),v(5,3,4),v(0,1,0),"But the stone still remembers.","Whisper"},
		{7,v(13,9,8),v(1,17,4),v(-24,9,9),"Beyond these gates, the king's promise endures.","Inscribe"},
		{8,v(10,12,22),v(-5,8,14),v(0,4,0),"And somewhere, beneath all that ruin...\nso does he.","Whisper","Sunken Gardens of Aethelgard",true},
		{4,v(-5,8,14),v(-7,10,24),v(0,5,0),nil,"Victory","CHAPTER I COMPLETE",true},
	},
	Opening = {
		{5,v(0,4,11),v(0,4,7),v(0,4,0), "There was an age when kings feared death.", "Chime"},
		{11,v(-34,24,50),v(-9,12,25),v(0,7,-8),"But one king feared something greater.", "Whisper"},
		{7,v(6,6,8),v(2,5,6),v(0,5,0),"To be forgotten.", "Murmur"},
		{14,v(-6,4,8),v(5,12,20),v(0,6,-4),"He raised monuments taller than mountains. Bound the memories of his people to stone. And commanded eternity itself to kneel.", "Inscribe"},
		{10,v(-4,4,17),v(3,11,20),v(0,19,-24),"The heavens answered.\nNot with salvation, but silence.", "Slam"},
		{11,v(16,16,32),v(-16,17,31),v(0,7,-6),"Kingdoms fell. Names vanished. The dead forgot why they had lived.", "Whisper"},
		{12,v(1,7,-4),v(1,1,-5),v(0,1,0),"Yet beneath the ruins of his ambition, something stirs.\nOne whose name the Covenant could not keep.", "Chime",nil,true},
		{7,v(-3,1,-6),v(3,2,-7),v(0,1,0),"Rise, Unremembered.", "Discover","OZYMANDIAN",true},
		{5,v(4,3,-7),v(0,4,9),v(0,1,0),"And behold what remains of eternity.", "Whisper",nil,true},
	},
}
