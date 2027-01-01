--!strict
-- Server bootstrap: the world first, then every combat service is initialised before any starts.
local Services = script.Parent.Services
local TerrainBuilder = require(Services.TerrainBuilder)
local MonumentBuilder = require(Services.MonumentBuilder)
local DiscoveryService = require(Services.DiscoveryService)
local CombatService = require(Services.CombatService)
local DummyService = require(Services.DummyService)
local BossAIService = require(Services.BossAIService)

TerrainBuilder.Build()
DiscoveryService.Start(MonumentBuilder.Build())

CombatService.Init()
DummyService.Init()
BossAIService.Init()

CombatService.Start()
DummyService.Start()
BossAIService.Start()
