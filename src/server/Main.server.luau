--!strict
-- Server entry point: starts services in a fixed order.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Network = require(ReplicatedStorage.Shared.Network)
local PlayerService = require(script.Parent.Services.PlayerService)
local RoundService = require(script.Parent.Services.RoundService)
local MonsterService = require(script.Parent.Services.MonsterService)
local RoomService = require(script.Parent.Services.RoomService)
local DoorService = require(script.Parent.Services.DoorService)
local MissionService = require(script.Parent.Services.MissionService)

Network.ensureRemotes()
PlayerService.start()
RoomService.start(RoundService)
DoorService.start(RoundService)
MissionService.start(RoundService)
MonsterService.start(RoundService)
RoundService.start({
	doors = DoorService,
	mission = MissionService,
})

print(`[{Config.GameName}] server started (v{Config.Version})`)
