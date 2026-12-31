--!strict
--[[
	InputFactory.luau
	Constructs the per-player InputContext ("OzymandianContext"), InputActions, and InputBindings
	for PC, Gamepad, and Touch/Scriptable transports (T-01, T-04).
	Must be parented under each Player instance so Server Authority routes & replays inputs.
]]

local InputFactory = {}

InputFactory.CONTEXT_NAME = "OzymandianContext"

local function makeBoolAction(parent: Instance, name: string, pcKey: Enum.KeyCode, padKey: Enum.KeyCode): InputAction
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	action.Enabled = true
	action.Parent = parent

	local kb = Instance.new("InputBinding")
	kb.Name = "PC"
	kb.KeyCode = pcKey
	kb.Parent = action

	local pad = Instance.new("InputBinding")
	pad.Name = "Gamepad"
	pad.KeyCode = padKey
	pad.Parent = action

	local touchScriptable = Instance.new("InputBinding")
	touchScriptable.Name = "TouchScriptable"
	touchScriptable.Type = Enum.InputBindingType.Scriptable
	touchScriptable.Parent = action

	return action
end

function InputFactory.buildForPlayer(player: Player): InputContext
	local existing = player:FindFirstChild(InputFactory.CONTEXT_NAME)
	if existing and existing:IsA("InputContext") then
		return existing
	end

	local ctx = Instance.new("InputContext")
	ctx.Name = InputFactory.CONTEXT_NAME
	ctx.Enabled = true
	ctx.Priority = 100
	ctx.Sink = false

	-- Move (Direction2D): WASD, Left Stick, Touch Stick (Scriptable)
	local move = Instance.new("InputAction")
	move.Name = "Move"
	move.Type = Enum.InputActionType.Direction2D
	move.Enabled = true
	move.Parent = ctx

	local moveKB = Instance.new("InputBinding")
	moveKB.Name = "Keyboard"
	moveKB.Up = Enum.KeyCode.W
	moveKB.Down = Enum.KeyCode.S
	moveKB.Left = Enum.KeyCode.A
	moveKB.Right = Enum.KeyCode.D
	moveKB.ClampMagnitudeToOne = true
	moveKB.Parent = move

	local movePad = Instance.new("InputBinding")
	movePad.Name = "Gamepad"
	movePad.KeyCode = Enum.KeyCode.Thumbstick1
	movePad.Deadzone = NumberRange.new(0.15, 0.95)
	movePad.ClampMagnitudeToOne = true
	movePad.Parent = move

	local moveTouch = Instance.new("InputBinding")
	moveTouch.Name = "TouchScriptable"
	moveTouch.Type = Enum.InputBindingType.Scriptable
	moveTouch.ClampMagnitudeToOne = true
	moveTouch.Parent = move

	-- CameraAim (Direction3D): Scriptable binding fed from client camera viewport ray
	local cameraAim = Instance.new("InputAction")
	cameraAim.Name = "CameraAim"
	cameraAim.Type = Enum.InputActionType.Direction3D
	cameraAim.Enabled = true
	cameraAim.Parent = ctx

	local aimScriptable = Instance.new("InputBinding")
	aimScriptable.Name = "AimScriptable"
	aimScriptable.Type = Enum.InputBindingType.Scriptable
	aimScriptable.Parent = cameraAim

	-- AimViaRemote (Bool): selects the aim source in the simulation (see AimSource.luau)
	local aimMode = Instance.new("InputAction")
	aimMode.Name = "AimViaRemote"
	aimMode.Type = Enum.InputActionType.Bool
	aimMode.Enabled = true
	aimMode.Parent = ctx

	local modeScriptable = Instance.new("InputBinding")
	modeScriptable.Name = "ModeScriptable"
	modeScriptable.Type = Enum.InputBindingType.Scriptable
	modeScriptable.Parent = aimMode

	-- Discrete combat actions matching Combat.md Controls table
	makeBoolAction(ctx, "Light", Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR1)
	makeBoolAction(ctx, "Heavy", Enum.KeyCode.R, Enum.KeyCode.ButtonR2)
	makeBoolAction(ctx, "Block", Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL1)
	makeBoolAction(ctx, "Dodge", Enum.KeyCode.Space, Enum.KeyCode.ButtonB)
	makeBoolAction(ctx, "Sprint", Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	makeBoolAction(ctx, "Drink", Enum.KeyCode.F, Enum.KeyCode.ButtonX)
	makeBoolAction(ctx, "Interact", Enum.KeyCode.E, Enum.KeyCode.ButtonY)

	-- Lock-on remains client-side selection/camera framing (Lock-on.md),
	-- still declared cleanly in InputContext for unified PC/Gamepad/Touch bindings.
	makeBoolAction(ctx, "LockOn", Enum.KeyCode.Q, Enum.KeyCode.ButtonR3)

	ctx.Parent = player
	return ctx
end

return InputFactory
