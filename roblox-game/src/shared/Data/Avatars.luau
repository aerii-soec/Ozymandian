--!strict
-- Entitlements are server-owned account flags. No product IDs or checkout until approved.
local Avatars = {}
Avatars.Bundles = {
	{"Gilded Eclipse","av_eclipse_body","av_eclipse_sword","av_eclipse_clasp","Blade","221D29","EFB844"},
	{"Moonlit Mirage","av_mirage_body","av_mirage_dagger","av_mirage_scarf","Dagger","587398","C6EEFF"},
	{"Ivory Seraph","av_seraph_body","av_seraph_mace","av_seraph_pendant","Mace","F6E8CF","BF8D44"},
	{"Astral Cartographer","av_astral_body","av_astral_staff","av_astral_brooch","Staff","422860","AB99FF"},
}
Avatars.Skins={} :: {[string]:{string}}
for _,set in Avatars.Bundles do
	for i=2,4 do Avatars.Skins[set[i]]=set end
end
function Avatars.fits(id:string,key:string,family:string):boolean
	local set=Avatars.Skins[id]
	return set~=nil and ((key=="Body" and id==set[2]) or (key=="MainHand" and id==set[3] and family==set[5])
		or ((key=="Accessory1" or key=="Accessory2") and id==set[4]))
end
return Avatars
