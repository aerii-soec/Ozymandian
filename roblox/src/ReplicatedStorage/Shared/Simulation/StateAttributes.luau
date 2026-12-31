--!strict
--[[
	StateAttributes.luau
	Reads and writes the 40 predicted combat/movement attributes on a character's HumanoidRootPart.
	Strictly stays well below Roblox Server Authority's 64-attribute / 50-char / 1KB limits.
	NEVER stores simulation state in module-level Lua tables.
]]

local CombatConfig = require(script.Parent.Parent.Config.CombatConfig)
local CombatTypes = require(script.Parent.Parent.Combat.CombatTypes)

export type PlayerSimState = CombatTypes.PlayerSimState

local StateAttributes = {}

function StateAttributes.seedRoot(root: BasePart, weaponId: string?)
	local w = if weaponId == "Maul" then "Maul" else "Sword"
	local hasShield = CombatConfig.Weapons[w].HasShield
	root:SetAttribute("OzState", "Free")
	root:SetAttribute("OzStateTimer", 0)
	root:SetAttribute("OzStateDur", 0)
	root:SetAttribute("OzAtkKind", "")
	root:SetAttribute("OzWeapon", w)
	root:SetAttribute("OzComboStep", 0)
	root:SetAttribute("OzComboReset", 0)
	root:SetAttribute("OzAtkSeq", 0)
	root:SetAttribute("OzHitCount", 0)
	root:SetAttribute("OzStamina", CombatConfig.Stats.BaseMaxStamina)
	root:SetAttribute("OzMaxStamina", CombatConfig.Stats.BaseMaxStamina)
	root:SetAttribute("OzStamDelay", 0)
	root:SetAttribute("OzHP", CombatConfig.Stats.BaseMaxHP)
	root:SetAttribute("OzMaxHP", CombatConfig.Stats.BaseMaxHP)
	root:SetAttribute("OzBlockRaised", 0)
	root:SetAttribute("OzLastBlkHit", 10)
	root:SetAttribute("OzDodgeDir", Vector3.new(0, 0, -1))
	root:SetAttribute("OzFacing", Vector3.new(0, 0, -1))
	root:SetAttribute("OzAimDir", Vector3.new(0, 0, -1))
	root:SetAttribute("OzMoveIntent", Vector2.zero)
	root:SetAttribute("OzSprintIntent", false)
	root:SetAttribute("OzSprinting", false)
	root:SetAttribute("OzBufAction", "")
	root:SetAttribute("OzBufTimer", 0)
	root:SetAttribute("OzPrevLight", false)
	root:SetAttribute("OzPrevHeavy", false)
	root:SetAttribute("OzPrevDodge", false)
	root:SetAttribute("OzPrevDrink", false)
	root:SetAttribute("OzPrevInt", false)
	root:SetAttribute("OzWaterskin", CombatConfig.Combat.DrinkCharges)
	root:SetAttribute("OzDrinkHealed", false)
	root:SetAttribute("OzDownCount", 0)
	root:SetAttribute("OzLastCombat", 0)
	root:SetAttribute("OzTargetedBy", 0)
	root:SetAttribute("OzReviveProg", 0)
	root:SetAttribute("OzReviveTarget", 0)
	root:SetAttribute("OzSoftSand", false)
	root:SetAttribute("OzAnimVer", 1)
	root:SetAttribute("OzShieldEquipped", hasShield)
	root:SetAttribute("OzInputSeq", 0)
end

function StateAttributes.read(root: BasePart): PlayerSimState
	return {
		State = (root:GetAttribute("OzState") :: any) or "Free",
		StateTimer = (root:GetAttribute("OzStateTimer") :: number) or 0,
		StateDur = (root:GetAttribute("OzStateDur") :: number) or 0,
		AtkKind = (root:GetAttribute("OzAtkKind") :: string) or "",
		Weapon = ((root:GetAttribute("OzWeapon") :: any) or "Sword"),
		ComboStep = (root:GetAttribute("OzComboStep") :: number) or 0,
		ComboReset = (root:GetAttribute("OzComboReset") :: number) or 0,
		AtkSeq = (root:GetAttribute("OzAtkSeq") :: number) or 0,
		HitCount = (root:GetAttribute("OzHitCount") :: number) or 0,
		Stamina = (root:GetAttribute("OzStamina") :: number) or CombatConfig.Stats.BaseMaxStamina,
		MaxStamina = (root:GetAttribute("OzMaxStamina") :: number) or CombatConfig.Stats.BaseMaxStamina,
		StamDelay = (root:GetAttribute("OzStamDelay") :: number) or 0,
		HP = (root:GetAttribute("OzHP") :: number) or CombatConfig.Stats.BaseMaxHP,
		MaxHP = (root:GetAttribute("OzMaxHP") :: number) or CombatConfig.Stats.BaseMaxHP,
		BlockRaised = (root:GetAttribute("OzBlockRaised") :: number) or 0,
		LastBlkHit = (root:GetAttribute("OzLastBlkHit") :: number) or 10,
		DodgeDir = (root:GetAttribute("OzDodgeDir") :: Vector3) or Vector3.new(0, 0, -1),
		Facing = (root:GetAttribute("OzFacing") :: Vector3) or Vector3.new(0, 0, -1),
		AimDir = (root:GetAttribute("OzAimDir") :: Vector3) or Vector3.new(0, 0, -1),
		MoveIntent = (root:GetAttribute("OzMoveIntent") :: Vector2) or Vector2.zero,
		SprintIntent = (root:GetAttribute("OzSprintIntent") :: boolean) == true,
		Sprinting = (root:GetAttribute("OzSprinting") :: boolean) == true,
		BufAction = ((root:GetAttribute("OzBufAction") :: any) or ""),
		BufTimer = (root:GetAttribute("OzBufTimer") :: number) or 0,
		PrevLight = (root:GetAttribute("OzPrevLight") :: boolean) == true,
		PrevHeavy = (root:GetAttribute("OzPrevHeavy") :: boolean) == true,
		PrevDodge = (root:GetAttribute("OzPrevDodge") :: boolean) == true,
		PrevDrink = (root:GetAttribute("OzPrevDrink") :: boolean) == true,
		PrevInt = (root:GetAttribute("OzPrevInt") :: boolean) == true,
		Waterskin = (root:GetAttribute("OzWaterskin") :: number) or CombatConfig.Combat.DrinkCharges,
		DrinkHealed = (root:GetAttribute("OzDrinkHealed") :: boolean) == true,
		DownCount = (root:GetAttribute("OzDownCount") :: number) or 0,
		LastCombat = (root:GetAttribute("OzLastCombat") :: number) or 0,
		TargetedBy = (root:GetAttribute("OzTargetedBy") :: number) or 0,
		ReviveProg = (root:GetAttribute("OzReviveProg") :: number) or 0,
		ReviveTarget = (root:GetAttribute("OzReviveTarget") :: number) or 0,
		SoftSand = (root:GetAttribute("OzSoftSand") :: boolean) == true,
		AnimVer = (root:GetAttribute("OzAnimVer") :: number) or 1,
		ShieldEquipped = (root:GetAttribute("OzShieldEquipped") :: boolean) ~= false,
		InputSeq = (root:GetAttribute("OzInputSeq") :: number) or 0,
	}
end

function StateAttributes.write(root: BasePart, s: PlayerSimState)
	root:SetAttribute("OzState", s.State)
	root:SetAttribute("OzStateTimer", s.StateTimer)
	root:SetAttribute("OzStateDur", s.StateDur)
	root:SetAttribute("OzAtkKind", s.AtkKind)
	root:SetAttribute("OzWeapon", s.Weapon)
	root:SetAttribute("OzComboStep", s.ComboStep)
	root:SetAttribute("OzComboReset", s.ComboReset)
	root:SetAttribute("OzAtkSeq", s.AtkSeq)
	root:SetAttribute("OzHitCount", s.HitCount)
	root:SetAttribute("OzStamina", s.Stamina)
	root:SetAttribute("OzMaxStamina", s.MaxStamina)
	root:SetAttribute("OzStamDelay", s.StamDelay)
	root:SetAttribute("OzHP", s.HP)
	root:SetAttribute("OzMaxHP", s.MaxHP)
	root:SetAttribute("OzBlockRaised", s.BlockRaised)
	root:SetAttribute("OzLastBlkHit", s.LastBlkHit)
	root:SetAttribute("OzDodgeDir", s.DodgeDir)
	root:SetAttribute("OzFacing", s.Facing)
	root:SetAttribute("OzAimDir", s.AimDir)
	root:SetAttribute("OzMoveIntent", s.MoveIntent)
	root:SetAttribute("OzSprintIntent", s.SprintIntent)
	root:SetAttribute("OzSprinting", s.Sprinting)
	root:SetAttribute("OzBufAction", s.BufAction)
	root:SetAttribute("OzBufTimer", s.BufTimer)
	root:SetAttribute("OzPrevLight", s.PrevLight)
	root:SetAttribute("OzPrevHeavy", s.PrevHeavy)
	root:SetAttribute("OzPrevDodge", s.PrevDodge)
	root:SetAttribute("OzPrevDrink", s.PrevDrink)
	root:SetAttribute("OzPrevInt", s.PrevInt)
	root:SetAttribute("OzWaterskin", s.Waterskin)
	root:SetAttribute("OzDrinkHealed", s.DrinkHealed)
	root:SetAttribute("OzDownCount", s.DownCount)
	root:SetAttribute("OzLastCombat", s.LastCombat)
	root:SetAttribute("OzTargetedBy", s.TargetedBy)
	root:SetAttribute("OzReviveProg", s.ReviveProg)
	root:SetAttribute("OzReviveTarget", s.ReviveTarget)
	root:SetAttribute("OzSoftSand", s.SoftSand)
	root:SetAttribute("OzAnimVer", s.AnimVer)
	root:SetAttribute("OzShieldEquipped", s.ShieldEquipped)
	root:SetAttribute("OzInputSeq", s.InputSeq)
end

return StateAttributes
