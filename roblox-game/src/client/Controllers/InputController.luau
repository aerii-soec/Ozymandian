--!strict
-- Keyboard / mouse and gamepad mapped to combat intents. Touch lives in MobileHUDController.
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage.Ozymandian.Shared.Util.Janitor)
local SM = require(ReplicatedStorage.Ozymandian.Shared.Combat.CharacterStateMachine)
local CharacterController = require(script.Parent.CharacterController)
local LockState = require(script.Parent.LockState)

type Binding = { down: SM.Intent, up: SM.Intent? }

local light: Binding = { down = "Light" }
local block: Binding = { down = "BlockStart", up = "BlockEnd" }
local heavy: Binding = { down = "HeavyStart", up = "HeavyRelease" }
local dodge: Binding = { down = "Dodge" }
local sprint: Binding = { down = "SprintStart", up = "SprintEnd" }
local slide: Binding = { down = "Slide" }
local art: Binding = { down = "Art" }
local heal: Binding = { down = "Heal" }

local KEYS: { [Enum.KeyCode]: Binding } = {
	[Enum.KeyCode.R] = heavy, [Enum.KeyCode.Space] = dodge, [Enum.KeyCode.LeftShift] = sprint,
	[Enum.KeyCode.C] = slide, [Enum.KeyCode.F] = art, [Enum.KeyCode.G] = heal,
	[Enum.KeyCode.ButtonL2] = art, [Enum.KeyCode.ButtonY] = heal,
	[Enum.KeyCode.ButtonR1] = light, [Enum.KeyCode.ButtonL1] = block, [Enum.KeyCode.ButtonR2] = heavy,
	[Enum.KeyCode.ButtonB] = dodge, [Enum.KeyCode.ButtonL3] = sprint, [Enum.KeyCode.DPadDown] = slide,
}
local MOUSE: { [Enum.UserInputType]: Binding } = {
	[Enum.UserInputType.MouseButton1] = light,
	[Enum.UserInputType.MouseButton2] = block,
}

local janitor = Janitor.new()
local InputController = {}

local function lookup(input: InputObject): Binding?
	return MOUSE[input.UserInputType] or KEYS[input.KeyCode]
end

function InputController.Init() end

function InputController.Start()
	janitor:Add(UserInputService.InputBegan:Connect(function(input, processed)
		-- Default bindings mark Space, Shift and gamepad buttons "processed", so only UI clicks are filtered.
		if processed and input.UserInputType == Enum.UserInputType.MouseButton1 then
			return
		end
		if UserInputService:GetFocusedTextBox() then
			return
		end
		local binding = lookup(input)
		if not binding then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space then
			local l = CharacterController.get()
			if not l or not LockState.inCombatZone(l.root.Position) then
				return -- the default controls jump
			end
		end
		CharacterController.send(binding.down)
	end))
	janitor:Add(UserInputService.InputEnded:Connect(function(input)
		local binding = lookup(input)
		if binding and binding.up then
			CharacterController.send(binding.up)
		end
	end))
end

function InputController.Destroy()
	janitor:Cleanup()
end

return InputController
