--!strict
-- Server authority: state machines, hit registration, damage, posture and replication.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Skills=require(Shared.Data.Skills)
local Mastery=require(Shared.Stats.Mastery)
local DataService=require(script.Parent.DataService)
local Config = require(Shared.Config.CombatConfig)
local SM = require(Shared.Combat.CharacterStateMachine)
local Hitbox = require(Shared.Combat.HitboxService)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local Types = require(Shared.Types.GameTypes)
local Factions = require(Shared.Multiplayer.Factions)
local LagCompensation = require(Shared.Multiplayer.LagCompensation)
local Formulas = require(Shared.Stats.Formulas)
local StoryConfig = require(Shared.Config.StoryConfig)
local MasteryService = require(script.Parent.MasteryService)
local Guard = require(script.Parent.Parent.Security.AntiExploitGuard)

export type Combatant = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	player: Player?,
	machine: SM.Machine?,
	-- Non state-machine targets (the boss) resolve incoming hits themselves.
	receive: ((attacker: Combatant, hit: SM.HitInfo, heavy: boolean, position: Vector3) -> ())?,
	onParried: ((defender: Combatant) -> ())?,
	role: Factions.Role, -- players
	session: string?,
	seeded: boolean, -- enemies only: also hostile to invaders
	defense: number,
	impact: number, -- posture / guard multiplier; 0.2 with an unmet weapon
	onProjectile: ((Vector3)->())?,
	shield: boolean, -- false when the shield's requirements are not met
	history: LagCompensation.History,
	reach: number,
	damageMultiplier: number,
	derived: Types.DerivedStats?,
	credit: {[Player]:{epoch:number,total:number,at:number}},
	contributors: { [Player]: boolean }, -- everyone who damaged this enemy
	hits: { [Model]: boolean }, -- whitelist: one registration per target per swing
	swingId: number,
	sweptTo: number,
	ack: number,
	dirty: boolean,
	rejected: boolean,
	lastSync: number,
	snapshot: string,
}

local combatants: { [Model]: Combatant } = {}
local byPlayer: { [Player]: Combatant } = {}
local janitor = Janitor.new()
local defeatedListeners: { (Combatant, number) -> () } = {}
local damagedListeners: { (Combatant, Combatant) -> () } = {}

local CombatService = {}

local function active(c:Combatant,key:string):boolean
	return (c.model:GetAttribute(key) or 0)>os.clock()
end

local function emit(kind: string, position: Vector3, attacker: Model?, target: Model?, amount: number?, heavy: boolean?, sourceAction:string?)
	local action = sourceAction or (attacker and attacker:GetAttribute("OZ_Action"))
	Bridge.replicateHit({ kind = kind, position = position, attacker = attacker, target = target, amount = amount,
		heavy = heavy, action = if type(action) == "string" then action else nil })
end
CombatService.emit = emit

local function publish(c: Combatant, m: SM.Machine, previous: SM.State)
	local model = c.model
	model:SetAttribute("OZ_State", m.state)
	model:SetAttribute("OZ_MotionStart", workspace:GetServerTimeNow() - math.max(0, os.clock()-m.enteredAt))
	model:SetAttribute("OZ_Action", m.action)
	model:SetAttribute("OZ_Startup", m.startup)
	model:SetAttribute("OZ_Charging", m.charging)
	local dodging = m.state == "Dodging"
	local airDash = dodging and c.humanoid.FloorMaterial == Enum.Material.Air and m.action ~= "Slide"
	model:SetAttribute("OZ_Dir", if dodging then m.dir else nil)
	model:SetAttribute("OZ_AirDash", airDash)
	if dodging then model:SetAttribute("OZ_Tier", m.tier) end
	model:SetAttribute("OZ_Seq", m.seq) -- set last: clients react to this
	c.dirty = true

	if m.state == "Dodging" and previous ~= m.state then
		if c.player then
			Guard.burst(c.player, 1.2)
		end
		Bridge.replicateHit({ kind = "Roll", position = c.root.Position, attacker = model,
			action = m.action, direction = m.dir, airDash = airDash }, c.player)
	end
end

function CombatService.register(model: Model, player: Player?): Combatant?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return nil
	end
	local c: Combatant = {
		model = model, humanoid = humanoid, root = root, player = player, machine = nil,
		receive = nil, onParried = nil, role = "Solo", session = nil, seeded = false, defense = 0, impact = 1,
		shield = true, history = {},
		reach = Config.Weapon.fallbackReach, damageMultiplier = 1, credit={}, contributors = {}, hits = {}, swingId = 0, sweptTo = 0,
		ack = 0, dirty = true, rejected = false, lastSync = 0, snapshot = "",
	}
	combatants[model] = c
	CollectionService:AddTag(model, "OZ_Combatant")
	return c
end

function CombatService.giveMachine(c: Combatant, tier: Types.EquipLoadTier?, maxStamina: number?)
	local machine = SM.new(os.clock(), tier, maxStamina)
	machine.onChanged = function(m, previous)
		publish(c, m, previous)
	end
	c.machine = machine
	publish(c, machine, "Idle")
end

-- Hibernation: forget a combatant without discarding its state.
function CombatService.suspend(c: Combatant)
	combatants[c.model] = nil
end

function CombatService.resume(c: Combatant)
	combatants[c.model] = c
end

-- Regional hazards (Eclipse Surge, Dust of Ages) empower every enemy that strikes a player.
local threatScale: ((attacker: Combatant, victim: Combatant) -> number)? = nil
function CombatService.setThreatScale(scale: ((attacker: Combatant, victim: Combatant) -> number)?)
	threatScale = scale
end

function CombatService.unregister(model: Model)
	local c = combatants[model]
	combatants[model] = nil
	if c and c.player and byPlayer[c.player] == c then
		byPlayer[c.player] = nil
	end
end

function CombatService.setPlayerCombatant(player: Player, c: Combatant)
	byPlayer[player] = c
end

function CombatService.combatantOf(player: Player): Combatant?
	return byPlayer[player]
end

function CombatService.onDefeated(listener: (Combatant, number) -> ())
	table.insert(defeatedListeners, listener)
end

-- Called once by whoever owns an enemy's death.
function CombatService.defeated(enemy: Combatant, reward: number)
	for _, listener in defeatedListeners do
		task.spawn(listener, enemy, reward)
	end
end

function CombatService.onDamaged(listener: (Combatant, Combatant) -> ()): () -> ()
	table.insert(damagedListeners, listener)
	return function()
		local index = table.find(damagedListeners, listener)
		if index then
			table.remove(damagedListeners, index)
		end
	end
end

local function side(c: Combatant): Factions.Side
	return { isPlayer = c.player ~= nil, role = c.role, session = c.session, seeded = c.seeded }
end

function CombatService.canDamage(attacker: Combatant, victim: Combatant): boolean
	if attacker.player and victim.player then return false end
	if attacker.model:GetAttribute("OZ_Encounter")~=victim.model:GetAttribute("OZ_Encounter") then return false end
	if attacker.player and (attacker.player:GetAttribute("OZ_Cue") or (attacker.model:GetAttribute("OZ_SafeUntil") or 0)>os.clock()) then return false end
	if victim.player and (victim.player:GetAttribute("OZ_Cue") or victim.player:GetAttribute("OZ_Resting")) then return false end
	local npc=if attacker.player then victim else attacker
	local actor=attacker.player or victim.player
	if actor and npc.model:GetAttribute("OZ_Hostile") then
		local owner=npc.model:GetAttribute("OZ_Owner")
		if actor:GetAttribute("OZ_Arena") or (owner and actor.UserId~=owner) then return false end
		if attacker.player and npc.model:GetAttribute("OZ_Concealed") then return false end
	end
	return Factions.canDamage(side(attacker), side(victim))
end

-- The living players this enemy is allowed to fight.
function CombatService.targetsFor(enemy: Combatant): { Combatant }
	local list: { Combatant } = {}
	for _, c in byPlayer do
		if c.humanoid.Health > 0 and CombatService.canDamage(enemy, c) then
			table.insert(list, c)
		end
	end
	return list
end

-- Everyone who shares this player's essence and aggro: the session, minus invaders.
function CombatService.allies(player: Player): { Player }
	local mine = byPlayer[player]
	local list: { Player } = { player }
	local party=player:GetAttribute("OZ_Party")
	if mine and party then
		for other, c in byPlayer do
			if other~=player and other:GetAttribute("OZ_Party")==party and player:GetAttribute("OZ_Encounter")==other:GetAttribute("OZ_Encounter") then
				table.insert(list, other)
			end
		end
	end
	return list
end

function CombatService.alivePlayers(): { Combatant }
	local list: { Combatant } = {}
	for _, c in byPlayer do
		if c.humanoid.Health > 0 then
			table.insert(list, c)
		end
	end
	return list
end

function CombatService.allModels(): { Instance }
	local list: { Instance } = {}
	for model in combatants do
		table.insert(list, model)
	end
	return list
end

-- The highest journey among the players fighting together.
local function cycleOf(player: Player): number
	local highest = 0
	for _, ally in CombatService.allies(player) do
		local cycle = ally:GetAttribute("OZ_Cycle")
		if type(cycle) == "number" then
			highest = math.max(highest, cycle)
		end
	end
	return highest
end

function CombatService.contribute(enemy:Combatant,p:Player,amount:number)
	local epoch=p:GetAttribute("OZ_SlotEpoch")
	if not epoch or amount<=0 then return end
	local old=enemy.credit[p]
	enemy.credit[p]={epoch=epoch,total=amount+(if old and old.epoch==epoch then old.total else 0),at=os.clock()}
	enemy.contributors[p]=true
end

function CombatService.earned(enemy:Combatant,p:Player):boolean
	local entry=enemy.credit[p]
	local c=byPlayer[p]
	if not entry or not c or p:GetAttribute("OZ_SlotEpoch")~=entry.epoch or not enemy.contributors[p] then return false end
	local boss=enemy.model:GetAttribute("OZ_StoryBoss")~=nil
	return entry.total>=enemy.humanoid.MaxHealth*(if boss then 0.025 else 0.05)
		and os.clock()-entry.at<(if boss then 90 else 35)
		and c.model:GetAttribute("OZ_Encounter")==enemy.model:GetAttribute("OZ_Encounter")
		and (c.root.Position-enemy.root.Position).Magnitude<165
end

local function support(p:Player,friend:Combatant,amount:number)
	if not friend.player or p==friend.player or amount<=0 then return end
	for _,enemy in combatants do
		local row=enemy.credit[friend.player]
		if row and row.epoch==friend.player:GetAttribute("OZ_SlotEpoch") and os.clock()-row.at<12
			and enemy.humanoid.Health>0 and CombatService.canDamage(enemy,friend)
			and (enemy.root.Position-friend.root.Position).Magnitude<90 then
			CombatService.contribute(enemy,p,amount*1.5)
		end
	end
end

-- The one place damage and posture are applied.
function CombatService.dealDamage(attacker: Combatant, victim: Combatant, hit: SM.HitInfo, heavy: boolean, position: Vector3?, sourceAction:string?)
	if victim.humanoid.Health <= 0 or not CombatService.canDamage(attacker, victim) then
		return
	end
	-- A fighter watching an arrival or an ending cannot be struck.
	local safeUntil = victim.model:GetAttribute("OZ_SafeUntil")
	if type(safeUntil) == "number" and os.clock() < safeUntil then
		return
	end
	-- New Game+: enemies hit harder and take proportionally more killing.
	if attacker.player and not victim.player then
		local scale = StoryConfig.cycleMultiplier(cycleOf(attacker.player))
		if scale > 1 then
			hit = table.clone(hit)
			hit.damage = math.max(1, math.floor(hit.damage / scale))
		end
	elseif victim.player and not attacker.player then
		local scale = StoryConfig.cycleMultiplier(cycleOf(victim.player))
		if scale > 1 then
			hit = table.clone(hit)
			hit.damage *= scale
		end
	end
	if threatScale and victim.player and not attacker.player then
		local scale = threatScale(attacker, victim)
		if scale ~= 1 then
			hit = table.clone(hit)
			hit.damage *= scale
		end
	end
	local kind=victim.model:GetAttribute("OZ_Hostile")
	if kind then
		hit=table.clone(hit)
		local state=victim.model:GetAttribute("OZ_AI")
		if victim.model:GetAttribute("OZ_Armor") then hit.poise=0 end
		if kind=="tally_guard" and state~="Stagger" and state~="Recovery" then
			if Hitbox.isFacing(victim.root,attacker.root.Position,125) then
				hit.damage*=if heavy then 0.8 else 0.32
			else hit.poise*=1.6 end
		elseif kind=="brass_scarab" then
			hit.damage*=if state=="Recovery" then (if heavy then 1.85 else 1.25) else 0.65
		elseif (kind=="bone_vulture" or kind=="mirage_wisp") and state=="Recovery" then hit.damage*=1.3 end
		if active(victim,"OZ_SaltWard") then
			hit.damage*=0.5
			if heavy or hit.poise>=30 then victim.model:SetAttribute("OZ_SaltWard",nil) end
		end
	end
	local initial = victim.humanoid.Health
	local function credit()
		local owner, stats = attacker.player, attacker.derived
		if owner and stats and not victim.player then
			MasteryService.record(victim.model, victim.humanoid, owner, stats.weaponClass, initial - victim.humanoid.Health)
		end
	end
	local where = position or (victim.root.Position + Vector3.new(0, 1, 0))
	local now = os.clock()
	if attacker.machine then
		attacker.machine.lastCombat = now
	end
	
	for _, listener in damagedListeners do
		task.spawn(listener, victim, attacker)
	end
	if victim.receive then
		victim.receive(attacker, hit, heavy, where)
		credit()
		return
	end
	local m = victim.machine
	if not m then
		return
	end

	local player = victim.player
	local ping = if player then player:GetNetworkPing() else 0
	local facing = Hitbox.isFacing(victim.root, attacker.root.Position, Config.Block.arc)
	local shield = victim.shield and victim.model:FindFirstChild("OzShield") ~= nil
	local outcome, damage = SM.resolveHit(m, hit, now, facing, ping, shield)
	if outcome=="Blocked" or outcome=="Parried" then
		if victim.player and not attacker.player then CombatService.contribute(attacker,victim.player,hit.damage*0.7) end
		victim.model:SetAttribute("OZ_Counter",now+1.4)
		if outcome=="Parried" then victim.model:SetAttribute("OZ_Oath",now+1.4) end
	end
	if damage>0 then
		if active(victim,"OZ_Verse") and hit.magic and hit.projectile and not heavy and not attacker.model:GetAttribute("OZ_BossState") then
			victim.model:SetAttribute("OZ_Verse",nil)
			CombatService.dealDamage(victim,attacker,{damage=damage*0.45,magic=true,guard=0,poise=5,unblockable=false,unparryable=true},false)
			damage*=0.4
		elseif active(victim,"OZ_Bell") then
			victim.model:SetAttribute("OZ_Bell",nil)
			damage*=0.35
		elseif active(victim,"OZ_Ward") then
			local caster=game:GetService("Players"):GetPlayerByUserId(victim.model:GetAttribute("OZ_Warder") or 0)
			if caster and victim.player and caster~=victim.player and table.find(CombatService.allies(victim.player),caster)
				and caster:GetAttribute("OZ_SlotEpoch")==victim.model:GetAttribute("OZ_WardEpoch") then
				CombatService.contribute(attacker,caster,damage*0.65)
			end
			damage*=0.7
		end
	end
	damage = Formulas.mitigate(damage, if hit.magic and victim.derived then victim.derived.resistance else victim.defense)

	if damage > 0 then
		if attacker.player and not victim.player then CombatService.contribute(victim,attacker.player,math.min(initial,damage)) end
		victim.humanoid:TakeDamage(damage)
		credit()
	end
	victim.dirty = true

	if outcome == "Evaded" then
		emit("Evade", where, attacker.model, victim.model)
	elseif outcome == "Parried" then
		emit("Parry", where, attacker.model, victim.model)
		local callback = attacker.onParried
		if callback then
			callback(victim)
		elseif attacker.machine then
			SM.stagger(attacker.machine, now, Config.Parry.attackerStagger)
		end
	elseif outcome == "Blocked" then
		emit("Block", where, attacker.model, victim.model, damage)
	elseif outcome == "GuardBroken" then
		emit("GuardBreak", where, attacker.model, victim.model, damage)
	elseif outcome == "Hit" or outcome == "Staggered" then
		emit("Hit", where, attacker.model, victim.model, damage, heavy,sourceAction)
		if outcome == "Staggered" then
			emit("Stagger", where + Vector3.new(0, 1.5, 0), attacker.model, victim.model)
		end
	end
end

local function committedHit(c: Combatant, other: Combatant, hit: SM.HitInfo, heavy: boolean, point: Vector3, action: string)
	local stats = c.derived
	local tag="OZ_Mark"..tostring(if c.player then c.player.UserId else 0)
	if active(other,tag) and other.root.CFrame.LookVector:Dot(c.root.Position-other.root.Position)<0 then
		hit=table.clone(hit)
		hit.damage*=1.45
		other.model:SetAttribute(tag,nil)
	end
	if stats and action ~= "Rebuke" and action ~= "Riposte" and other.model:GetAttribute("OZ_BossState") ~= "Staggered"
		and math.random() < stats.critChance then
		hit = table.clone(hit)
		hit.damage = math.floor(hit.damage * stats.critMultiplier)
	end
	CombatService.dealDamage(c, other, hit, heavy, point,action)
end

-- Server-owned projectile collision. Aim follows the character (lock-on turns it); never accept a target ID.
local function shoot(c: Combatant, family: string, hit: SM.HitInfo, action: string, options:any?)
	local opt=options or {}
	local scope=c.model:GetAttribute("OZ_Encounter")
	local weapon=c.model:GetAttribute("OZ_WeaponUid")
	local start = opt.origin or c.root.Position + Vector3.new(0, 0.55, 0)
	local forward = c.root.CFrame.LookVector
	local dir, best = forward, 0.965
	local limit = opt.range or 85
	local ignore = CombatService.allModels()
	for _, other in combatants do
		if other.player or other.humanoid.Health <= 0 or not CombatService.canDamage(c, other) then continue end
		local delta = other.root.Position - start
		if delta.Magnitude < 0.1 or delta.Magnitude > limit then continue end
		-- Facing is horizontal even when the lock is on a balcony or a large boss.
		local flat = Vector3.new(delta.X,0,delta.Z)
		if flat.Magnitude<.1 or math.abs(delta.Y)>flat.Magnitude*.85+2 then continue end
		local dot = forward:Dot(flat.Unit) - delta.Magnitude*.00004
		if dot > best and Hitbox.hasLineOfSight(start, other.root.Position, ignore) then
			best, dir = dot, delta.Unit
		end
	end
	dir=opt.dir or dir
	hit.projectile=true
	local speed = opt.speed or 108
	local bolt = Instance.new("Part")
	bolt.Name = "OzShot"
	bolt.Size = if family == "Bow" then Vector3.new(0.09,0.09,2.5) else Vector3.new(0.38,0.38,1.4)
	bolt.Color = if family == "Staff" then Color3.fromRGB(110,214,255) else Color3.fromRGB(255,176,70)
	bolt.Material = Enum.Material.Neon
	bolt.Anchored, bolt.CanCollide, bolt.CanQuery, bolt.CanTouch = true, false, false, false
	bolt.CFrame = CFrame.lookAt(start, start + dir)
	bolt.CastShadow = false
	bolt:SetAttribute("Family",family)
	bolt:SetAttribute("OZ_Encounter",scope)
	bolt:SetAttribute("Power",opt.heavy==true)
	bolt:SetAttribute("FlightSpeed",speed)
	bolt:SetAttribute("Distance",limit)
	bolt:SetAttribute("Launch",workspace:GetServerTimeNow())
	bolt.Transparency = 1
	bolt.Parent = workspace
	local traveled = 0
	local conn: RBXScriptConnection
	local function stop()
		conn:Disconnect()
		bolt:Destroy()
	end
	conn = RunService.Heartbeat:Connect(function(dt)
		if c.model:GetAttribute("OZ_Encounter")~=scope or weapon~=c.model:GetAttribute("OZ_WeaponUid") or not bolt.Parent or combatants[c.model] ~= c or c.humanoid.Health <= 0 then stop() return end
		local from = start + dir * traveled
		local distance = math.min(limit - traveled, dt * speed)
		local target: Combatant? = nil
		local nearest = distance
		for _, other in combatants do
			if other.player or other.humanoid.Health <= 0 or not CombatService.canDamage(c, other) then continue end
			if other==opt.skip or (opt.seen and opt.seen[other]) then continue end
			local delta = other.root.Position - from
			if other.onProjectile and delta.Magnitude<20 and delta.Magnitude>7 and delta.Unit:Dot(dir)>0.975
				and Hitbox.hasLineOfSight(from,other.root.Position,ignore) then other.onProjectile(dir) end
			local t = math.clamp(delta:Dot(dir), 0, nearest)
			local radius = math.clamp(other.root.Size.Magnitude * 0.5, 2.2, 6)
			if (delta - dir * t).Magnitude <= radius then target, nearest = other, t end
		end
		local point = from + dir * nearest
		local exclude = CombatService.allModels()
		if not Hitbox.hasLineOfSight(from, point, exclude) then stop() return end
		if target then
			stop()
			if Hitbox.hasLineOfSight(from, target.root.Position, exclude) then
				if opt.seen then opt.seen[target]=true end
				committedHit(c, target, hit, opt.heavy==true, point, action)
				if opt.contact then opt.contact(target,point,dir) end
			end
			return
		end
		traveled += distance
		if traveled >= limit then stop() end
	end)
end

-- Short steps use a character-width sweep and require a safe landing.
local function shift(c:Combatant,delta:Vector3)
	local params=RaycastParams.new()
	params.FilterDescendantsInstances={c.model}
	params.RespectCanCollide=true
	if workspace:Blockcast(c.root.CFrame,Vector3.new(2,3,2),delta,params) then return end
	if not workspace:Raycast(c.root.Position+delta,Vector3.new(0,-5,0),params) then return end
	if c.player then Guard.burst(c.player,0.6) end
	if c.model:GetAttribute("OZ_Hostile") then c.root.CFrame+=delta else c.model:PivotTo(c.model:GetPivot()+delta) end
end

local function cast(player:Player,p:any):Types.RequestResult
	local c=byPlayer[player]
	local data=DataService.peek(player)
	if not c or not data or not c.machine or not c.derived or combatants[c.model]~=c or c.humanoid.Health<=0
		or player:GetAttribute("OZ_Cue") or player:GetAttribute("OZ_Resting") or active(c,"OZ_SafeUntil") then return {ok=false,error="Unavailable"} end
	local m,stats=c.machine,c.derived
	local now=os.clock()
	local skill=Skills.get(stats.weaponClass,p.weapon,p.index)
	if not skill or data.Equipment.MainHand~=p.uid or not Mastery.allowed(data,p.weapon,p.index)
		or not stats.weaponMet then return {ok=false,error="Locked"} end
	local id=skill.id
	local counter=id=="counter" or id=="oath"
	local gate=if id=="counter" then "OZ_Counter" else "OZ_Oath"
	if counter and not active(c,gate) then return {ok=false,error="Time a guard first"} end
	if m.state~="Idle" and not (counter and m.state=="Blocking" and m.action~="Stun") then return {ok=false,error="Busy"} end
	local cd="OZ_CD_"..id
	local clock=workspace:GetServerTimeNow()
	local mana=player:GetAttribute("OZ_Mana") or 0
	local cost=math.round(skill.mana*stats.manaRate)
	if (c.model:GetAttribute(cd) or 0)>clock or m.stamina<skill.stamina or mana<cost or not Guard.admit(player,m,"Art",now) then
		return {ok=false,error="Not ready"}
	end
	if counter then
		c.model:SetAttribute("OZ_Oath",nil)
		c.model:SetAttribute("OZ_Counter",nil)
		m.rebukeUntil=0
	end
	m.buffer=nil
	m.stamina-=skill.stamina
	m.lastSpend,m.lastCombat,m.startup=now,now,skill.wind
	player:SetAttribute("OZ_Mana",mana-cost)
	c.model:SetAttribute(cd,clock+skill.cooldown)
	SM.enter(m,"Casting",now,skill.wind+(skill.hits-1)*skill.gap+0.15+skill.recovery,id)
	local seq=m.seq
	local frame=c.root.CFrame
	local front,right=frame.LookVector,frame.RightVector
	local center=frame.Position
	local fixed=id=="flight" or id=="field" or id=="ember" or id=="eclipse"
	if fixed then
		local best=0.85
		center+=front*13
		local ignore=CombatService.allModels()
		for _,other in combatants do
			local delta=other.root.Position-frame.Position
			if other.player or other.humanoid.Health<=0 or delta.Magnitude>48 or delta.Magnitude<0.1 or not CombatService.canDamage(c,other) then continue end
			local dot=front:Dot(delta.Unit)
			if dot>best and Hitbox.hasLineOfSight(frame.Position,other.root.Position,ignore) then best,center=dot,other.root.Position end
		end
	end
	emit("Telegraph",center,c.model,nil,skill.wind)
	local function valid():boolean
		return combatants[c.model]==c and byPlayer[player]==c and m.seq==seq and c.humanoid.Health>0
			and data.Equipment.MainHand==p.uid and not player:GetAttribute("OZ_Resting")
	end
	local connected=false
	local function pulse(beat:number)
		if not valid() then return end
		if id=="vigil" and beat==2 and not connected then return end
		if id=="eye" and (frame.Position-c.root.Position).Magnitude>0.8 then SM.enter(m,"Idle",os.clock()) return end
		if id=="brace" and (c.root.Position-frame.Position).Magnitude>1 then return end
		if id=="needle" or id=="orbit" then shift(c,right*3)
		elseif id=="retreat" or id=="feint" then shift(c,-front*3)
		elseif id=="road" then shift(c,front*1.4)
		elseif id=="counter" or id=="burden" or id=="ravager" then shift(c,front*3) end
		local origin=if fixed then center else c.root.Position
		local ignore=CombatService.allModels()
		if fixed and not Hitbox.hasLineOfSight(c.root.Position,origin,ignore) then return end
		emit("Swing",origin,c.model,nil,nil,skill.poise>=35)
		if id=="verse" or id=="bell" then
			c.model:SetAttribute(if id=="verse" then "OZ_Verse" else "OZ_Bell",os.clock()+2)
			return
		end
		if id=="ward" or id=="phoenix" or id=="shelter" or id=="ring" or id=="mirror" then
			for _,ally in CombatService.allies(player) do
				local friend=byPlayer[ally]
				if not friend or friend.humanoid.Health<=0 or (friend.root.Position-origin).Magnitude>skill.range then continue end
				if friend~=c and not Hitbox.hasLineOfSight(origin,friend.root.Position,ignore) then continue end
				if id=="phoenix" then
					support(player,friend,math.min(friend.humanoid.MaxHealth-friend.humanoid.Health,friend.humanoid.MaxHealth*0.18))
					friend.humanoid.Health=math.min(friend.humanoid.MaxHealth,friend.humanoid.Health+friend.humanoid.MaxHealth*0.18)
				elseif id=="mirror" then ally:SetAttribute("OZ_InputLagUntil",nil)
				else friend.model:SetAttribute("OZ_Warder",player.UserId)
					friend.model:SetAttribute("OZ_WardEpoch",player:GetAttribute("OZ_SlotEpoch"))
					friend.model:SetAttribute("OZ_Ward",os.clock()+(if id=="ward" then 5 else 3)) end
				emit("Block",friend.root.Position,c.model,friend.model)
			end
			if skill.damage==0 then return end
		end
		local magic=skill.mana>0 and id~="censer" and id~="shelter"
		local power=if magic then stats.magicMultiplier else stats.damageMultiplier
		local falloff=if id=="toll" then 1-0.23*(beat-1) else 1
		local hit:SM.HitInfo={damage=math.round(skill.damage*power*falloff),poise=skill.poise*falloff,guard=skill.poise*0.65,
			magic=magic,unblockable=false,unparryable=false}
		local seen={}
		local function fan(at:Vector3,direction:Vector3,n:number,spread:number,scale:number,skip:Combatant?,distance:number)
			local sub=table.clone(hit)
			sub.damage=math.round(hit.damage*scale)
			for i=1,n do
				local angle=(i-(n+1)/2)*spread
				shoot(c,stats.weaponClass,sub,id,{origin=at,dir=CFrame.Angles(0,angle,0):VectorToWorldSpace(direction),seen=seen,skip=skip,range=distance})
			end
		end
		if id=="split" then fan(origin,front,3,0.19,1,nil,70) return end
		if id=="eclipse" then fan(origin,front,8,math.pi/4,1,nil,15) return end
		if skill.range>=70 then
			shoot(c,stats.weaponClass,hit,id,{range=skill.range,contact=function(other:Combatant,point:Vector3,dir:Vector3)
				if id=="prism" then fan(point,dir,3,0.48,0.55,other,22)
				elseif id=="pin" and not other.model:GetAttribute("OZ_BossState") then
					local h=other.humanoid
					other.model:SetAttribute("OZ_Pinned",os.clock()+2)
					local speed=h.WalkSpeed
					h.WalkSpeed=speed*0.6
					task.delay(2,function() if h.Parent and math.abs(h.WalkSpeed-speed*0.6)<0.01 then h.WalkSpeed=speed end end)
				end
			end})
			return
		end
		if id=="moon" then fan(origin,front,5,0.26,0.35,nil,14) end
		local arc=if id=="monument" and beat==2 then 360 elseif id=="vigil" and beat==2 then 56 else skill.arc
		local count=0
		for _,other in combatants do
			if other.player or other.humanoid.Health<=0 or not CombatService.canDamage(c,other) then continue end
			local delta=other.root.Position-origin
			if delta.Magnitude>skill.range or (arc<360 and delta.Magnitude>0 and front:Dot(delta.Unit)<math.cos(math.rad(arc/2))) then continue end
			if not Hitbox.hasLineOfSight(origin,other.root.Position,ignore) then continue end
			committedHit(c,other,hit,skill.poise>=35,other.root.Position,id)
			if not valid() then return end
			connected=true
			if id=="mark" then other.model:SetAttribute("OZ_Mark"..player.UserId,os.clock()+8)
			elseif id=="censer" then
				CombatService.dealDamage(c,other,{damage=8*stats.magicMultiplier,magic=true,guard=0,poise=0,unblockable=false,unparryable=true},false)
			elseif not other.model:GetAttribute("OZ_BossState") and delta.Magnitude>0.1 then
				if (id=="recall" or id=="hook") and beat==1 then shift(other,-delta.Unit*math.min(2,delta.Magnitude/2))
				elseif id=="spin" then shift(other,delta.Unit*2) end
			end
			count+=1
			if count>=skill.cap then break end
		end
		if id=="pivot" or id=="ravager" then shift(c,-right*2) end
	end
	for i=1,skill.hits do task.delay(skill.wind+(i-1)*skill.gap,pulse,i) end
	return {ok=true}
end

local function resolveSwing(c: Combatant, m: SM.Machine, now: number, dt: number)
	if m.swingId ~= c.swingId then
		c.swingId = m.swingId
		c.sweptTo = 0
		table.clear(c.hits)
	end
	local alpha = SM.activeAlpha(m, now, dt)
	local action = m.action
	if not alpha or alpha <= 0 or not action or c.sweptTo >= 1 then
		return
	end
	local stats = c.derived
	local family = if stats then stats.weaponClass else "Blade"
	local attack = Config.attack(family,action)
	if stats and action == m.art and c.sweptTo == 0 and stats.artMana > 0 and c.player then
		local mana = c.player:GetAttribute("OZ_Mana") or 0
		if mana < stats.artMana then c.sweptTo = 1 return end
		c.player:SetAttribute("OZ_Mana",mana-stats.artMana)
	end
	local range = Config.shotRange(family,action)
	if range and stats then
		-- Consume the entire active window before spawning: one shot, never a second melee hit.
		c.sweptTo = 1
		local art = action == m.art
		local scale = if family=="Bow" then stats.damageMultiplier else stats.magicMultiplier
		local power = if art then 29 else Config.damage(m.motion)*.76
		local speed = if family=="Bow" then 124 elseif family=="Staff" then 96 else 78
		Bridge.replicateHit({kind="Swing",action=action,position=c.root.Position,attacker=c.model,heavy=attack.heavy},c.player)
		shoot(c,family,{
			damage=math.max(1,math.floor(power*scale)),
			poise=(if art then 15 else attack.poise*.56)*c.impact,
			guard=if art then 10 else attack.guard*.7,
			magic=family~="Bow",unblockable=false,unparryable=false,
		},action,{range=range,speed=speed*(if attack.heavy then 1.18 else 1),heavy=attack.heavy})
		return
	end
	-- Other players hear the cut when the blade starts moving. A cancelled
	-- windup stays silent and the owner already plays the predicted swing.
	if c.sweptTo == 0 and alpha > 0 then
		Bridge.replicateHit({ kind = "Swing", action = action, position = c.root.Position,
			attacker = c.model, heavy = attack.heavy }, c.player)
	end

	local targets: { Model } = {}
	local rivals: { Combatant } = {}
	for model, other in combatants do
		if other ~= c and not c.hits[model] and other.humanoid.Health > 0 and CombatService.canDamage(c, other) then
			if other.player then
				table.insert(rivals, other)
			else
				table.insert(targets, model)
			end
		end
	end
	local from = c.sweptTo
	local found = Hitbox.sweep(c.root, attack, c.reach, from, alpha, targets)
	c.sweptTo = alpha

	local hit: SM.HitInfo = {
		damage = math.max(1, math.floor(Config.damage(m.motion) * c.damageMultiplier)),
		poise = attack.poise * c.impact,
		guard = attack.guard * c.impact,
		unblockable = false,
		unparryable = false,
	}

	if stats and stats.weaponClass == "Mace" and action == m.art then
		hit.damage = math.floor(hit.damage * 0.8 + 12 * stats.magicMultiplier)
	end
	local ignore = CombatService.allModels()
	for model, part in found do
		local other = combatants[model]
		if not other then
			continue
		end
		-- Distance sanity: the touched part must be plausibly within weapon range.
		local gap = (part.Position - c.root.Position).Magnitude - part.Size.Magnitude / 2
		if gap > c.reach + attack.reachBonus + 2 then
			continue
		end
		if not Hitbox.hasLineOfSight(c.root.Position, part.Position, ignore) then
			continue
		end
		c.hits[model] = true
		local contact = part.Position:Lerp(c.root.Position, math.min(0.5, 1.5 / math.max(1, (part.Position - c.root.Position).Magnitude)))
		committedHit(c, other, hit, attack.heavy, contact, action)
		if not SM.isAttacking(m) then
			return -- interrupted by a parry
		end
	end

	-- PvP is lag compensated: test against where the target was on the attacker's screen.
	local player = c.player
	if not player or #rivals == 0 then
		return
	end
	local when = LagCompensation.rewindTime(now, player:GetNetworkPing())
	local look = c.root.CFrame.LookVector
	local flat = math.max(1e-3, math.sqrt(look.X * look.X + look.Z * look.Z))
	for _, other in rivals do
		local x, y, z = LagCompensation.sample(other.history, when)
		if not x or not y or not z then
			continue
		end
		local origin = c.root.Position
		if math.abs(y - origin.Y) <= 7 and LagCompensation.inSwing(x - origin.X, z - origin.Z, look.X / flat, look.Z / flat,
			c.reach + attack.reachBonus, attack.yawFrom, attack.yawTo, from, alpha)
			and Hitbox.hasLineOfSight(origin, other.root.Position, ignore) then
			c.hits[other.model] = true
			CombatService.dealDamage(c, other, hit, attack.heavy, Vector3.new(x, y + 1, z))
			if not SM.isAttacking(m) then
				return
			end
		end
	end
end

local function sync(c: Combatant, m: SM.Machine, now: number)
	local player = c.player
	if not player then
		return
	end
	local health = math.ceil(c.humanoid.Health)
	local snapshot = `{math.floor(m.stamina)}:{math.floor(m.poise)}:{health}:{m.maxStamina}`
	if not c.dirty and (snapshot == c.snapshot or now - c.lastSync < 0.1) then
		return
	end
	Bridge.syncState(player, {
		state = m.state, action = m.action, duration = m.duration, stamina = m.stamina, maxStamina = m.maxStamina, poise = m.poise,
		health = c.humanoid.Health, maxHealth = c.humanoid.MaxHealth, ack = c.ack,
		riposte = math.max(0, m.rebukeUntil - now), rejected = c.rejected,
	})
	c.dirty, c.rejected, c.lastSync, c.snapshot = false, false, now, snapshot
end

local function step(dt: number)
	local now = os.clock()
	for model, c in combatants do
		if not model:IsDescendantOf(workspace) then
			combatants[model] = nil
			continue
		end
		local m = c.machine
		if not m then
			continue
		end
		if m.state=="Casting" and m.action=="eye" and c.humanoid.MoveDirection.Magnitude>0.15 then SM.enter(m,"Idle",now) end
		local velocity = c.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		if SM.step(m, now, dt, velocity.Magnitude > 2) then
			c.rejected = true
			c.dirty = true
		end
		if c.player then
			local p = c.root.Position
			LagCompensation.push(c.history, now, p.X, p.Y, p.Z)
			resolveSwing(c, m, now, dt)
		end
		sync(c, m, now)
	end
end

-- Remotes are created here; player lifecycle and intent intake live in CharacterService.
function CombatService.Init()
	Bridge.Init()
end

function CombatService.Start()
	Bridge.handle("Cast",cast)
	janitor:Add(RunService.Heartbeat:Connect(step))
end

function CombatService.sync(c: Combatant)
	local m = c.machine
	if m then
		sync(c, m, os.clock())
	end
end

function CombatService.Destroy()
	janitor:Cleanup()
	table.clear(combatants)
	table.clear(byPlayer)
	table.clear(defeatedListeners)
	table.clear(damagedListeners)
	threatScale = nil
end

return CombatService
