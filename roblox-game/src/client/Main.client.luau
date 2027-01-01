--!strict
-- Client bootstrap.
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Controllers = script.Parent.Controllers
local SoundController = require(Controllers.SoundController)
local CameraController = require(Controllers.CameraController)
local HudController = require(Controllers.HudController)
local CombatVFXController = require(Controllers.CombatVFXController)
local CharacterController = require(Controllers.CharacterController)
local AnimationController = require(Controllers.AnimationController)
local InputController = require(Controllers.InputController)
local AtmosphereController = require(Controllers.AtmosphereController)
local TargetLockController = require(Controllers.TargetLockController)
local DiscoveryController = require(Controllers.DiscoveryController)
local MobileHUDController = require(Controllers.MobileHUDController)

SoundController.Init()
CameraController.Init()
HudController.Init()
CombatVFXController.Init()
CharacterController.Init()
AnimationController.Init()
InputController.Init()
AtmosphereController.Init()
TargetLockController.Init()
DiscoveryController.Init()
MobileHUDController.Init()

SoundController.Start()
CameraController.Start()
HudController.Start()
CombatVFXController.Start()
CharacterController.Start()
AnimationController.Start()
InputController.Start()
AtmosphereController.Start()
TargetLockController.Start()
DiscoveryController.Start()
MobileHUDController.Start()
