--!strict
-- Cleanup container (Janitor / Trove pattern). Holds connections, instances, functions, threads and
-- other janitors, and releases them newest-first. Once destroyed, anything added is released at once,
-- so a late yield (WaitForChild, task.delay) can never leak into a dead character.

export type Janitor = {
	Add: <T>(self: Janitor, item: T, method: string?, index: string?) -> T,
	Remove: (self: Janitor, index: string) -> (),
	Get: (self: Janitor, index: string) -> any,
	Cleanup: (self: Janitor) -> (),
	Destroy: (self: Janitor) -> (),
	LinkToInstance: (self: Janitor, instance: Instance) -> (),
	IsDestroyed: (self: Janitor) -> boolean,
}

type Entry = { item: any, method: string?, index: string? }

local function dispose(entry: Entry)
	local item = entry.item
	local kind = typeof(item)
	local method = entry.method
	if method then
		local callable: any = (item :: any)[method]
		if callable then
			(callable :: any)(item)
		end
	elseif kind == "RBXScriptConnection" then
		(item :: RBXScriptConnection):Disconnect()
	elseif kind == "Instance" then
		(item :: Instance):Destroy()
	elseif kind == "function" then
		(item :: () -> ())()
	elseif kind == "thread" then
		-- cancelling the running thread throws; that thread is about to finish anyway
		pcall(task.cancel, item :: thread)
	elseif kind == "table" then
		local object = item :: any
		local release: any = object.Destroy or object.Cleanup or object.Disconnect
		if release then
			(release :: any)(object)
		end
	end
end

local function safeDispose(entry: Entry)
	local ok, message = pcall(dispose :: any, entry)
	if not ok then
		warn("[Janitor] cleanup failed: " .. tostring(message))
	end
end

local Janitor = {}

function Janitor.new(): Janitor
	local entries: { Entry } = {}
	local destroyed = false
	local link: any = nil
	local self = {}

	function self.Remove(_: any, index: string)
		for i = #entries, 1, -1 do
			local entry = entries[i]
			if entry.index == index then
				table.remove(entries, i)
				safeDispose(entry)
			end
		end
	end

	function self.Add(_: any, item: any, method: string?, index: string?): any
		local entry: Entry = { item = item, method = method, index = index }
		if destroyed then
			safeDispose(entry)
			return item
		end
		if index then
			self.Remove(self, index)
		end
		table.insert(entries, entry)
		return item
	end

	function self.Get(_: any, index: string): any
		for _, entry in entries do
			if entry.index == index then
				return entry.item
			end
		end
		return nil
	end

	function self.Cleanup(_: any)
		-- Anything added while cleaning is picked up by the same loop.
		while #entries > 0 do
			safeDispose(table.remove(entries) :: Entry)
		end
	end

	function self.Destroy(_: any)
		if destroyed then
			return
		end
		destroyed = true
		if link then
			link:Disconnect()
			link = nil
		end
		self.Cleanup(self)
	end

	function self.LinkToInstance(_: any, instance: Instance)
		if link then
			link:Disconnect()
		end
		link = instance.Destroying:Connect(function()
			self.Destroy(self)
		end)
	end

	function self.IsDestroyed(_: any): boolean
		return destroyed
	end

	return (self :: any) :: Janitor
end

return Janitor
