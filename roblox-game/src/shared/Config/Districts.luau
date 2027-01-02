--!strict
local Districts={}
Districts.Camps={Vector3.new(29,0,21),Vector3.new(-206,0,-12),Vector3.new(-221,0,128),
	Vector3.new(180,0,-70),Vector3.new(194,0,252),Vector3.new(-16,0,279),Vector3.new(-440,0,-38)}
function Districts.at(x:number,z:number):string
	if x < -410 and math.abs(z)<105 then return "Inner Empire Canal" end
	if (z< -112 and x> -220 and (x<110 or z< -165)) or (z< -40 and math.abs(x)<52) then return "Fallen Court" end
	if z>=166 and x>78 and (x<154 or z>=211) then return "Glass Ravines" end
	if x<-55 then
		if z>=198 and x>=-166 then return "Buried Sanctum" end
		return if z>24 then "Bone Dunes" else "Broken Colossi"
	end
	if z>189 then return if x<78 then "Buried Sanctum" else "Glass Ravines" end
	if x>110 then return "Gates of Dust" end
	return "Threshold Camp"
end
Districts.Routes={
	Threshold="West · Colossi    East · Gates    South · Sanctum",
	CourtGate="North · Court    West · Colossi    South · Camp",
	Pilgrim="South · Fortress    East · Watch    West · Camp",
	Colossi="West · Canal    South · Bones    East · Camp",
	Bones="West · Fog    North · Colossi    East · Sanctum",
	Glass="North · Fortress    South · Spires    West · Sanctum",
	Sanctum="West · Descent    North · Camp    East · Glass",
	Canal="South · Bones    East · Colossi    North · Ruins",
}
return Districts
