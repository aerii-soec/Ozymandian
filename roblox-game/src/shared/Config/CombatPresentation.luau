--!strict
-- Presentation only. Damage, stamina, active windows and travel belong to the combat machine.
local Config = require(script.Parent.CombatConfig)

local Presentation = {}
export type Style = {
	wind: number, carry: number, sink: number, pitch: number, trail: number, swing: string,
}
local styles: { [string]: Style } = {
	Blade = { wind = 1.0, carry = 1, sink = 0.14, pitch = 1, trail = 0.135, swing = "Swing" },
	Dagger = { wind = 0.73, carry = 0.55, sink = 0.21, pitch = 1.14, trail = 0.085, swing = "KnifeCut" },
	Spear = { wind = 0.94, carry = 0.82, sink = 0.19, pitch = 0.98, trail = 0.11, swing = "PoleSweep" },
	Great = { wind = 1.22, carry = 1.32, sink = 0.29, pitch = 0.85, trail = 0.195, swing = "GreatCut" },
}

styles.Axe = {wind=1.08,carry=1.17,sink=.24,pitch=.91,trail=.155,swing="GreatCut"}
styles.Warhammer = {wind=.86,carry=1.46,sink=.33,pitch=.73,trail=.18,swing="HammerRush"}
styles.Mace = {wind=.9,carry=1.12,sink=.17,pitch=1.06,trail=.12,swing="HammerRush"}
styles.Bow = {wind=.25,carry=.68,sink=.08,pitch=1,trail=.09,swing="BowLoose"}
styles.Staff = {wind=.55,carry=.85,sink=.12,pitch=1,trail=.16,swing="GlassCast"}
styles.Catalyst = {wind=.65,carry=.9,sink=.11,pitch=.94,trail=.13,swing="EmberCast"}

function Presentation.style(class: string?): Style
	return styles[class or "Blade"] or styles.Blade
end

function Presentation.swing(class: string?, action: string?, heavy: boolean): (string, number)
	local style = Presentation.style(class)
	if action == "Rebuke" then return "Counter", style.pitch end
	if Config.shotRange(class,"Light1") then
		return style.swing, style.pitch * (if heavy then .82 elseif action=="Light2" then 1.09 else 1)
	end
	if action == "ArtCleave" then return "SandCleave", style.pitch end
	if action == "ArtGale" then return "PiercingGale", style.pitch end
	if action == "Light3" then return "Finisher", style.pitch end
	if heavy then return "HeavySwing", style.pitch end
	return style.swing, style.pitch * (if action == "Light2" then 1.09 else 1)
end

-- Pose hold in seconds, camera strength, field-of-view kick. Keep low-weight
-- strikes short enough for the next chain input even at 30 Hz.
function Presentation.response(kind: string, heavy: boolean, action: string?): (number, number, number)
	if kind == "Parry" then return 0.09, 0.72, -4 end
	if kind == "GuardBreak" then return 0.075, 0.81, 3 end
	if kind == "Block" then return 0.025, 0.24, -0.7 end
	if kind ~= "Hit" then return 0, 0, 0 end
	if action == "Rebuke" or action == "ArtCleave" then return 0.082, 0.76, -3.2 end
	if heavy then return Config.Hitstop, 0.62, -2.6 end
	if action == "Light3" then return 0.058, 0.48, -2.1 end
	return 0.034, 0.26, -1.15
end

return Presentation
