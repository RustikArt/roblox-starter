--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameRules = require(ReplicatedStorage.Shared.GameRules)
local Network = require(ReplicatedStorage.Shared.Network)

local RoundService = {}

local state: any = "Waiting"
local roundEndAt = 0
local countdownEndAt = 0
local monster: Player? = nil
local roles: { [Player]: string } = {}
local aliveSurvivors = 0
local escapedSurvivors = 0
local missionService: any = nil

local lobbySpawn: BasePart? = nil
local function teleportToLobby(player: Player)
	if player.Character and lobbySpawn then
		local root = player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.CFrame = lobbySpawn.CFrame + Vector3.new(0, 5, 0)
		end
	end
end

local function resetCharacter(player: Player)
	player:SetAttribute("Alive", true)
	player:SetAttribute("Terror", 0)
	player:SetAttribute("Stamina", Config.MaxStamina)
	player:SetAttribute("Escaped", false)
	if player.Character then
		player:LoadCharacterAsync()
	end
end

local function chooseMonster()
	local candidates = Players:GetPlayers()
	if #candidates == 0 then
		return
	end
	local index = GameRules.chooseMonsterIndex(#candidates, math.random())
	monster = candidates[index]
	for _, player in candidates do
		roles[player] = if player == monster then "Monster" else "Survivor"
	end
end

local function broadcast()
	local now = workspace:GetServerTimeNow()
	local remaining = math.max(
		0,
		if state == "Playing" then roundEndAt - now else if state == "Countdown" then countdownEndAt - now else 0
	)
	for _, player in Players:GetPlayers() do
		local role = roles[player] or "None"
		local payload = table.concat({
			state,
			tostring(math.ceil(remaining)),
			role,
			tostring(aliveSurvivors),
			tostring(escapedSurvivors),
			tostring(player:GetAttribute("Terror") or 0),
			tostring(player:GetAttribute("Stamina") or Config.MaxStamina),
		}, "|")
		Network.get("State"):FireClient(player, payload)
	end
end

function RoundService.isRole(player: Player, role: string): boolean
	return roles[player] == role
end

function RoundService.isAlive(player: Player): boolean
	return player:GetAttribute("Alive") ~= false
end

function RoundService.getState(): GameRules.RoundState
	return state :: GameRules.RoundState
end

function RoundService.getMonster(): Player?
	return monster
end

function RoundService.endRound(winners: "Monster" | "Survivors", reason: string)
	if state == "Ended" then
		return
	end
	state = "Ended"
	roundEndAt = 0
	local message = if winners == "Survivors" then "Les survivants s'échappent." else "Le monstre gagne."
	if reason ~= "" then
		message ..= ` {reason}`
	end
	for _, player in Players:GetPlayers() do
		Network.get("Toast"):FireClient(player, message)
	end
	task.delay(Config.EndSeconds, function()
		if state == "Ended" then
			state = "Waiting"
			monster = nil
			for _, player in Players:GetPlayers() do
				roles[player] = "Survivor"
				resetCharacter(player)
				teleportToLobby(player)
			end
		end
	end)
end

function RoundService.start(services: { monster: any, mission: any, room: any })
	missionService = services.mission

	local map = workspace:WaitForChild("Map")
	local lobby = map:WaitForChild("Lobby")
	lobbySpawn = lobby:FindFirstChild("Spawn") :: BasePart?

	for _, player in Players:GetPlayers() do
		resetCharacter(player)
		roles[player] = "Survivor"
	end

	Players.PlayerAdded:Connect(function(player)
		resetCharacter(player)
		if state == "Preparing" or state == "Playing" or state == "Ended" then
			roles[player] = "None"
			player:SetAttribute("Alive", false)
		else
			roles[player] = "Survivor"
		end
		task.defer(teleportToLobby, player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		roles[player] = nil
		if player == monster and state ~= "Waiting" and state ~= "Ended" then
			RoundService.endRound("Survivors", "Le monstre a quitté la partie.")
		end
	end)

	task.spawn(function()
		local broadcastTimer = 0
		while true do
			task.wait(0.25)
			local now = workspace:GetServerTimeNow()
			local playerCount = #Players:GetPlayers()

			if state == "Waiting" and GameRules.canStart(playerCount, Config.MinPlayers) then
				state = "Countdown"
				countdownEndAt = now + Config.LobbyCountdown
			elseif state == "Countdown" and playerCount < Config.MinPlayers then
				state = "Waiting"
			elseif state == "Countdown" and now >= countdownEndAt then
				chooseMonster()
				state = "Preparing"
				for _, player in Players:GetPlayers() do
					resetCharacter(player)
					if roles[player] == "Monster" then
						player:SetAttribute("Transformed", false)
					end
					if player.Character then
						local root = player.Character:FindFirstChild("HumanoidRootPart")
						if root and root:IsA("BasePart") then
							local offset = Vector3.new(math.random(-45, 45), 5, math.random(-220, -140))
							root.CFrame = CFrame.new(offset)
						end
					end
				end
				task.delay(Config.PreparationSeconds, function()
					if RoundService.getState() == "Preparing" then
						state = "Playing"
						roundEndAt = workspace:GetServerTimeNow() + Config.RoundSeconds
						if missionService then
							missionService.reset()
						end
					end
				end)
			elseif state == "Playing" then
				aliveSurvivors = 0
				escapedSurvivors = 0
				for _, player in Players:GetPlayers() do
					if roles[player] == "Survivor" then
						if player:GetAttribute("Alive") ~= false then
							aliveSurvivors += 1
							if player:GetAttribute("Escaped") == true then
								escapedSurvivors += 1
							end
						end
					end
				end
				if aliveSurvivors == 0 then
					RoundService.endRound("Monster", "Tous les survivants sont morts.")
				elseif escapedSurvivors > 0 and GameRules.hasEscaped(aliveSurvivors, escapedSurvivors) then
					RoundService.endRound("Survivors", "Tout le groupe a atteint la sortie.")
				elseif now >= roundEndAt then
					RoundService.endRound("Monster", "Le temps est écoulé.")
				end
			end

			broadcastTimer += 0.25
			if broadcastTimer >= 0.5 then
				broadcastTimer = 0
				broadcast()
			end
		end
	end)
end

return RoundService
