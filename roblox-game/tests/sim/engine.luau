-- A deliberately small stand-in for the Roblox engine: just enough to execute the server scripts.
SIM = { time = 100, threads = {}, log = {}, remotes = {} }
local luauTypeof = typeof
local vectorMeta
typeof = function(v)
	if vectorMeta and getmetatable(v) == vectorMeta then return "Vector3" end
	return luauTypeof(v)
end
os = { clock = function() return SIM.time end }

local V = {}
vectorMeta = V
V.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X^2 + v.Y^2 + v.Z^2) end
	if k == "Unit" then local m = v.Magnitude; return Vector3.new(v.X/m, v.Y/m, v.Z/m) end
	return V[k]
end
V.__add = function(a, b) return Vector3.new(a.X+b.X, a.Y+b.Y, a.Z+b.Z) end
V.__sub = function(a, b) return Vector3.new(a.X-b.X, a.Y-b.Y, a.Z-b.Z) end
V.__unm = function(a) return Vector3.new(-a.X, -a.Y, -a.Z) end
V.__mul = function(a, b)
	if type(a) == "number" then a, b = b, a end
	if type(b) == "number" then return Vector3.new(a.X*b, a.Y*b, a.Z*b) end
	return Vector3.new(a.X*b.X, a.Y*b.Y, a.Z*b.Z)
end
V.__div = function(a, b) return Vector3.new(a.X/b, a.Y/b, a.Z/b) end
function V.Dot(a, b) return a.X*b.X + a.Y*b.Y + a.Z*b.Z end
function V.Cross(a, b) return Vector3.new(a.Y*b.Z-a.Z*b.Y, a.Z*b.X-a.X*b.Z, a.X*b.Y-a.Y*b.X) end
function V.Min(a, b) return Vector3.new(math.min(a.X,b.X), math.min(a.Y,b.Y), math.min(a.Z,b.Z)) end
function V.Max(a, b) return Vector3.new(math.max(a.X,b.X), math.max(a.Y,b.Y), math.max(a.Z,b.Z)) end
function V.Lerp(a, b, t) return a + (b - a) * t end
Vector3 = { new = function(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end }
Vector3.zero, Vector3.one = Vector3.new(0,0,0), Vector3.new(1,1,1)
Vector3.xAxis, Vector3.yAxis, Vector3.zAxis = Vector3.new(1,0,0), Vector3.new(0,1,0), Vector3.new(0,0,1)
Vector2 = { new = function(x, y) return setmetatable({ X = x, Y = y }, { __mul = function(a, k) return Vector2.new(a.X * k, a.Y * k) end }) end }

-- CFrame = position p + row-major rotation m
local C = {}
local function cf(p, m) return setmetatable({ p = p, m = m or {1,0,0, 0,1,0, 0,0,1} }, C) end
local function rot(m, v) return Vector3.new(m[1]*v.X+m[2]*v.Y+m[3]*v.Z, m[4]*v.X+m[5]*v.Y+m[6]*v.Z, m[7]*v.X+m[8]*v.Y+m[9]*v.Z) end
local function tr(m) return {m[1],m[4],m[7], m[2],m[5],m[8], m[3],m[6],m[9]} end
local function mm(a, b)
	local r = {}
	for i = 0, 2 do for j = 1, 3 do r[i*3+j] = a[i*3+1]*b[j] + a[i*3+2]*b[3+j] + a[i*3+3]*b[6+j] end end
	return r
end
C.__index = function(c, k)
	if k == "Position" then return c.p end
	if k == "LookVector" then return Vector3.new(-c.m[3], -c.m[6], -c.m[9]) end
	if k == "UpVector" then return Vector3.new(c.m[2], c.m[5], c.m[8]) end
	if k == "RightVector" then return Vector3.new(c.m[1], c.m[4], c.m[7]) end
	if k == "Rotation" then return cf(Vector3.zero, c.m) end
	return C[k]
end
C.__mul = function(a, b) return cf(a.p + rot(a.m, b.p), mm(a.m, b.m)) end
C.__add = function(a, v) return cf(a.p + v, a.m) end
function C.Inverse(c) local t = tr(c.m); return cf(-rot(t, c.p), t) end
function C.ToObjectSpace(c, o) return c:Inverse() * o end
function C.PointToWorldSpace(c, v) return c.p + rot(c.m, v) end
function C.PointToObjectSpace(c, v) return rot(tr(c.m), v - c.p) end
CFrame = {}
CFrame.new = function(a, b, c)
	if type(a) == "number" then return cf(Vector3.new(a, b, c)) end
	return cf(a or Vector3.zero)
end
CFrame.identity = cf(Vector3.zero)
CFrame.Angles = function(x, y, z)
	local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
	return cf(Vector3.zero, mm(mm({1,0,0, 0,cx,-sx, 0,sx,cx}, {cy,0,sy, 0,1,0, -sy,0,cy}), {cz,-sz,0, sz,cz,0, 0,0,1}))
end
CFrame.fromEulerAnglesYXZ = function(x, y, z) return CFrame.Angles(0, y, 0) * CFrame.Angles(x, 0, 0) * CFrame.Angles(0, 0, z) end
CFrame.fromMatrix = function(p, r, u, b) return cf(p, { r.X, u.X, b.X, r.Y, u.Y, b.Y, r.Z, u.Z, b.Z }) end
function C.Lerp(a, b, t) return cf(a.p + (b.p - a.p) * t, t < 0.1 and a.m or b.m) end
function C.VectorToWorldSpace(c, v) return rot(c.m, v) end
function C.VectorToObjectSpace(c, v) return rot(tr(c.m), v) end
CFrame.lookAt = function(at, to)
	local look = (to - at).Unit
	local right = look:Cross(Vector3.yAxis).Unit
	local up = right:Cross(look)
	return cf(at, { right.X, up.X, -look.X, right.Y, up.Y, -look.Y, right.Z, up.Z, -look.Z })
end

local function stub() return setmetatable({}, { __call = function() return {} end }) end
local function color(r, g, b) return { R = r or 0, G = g or 0, B = b or 0, Lerp = function(a) return a end } end
Color3 = { fromRGB = color, new = color, fromHSV = color }
function Color3.fromHex(value)
	return color(tonumber(value:sub(1,2),16),tonumber(value:sub(3,4),16),tonumber(value:sub(5,6),16))
end
UDim2 = { fromScale = stub, fromOffset = stub, new = stub }
UDim = { new = function() return {} end }
NumberSequence = { new = function() return {} end }
NumberSequenceKeypoint = { new = function() return {} end }
NumberRange = { new = function() return {} end }
ColorSequenceKeypoint = {new=function(t,c) return {Time=t,Value=c} end}
ColorSequence = { new = function() return {} end }
OverlapParams = { new = function() return {} end }
RaycastParams = { new = function() return {} end }
Random = { new = function()
	local seed = 7
	local function draw()
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	return {
		NextNumber=function(_,a,b) return if a then a+(b-a)*draw() else draw() end,
		NextInteger=function(_,a,b) return a+math.floor(draw()*(b-a+1)) end,
	}
end }
TweenInfo = { new = function() return {} end }
Region3 = { new = function(a, b) return { min = a, max = b } end }
Enum = setmetatable({ ContextActionPriority = { High = { Value = 3000 } } }, { __index = function(root, group)
	local g = setmetatable({}, { __index = function(t, item) local v = group == "RenderPriority" and { Value = 200 } or group .. "." .. item; rawset(t, item, v); return v end })
	rawset(root, group, g); return g
end })

SIM.signals = setmetatable({}, { __mode = "k" })
-- Every live connection anywhere, for the teardown audit.
function SIM.connections()
	local n = 0
	for s in SIM.signals do n += #s.list end
	return n
end
local function signal()
	local s = { list = {} }
	SIM.signals[s] = true
	function s.Connect(_, f) table.insert(s.list, f); return { Disconnect = function() local i = table.find(s.list, f); if i then table.remove(s.list, i) end end } end
	function s.Once(_, f) return s:Connect(f) end
	function s.Fire(_, ...) for _, f in table.clone(s.list) do task.spawn(f, ...) end end
	function s.Wait() coroutine.yield() end
	return s
end
SIM.signal = signal

warn = function(...) print("      [warn]", ...) end

task = {}
function task.spawn(f, ...)
	local co = coroutine.create(f)
	local ok, err = coroutine.resume(co, ...)
	if not ok then error(debug.traceback(co, err)) end
	return co
end
function task.delay(t, f, ...)
	local args = { ... }
	table.insert(SIM.threads, { at = SIM.time + t, run = function() task.spawn(f, table.unpack(args)) end })
end
function task.defer(f, ...) task.delay(0, f, ...) end
function task.wait(t)
	local co = coroutine.running()
	table.insert(SIM.threads, { at = SIM.time + (t or 0), run = function()
		local ok, err = coroutine.resume(co)
		if not ok then error(debug.traceback(co, err)) end
	end })
	coroutine.yield()
end
function task.cancel() end

local PARTS = { Part = true, WedgePart = true, SpawnLocation = true }
local Methods, Meta = {}, {}
Meta.__index = function(self, k)
	local props = rawget(self, "props")
	if props[k] ~= nil then return props[k] end
	if k == "Parent" then return rawget(self, "parent") end
	if k == "Position" and props.CFrame then return props.CFrame.p end
	if k == "AssemblyLinearVelocity" then return Vector3.zero end
	if k == "WorldPosition" then local host = rawget(self, "parent"); return host.CFrame:PointToWorldSpace(props.Position or Vector3.zero) end
	if Methods[k] then return Methods[k] end
	for _, c in rawget(self, "children") do if c.Name == k then return c end end
	return nil
end
Meta.__newindex = function(self, k, v)
	if k == "Parent" then
		local old = rawget(self, "parent")
		if old then local list = rawget(old, "children"); local i = table.find(list, self); if i then table.remove(list, i) end end
		rawset(self, "parent", v)
		if v then table.insert(rawget(v, "children"), self) end
	else
		rawget(self, "props")[k] = v
	end
end
function Methods.IsA(s, c) return s.ClassName == c or (c == "BasePart" and PARTS[s.ClassName] == true) or (c == "Model" and s.ClassName == "Model") end
function Methods.FindFirstChild(s, n) for _, c in rawget(s, "children") do if c.Name == n then return c end end return nil end
function Methods.WaitForChild(s, n) return Methods.FindFirstChild(s, n) end
function Methods.FindFirstChildOfClass(s, n) for _, c in rawget(s, "children") do if c.ClassName == n then return c end end return nil end
function Methods.GetDescendants(s)
	local out = {}
	local function walk(n) for _, c in rawget(n, "children") do table.insert(out, c); walk(c) end end
	walk(s)
	return out
end
function Methods.FindFirstAncestorOfClass(s, n) local p = s.Parent; while p do if p.ClassName == n then return p end p = p.Parent end return nil end
function Methods.GetPivot(s) return (s.PrimaryPart or s:FindFirstChild("HumanoidRootPart")).CFrame end
function Methods.FindFirstChildWhichIsA(s, n) for _, c in Methods.GetDescendants(s) do if c.ClassName == n then return c end end return nil end
function Methods.IsDescendantOf(s, a) local p = s.Parent; while p do if p == a then return true end p = p.Parent end return false end
function Methods.Destroy(s) local d = rawget(s, "props").Destroying; if d then d:Fire(); table.clear(d.list) end; s.Parent = nil; for _, c in table.clone(rawget(s, "children")) do Methods.Destroy(c) end end
local changed = setmetatable({}, { __mode = "k" })
local function attributeSignal(s, n) changed[s] = changed[s] or {}; changed[s][n] = changed[s][n] or signal(); return changed[s][n] end
function Methods.SetAttribute(s, n, v)
	local old = rawget(s, "attributes")[n]
	rawget(s, "attributes")[n] = v
	if old ~= v and changed[s] and changed[s][n] then changed[s][n]:Fire() end
end
function Methods.GetAttributeChangedSignal(s, n) return attributeSignal(s, n) end
function Methods.GetPropertyChangedSignal() return signal() end
function Methods.InputHoldBegin(s)
	s.holding = (s.holding or 0) + 1
	local token = s.holding
	task.delay(s.HoldDuration or 0, function() if s.holding == token then s.Triggered:Fire(SIM.players[1]) end end)
end
function Methods.InputHoldEnd(s) s.holding = (s.holding or 0) + 1 end
function Methods.GetAttribute(s, n) return rawget(s, "attributes")[n] end
function Methods.PivotTo(s, target)
	local root = s.PrimaryPart or s:FindFirstChild("HumanoidRootPart")
	local delta = target * root.CFrame:Inverse()
	for _, d in Methods.GetDescendants(s) do if d:IsA("BasePart") then d.CFrame = delta * d.CFrame end end
end
function Methods.SetNetworkOwner() end
function Methods.SetStateEnabled() end
function Methods.TakeDamage(s, n) s.Health = math.max(0, s.Health - n); if s.Health == 0 then s.Died:Fire() end end
function Methods.MoveTo(s, point) s.goal = point end
function Methods.GetPlayerByUserId(_,id)
	for _,p in SIM.players do if p.UserId==id then return p end end
end
function Methods.GetPlayers(s) return table.clone(SIM.players) end
function Methods.GetChildren(s) return table.clone(rawget(s, "children")) end
function Methods.GetNetworkPing() return 0.05 end
function Methods.FireClient(s, player, payload) table.insert(SIM.log, { remote = s.Name, player = player, data = payload }); local me = game:GetService("Players").LocalPlayer; if not me or me == player then s.OnClientEvent:Fire(payload) end end
function Methods.FireAllClients(s, payload) table.insert(SIM.log, { remote = s.Name, data = payload }); s.OnClientEvent:Fire(payload) end
function Methods.FireServer(s, ...) SIM.sent += 1; s.OnServerEvent:Fire(SIM.players[1], ...) end
SIM.sent = 0
function Methods.Play() end
function Methods.Kick(s, reason) s.kicked = reason end
function Methods.LoadCharacterAsync(s) if SIM.spawner then SIM.spawner(s) end end
function Methods.InvokeServer(s, ...) return s.OnServerInvoke(SIM.players[1], ...) end
function Methods.Stop() end
function Methods.Emit() end
function Methods.AdjustSpeed() end
function Methods.ClearAllChildren(s) for _, c in table.clone(rawget(s, "children")) do Methods.Destroy(c) end end
function Methods.LoadAnimation() local t = Instance.new("AnimationTrack"); t.Length = 1; t.Speed = 1; return t end

Instance = { new = function(class)
	local o = setmetatable({ props = { ClassName = class, Name = class }, children = {}, attributes = {} }, Meta)
	if class=="ScreenGui" or class=="Frame" or class=="ScrollingFrame" then o.AbsoluteSize=Vector2.new(844,390) end
	if PARTS[class] then o.CFrame = CFrame.identity; o.Size = Vector3.one; o.CanQuery = true; o.CanCollide = true; o.Transparency = 0; o.Color = Color3.new(); o.Material = Enum.Material.Plastic end
	if class == "Humanoid" then o.Health = 100; o.MaxHealth = 100; o.WalkSpeed = 16; o.HipHeight = 2; o.Died = signal() end
	o.Destroying = signal()
	if PARTS[class] then o.AncestryChanged = signal() end
	if class == "Model" then o.DescendantAdded = signal() end
	if class == "RemoteEvent" then o.OnServerEvent = signal(); o.OnClientEvent = signal() end
	if class == "TextButton" then o.InputBegan = signal(); o.InputEnded = signal(); o.Activated = signal() end
	if class == "ProximityPrompt" then o.Triggered = signal() end
	if class == "Frame" or class == "ScrollingFrame" then o.AbsolutePosition = Vector3.zero; o.CanvasPosition = Vector3.zero end
	if class == "Motor6D" or class == "AnimationConstraint" then o.C0 = CFrame.identity; o.Transform = CFrame.identity end
	return o
end }

workspace = Instance.new("Workspace")
workspace.ChildAdded = signal()
-- Flat ground at y = 0 for straight-down rays; nothing else is solid.
SIM.raycast = function(_, origin, direction)
	if direction.X == 0 and direction.Z == 0 and direction.Y < 0 and origin.Y + direction.Y <= 0 then
		return { Position = Vector3.new(origin.X, 0, origin.Z), Normal = Vector3.yAxis, Instance = workspace }
	end
	return nil
end
workspace.Raycast = SIM.raycast
workspace.GetServerTimeNow = function() return SIM.time end
workspace.GetPartBoundsInBox = function(_, box, size, params)
	local found = {}
	for _, model in params.FilterDescendantsInstances do
		for _, p in Methods.GetDescendants(model) do
			if p:IsA("BasePart") and p.CanQuery then
				local l = box:PointToObjectSpace(p.Position)
				local half = (size + p.Size) / 2
				if math.abs(l.X) <= half.X and math.abs(l.Y) <= half.Y and math.abs(l.Z) <= half.Z then table.insert(found, p) end
			end
		end
	end
	return found
end

SIM.players = {}
local services = {}
local function service(name)
	if not services[name] then
		local s = Instance.new(name)
		s.Name = name
		services[name] = s
	end
	return services[name]
end
service("RunService").Heartbeat = signal()
service("RunService").IsServer = function() return true end
service("RunService").IsStudio = function() return true end
service("PhysicsService").RegisterCollisionGroup = function(_, name) SIM.groups = SIM.groups or {}; SIM.groups[name] = {} end
service("PhysicsService").CollisionGroupSetCollidable = function(_, a, b, v) SIM.groups[a][b] = v end
service("Players").PlayerAdded = signal()
service("Players").PlayerRemoving = signal()
function Methods.AddTag(o,tag) service("CollectionService"):AddTag(o,tag) end
service("CollectionService").RemoveTag = function() end
service("PathfindingService").CreatePath = function()
	local path = { Status = Enum.PathStatus.Success }
	function path.ComputeAsync(_, a, b) path.points = { { Position = a }, { Position = b } } end
	function path.GetWaypoints() return path.points end
	function path.Destroy() path.points = nil end
	return path
end
local tagged = {}
service("CollectionService").AddTag = function(_, o, tag) tagged[tag] = tagged[tag] or {}; tagged[tag][o] = true end
service("CollectionService").RemoveTag = function(_, o, tag) if tagged[tag] then tagged[tag][o] = nil end end
service("CollectionService").GetInstanceAddedSignal = function() return signal() end
service("CollectionService").GetInstanceRemovedSignal = function() return signal() end
service("CollectionService").HasTag = function(_, o, tag) return tagged[tag] ~= nil and tagged[tag][o] == true end
service("CollectionService").GetTagged = function(_, tag) local out = {}; for o in tagged[tag] or {} do table.insert(out, o) end return out end
local run = service("RunService")
run.PreSimulation, run.PostSimulation, run.RenderStepped = signal(), signal(), signal()
SIM.bound = {}
run.BindToRenderStep = function(_, name, _, f) SIM.bound[name] = f end
run.UnbindFromRenderStep = function(_, name) SIM.bound[name] = nil end
service("Players").GetPlayerFromCharacter = function(_, m) for _, p in SIM.players do if p.Character == m then return p end end return nil end
local uis = service("UserInputService")
uis.InputBegan, uis.InputEnded, uis.TouchEnabled = signal(), signal(), true
uis.InputChanged = signal()
uis.WindowFocusReleased = signal()
uis.GetFocusedTextBox = function() return nil end
service("TweenService").Create = function(_, object, _, goals)
	local t = { Completed = signal() }
	function t.Play() for k, v in goals do object[k] = v end; t.Completed:Fire(Enum.PlaybackState.Completed) end
	function t.Cancel() end
	return t
end
service("TweenService").GetValue = function(_, t) return t end
service("Debris").AddItem = function(_, o, life) task.delay(life, function() o:Destroy() end) end
service("ContentProvider").PreloadAsync = function() end
workspace.Blockcast = function() return nil end
workspace.CurrentCamera = {children={}, CameraType=Enum.CameraType.Custom,
	CFrame = CFrame.identity, FieldOfView = 70, ViewportSize = { X = 844, Y = 390 },
	GetPropertyChangedSignal = function() return signal() end,
	ViewportPointToRay = function() return { Origin = Vector3.zero, Direction = Vector3.new(0, 0, -1) } end,
}
SIM.chunks = 0
workspace.Terrain = {
	SetMaterialColor = function() end,
	WriteVoxels = function(_, region, resolution, materials, occupancy)
		assert(#materials == (region.max.X - region.min.X) / resolution, "X size")
		assert(#materials[1] == (region.max.Y - region.min.Y) / resolution, "Y size")
		assert(#occupancy[1][1] == (region.max.Z - region.min.Z) / resolution, "Z size")
		SIM.chunks += 1
	end,
}
SIM.actions = {}
local cas = service("ContextActionService")
cas.BindAction = function(_, name, f, _, ...) SIM.actions[name] = { f = f, keys = { ... } } end
cas.BindActionAtPriority = function(_, name, f, _, _, ...) SIM.actions[name] = { f = f, keys = { ... } } end
cas.UnbindAction = function(_, name) SIM.actions[name] = nil end
local prompts = service("ProximityPromptService")
prompts.PromptShown, prompts.PromptHidden = signal(), signal()
service("StarterGui").SetCoreGuiEnabled = function() end
uis.TouchTapInWorld = signal()
game = { GetService = function(_, n) return service(n) end, IsLoaded = function() return true end }

-- One simulation frame: timers, humanoid walking, then Heartbeat.
function SIM.frame(dt)
	SIM.time += dt
	for i = #SIM.threads, 1, -1 do
		local t = SIM.threads[i]
		if t.at <= SIM.time then table.remove(SIM.threads, i); t.run() end
	end
	for _, model in workspace:GetDescendants() do
		local h = model.ClassName == "Model" and model:FindFirstChildOfClass("Humanoid")
		if h and model.PrimaryPart then
			local root = model.PrimaryPart
			local align = root:FindFirstChildOfClass("AlignOrientation")
			if align then model:PivotTo(CFrame.new(root.Position) * align.CFrame.Rotation) end
			if h.goal then
				local d = (h.goal - root.Position) * Vector3.new(1, 0, 1)
				if d.Magnitude > 0.5 then model:PivotTo(root.CFrame + d.Unit * math.min(d.Magnitude, h.WalkSpeed * dt)) end
			end
		end
	end
	run.PreSimulation:Fire(dt)
	run.Heartbeat:Fire(dt)
	run.PostSimulation:Fire(dt)
	run.RenderStepped:Fire(dt)
	for _, f in SIM.bound do f(dt) end
end
