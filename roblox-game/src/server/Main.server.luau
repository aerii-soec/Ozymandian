--!strict
-- Server bootstrap: remotes and collision groups first, then the world, then the services.
-- DataService starts last so that every listener exists before the first profile arrives.
-- Teardown runs in reverse order, so nothing outlives the script.
local Services = script.Parent.Services
local Security = script.Parent.Security
local Bridge = require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Network.NetworkBridge)
local DistrictService=require(Services.DistrictService)
local TerrainBuilder = require(Services.TerrainBuilder)
local MonumentBuilder = require(Services.MonumentBuilder)
local CollisionService = require(Services.CollisionService)
local AntiExploitGuard = require(Security.AntiExploitGuard)
local DataService = require(Services.DataService)
local InteractionService = require(Services.InteractionService)
local InventoryService = require(Services.InventoryService)
local LevelingService = require(Services.LevelingService)
local DeathDropService = require(Services.DeathDropService)
local CharacterService = require(Services.CharacterService)
local DiscoveryService = require(Services.DiscoveryService)
local MonolithService = require(Services.MonolithService)
local CombatService = require(Services.CombatService)
local EnemyService = require(Services.EnemyService)
local BossAIService = require(Services.BossAIService)
local WorldObjectService = require(Services.WorldObjectService)
local PartyService = require(Services.PartyService)
local LoreService = require(Services.LoreService)
local QuestService = require(Services.QuestService)
local WardenService = require(Services.WardenService)
local EndingService = require(Services.EndingService)
local SpatialGridService = require(Services.OpenWorld.SpatialGridService)
local BiomeService = require(Services.OpenWorld.BiomeService)
local WeatherService = require(Services.OpenWorld.WeatherService)
local ProgressionService = require(Services.Progression.ProgressionService)
local ArenaService = require(Services.Combat.ArenaService)

CombatService.Init() -- creates the remotes
CharacterService.Init() -- disables automatic spawning before anyone can spawn
CollisionService.Init()
DataService.Init()

TerrainBuilder.Build()
InteractionService.Start()
DistrictService.Start()
DiscoveryService.Start(MonumentBuilder.Build())
MonolithService.Start()

BossAIService.Init()

AntiExploitGuard.Start()
CombatService.Start()
EnemyService.Start()
BossAIService.Start()
WorldObjectService.Start()
InventoryService.Start()
LevelingService.Start()
DeathDropService.Start()
QuestService.Start() -- quest and reward listeners share the defeat record
ProgressionService.Start() -- build release seals before profiles load
LoreService.Start()
WardenService.Start()
EndingService.Start()
BiomeService.Start()
WeatherService.Start()
SpatialGridService.Start()
CharacterService.Start()
ArenaService.Start()
PartyService.Start()
DataService.Start()

local started = {
	CombatService, AntiExploitGuard, InteractionService, DiscoveryService, MonolithService, BossAIService,
	EnemyService, WorldObjectService, InventoryService, LevelingService, DeathDropService, CharacterService,
	PartyService, QuestService, LoreService, WardenService, EndingService, BiomeService, WeatherService, SpatialGridService,
	ProgressionService, ArenaService, DataService,
}

local torn = false
local function teardown()
	if torn then
		return
	end
	torn = true
	for i = #started, 1, -1 do
		local ok, message = pcall((started[i] :: any).Destroy)
		if not ok then
			warn(`[Main] teardown failed: {message}`)
		end
	end
	Bridge.release()
end
script.Destroying:Connect(teardown)
