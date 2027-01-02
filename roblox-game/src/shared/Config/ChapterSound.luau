-- Placeholder mix: wind pitch, ambient gain and entry cue. Empty score keys are intentionally silent.
local ChapterSound={}
ChapterSound.districts={
	["Sepulchre of Forgotten Names"]={.27,.04,"Whisper"},
	["Threshold Camp"]={.53,.07,"Chime"},
	["Broken Colossi"]={.4,.13,"Blunt"},
	["Gates of Dust"]={.36,.09,"Inscribe"},
	["Bone Dunes"]={.74,.16,"Roar"},
	["Glass Ravines"]={.92,.1,"Chime"},
	["Buried Sanctum"]={.25,.05,"Murmur"},
	["Fallen Court"]={.45,.06,"Whisper"},
	["Inner Empire Canal"]={.62,.12,"Discover"},
}
ChapterSound.score={} -- key to approved SoundId
function ChapterSound.mix(district,film,danger)
	local profile=ChapterSound.districts[district] or ChapterSound.districts["Threshold Camp"]
	local scene=film and string.split(film,"/")[1]
	local key=scene or (if danger then "Danger" else district)
	return profile, key, if scene=="ankh_vorIntro" then 0 elseif scene then .35 else 1
end
return ChapterSound
