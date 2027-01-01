--!strict
-- Server bootstrap: every service is initialised before any of them starts.
local Services = script.Parent.Services
local CombatService = require(Services.CombatService)
local DummyService = require(Services.DummyService)
local BossAIService = require(Services.BossAIService)

CombatService.Init()
DummyService.Init()
BossAIService.Init()

CombatService.Start()
DummyService.Start()
BossAIService.Start()
