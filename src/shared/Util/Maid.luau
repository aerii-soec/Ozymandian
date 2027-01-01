--!strict
-- Minimal cleanup container for connections, instances, functions and threads.

export type Maid = {
	Give: <T>(self: Maid, task: T) -> T,
	Clean: (self: Maid) -> (),
}

local function dispose(item: any)
	local kind = typeof(item)
	if kind == "RBXScriptConnection" then
		(item :: RBXScriptConnection):Disconnect()
	elseif kind == "Instance" then
		(item :: Instance):Destroy()
	elseif kind == "function" then
		(item :: () -> ())()
	elseif kind == "thread" then
		pcall(task.cancel, item :: thread)
	elseif kind == "table" then
		local object = item :: { Destroy: ((self: any) -> ())? }
		local destroy = object.Destroy
		if destroy then
			destroy(object)
		end
	end
end

local Maid = {}

function Maid.new(): Maid
	local tasks: { any } = {}
	local maid = {}
	function maid.Give(_self: any, item: any): any
		table.insert(tasks, item)
		return item
	end
	function maid.Clean(_self: any)
		local pending = table.clone(tasks)
		table.clear(tasks)
		for i = #pending, 1, -1 do
			dispose(pending[i])
		end
	end
	return (maid :: any) :: Maid
end

return Maid
