--!strict

local Players = game:GetService("Players")

local PlayerService = {}

function PlayerService.start()
	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("Alive", true)
		player:SetAttribute("Stamina", 100 :: any)
		player:SetAttribute("Terror", 0 :: any)
		player:SetAttribute("Fuses", 0 :: any)
		player:SetAttribute("Cards", 0 :: any)
		player:SetAttribute("Cores", 0 :: any)
		player:SetAttribute("Escaped", false)
	end)

	for _, player in Players:GetPlayers() do
		player:SetAttribute("Alive", true)
		player:SetAttribute("Stamina", 100 :: any)
		player:SetAttribute("Terror", 0 :: any)
		player:SetAttribute("Fuses", 0 :: any)
		player:SetAttribute("Cards", 0 :: any)
		player:SetAttribute("Cores", 0 :: any)
		player:SetAttribute("Escaped", false)
	end
end

return PlayerService
