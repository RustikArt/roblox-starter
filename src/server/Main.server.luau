--!strict
-- Server entry point: starts services in a fixed order.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Network = require(ReplicatedStorage.Shared.Network)
local PlayerService = require(script.Parent.Services.PlayerService)
local RoundService = require(script.Parent.Services.RoundService)
local MonsterService = require(script.Parent.Services.MonsterService)
local DoorService = require(script.Parent.Services.DoorService)
local MissionService = require(script.Parent.Services.MissionService)
local MapService = require(script.Parent.Services.MapService)

Network.ensureRemotes()
PlayerService.start()
MapService.start()
DoorService.start(RoundService)
MissionService.start(RoundService, MapService)
MonsterService.start(RoundService, MapService)
RoundService.start({
	doors = DoorService,
	mission = MissionService,
	map = MapService,
})

print(`[{Config.GameName}] server started (v{Config.Version})`)
