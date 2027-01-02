-- In-memory stand-in for ProfileService with the same surface DataService uses.
local function copy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, item in v do out[k] = copy(item) end
	return out
end
SIM.saves, SIM.profiles = {}, {}
local ProfileService = {}
function ProfileService.GetProfileStore(_, template)
	local store = {}
	function store.LoadProfileAsync(_, key)
		if SIM.failLoad then return nil end
		local profile, listeners, active = { Data = copy(SIM.saves[key] or template) }, {}, true
		profile.MetaData = {MetaTagsLatest = {}, MetaTags = {}}
		function profile.SetMetaTag(_, key, value) profile.MetaData.MetaTags[key] = value end
		function profile.Save()
			SIM.saves[key] = copy(profile.Data)
			profile.MetaData.MetaTagsLatest = copy(profile.MetaData.MetaTags)
		end
		function profile.AddUserId() end
		function profile.Reconcile() for k, v in template do if profile.Data[k] == nil then profile.Data[k] = copy(v) end end end
		function profile.ListenToRelease(_, f) table.insert(listeners, f) end
		function profile.IsActive() return active end
		function profile.Release()
			active = false
			SIM.saves[key] = copy(profile.Data)
			for _, f in listeners do f() end
		end
		SIM.profiles[key] = profile
		return profile
	end
	return store
end
return ProfileService
