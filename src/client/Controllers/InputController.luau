--!strict
-- Keyboard / mouse, gamepad and touch mapped to combat intents.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Maid = require(ReplicatedStorage.Ozymandian.Shared.Util.Maid)
local SM = require(ReplicatedStorage.Ozymandian.Shared.Combat.CharacterStateMachine)
local CharacterController = require(script.Parent.CharacterController)

type Binding = { down: SM.Intent, up: SM.Intent? }

local light: Binding = { down = "Light" }
local block: Binding = { down = "BlockStart", up = "BlockEnd" }
local heavy: Binding = { down = "HeavyStart", up = "HeavyRelease" }
local dodge: Binding = { down = "Dodge" }
local sprint: Binding = { down = "SprintStart", up = "SprintEnd" }
local slide: Binding = { down = "Slide" }

local KEYS: { [Enum.KeyCode]: Binding } = {
	[Enum.KeyCode.R] = heavy, [Enum.KeyCode.Space] = dodge, [Enum.KeyCode.LeftShift] = sprint,
	[Enum.KeyCode.C] = slide,
	[Enum.KeyCode.ButtonR1] = light, [Enum.KeyCode.ButtonL1] = block, [Enum.KeyCode.ButtonR2] = heavy,
	[Enum.KeyCode.ButtonB] = dodge, [Enum.KeyCode.ButtonL3] = sprint, [Enum.KeyCode.DPadDown] = slide,
}
local MOUSE: { [Enum.UserInputType]: Binding } = {
	[Enum.UserInputType.MouseButton1] = light,
	[Enum.UserInputType.MouseButton2] = block,
}

local maid = Maid.new()
local InputController = {}

local function lookup(input: InputObject): Binding?
	return MOUSE[input.UserInputType] or KEYS[input.KeyCode]
end

local function touchButtons()
	local gui = maid:Give(Instance.new("ScreenGui"))
	gui.Name = "OzTouch"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local function button(label: string, x: number, y: number, binding: Binding, toggle: boolean?)
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(64, 64)
		b.Position = UDim2.new(1, x, 1, y)
		b.Text = label
		b.Font = Enum.Font.GothamBold
		b.TextSize = 13
		b.TextColor3 = Color3.new(1, 1, 1)
		b.BackgroundColor3 = Color3.fromRGB(40, 32, 22)
		b.BackgroundTransparency = 0.25
		b.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = b
		local on = false
		b.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			if toggle then
				on = not on
				local intent = if on then binding.down else binding.up
				if intent then
					CharacterController.send(intent)
				end
			else
				CharacterController.send(binding.down)
			end
		end)
		b.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch and not toggle and binding.up then
				CharacterController.send(binding.up)
			end
		end)
	end

	button("Attack", -170, -170, light)
	button("Heavy", -250, -150, heavy)
	button("Block", -170, -250, block)
	button("Roll", -90, -260, dodge)
	button("Sprint", -250, -230, sprint, true)
	button("Slide", -330, -150, slide)
end

function InputController.Init() end

function InputController.Start()
	maid:Give(UserInputService.InputBegan:Connect(function(input, processed)
		-- Default bindings mark Space, Shift and gamepad buttons "processed", so only UI clicks are filtered.
		if processed and input.UserInputType == Enum.UserInputType.MouseButton1 then
			return
		end
		if UserInputService:GetFocusedTextBox() then
			return
		end
		local binding = lookup(input)
		if binding then
			CharacterController.send(binding.down)
		end
	end))
	maid:Give(UserInputService.InputEnded:Connect(function(input)
		local binding = lookup(input)
		if binding and binding.up then
			CharacterController.send(binding.up)
		end
	end))
	if UserInputService.TouchEnabled then
		touchButtons()
	end
end

function InputController.Destroy()
	maid:Clean()
end

return InputController
