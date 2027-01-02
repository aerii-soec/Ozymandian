local people = require(script.Parent.Witnesses)
local Journey = {}
function Journey.route(d)
	local b, f = d.Progression.bossesDefeated,d.Quest.flags
	if d.ChapterCompleted then return "A land remembered","Return to old friends or search the salt archive." end
	if b.khem_ra and b.ankh_vor then return "A promise downstream","Follow the western towpath to the dry lock." end
	if b.khem_ra then
		if not d.DiscoveredLocations["Monolith:Glass"] then return "The air holds you","Try the high glass steps or explore the salt archive." end
		return "An iron wind","Look for broken chains beneath the western ribs."
	end
	if b.ankh_vor then return "The other oath","Ask Kaelen about the watch or search the eastern ramparts." end
	if not d.DiscoveredLocations["Monolith:Threshold"] and not d.DiscoveredLocations["Monolith:Colossi"] then
		return "A place to return to","Rest by the camp stone or meet the mapmaker."
	end
	if not f["Witness:Traveller"] and not f["Witness:Mika"] and not d.DiscoveredLocations["Monolith:Colossi"] then
		return "Names in the quarry","Follow the fallen legs west or ask the Traveller."
	end
	if not f["Witness:Kaelen"] then return "A missing watch","Find the deserter northeast of camp or seek the kiln." end
	return "Unsigned orders","Explore the fortress or take the rib road west."
end
function Journey.notes(d)
	local title,hint=Journey.route(d)
	local lines={hint}
	for _,id in {"Traveller","Maiden","Mika","Kaelen","Vael"} do
		local key="Witness:"..id
		local w,f=people[id],d.Quest.flags
		if f[key] or f[key..":found"] then
			local status=if f[key..":paid"] then "Returned" elseif f[key..":found"] then "Return "..w.relic elseif f[key] then w.site else ""
			if id=="Vael" and (f.vael_hostile or f.vael_slain) then status="His stall stands empty" end
			table.insert(lines,id.." • "..status)
		end
	end
	for _,row in require(script.Parent.Echoes) do
		local key="Echo:"..row[1]
		local f=d.Quest.flags
		if f[key] then table.insert(lines,row[1].." • "..row[3][3].." "..row[4][3])
		elseif f[key.."1"] or f[key.."2"] then table.insert(lines,row[1].." • Find the matching seal") end
	end
	return title,table.concat(lines,"\n")
end
return Journey
