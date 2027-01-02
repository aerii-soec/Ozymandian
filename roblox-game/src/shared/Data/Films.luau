-- seconds, camera start, end, subject, narration, marker, title
local v = Vector3.new
return {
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
