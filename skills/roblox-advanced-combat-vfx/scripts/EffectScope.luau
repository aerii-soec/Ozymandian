--!strict
-- Own temporary resources; cleanup is idempotent.
local Scope = {}
Scope.__index = Scope
function Scope.new()
 return setmetatable({closed = false, callbacks = {} :: {() -> ()}}, Scope)
end
function Scope:add(callback: () -> ())
 if self.closed then callback() else table.insert(self.callbacks, callback) end
end
function Scope:close()
 if self.closed then return end
 self.closed = true
 for i = #self.callbacks, 1, -1 do
  local ok, err = pcall(self.callbacks[i])
  if not ok then warn(err) end
 end
 table.clear(self.callbacks)
end
function Scope:own(instance: Instance): Instance
 self:add(function() instance:Destroy() end)
 return instance
end
function Scope:expire(seconds: number)
 assert(seconds >= 0 and seconds < math.huge)
 task.delay(seconds, function() self:close() end)
end
return Scope
