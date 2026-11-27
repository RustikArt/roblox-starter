--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameRules = require(ReplicatedStorage.Shared.GameRules)
local Network = require(ReplicatedStorage.Shared.Network)
local MapReferences = require(script.Parent.MapReferences)

local RoundService = {}

type Role = "Waiting" | "Spectator" | "Monster" | "Survivor"

local state: GameRules.RoundState = "Waiting"
local phaseEndsAt = 0
local roundId = 0
local monster: Player? = nil
local roles: { [Player]: Role } = {}
local lookDirections: { [Player]: Vector3 } = {}
local aliveSurvivors = 0
local escapedSurvivors = 0
local missionService: any = nil
local doorService: any = nil
local mapService: any = nil
local lobbySpawn: BasePart? = nil
local monsterSpawn: BasePart? = nil
local survivorSpawns: { BasePart } = {}

local function setNumberAttribute(player: Player, name: string, value: number)
	player:SetAttribute(name, value)
end

local function setRole(player: Player, role: Role)
	roles[player] = role
end

local function broadcast()
	local now = workspace:GetServerTimeNow()
	local remaining = math.max(0, math.ceil(phaseEndsAt - now))
	for _, player in Players:GetPlayers() do
		local role = roles[player] or "Waiting"
		Network.get("State"):FireClient(player, {
			roundState = state,
			remaining = remaining,
			role = role,
			aliveSurvivors = aliveSurvivors,
			escapedSurvivors = escapedSurvivors,
			terror = tonumber(player:GetAttribute("Terror")) or 0,
			stamina = tonumber(player:GetAttribute("Stamina")) or Config.MaxStamina,
			isAlive = player:GetAttribute("Alive") ~= false,
		})
	end
end

local function resetPlayerRoundAttributes(player: Player)
	player:SetAttribute("Alive", true)
	player:SetAttribute("Escaped", false)
	player:SetAttribute("Sprinting", false)
	setNumberAttribute(player, "Terror", 0)
	setNumberAttribute(player, "Stamina", Config.MaxStamina)
end

local function handleCharacterDeath(player: Player, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	humanoid.Died:Connect(function()
		if player.Character ~= character then
			return
		end
		if state == "Playing" then
			if player:GetAttribute("Alive") ~= false then
				player:SetAttribute("Alive", false)
				player:SetAttribute("Sprinting", false)
				if roles[player] == "Monster" then
					RoundService.endRound("Survivors", "Le monstre est mort.")
				end
				broadcast()
			end
		else
			task.delay(1, function()
				if player.Parent == Players and player.Character == character then
					task.spawn(function()
						local ok, err = pcall(function()
							player:LoadCharacterAsync()
						end)
						if not ok then
							warn(`Could not respawn {player.Name} in lobby: {tostring(err)}`)
						end
					end)
				end
			end)
		end
	end)
end

local function moveCharacter(player: Player, spawnPart: BasePart)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.CFrame = spawnPart.CFrame + Vector3.new(0, 3, 0)
	end
end

local function placeCharacter(player: Player, spawnPart: BasePart?): boolean
	local character = player.Character
	if not character then
		warn(`Character missing after load for {player.Name}`)
		return false
	end
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or not root:IsA("BasePart") then
		warn(`HumanoidRootPart missing after load for {player.Name}`)
		return false
	end
	if spawnPart then
		root.CFrame = spawnPart.CFrame + Vector3.new(0, 3, 0)
	end
	handleCharacterDeath(player, character)
	return true
end

local function loadCharacterAt(player: Player, spawnPart: BasePart?): boolean
	if player.Parent ~= Players then
		return false
	end
	local ok, err = pcall(function()
		player:LoadCharacterAsync()
	end)
	if not ok then
		warn(`Could not load character for {player.Name}: {tostring(err)}`)
		return false
	end
	return placeCharacter(player, spawnPart)
end

local function loadSpawns()
	local map = MapReferences.getMap()
	local lobby = MapReferences.getLobby(map)
	local lobbyInstance = lobby:FindFirstChild("Spawn")
	assert(lobbyInstance and lobbyInstance:IsA("BasePart"), "Map.Lobby.Spawn must be a BasePart")
	lobbySpawn = lobbyInstance

	local manor = MapReferences.getManor(map)
	local spawns = manor:FindFirstChild("Spawns")
	assert(spawns and spawns:IsA("Folder"), "Map.Manor.Spawns must be a Folder")
	local monsterInstance = spawns:FindFirstChild("Monster")
	assert(monsterInstance and monsterInstance:IsA("BasePart"), "Map.Manor.Spawns.Monster must be a BasePart")
	monsterSpawn = monsterInstance

	table.clear(survivorSpawns)
	for _, instance in spawns:GetChildren() do
		if instance:IsA("BasePart") and string.match(instance.Name, "^Survivor%d+$") then
			table.insert(survivorSpawns, instance)
		end
	end
	table.sort(survivorSpawns, function(left, right)
		return left.Name < right.Name
	end)
	assert(#survivorSpawns >= Config.MaxPlayers - 1, "Map needs one survivor spawn per round slot")
end

local function shuffledPlayers(): { Player }
	local candidates = Players:GetPlayers()
	for index = #candidates, 2, -1 do
		local swapIndex = math.random(1, index)
		candidates[index], candidates[swapIndex] = candidates[swapIndex], candidates[index]
	end
	return candidates
end

local function beginRound()
	if state ~= "Countdown" then
		return
	end

	roundId += 1
	local activeRoundId = roundId
	local candidates = shuffledPlayers()
	if not GameRules.canStart(#candidates, Config.MinPlayers) then
		state = "Waiting"
		phaseEndsAt = 0
		return
	end

	local participantCount = math.min(#candidates, Config.MaxPlayers)
	if mapService then
		mapService.prepareRound()
	end
	local monsterIndex = GameRules.chooseMonsterIndex(participantCount, math.random())
	monster = nil
	for index, player in candidates do
		if index <= participantCount then
			if index == monsterIndex then
				monster = player
				setRole(player, "Monster")
			else
				setRole(player, "Survivor")
			end
		else
			setRole(player, "Spectator")
		end
	end
	if not monster then
		state = "Waiting"
		phaseEndsAt = 0
		return
	end

	state = "Preparing"
	phaseEndsAt = 0
	if doorService then
		doorService.reset()
	end
	local survivorSpawnIndex = 0
	for _, player in candidates do
		if roles[player] == "Monster" then
			resetPlayerRoundAttributes(player)
			if not loadCharacterAt(player, monsterSpawn) then
				RoundService.endRound("Survivors", "Impossible de charger le monstre.")
				return
			end
		elseif roles[player] == "Survivor" then
			survivorSpawnIndex += 1
			resetPlayerRoundAttributes(player)
			if not loadCharacterAt(player, survivorSpawns[survivorSpawnIndex]) then
				player:SetAttribute("Alive", false)
				warn(`Could not place survivor {player.Name} into round {activeRoundId}`)
			end
		else
			player:SetAttribute("Alive", false)
			if not loadCharacterAt(player, lobbySpawn) then
				warn(`Could not load spectator {player.Name}`)
			end
		end
		if roundId ~= activeRoundId or RoundService.getState() ~= "Preparing" then
			return
		end
	end

	phaseEndsAt = workspace:GetServerTimeNow() + Config.PreparationSeconds
	if missionService then
		missionService.reset()
	end
	broadcast()
end

local function beginCavePhase()
	if state ~= "Preparing" or not missionService or not missionService.isHouseComplete() then
		return
	end
	state = "Playing"
	phaseEndsAt = workspace:GetServerTimeNow() + Config.RoundSeconds
	missionService.startCave()

	local survivorSpawnIndex = 0
	for _, player in Players:GetPlayers() do
		if roles[player] == "Monster" and player:GetAttribute("Alive") ~= false then
			moveCharacter(player, mapService.getCaveSpawn("Monster"))
		elseif roles[player] == "Survivor" and player:GetAttribute("Alive") ~= false then
			survivorSpawnIndex += 1
			moveCharacter(player, mapService.getCaveSpawn("Survivor", survivorSpawnIndex))
		end
	end
	broadcast()
end

function RoundService.isRole(player: Player, role: string): boolean
	return roles[player] == role
end

function RoundService.isAlive(player: Player): boolean
	return player:GetAttribute("Alive") ~= false
end

function RoundService.getState(): GameRules.RoundState
	return state
end

function RoundService.getMonster(): Player?
	return monster
end

function RoundService.setLookDirection(player: Player, direction: Vector3)
	if state == "Playing" and roles[player] == "Survivor" and player.Parent == Players then
		lookDirections[player] = direction
	end
end

function RoundService.getLookDirection(player: Player): Vector3?
	return lookDirections[player]
end

function RoundService.endRound(winners: "Monster" | "Survivors", reason: string)
	if state == "Ended" or state == "Waiting" then
		return
	end
	roundId += 1
	state = "Ended"
	phaseEndsAt = workspace:GetServerTimeNow() + Config.EndSeconds
	if missionService then
		missionService.stop()
	end
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Sprinting", false)
		Network.get("Toast"):FireClient(
			player,
			if winners == "Survivors" then "Victoire des survivants. " .. reason else "Victoire du monstre. " .. reason
		)
	end
	broadcast()

	local endedRoundId = roundId
	task.delay(Config.EndSeconds, function()
		if RoundService.getState() ~= "Ended" or roundId ~= endedRoundId then
			return
		end
		state = "Waiting"
		phaseEndsAt = 0
		monster = nil
		aliveSurvivors = 0
		escapedSurvivors = 0
		for _, player in Players:GetPlayers() do
			setRole(player, "Waiting")
			resetPlayerRoundAttributes(player)
			lookDirections[player] = nil
			task.spawn(function()
				loadCharacterAt(player, lobbySpawn)
			end)
		end
		broadcast()
	end)
end

function RoundService.start(services: { doors: any, mission: any, map: any })
	missionService = services.mission
	doorService = services.doors
	mapService = services.map
	Players.CharacterAutoLoads = false
	loadSpawns()

	Players.PlayerAdded:Connect(function(player)
		setRole(player, if state == "Waiting" or state == "Countdown" then "Waiting" else "Spectator")
		resetPlayerRoundAttributes(player)
		if state ~= "Waiting" and state ~= "Countdown" then
			player:SetAttribute("Alive", false)
		end
		task.spawn(function()
			loadCharacterAt(player, lobbySpawn)
		end)
	end)

	Players.PlayerRemoving:Connect(function(player)
		local wasMonster = player == monster
		roles[player] = nil
		lookDirections[player] = nil
		if wasMonster and state ~= "Waiting" and state ~= "Ended" then
			RoundService.endRound("Survivors", "Le monstre a quitté la partie.")
		end
	end)

	for _, player in Players:GetPlayers() do
		setRole(player, "Waiting")
		resetPlayerRoundAttributes(player)
		task.spawn(function()
			loadCharacterAt(player, lobbySpawn)
		end)
	end

	task.spawn(function()
		local broadcastTimer = 0
		while true do
			task.wait(0.25)
			local now = workspace:GetServerTimeNow()
			local playerCount = #Players:GetPlayers()

			if state == "Waiting" and GameRules.canStart(playerCount, Config.MinPlayers) then
				state = "Countdown"
				phaseEndsAt = now + Config.LobbyCountdown
			elseif state == "Countdown" and playerCount < Config.MinPlayers then
				state = "Waiting"
				phaseEndsAt = 0
			elseif state == "Countdown" and now >= phaseEndsAt then
				task.spawn(beginRound)
			elseif state == "Preparing" and now >= phaseEndsAt and phaseEndsAt > 0 then
				if missionService and missionService.isHouseComplete() then
					beginCavePhase()
				else
					RoundService.endRound("Monster", "Les objets n'ont pas été rangés dans le carton.")
				end
			elseif state == "Preparing" and missionService and missionService.isHouseComplete() then
				beginCavePhase()
			elseif state == "Playing" then
				aliveSurvivors = 0
				escapedSurvivors = 0
				for _, player in Players:GetPlayers() do
					if roles[player] == "Survivor" and player:GetAttribute("Alive") ~= false then
						aliveSurvivors += 1
						if player:GetAttribute("Escaped") == true then
							escapedSurvivors += 1
						end
					end
				end

				if aliveSurvivors == 0 then
					RoundService.endRound("Monster", "Tous les survivants sont morts ou partis.")
				elseif GameRules.hasEscaped(aliveSurvivors, escapedSurvivors) then
					RoundService.endRound("Survivors", "Tous les survivants encore en vie ont fui.")
				elseif now >= phaseEndsAt then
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
