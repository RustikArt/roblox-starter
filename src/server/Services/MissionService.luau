--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Network = require(ReplicatedStorage.Shared.Network)

local MissionService = {}

local round: any = nil
local fusesInstalled = 0
local cardsInstalled = 0
local coresInstalled = 0
local objects: { [string]: BasePart } = {}

local function makeObject(name: string, position: Vector3, color: Color3)
	local existing = objects[name]
	if existing and existing.Parent then
		return existing
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = Vector3.new(3, 3, 3)
	part.Position = position
	part.Color = color
	part:SetAttribute("InteractKind", name)
	part.Parent = workspace:WaitForChild("Map")

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Interact"
	prompt.ActionText = "Utiliser"
	prompt.ObjectText = name
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 12
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		Network.get("RequestInteract"):FireClient(player, name)
	end)
	objects[name] = part
	return part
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
	if not root or not root:IsA("BasePart") then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if character then { character } else {}
	params.IgnoreWater = true
	local direction = part.Position - root.Position
	local result = workspace:Raycast(root.Position, direction, params)
	return result == nil or result.Instance == part or result.Instance:IsDescendantOf(part)
end

local function broadcastMissions()
	local payload = table.concat({
		tostring(fusesInstalled),
		tostring(cardsInstalled),
		tostring(coresInstalled),
		if fusesInstalled >= 3 then "1" else "0",
		if cardsInstalled >= 3 then "1" else "0",
		if coresInstalled >= 3 then "1" else "0",
	}, "|")
	for _, player in Players:GetPlayers() do
		player:SetAttribute("MissionProgress", payload)
	end
end

function MissionService.reset()
	fusesInstalled = 0
	cardsInstalled = 0
	coresInstalled = 0
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Fuses", 0 :: any)
		player:SetAttribute("Cards", 0 :: any)
		player:SetAttribute("Cores", 0 :: any)
		player:SetAttribute("Escaped", false)
	end
	makeObject("Fuse1", Vector3.new(-35, 3, -145), Color3.fromRGB(220, 180, 60))
	makeObject("Fuse2", Vector3.new(55, 3, -205), Color3.fromRGB(220, 180, 60))
	makeObject("Fuse3", Vector3.new(-65, 3, -260), Color3.fromRGB(220, 180, 60))
	makeObject("FusePanel", Vector3.new(0, 3, -210), Color3.fromRGB(90, 120, 90))
	makeObject("Card1", Vector3.new(75, 3, -145), Color3.fromRGB(70, 160, 210))
	makeObject("Card2", Vector3.new(-75, 3, -230), Color3.fromRGB(70, 160, 210))
	makeObject("Card3", Vector3.new(45, 3, -270), Color3.fromRGB(70, 160, 210))
	makeObject("VaultPanel", Vector3.new(75, 3, -210), Color3.fromRGB(70, 100, 160))
	makeObject("Core1", Vector3.new(-25, 3, -270), Color3.fromRGB(170, 90, 210))
	makeObject("Core2", Vector3.new(25, 3, -155), Color3.fromRGB(170, 90, 210))
	makeObject("Core3", Vector3.new(-80, 3, -175), Color3.fromRGB(170, 90, 210))
	makeObject("ExitTerminal", Vector3.new(0, 3, -280), Color3.fromRGB(180, 70, 70))
	broadcastMissions()
end

function MissionService.isExitUnlocked(): boolean
	return fusesInstalled >= 3 and cardsInstalled >= 3 and coresInstalled >= 3
end

function MissionService.start(roundService: any)
	round = roundService

	makeObject("Fuse1", Vector3.new(-35, 3, -145), Color3.fromRGB(220, 180, 60))
	makeObject("Fuse2", Vector3.new(55, 3, -205), Color3.fromRGB(220, 180, 60))
	makeObject("Fuse3", Vector3.new(-65, 3, -260), Color3.fromRGB(220, 180, 60))
	makeObject("FusePanel", Vector3.new(0, 3, -210), Color3.fromRGB(90, 120, 90))

	makeObject("Card1", Vector3.new(75, 3, -145), Color3.fromRGB(70, 160, 210))
	makeObject("Card2", Vector3.new(-75, 3, -230), Color3.fromRGB(70, 160, 210))
	makeObject("Card3", Vector3.new(45, 3, -270), Color3.fromRGB(70, 160, 210))
	makeObject("VaultPanel", Vector3.new(75, 3, -210), Color3.fromRGB(70, 100, 160))

	makeObject("Core1", Vector3.new(-25, 3, -270), Color3.fromRGB(170, 90, 210))
	makeObject("Core2", Vector3.new(25, 3, -155), Color3.fromRGB(170, 90, 210))
	makeObject("Core3", Vector3.new(-80, 3, -175), Color3.fromRGB(170, 90, 210))
	makeObject("ExitTerminal", Vector3.new(0, 3, -280), Color3.fromRGB(180, 70, 70))

	Network.get("RequestInteract").OnServerEvent:Connect(function(player)
		if round.getState() ~= "Playing" or not round.isRole(player, "Survivor") or not round.isAlive(player) then
			return
		end

		local nearbyKind: string? = nil
		for kind, part in objects do
			local distance = distanceTo(player, part)
			if distance and distance <= 14 and hasLineOfSight(player, part) then
				nearbyKind = kind
				break
			end
		end
		if not nearbyKind then
			return
		end

		if string.match(nearbyKind, "^Fuse%d$") then
			local count = tonumber(player:GetAttribute("Fuses")) or 0
			player:SetAttribute("Fuses", count + 1)
			objects[nearbyKind]:Destroy()
			objects[nearbyKind] = nil
			Network.get("Toast"):FireClient(player, "Fusible récupéré.")
		elseif nearbyKind == "FusePanel" then
			if (tonumber(player:GetAttribute("Fuses")) or 0) >= 3 then
				player:SetAttribute("Fuses", 0)
				fusesInstalled = 3
				broadcastMissions()
				Network.get("Toast"):FireClient(player, "Courant rétabli.")
			else
				Network.get("Toast"):FireClient(player, "Il faut 3 fusibles.")
			end
		elseif string.match(nearbyKind, "^Card%d$") then
			local count = tonumber(player:GetAttribute("Cards")) or 0
			player:SetAttribute("Cards", count + 1)
			objects[nearbyKind]:Destroy()
			objects[nearbyKind] = nil
			Network.get("Toast"):FireClient(player, "Carte d'accès récupérée.")
		elseif nearbyKind == "VaultPanel" then
			if fusesInstalled >= 3 and (tonumber(player:GetAttribute("Cards")) or 0) >= 3 then
				player:SetAttribute("Cards", 0)
				cardsInstalled = 3
				broadcastMissions()
				Network.get("Toast"):FireClient(player, "Accès sécurisé débloqué.")
			else
				Network.get("Toast"):FireClient(player, "Rétablissez le courant puis récupérez 3 cartes.")
			end
		elseif string.match(nearbyKind, "^Core%d$") then
			local count = tonumber(player:GetAttribute("Cores")) or 0
			player:SetAttribute("Cores", count + 1)
			objects[nearbyKind]:Destroy()
			objects[nearbyKind] = nil
			Network.get("Toast"):FireClient(player, "Module nécessaire récupéré.")
		elseif nearbyKind == "ExitTerminal" then
			if cardsInstalled >= 3 and (tonumber(player:GetAttribute("Cores")) or 0) >= 3 then
				player:SetAttribute("Cores", 0)
				coresInstalled = 3
				broadcastMissions()
				Network.get("Toast"):FireClient(player, "Sortie principale activée.")
			else
				Network.get("Toast"):FireClient(player, "L'accès sécurisé et les 3 modules sont requis.")
			end
		end
	end)

	local exitDoor = workspace:WaitForChild("Map"):WaitForChild("Manor"):WaitForChild("Exit"):WaitForChild("ExitDoor")
	if exitDoor and exitDoor:IsA("BasePart") then
		exitDoor.Touched:Connect(function(hit)
			local character = hit.Parent
			local player = Players:GetPlayerFromCharacter(character)
			if
				player
				and round.isRole(player, "Survivor")
				and round.isAlive(player)
				and MissionService.isExitUnlocked()
				and player:GetAttribute("Escaped") ~= true
			then
				player:SetAttribute("Escaped", true)
				local root = character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					root.Anchored = true
				end
				Network.get("Toast"):FireClient(player, "Vous avez atteint la sortie.")
			end
		end)
	end

	broadcastMissions()
end

return MissionService
