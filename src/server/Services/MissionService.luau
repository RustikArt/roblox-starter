--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local MissionRules = require(ReplicatedStorage.Shared.MissionRules)
local Network = require(ReplicatedStorage.Shared.Network)
local MapReferences = require(script.Parent.MapReferences)

local MissionService = {}

type MissionState = MissionRules.MissionState

local round: any = nil
local mapService: any = nil
local state: MissionState = MissionRules.newState()
local objects: { [string]: BasePart } = {}
local folder: Folder? = nil
local exitDoor: BasePart? = nil
local lastInteractionAt: { [Player]: number } = {}

local function sendToast(player: Player, message: string)
	Network.get("Toast"):FireClient(player, message)
end

local function broadcastState()
	Network.get("MissionState"):FireAllClients({
		houseItemsCollected = state.houseItemsCollected,
		houseItemsRequired = Config.HouseItemCount,
		boxPacked = state.boxPacked,
		caveArtifactCollected = state.caveArtifactCollected,
		caveItemsCollected = state.caveItemsCollected,
		caveItemsRequired = Config.CaveItemCount,
		caveObjectiveComplete = MissionRules.isCaveObjectiveComplete(state, Config.CaveItemCount),
	})
end

local function createObject(name: string, position: Vector3, color: Color3, actionText: string)
	local parent = folder
	if not parent then
		return
	end

	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = if name == "Box" then Vector3.new(7, 4, 5) else Vector3.new(2.5, 2.5, 2.5)
	part.Position = position
	part.Color = color
	part.Material = if name == "Box" then Enum.Material.WoodPlanks else Enum.Material.SmoothPlastic
	part:SetAttribute("InteractKind", name)
	part.Parent = parent

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Interact"
	prompt.ActionText = actionText
	prompt.ObjectText = if name == "Box" then "Carton" else "Objet"
	prompt.HoldDuration = Config.InteractionHoldDuration
	prompt.MaxActivationDistance = Config.InteractionDistance
	prompt.RequiresLineOfSight = true
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		MissionService.interact(player, name)
	end)

	objects[name] = part
end

local function openExit()
	local door = exitDoor
	if not door then
		return
	end
	door.CanCollide = false
	door.CanTouch = false
	TweenService:Create(door, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = door.CFrame + Vector3.new(0, door.Size.Y + 2, 0),
		Transparency = 0.45,
	}):Play()
end

local function closeExit()
	local door = exitDoor
	if not door then
		return
	end
	door.Transparency = 0
	door.CanCollide = true
	door.CanTouch = true
end

local function distanceTo(player: Player, part: BasePart): number?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	return (root.Position - part.Position).Magnitude
end

local function hasLineOfSight(player: Player, part: BasePart): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	local result = workspace:Raycast(root.Position, part.Position - root.Position, params)
	return result == nil or result.Instance == part or result.Instance:IsDescendantOf(part)
end

function MissionService.interact(player: Player, objectName: string)
	if not round.isAlive(player) or not round.isRole(player, "Survivor") or player:GetAttribute("Escaped") == true then
		return
	end

	local part = objects[objectName]
	if not part or not part.Parent then
		return
	end

	local isHouseInteraction = string.match(objectName, "^HouseItem%d$") ~= nil or objectName == "Box"
	if isHouseInteraction and round.getState() ~= "Preparing" then
		return
	elseif not isHouseInteraction and round.getState() ~= "Playing" then
		return
	end

	local now = workspace:GetServerTimeNow()
	if now - (lastInteractionAt[player] or 0) < 0.25 then
		return
	end
	local distance = distanceTo(player, part)
	if not distance or distance > Config.InteractionDistance + 1 or not hasLineOfSight(player, part) then
		return
	end
	lastInteractionAt[player] = now

	if string.match(objectName, "^HouseItem%d$") then
		if not MissionRules.collectHouseItem(state, Config.HouseItemCount) then
			return
		end
		part:Destroy()
		objects[objectName] = nil
		sendToast(player, "Objet rangé à proximité du carton.")
	elseif objectName == "Box" then
		if not MissionRules.packBox(state, Config.HouseItemCount) then
			sendToast(player, "Il manque des objets à ranger dans le carton.")
			return
		end
		sendToast(player, "Le carton est prêt. Direction la cave.")
	elseif objectName == "Artifact" then
		if not MissionRules.collectCaveArtifact(state) then
			return
		end
		part:Destroy()
		objects[objectName] = nil
		sendToast(player, "Objet principal récupéré.")
	elseif string.match(objectName, "^CaveItem%d$") then
		if not MissionRules.collectCaveItem(state, Config.CaveItemCount) then
			return
		end
		part:Destroy()
		objects[objectName] = nil
		sendToast(player, "Objet de la cave récupéré.")
	end

	if MissionRules.isCaveObjectiveComplete(state, Config.CaveItemCount) then
		openExit()
		sendToast(player, "La sortie est ouverte.")
	end
	broadcastState()
end

local function markEscaped(player: Player, character: Model)
	if
		round.getState() ~= "Playing"
		or not round.isRole(player, "Survivor")
		or not round.isAlive(player)
		or player:GetAttribute("Escaped") == true
		or not MissionRules.isCaveObjectiveComplete(state, Config.CaveItemCount)
	then
		return
	end

	player:SetAttribute("Escaped", true)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
	end
	sendToast(player, "Vous avez atteint la sortie.")
end

function MissionService.reset()
	if folder then
		folder:ClearAllChildren()
	end
	table.clear(objects)
	state = MissionRules.newState()
	closeExit()

	local positions = mapService.getHouseItemPositions(Config.HouseItemCount)
	for index, position in positions do
		createObject(`HouseItem{index}`, position, Color3.fromRGB(205, 182, 136), "Ramasser")
	end
	createObject("Box", mapService.getBoxPosition(), Color3.fromRGB(131, 83, 47), "Ranger les objets")
	broadcastState()
end

function MissionService.startCave()
	if not state.boxPacked then
		return
	end
	local houseItemNames = {}
	for name in objects do
		if string.match(name, "^HouseItem%d$") then
			table.insert(houseItemNames, name)
		end
	end
	for _, name in houseItemNames do
		local part = objects[name]
		if part then
			part:Destroy()
		end
		objects[name] = nil
	end

	local positions = mapService.getCaveItemPositions(Config.CaveItemCount + 1)
	createObject("Artifact", positions[1], Color3.fromRGB(150, 128, 104), "Récupérer")
	for index = 1, Config.CaveItemCount do
		createObject(`CaveItem{index}`, positions[index + 1], Color3.fromRGB(117, 127, 134), "Ramasser")
	end
	broadcastState()
end

function MissionService.isHouseComplete(): boolean
	return state.boxPacked
end

function MissionService.stop()
	if folder then
		folder:ClearAllChildren()
	end
	table.clear(objects)
	table.clear(lastInteractionAt)
	state = MissionRules.newState()
	closeExit()
	broadcastState()
end

function MissionService.getState(): MissionState
	return {
		houseItemsCollected = state.houseItemsCollected,
		boxPacked = state.boxPacked,
		caveArtifactCollected = state.caveArtifactCollected,
		caveItemsCollected = state.caveItemsCollected,
	}
end

function MissionService.start(roundService: any, mapServiceInstance: any)
	round = roundService
	mapService = mapServiceInstance

	local map = MapReferences.getMap()
	local manor = MapReferences.getManor(map)
	local missionFolder = map:FindFirstChild("MissionInteractables")
	if not missionFolder then
		local createdFolder = Instance.new("Folder")
		createdFolder.Name = "MissionInteractables"
		createdFolder.Parent = map
		missionFolder = createdFolder
	end
	assert(missionFolder and missionFolder:IsA("Folder"), "Map.MissionInteractables must be a Folder")
	folder = missionFolder

	local exit = manor:FindFirstChild("Exit")
	assert(exit and exit:IsA("Folder"), "Manor.Exit must be a Folder")
	local exitDoorInstance = exit:FindFirstChild("ExitDoor")
	assert(exitDoorInstance and exitDoorInstance:IsA("BasePart"), "Manor.Exit.ExitDoor must be a BasePart")
	exitDoor = exitDoorInstance

	local geometry = manor:FindFirstChild("Geometry")
	assert(geometry and geometry:IsA("Folder"), "Manor.Geometry must be a Folder")
	local exitZoneInstance = geometry:FindFirstChild("ExitZone")
	assert(exitZoneInstance and exitZoneInstance:IsA("BasePart"), "Manor.Geometry.ExitZone must be a BasePart")
	exitZoneInstance.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if player and character then
			markEscaped(player, character)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastInteractionAt[player] = nil
	end)

	broadcastState()
end

return MissionService
