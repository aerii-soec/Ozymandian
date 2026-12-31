--!strict
--[[
	CombatStateMachine.luau
	Pure deterministic player combat state machine for Ozymandian M0 (T-02).
	Signature: stepPlayer(state, inputs, dt, moveWorldDir) -> () (mutates state table deterministically)
	Zero UI, zero RemoteEvents, zero persistence, zero irreversible side effects.
]]

local CombatConfig = require(script.Parent.Parent.Config.CombatConfig)
local CombatTypes = require(script.Parent.CombatTypes)

export type PlayerSimState = CombatTypes.PlayerSimState
export type PlayerInputs = CombatTypes.PlayerInputs
export type WeaponId = CombatTypes.WeaponId
export type AttackKind = CombatTypes.AttackKind

local CombatStateMachine = {}

local VALID_STATES: { [string]: boolean } = {
	Free = true,
	AtkStart = true,
	AtkActive = true,
	AtkRec = true,
	Block = true,
	BlockStun = true,
	Dodge = true,
	Drink = true,
	Interact = true,
	Stagger = true,
	Downed = true,
	Dead = true,
}

local function safeHorizontal(v: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	local mag = flat.Magnitude
	if mag > 1e-4 and mag == mag and mag < math.huge then
		return flat / mag
	end
	return fallback
end

local function getAttackDef(weaponId: WeaponId, atkKind: string)
	local weapon = CombatConfig.Weapons[weaponId] or CombatConfig.Weapons.Sword
	return weapon.Attacks[atkKind] or weapon.Attacks.Light1
end

local function spendStamina(state: PlayerSimState, cost: number): boolean
	if state.Stamina <= 0 then
		return false
	end
	state.Stamina = math.max(0, state.Stamina - cost)
	state.StamDelay = CombatConfig.Stats.StaminaRegenDelaySec
	return true
end

local function canAffordAction(state: PlayerSimState): boolean
	-- Stamina and Defence.md: "An action needs more than 0 stamina. It may empty the bar; the value never goes below 0."
	return state.Stamina > 0
end

-- Stamina and Defence.md: regenerates after the delay; never during attacks or dodges
local function regenStamina(state: PlayerSimState, ratePerSec: number, dt: number)
	if state.StamDelay <= 0 then
		state.Stamina = math.min(state.MaxStamina, state.Stamina + ratePerSec * dt)
	end
end

local function clearBuffer(state: PlayerSimState)
	state.BufAction = ""
	state.BufTimer = 0
end

local function enterAttack(state: PlayerSimState, kind: AttackKind, atkSeqIncrement: boolean)
	local def = getAttackDef(state.Weapon, kind)
	state.State = "AtkStart"
	state.StateTimer = 0
	state.StateDur = def.Startup
	state.AtkKind = kind
	state.Sprinting = false
	if atkSeqIncrement then
		state.AtkSeq += 1
	end
	if kind == "Light1" then
		state.ComboStep = 1
	elseif kind == "Light2" then
		state.ComboStep = 2
	elseif kind == "Light3" then
		state.ComboStep = 3
	else
		state.ComboStep = 0
	end
	state.ComboReset = CombatConfig.Combat.ComboResetAfterFreeSec
	-- Lock facing to accepted aim/facing at attack start (Lock-on.md: camera movement cannot widen arc mid-swing)
	if state.AimDir.Magnitude > 1e-4 then
		state.Facing = safeHorizontal(state.AimDir, state.Facing)
	end
end

local function nextLightKind(state: PlayerSimState): AttackKind
	local weapon = CombatConfig.Weapons[state.Weapon] or CombatConfig.Weapons.Sword
	if state.ComboStep == 1 and weapon.Attacks.Light2 then
		return "Light2"
	elseif state.ComboStep == 2 and weapon.Attacks.Light3 then
		return "Light3"
	end
	return "Light1"
end

local function enterDodge(state: PlayerSimState, moveWorldDir: Vector3)
	state.State = "Dodge"
	state.StateTimer = 0
	state.StateDur = CombatConfig.Combat.DodgeDurationSec
	state.AtkKind = ""
	state.Sprinting = false
	if moveWorldDir.Magnitude > 1e-4 then
		state.DodgeDir = safeHorizontal(moveWorldDir, state.Facing)
	else
		-- Stamina and Defence.md: "no input means a backstep"
		state.DodgeDir = -safeHorizontal(state.Facing, Vector3.new(0, 0, -1))
	end
end

local function tryConsumeAction(state: PlayerSimState, action: string, inputs: PlayerInputs, moveWorldDir: Vector3): boolean
	if action == "Dodge" then
		if canAffordAction(state) and spendStamina(state, CombatConfig.StaminaCost.Dodge) then
			enterDodge(state, moveWorldDir)
			return true
		end
		return false
	elseif action == "Light" then
		if canAffordAction(state) and spendStamina(state, CombatConfig.StaminaCost.Light) then
			local kind = nextLightKind(state)
			enterAttack(state, kind, true)
			return true
		end
		return false
	elseif action == "Heavy" then
		-- Rebuke check: within 0.35s of a blocked hit while in Block or BlockStun
		if (state.State == "Block" or state.State == "BlockStun") and state.LastBlkHit <= CombatConfig.Combat.RebukeWindowSec then
			if canAffordAction(state) and spendStamina(state, CombatConfig.StaminaCost.Rebuke) then
				enterAttack(state, "Rebuke", true)
				return true
			end
			return false
		end
		if canAffordAction(state) and spendStamina(state, CombatConfig.StaminaCost.Heavy) then
			enterAttack(state, "Heavy", true)
			return true
		end
		return false
	end
	return false
end

function CombatStateMachine.isInCombat(state: PlayerSimState): boolean
	return state.TargetedBy > 0 or state.LastCombat > 0
end

function CombatStateMachine.isDodgeInvulnerable(state: PlayerSimState): boolean
	if state.State ~= "Dodge" then
		return false
	end
	return state.StateTimer >= CombatConfig.Combat.DodgeIFrameStartSec
		and state.StateTimer <= CombatConfig.Combat.DodgeIFrameEndSec
end

function CombatStateMachine.applyAuthoritativeHit(
	state: PlayerSimState,
	rawDamage: number,
	guardCost: number,
	attackerPos: Vector3,
	playerPos: Vector3,
	unblockable: boolean,
	isMultiplayerSession: boolean
): { Outcome: string, DamageDealt: number, StaminaSpent: number }
	if state.State == "Dead" or state.State == "Downed" then
		return { Outcome = "Ignored", DamageDealt = 0, StaminaSpent = 0 }
	end

	-- Dodge invulnerability window [0.10, 0.40]
	if CombatStateMachine.isDodgeInvulnerable(state) then
		return { Outcome = "Dodged", DamageDealt = 0, StaminaSpent = 0 }
	end

	-- Check front 120 deg Block (not during BlockStun? Spec: Block covers front 120 deg; guard break interrupts)
	local blocked = false
	if not unblockable and (state.State == "Block" or state.State == "BlockStun") and state.BlockRaised >= CombatConfig.Combat.BlockRaiseTimeSec then
		local toAttacker = safeHorizontal(attackerPos - playerPos, state.Facing)
		local facing = safeHorizontal(state.Facing, Vector3.new(0, 0, -1))
		local dot = math.clamp(facing:Dot(toAttacker), -1, 1)
		local angleDeg = math.deg(math.acos(dot))
		if angleDeg <= CombatConfig.Combat.BlockArcDeg * 0.5 then
			blocked = true
		end
	end

	local finalDamage = rawDamage
	local stamSpent = 0
	local guardBroken = false

	if blocked then
		local reduction = if state.ShieldEquipped
			then CombatConfig.Combat.ShieldDamageReduction
			else CombatConfig.Combat.WeaponBlockDamageReduction
		local costMult = if state.ShieldEquipped then 1.0 else CombatConfig.Combat.WeaponBlockStaminaMultiplier
		finalDamage = math.max(1, math.floor(rawDamage * (1.0 - reduction)))
		local totalGuardCost = guardCost * costMult
		stamSpent = math.min(state.Stamina, totalGuardCost)
		state.Stamina = math.max(0, state.Stamina - totalGuardCost)
		state.StamDelay = CombatConfig.Stats.StaminaRegenDelaySec
		if state.Stamina <= 0 then
			guardBroken = true
		else
			state.State = "BlockStun"
			state.StateTimer = 0
			state.StateDur = CombatConfig.Combat.BlockStunDurationSec
			state.LastBlkHit = 0
			state.AtkKind = ""
		end
	end

	state.HP = math.max(0, state.HP - finalDamage)
	state.LastCombat = CombatConfig.Simulation.OutOfCombatDelaySec

	-- Same-step priority: Dead > Downed > Stagger > Player input
	if state.HP <= 0 then
		clearBuffer(state)
		state.AtkKind = ""
		state.Sprinting = false
		state.AnimVer += 1
		if isMultiplayerSession then
			state.State = "Downed"
			state.StateTimer = 0
			state.DownCount += 1
			local bleedTable = CombatConfig.Combat.DownedBleedOutSec
			local idx = math.min(state.DownCount, #bleedTable)
			state.StateDur = bleedTable[idx]
			return { Outcome = "Downed", DamageDealt = finalDamage, StaminaSpent = stamSpent }
		else
			state.State = "Dead"
			state.StateTimer = 0
			state.StateDur = 3.0
			return { Outcome = "Dead", DamageDealt = finalDamage, StaminaSpent = stamSpent }
		end
	end

	if guardBroken then
		clearBuffer(state)
		state.AtkKind = ""
		state.Sprinting = false
		state.State = "Stagger"
		state.StateTimer = 0
		state.StateDur = CombatConfig.Combat.GuardBreakStaggerDurationSec
		state.AnimVer += 1
		return { Outcome = "GuardBreak", DamageDealt = finalDamage, StaminaSpent = stamSpent }
	end

	if blocked then
		return { Outcome = "Blocked", DamageDealt = finalDamage, StaminaSpent = stamSpent }
	end

	if finalDamage >= CombatConfig.Combat.StaggerDamageThreshold then
		clearBuffer(state)
		state.AtkKind = ""
		state.Sprinting = false
		state.State = "Stagger"
		state.StateTimer = 0
		state.StateDur = CombatConfig.Combat.StaggerDurationSec
		state.AnimVer += 1
		return { Outcome = "Staggered", DamageDealt = finalDamage, StaminaSpent = 0 }
	end

	return { Outcome = "Hit", DamageDealt = finalDamage, StaminaSpent = 0 }
end

function CombatStateMachine.stepPlayer(
	state: PlayerSimState,
	inputs: PlayerInputs,
	dt: number,
	moveWorldDir: Vector3
)
	if dt <= 0 or dt ~= dt then
		return
	end

	-- Anti-stuck self-healing guard
	if not VALID_STATES[state.State] or state.StateTimer ~= state.StateTimer or state.StateTimer < 0 then
		state.State = "Free"
		state.StateTimer = 0
		state.StateDur = 0
		state.AtkKind = ""
		clearBuffer(state)
		state.AnimVer += 1
	end

	-- Clamp inputs & update edge triggers
	local lightJustPressed = inputs.LightDown and not state.PrevLight
	local heavyJustPressed = inputs.HeavyDown and not state.PrevHeavy
	local dodgeJustPressed = inputs.DodgeDown and not state.PrevDodge
	local drinkJustPressed = inputs.DrinkDown and not state.PrevDrink
	local interactJustPressed = inputs.InteractDown and not state.PrevInt

	state.PrevLight = inputs.LightDown
	state.PrevHeavy = inputs.HeavyDown
	state.PrevDodge = inputs.DodgeDown
	state.PrevDrink = inputs.DrinkDown
	state.PrevInt = inputs.InteractDown

	state.MoveIntent = Vector2.new(
		math.clamp(inputs.Move.X, -1, 1),
		math.clamp(inputs.Move.Y, -1, 1)
	)
	state.SprintIntent = inputs.SprintDown
	if inputs.AimDir.Magnitude > 1e-4 then
		state.AimDir = inputs.AimDir.Unit
	end

	-- Tick passive timers
	state.StateTimer += dt
	if state.LastCombat > 0 then
		state.LastCombat = math.max(0, state.LastCombat - dt)
	end
	if state.LastBlkHit < 10.0 then
		state.LastBlkHit += dt
	end
	if state.StamDelay > 0 then
		state.StamDelay = math.max(0, state.StamDelay - dt)
	end

	-- Input buffer lifetime & newest-press replacement (only while living and not Stagger/Downed/Dead)
	if state.BufTimer > 0 then
		state.BufTimer = math.max(0, state.BufTimer - dt)
		if state.BufTimer <= 0 then
			state.BufAction = ""
		end
	end

	if state.State ~= "Stagger" and state.State ~= "Downed" and state.State ~= "Dead" then
		if dodgeJustPressed then
			state.BufAction = "Dodge"
			state.BufTimer = CombatConfig.Combat.InputBufferLifetimeSec
		elseif heavyJustPressed then
			state.BufAction = "Heavy"
			state.BufTimer = CombatConfig.Combat.InputBufferLifetimeSec
		elseif lightJustPressed then
			state.BufAction = "Light"
			state.BufTimer = CombatConfig.Combat.InputBufferLifetimeSec
		end
	else
		clearBuffer(state)
	end

	-- Priority: Dead / Downed / Stagger
	if state.State == "Dead" then
		state.Sprinting = false
		return
	end

	if state.State == "Downed" then
		state.Sprinting = false
		if state.StateTimer >= state.StateDur then
			state.State = "Dead"
			state.StateTimer = 0
			state.StateDur = 3.0
			state.AnimVer += 1
		end
		return
	end

	if state.State == "Stagger" then
		state.Sprinting = false
		regenStamina(state, CombatConfig.Stats.StaminaRegenPerSec, dt)
		if state.StateTimer >= state.StateDur then
			state.State = "Free"
			state.StateTimer = 0
			state.StateDur = 0
		end
		return
	end

	-- State-specific transitions
	if state.State == "AtkStart" then
		-- Startup -> Dodge only in the first 0.10 s
		if state.BufAction == "Dodge" and state.StateTimer <= CombatConfig.Combat.StartupDodgeCancelWindowSec then
			if tryConsumeAction(state, "Dodge", inputs, moveWorldDir) then
				clearBuffer(state)
				return
			end
		end
		if state.StateTimer >= state.StateDur then
			local def = getAttackDef(state.Weapon, state.AtkKind)
			state.State = "AtkActive"
			state.StateTimer = 0
			state.StateDur = def.Active
		end
		return

	elseif state.State == "AtkActive" then
		if state.StateTimer >= state.StateDur then
			local def = getAttackDef(state.Weapon, state.AtkKind)
			state.State = "AtkRec"
			state.StateTimer = 0
			state.StateDur = def.Recovery
		end
		return

	elseif state.State == "AtkRec" then
		-- Last 40% of recovery allows next light attack or Dodge
		local cancelThreshold = state.StateDur * (1.0 - CombatConfig.Combat.RecoveryCancelFraction)
		if state.StateTimer >= cancelThreshold then
			if state.BufAction == "Dodge" or state.BufAction == "Light" then
				if tryConsumeAction(state, state.BufAction, inputs, moveWorldDir) then
					clearBuffer(state)
					return
				end
			end
		end
		if state.StateTimer >= state.StateDur then
			state.State = "Free"
			state.StateTimer = 0
			state.StateDur = 0
			state.AtkKind = ""
			state.ComboReset = CombatConfig.Combat.ComboResetAfterFreeSec
		else
			return
		end

	elseif state.State == "Dodge" then
		if state.StateTimer >= state.StateDur then
			state.State = "Free"
			state.StateTimer = 0
			state.StateDur = 0
		else
			return
		end

	elseif state.State == "BlockStun" then
		-- Rebuke from BlockStun
		if state.BufAction == "Heavy" and state.LastBlkHit <= CombatConfig.Combat.RebukeWindowSec then
			if tryConsumeAction(state, "Heavy", inputs, moveWorldDir) then
				clearBuffer(state)
				return
			end
		end
		if state.StateTimer >= state.StateDur then
			if inputs.BlockDown then
				state.State = "Block"
				state.StateTimer = 0
				state.StateDur = 0
			else
				state.State = "Free"
				state.StateTimer = 0
				state.StateDur = 0
				state.BlockRaised = 0
			end
		else
			return
		end

	elseif state.State == "Block" then
		state.BlockRaised += dt
		-- Dodge allowed out of block (P16)
		if state.BufAction == "Dodge" then
			if tryConsumeAction(state, "Dodge", inputs, moveWorldDir) then
				clearBuffer(state)
				state.BlockRaised = 0
				return
			end
		end
		-- Rebuke allowed from Block within 0.35s of blocked hit
		if state.BufAction == "Heavy" and state.LastBlkHit <= CombatConfig.Combat.RebukeWindowSec then
			if tryConsumeAction(state, "Heavy", inputs, moveWorldDir) then
				clearBuffer(state)
				state.BlockRaised = 0
				return
			end
		end
		-- Stamina regens at 20/s while holding block after 0.8s delay
		regenStamina(state, CombatConfig.Stats.StaminaRegenWhileBlockingPerSec, dt)
		if not inputs.BlockDown then
			state.State = "Free"
			state.StateTimer = 0
			state.StateDur = 0
			state.BlockRaised = 0
		else
			return
		end

	elseif state.State == "Drink" then
		-- Healing and charge apply at 0.70 s of 1.0 s
		regenStamina(state, CombatConfig.Stats.StaminaRegenPerSec, dt)
		if not state.DrinkHealed and state.StateTimer >= CombatConfig.Combat.DrinkApplySec then
			state.DrinkHealed = true
			if state.Waterskin > 0 then
				state.Waterskin -= 1
				local heal = math.floor(state.MaxHP * CombatConfig.Combat.DrinkHealFraction)
				state.HP = math.min(state.MaxHP, state.HP + heal)
			end
		end
		if state.StateTimer >= state.StateDur then
			state.State = "Free"
			state.StateTimer = 0
			state.StateDur = 0
			state.DrinkHealed = false
		else
			return
		end

	elseif state.State == "Interact" then
		regenStamina(state, CombatConfig.Stats.StaminaRegenPerSec, dt)
		if not inputs.InteractDown then
			state.State = "Free"
			state.StateTimer = 0
			state.StateDur = 0
			state.ReviveProg = 0
			state.ReviveTarget = 0
		else
			return
		end
	end

	-- Now in Free state
	if state.State == "Free" then
		-- Combo resets 0.4s after returning to Free
		if state.ComboStep > 0 then
			state.ComboReset = math.max(0, state.ComboReset - dt)
			if state.ComboReset <= 0 then
				state.ComboStep = 0
			end
		end

		-- Try buffered action first (Dodge > Heavy > Light)
		if state.BufAction ~= "" then
			if tryConsumeAction(state, state.BufAction, inputs, moveWorldDir) then
				clearBuffer(state)
				return
			end
		end

		-- Block hold
		if inputs.BlockDown then
			state.State = "Block"
			state.StateTimer = 0
			state.StateDur = 0
			state.BlockRaised = 0
			state.Sprinting = false
			return
		end

		-- Drink Waterskin
		if drinkJustPressed and state.Waterskin > 0 and state.HP < state.MaxHP then
			state.State = "Drink"
			state.StateTimer = 0
			state.StateDur = CombatConfig.Combat.DrinkDurationSec
			state.DrinkHealed = false
			state.Sprinting = false
			return
		end

		-- Interact / Revive hold
		if interactJustPressed or inputs.InteractDown then
			-- Server checks valid downed ally in 6 studs; simulation enters Interact while held when near or triggered
			if interactJustPressed then
				state.State = "Interact"
				state.StateTimer = 0
				state.StateDur = 0
				state.Sprinting = false
				return
			end
		end

		-- Sprinting in Free state
		local moving = state.MoveIntent.Magnitude > 0.1
		if inputs.SprintDown and moving and state.Stamina > 0 then
			state.Sprinting = true
			if CombatStateMachine.isInCombat(state) then
				state.Stamina = math.max(0, state.Stamina - CombatConfig.Stats.SprintCombatStaminaPerSec * dt)
				state.StamDelay = CombatConfig.Stats.StaminaRegenDelaySec
				if state.Stamina <= 0 then
					state.Sprinting = false
				end
			else
				-- Out-of-combat sprinting spends nothing, so it must not stall regeneration
				regenStamina(state, CombatConfig.Stats.StaminaRegenPerSec, dt)
			end
		else
			state.Sprinting = false
			regenStamina(state, CombatConfig.Stats.StaminaRegenPerSec, dt)
		end
	end
end

return CombatStateMachine
