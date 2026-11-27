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
type ItemDefinition = { position: Vector3, color: Color3 }

local round: any = nil
local state: MissionState = MissionRules.newState()
local objects: { [string]: BasePart } = {}
local folder: Folder? = nil
local vaultDoor: BasePart? = nil
local exitDoor: BasePart? = nil
local closedVaultCFrame: CFrame? = nil
local closedExitCFrame: CFrame? = nil
local lastInteractionAt: { [Player]: number } = {}
local handleInteraction: (Player, string) -> ()

local itemDefinitions: { [string]: ItemDefinition } = Config.MissionItems

local function sendToast(player: Player, message: string)
	Network.get("Toast"):FireClient(player, message)
end

local function getSnapshot(): MissionState
	return {
		fuseInventory = state.fuseInventory,
		cardInventory = state.cardInventory,
		coreInventory = state.coreInventory,
		fusesCollected = state.fusesCollected,
		cardsCollected = state.cardsCollected,
		coresCollected = state.coresCollected,
		powerRestored = state.powerRestored,
		vaultUnlocked = state.vaultUnlocked,
		exitPowered = state.exitPowered,
	}
end

local function broadcastState()
	Network.get("MissionState"):FireAllClients(getSnapshot())
end

local function kindForObject(name: string): MissionRules.ItemKind?
	if string.match(name, "^Fuse%d$") then
		return "Fuse"
	elseif string.match(name, "^Card%d$") then
		return "Card"
	elseif string.match(name, "^Core%d$") then
		return "Core"
	end
	return nil
end

local function updatePromptAvailability()
	for name, part in objects do
		local prompt = part:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			if string.match(name, "^Card%d$") or name == "VaultPanel" then
				prompt.Enabled = state.powerRestored
			elseif string.match(name, "^Core%d$") or name == "ExitTerminal" then
				prompt.Enabled = state.vaultUnlocked
			elseif name == "FusePanel" then
				prompt.Enabled = not state.powerRestored
			else
				prompt.Enabled = true
			end
		end
	end
end

local function createObject(name: string, definition: ItemDefinition)
	local parent = folder
	if not parent then
		return
	end

	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = Vector3.new(3, 3, 3)
	part.Position = definition.position
	part.Color = definition.color
	part.Material = Enum.Material.Neon
	part:SetAttribute("InteractKind", name)
	part.Parent = parent

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Interact"
	prompt.ActionText = if kindForObject(name) then "Récupérer" else "Installer"
	prompt.ObjectText = name
	prompt.HoldDuration = Config.InteractionHoldDuration
	prompt.MaxActivationDistance = Config.InteractionDistance
	prompt.RequiresLineOfSight = true
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		handleInteraction(player, name)
	end)

	objects[name] = part
end

local function openDoor(door: BasePart?)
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

local function closeDoor(door: BasePart?, closedCFrame: CFrame?)
	if not door or not closedCFrame then
		return
	end
	door.CFrame = closedCFrame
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

handleInteraction = function(player: Player, objectName: string)
	if
		round.getState() ~= "Playing"
		or not round.isRole(player, "Survivor")
		or not round.isAlive(player)
		or player:GetAttribute("Escaped") == true
	then
		return
	end

	local now = workspace:GetServerTimeNow()
	if now - (lastInteractionAt[player] or 0) < 0.25 then
		return
	end

	local part = objects[objectName]
	if not part or not part.Parent then
		return
	end
	local distance = distanceTo(player, part)
	if not distance or distance > Config.InteractionDistance + 1 or not hasLineOfSight(player, part) then
		return
	end
	lastInteractionAt[player] = now

	if kindForObject(objectName) then
		local collected = false
		if string.match(objectName, "^Fuse%d$") then
			collected = MissionRules.collect(state, "Fuse", Config.MissionItemCount)
		elseif string.match(objectName, "^Card%d$") then
			collected = MissionRules.collect(state, "Card", Config.MissionItemCount)
		elseif string.match(objectName, "^Core%d$") then
			collected = MissionRules.collect(state, "Core", Config.MissionItemCount)
		end
		if not collected then
			sendToast(player, "Cet objet n'est pas encore accessible.")
			return
		end
		part:Destroy()
		objects[objectName] = nil
		sendToast(player, `Objet récupéré: {string.gsub(objectName, "%d", "")}. Progression partagée.`)
	else
		local activated = false
		if objectName == "FusePanel" then
			activated = MissionRules.activate(state, "FusePanel", Config.MissionItemCount)
		elseif objectName == "VaultPanel" then
			activated = MissionRules.activate(state, "VaultPanel", Config.MissionItemCount)
		elseif objectName == "ExitTerminal" then
			activated = MissionRules.activate(state, "ExitTerminal", Config.MissionItemCount)
		end
		if not activated then
			sendToast(player, "Il manque des éléments ou une mission préalable.")
			return
		end

		if objectName == "VaultPanel" then
			openDoor(vaultDoor)
			sendToast(player, "Le passage vers le caveau est ouvert.")
		elseif objectName == "ExitTerminal" then
			openDoor(exitDoor)
			sendToast(player, "La sortie principale est ouverte.")
		else
			sendToast(player, "Le courant est rétabli. Les cartes sont accessibles.")
		end
	end

	updatePromptAvailability()
	broadcastState()
end

local function markEscaped(player: Player, character: Model)
	if
		round.getState() ~= "Playing"
		or not round.isRole(player, "Survivor")
		or not round.isAlive(player)
		or player:GetAttribute("Escaped") == true
		or not MissionRules.isExitUnlocked(state)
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
	closeDoor(vaultDoor, closedVaultCFrame)
	closeDoor(exitDoor, closedExitCFrame)
	if folder then
		for name, definition in itemDefinitions do
			createObject(name, definition)
		end
	end
	updatePromptAvailability()
	broadcastState()
end

function MissionService.stop()
	if folder then
		folder:ClearAllChildren()
	end
	table.clear(objects)
	table.clear(lastInteractionAt)
	state = MissionRules.newState()
	closeDoor(vaultDoor, closedVaultCFrame)
	closeDoor(exitDoor, closedExitCFrame)
	broadcastState()
end

function MissionService.getState(): MissionState
	return getSnapshot()
end

function MissionService.start(roundService: any)
	round = roundService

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

	local geometryInstance = manor:FindFirstChild("Geometry")
	assert(geometryInstance and geometryInstance:IsA("Folder"), "Manor.Geometry must be a Folder")
	local geometry = geometryInstance
	local vaultDoorInstance = geometry:FindFirstChild("VaultDoor")
	assert(vaultDoorInstance and vaultDoorInstance:IsA("BasePart"), "Manor.Geometry.VaultDoor must be a BasePart")
	local vaultDoorPart = vaultDoorInstance :: BasePart
	vaultDoor = vaultDoorPart
	closedVaultCFrame = vaultDoorPart.CFrame

	local exit = manor:FindFirstChild("Exit")
	assert(exit and exit:IsA("Folder"), "Manor.Exit must be a Folder")
	local exitDoorInstance = exit:FindFirstChild("ExitDoor")
	assert(exitDoorInstance and exitDoorInstance:IsA("BasePart"), "Manor.Exit.ExitDoor must be a BasePart")
	local exitDoorPart = exitDoorInstance :: BasePart
	exitDoor = exitDoorPart
	closedExitCFrame = exitDoorPart.CFrame

	local exitZoneInstance = geometry:FindFirstChild("ExitZone")
	assert(exitZoneInstance and exitZoneInstance:IsA("BasePart"), "Manor.Geometry.ExitZone must be a BasePart")
	local exitZonePart = exitZoneInstance :: BasePart
	exitZonePart.Touched:Connect(function(hit)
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
