--!strict
-- Server bootstrap: remotes and collision groups first, then the world, then the services.
-- DataService starts last so that every listener exists before the first profile arrives.
local Services = script.Parent.Services
local TerrainBuilder = require(Services.TerrainBuilder)
local MonumentBuilder = require(Services.MonumentBuilder)
local CollisionService = require(Services.CollisionService)
local DataService = require(Services.DataService)
local CharacterService = require(Services.CharacterService)
local DiscoveryService = require(Services.DiscoveryService)
local MonolithService = require(Services.MonolithService)
local CombatService = require(Services.CombatService)
local DummyService = require(Services.DummyService)
local BossAIService = require(Services.BossAIService)

CombatService.Init() -- creates the remotes
CharacterService.Init() -- disables automatic spawning before anyone can spawn
CollisionService.Init()
DataService.Init()

TerrainBuilder.Build()
DiscoveryService.Start(MonumentBuilder.Build())
MonolithService.Start()

DummyService.Init()
BossAIService.Init()

CombatService.Start()
DummyService.Start()
BossAIService.Start()
CharacterService.Start()
DataService.Start()
