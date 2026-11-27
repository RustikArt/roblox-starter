--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MapReferences = require(script.Parent.MapReferences)

local RoomService = {}

local round: any = nil
local roomState: { [string]: { unobserved: number, variant: number, lastChange: number } } = {}

local function createVariant(room: Folder, variantIndex: number)
	local name = `Variant{variantIndex}`
	local existing = room:FindFirstChild(name)
	if existing then
		return existing :: Folder
	end

	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = room

	local center = room:FindFirstChild("Center")
	if center and center:IsA("BasePart") then
		for index = 1, 3 do
			local furniture = Instance.new("Part")
			furniture.Name = `Furniture{index}`
			furniture.Anchored = true
			furniture.Size = Vector3.new(8, 4, 4)
			furniture.Position = center.Position
				+ Vector3.new(
					if variantIndex == 1 then -16 + index * 12 else 16 - index * 12,
					2,
					if variantIndex == 1 then -8 else 8
				)
			furniture.Color = if variantIndex == 1 then Color3.fromRGB(62, 45, 36) else Color3.fromRGB(45, 62, 55)
			furniture.Parent = folder
		end
	end
	return folder
end

local function setVariantVisible(room: Folder, variantIndex: number)
	for index = 1, 2 do
		local folder = room:FindFirstChild(`Variant{index}`)
		if folder then
			local visible = index == variantIndex
			for _, part in folder:GetChildren() do
				if part:IsA("BasePart") then
					part.Transparency = if visible then 0 else 1
					part.CanCollide = visible
					part.CanQuery = visible
				end
			end
		end
	end
end

local function isObserved(survivor: Player, center: BasePart): boolean
	local character = survivor.Character
	local head = character and character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return false
	end

	local distance = (head.Position - center.Position).Magnitude
	if distance > Config.RoomObservationDistance then
		return false
	end
	local direction = (center.Position - head.Position)
	local viewDirection = round.getLookDirection(survivor) or head.CFrame.LookVector
	if viewDirection:Dot(direction.Unit) < 0.35 then
		return false
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if character then { character } else {}
	params.IgnoreWater = true
	local result = workspace:Raycast(head.Position, direction, params)
	return result == nil or result.Instance == center or result.Instance:IsDescendantOf(center.Parent)
end

function RoomService.start(roundService: any)
	round = roundService
	local manor = MapReferences.getManor(MapReferences.getMap())

	for _, roomName in { "Hall", "Salon", "Library", "Kitchen", "Storage" } do
		local room = manor:FindFirstChild(roomName)
		if room and room:IsA("Folder") then
			createVariant(room, 1)
			createVariant(room, 2)
			roomState[roomName] = {
				unobserved = 0,
				variant = 1,
				lastChange = workspace:GetServerTimeNow(),
			}
			setVariantVisible(room, 1)
		end
	end

	task.spawn(function()
		while true do
			task.wait(Config.RoomCheckInterval)
			if round.getState() ~= "Playing" then
				continue
			end

			local now = workspace:GetServerTimeNow()
			local canChange = true
			for roomName, state in roomState do
				local room = manor:FindFirstChild(roomName)
				local center = room and room:FindFirstChild("Center")
				if room and room:IsA("Folder") and center and center:IsA("BasePart") then
					local observed = false
					local playerNearby = false
					for _, player in Players:GetPlayers() do
						if round.isAlive(player) then
							local character = player.Character
							local root = character and character:FindFirstChild("HumanoidRootPart")
							if root and root:IsA("BasePart") then
								if (root.Position - center.Position).Magnitude < Config.RoomSafetyDistance then
									playerNearby = true
								end
							end
							if round.isRole(player, "Survivor") and isObserved(player, center) then
								observed = true
							end
						end
					end

					if observed then
						state.unobserved = 0
					else
						state.unobserved += Config.RoomCheckInterval
					end

					if
						canChange
						and not observed
						and not playerNearby
						and state.unobserved >= Config.RoomTransformDelay
						and now - state.lastChange >= Config.RoomMinimumInterval
					then
						local nextVariant = if state.variant == 1 then 2 else 1
						setVariantVisible(room, nextVariant)
						state.variant = nextVariant
						state.lastChange = now
						state.unobserved = 0
						canChange = false
					end
				end
			end
		end
	end)
end

return RoomService
