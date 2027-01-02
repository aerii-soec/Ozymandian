--!strict
-- Client bootstrap.
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Controllers = script.Parent.Controllers
local SoundController = require(Controllers.SoundController)
local CameraController = require(Controllers.CameraController)
local HudController = require(Controllers.UI.HUDController)
local VFXSoundController = require(Controllers.VFXSoundController)
local InteractionController = require(Controllers.InteractionController)
local MenuController = require(Controllers.UI.MenuController)
local CharacterController = require(Controllers.CharacterController)
local AnimationController = require(Controllers.AnimationController)
local InputController = require(Controllers.InputController)
local WeatherClientController = require(Controllers.OpenWorld.WeatherClientController)
local BiomeClientController = require(Controllers.OpenWorld.BiomeClientController)
local FieldBossController = require(Controllers.OpenWorld.FieldBossController)
local CompassController = require(Controllers.UI.CompassController)
local WorldMapController = require(Controllers.UI.WorldMapController)
local LockOnController = require(Controllers.LockOnController)
local ProfileController = require(Controllers.ProfileController)
local InventoryController = require(Controllers.InventoryController)
local DiscoveryController = require(Controllers.DiscoveryController)
local MobileHUDController = require(Controllers.MobileHUDController)
local CinematicController = require(Controllers.CinematicController)
local LoreController = require(Controllers.LoreController)
local DialogueUIController = require(Controllers.UI.DialogueUIController)
local ItemInspectUI = require(Controllers.UI.ItemInspectUI)
local CreditsRollUI = require(Controllers.UI.CreditsRollUI)
local EndingController = require(Controllers.EndingController)
local BossHUDController = require(Controllers.UI.BossHUDController)
local DesolationBossFX = require(Controllers.FX.DesolationBossFX)

-- Init builds state and instances in dependency order; Start connects. Teardown runs in reverse.
local FirstSteps = require(Controllers.UI.FirstSteps)
local CharacterSelect = require(Controllers.UI.CharacterSelect)
local ScopeController=require(Controllers.ScopeController)
local order = {
	ScopeController,
	SoundController, CameraController, HudController, ProfileController, InventoryController, MenuController,
	InteractionController, VFXSoundController, CharacterController, AnimationController, InputController,
	WeatherClientController, BiomeClientController, LockOnController, DiscoveryController, MobileHUDController, CinematicController,
	LoreController, DialogueUIController, ItemInspectUI, CreditsRollUI, EndingController, CompassController, WorldMapController, FieldBossController,
	BossHUDController, DesolationBossFX, FirstSteps, CharacterSelect,
}

for _, controller in order do
	(controller :: any).Init()
end
for _, controller in order do
	(controller :: any).Start()
end

script.Destroying:Connect(function()
	for i = #order, 1, -1 do
		local destroy = (order[i] :: any).Destroy
		if destroy then
			local ok, message = pcall(destroy)
			if not ok then
				warn(`[Main] teardown failed: {message}`)
			end
		end
	end
end)
