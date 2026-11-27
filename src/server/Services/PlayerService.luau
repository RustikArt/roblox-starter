--!strict

local Players = game:GetService("Players")

local PlayerService = {}

local function setNumberAttribute(player: Player, name: string, value: number)
	player:SetAttribute(name, value)
end

local function initializePlayer(player: Player)
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	player:SetAttribute("Alive", true)
	player:SetAttribute("Escaped", false)
	player:SetAttribute("Sprinting", false)
	player:SetAttribute("Transformed", false)
	setNumberAttribute(player, "Stamina", 100)
	setNumberAttribute(player, "Terror", 0)
end

function PlayerService.start()
	Players.PlayerAdded:Connect(initializePlayer)

	for _, player in Players:GetPlayers() do
		initializePlayer(player)
	end
end

return PlayerService
