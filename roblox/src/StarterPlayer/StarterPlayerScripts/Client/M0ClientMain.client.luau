--!strict
--[[
	M0ClientMain.client.luau
	Client entry point for Ozymandian M0 Technical Validation Prototype (T-01..T-07).
	Initializes shared simulation prediction, rollback-safe animation sync,
	local lock-on & camera aim conversion, reversible predicted effects, and HUD/Touch/Diag UI.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerSimulation = require(ReplicatedStorage.Shared.Simulation.PlayerSimulation)
local AnimationSync = require(ReplicatedStorage.Shared.Animation.AnimationSync)

local LockOnController = require(script.Parent.Parent.Camera.LockOnController)
local PredictedEffects = require(script.Parent.Parent.Presentation.PredictedEffects)
local TouchAndHudUI = require(script.Parent.Parent.UI.TouchAndHudUI)

PlayerSimulation.setClientMispredictionHook(function(_simTime: number, _instances: { Instance })
	TouchAndHudUI.recordMisprediction()
end)

PlayerSimulation.Initialize()
AnimationSync.Initialize()
LockOnController.Initialize()
PredictedEffects.Initialize()
TouchAndHudUI.Initialize()

print("[Ozymandian M0 Client] Initialized.")
