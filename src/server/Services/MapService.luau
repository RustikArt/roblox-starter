--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local MapReferences = require(script.Parent.MapReferences)

local MapService = {}

local caveFolder: Folder? = nil
local boundaryFolder: Folder? = nil
local caveModules: { [number]: Folder } = {}
local moduleCenters: { [number]: Vector3 } = {}
local teleportModuleIndices: { number } = {}
local monsterSpawn: BasePart? = nil
local survivorSpawns: { BasePart } = {}
local teleportMarkers: { BasePart } = {}
local exitDoor: BasePart? = nil
local exitZone: BasePart? = nil

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	position: Vector3,
	material: Enum.Material,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Position = position
	part.Material = material
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function makeMarker(parent: Instance, name: string, position: Vector3): Part
	local marker =
		makePart(parent, name, Vector3.new(2, 2, 2), position, Enum.Material.SmoothPlastic, Color3.new(1, 1, 1))
	marker.Transparency = 1
	marker.CanCollide = false
	marker.CanTouch = false
	marker.CanQuery = false
	return marker
end

local function styleHouse(manor: Folder)
	local floor = manor:FindFirstChild("Floor")
	if floor and floor:IsA("BasePart") then
		floor.Material = Enum.Material.WoodPlanks
		floor.Color = Color3.fromRGB(112, 78, 54)
	end

	local geometry = manor:FindFirstChild("Geometry")
	if geometry and geometry:IsA("Folder") then
		for _, part in geometry:GetChildren() do
			if part:IsA("BasePart") and string.find(part.Name, "Wall") then
				part.Material = Enum.Material.WoodPlanks
				part.Color = Color3.fromRGB(143, 111, 82)
			elseif part:IsA("BasePart") and string.match(part.Name, "^Door_") then
				part.Material = Enum.Material.WoodPlanks
				part.Color = Color3.fromRGB(81, 49, 32)
			end
		end
	end

	local decor = Instance.new("Folder")
	decor.Name = "HouseDecor"
	decor.Parent = manor
	local rug = makePart(
		decor,
		"HallRug",
		Vector3.new(24, 0.25, 16),
		Vector3.new(0, 0.75, -180),
		Enum.Material.Fabric,
		Color3.fromRGB(127, 74, 58)
	)
	rug.CanCollide = false
	makePart(
		decor,
		"SofaSeat",
		Vector3.new(15, 2, 6),
		Vector3.new(-89, 2, -180),
		Enum.Material.Fabric,
		Color3.fromRGB(78, 106, 82)
	)
	makePart(
		decor,
		"SofaBack",
		Vector3.new(15, 5, 1),
		Vector3.new(-89, 5, -183),
		Enum.Material.Fabric,
		Color3.fromRGB(78, 106, 82)
	)
	makePart(
		decor,
		"Bookcase",
		Vector3.new(7, 12, 4),
		Vector3.new(89, 6, -185),
		Enum.Material.WoodPlanks,
		Color3.fromRGB(76, 49, 34)
	)
	makePart(
		decor,
		"KitchenCabinet",
		Vector3.new(8, 8, 5),
		Vector3.new(-89, 4, -255),
		Enum.Material.WoodPlanks,
		Color3.fromRGB(112, 73, 48)
	)
	makePart(
		decor,
		"StorageCrate",
		Vector3.new(8, 5, 8),
		Vector3.new(89, 2.5, -255),
		Enum.Material.WoodPlanks,
		Color3.fromRGB(121, 84, 55)
	)
end

local function createModule(index: number): Folder
	local parent = caveFolder
	assert(parent, "Cave module folder is not initialized")
	local folder = Instance.new("Folder")
	folder.Name = `Module{index}`
	folder.Parent = parent

	local center = Vector3.new(0, -30, -430)
	moduleCenters[index] = center
	makePart(
		folder,
		"RockFloor",
		Vector3.new(72, 2, 72),
		center - Vector3.new(0, 3, 0),
		Enum.Material.Slate,
		Color3.fromRGB(38 + index * 2, 39 + index, 42 + index)
	)
	makePart(
		folder,
		"Ceiling",
		Vector3.new(72, 3, 72),
		center + Vector3.new(0, 28, 0),
		Enum.Material.Rock,
		Color3.fromRGB(22, 23, 26)
	)

	local rockOffsets = {
		Vector3.new(-27, 4, -26),
		Vector3.new(27, 7, -25),
		Vector3.new(-26, 5, 27),
		Vector3.new(26, 3, 26),
	}
	for rockIndex, offset in rockOffsets do
		local rock = makePart(
			folder,
			`Rock{rockIndex}`,
			Vector3.new(7 + rockIndex, 8 + (index + rockIndex) % 8, 8),
			center + offset,
			Enum.Material.Rock,
			Color3.fromRGB(53 + index, 52 + rockIndex, 49 + index)
		)
		rock.Shape = Enum.PartType.Ball
	end

	return folder
end

local function moveModule(module: Folder, center: Vector3)
	local previousCenter = moduleCenters[tonumber(string.match(module.Name, "%d+")) or 0]
	if not previousCenter then
		return
	end
	local offset = center - previousCenter
	for _, descendant in module:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Position += offset
		end
	end
	local index = tonumber(string.match(module.Name, "%d+"))
	if index then
		moduleCenters[index] = center
	end
end

local function moveMarker(marker: BasePart, position: Vector3)
	marker.CFrame = CFrame.new(position)
end

function MapService.prepareRound(seed: number?)
	local roundSeed = seed or math.random(1, 2147483646)
	local layout = MapRules.createLayout(roundSeed)
	local centersByModule: { [number]: Vector3 } = {}

	for _, cell in layout.cells do
		centersByModule[cell.moduleIndex] = Vector3.new(cell.x * 72, -30, -430 + cell.z * 72)
	end
	local boundaries = boundaryFolder
	assert(boundaries, "Cave boundary folder is not initialized")
	boundaries:ClearAllChildren()
	local occupiedCells: { [string]: boolean } = {}
	for _, cell in layout.cells do
		occupiedCells[`${cell.x}:{cell.z}`] = true
	end
	local edges = {
		{ x = -1, z = 0, offset = Vector3.new(-36, 10, 0), size = Vector3.new(2, 24, 72) },
		{ x = 1, z = 0, offset = Vector3.new(36, 10, 0), size = Vector3.new(2, 24, 72) },
		{ x = 0, z = -1, offset = Vector3.new(0, 10, -36), size = Vector3.new(72, 24, 2) },
		{ x = 0, z = 1, offset = Vector3.new(0, 10, 36), size = Vector3.new(72, 24, 2) },
	}
	for _, cell in layout.cells do
		local center = centersByModule[cell.moduleIndex]
		for edgeIndex, edge in edges do
			if not occupiedCells[`${cell.x + edge.x}:{cell.z + edge.z}`] then
				makePart(
					boundaries,
					`Boundary{cell.moduleIndex}_{edgeIndex}`,
					edge.size,
					center + edge.offset,
					Enum.Material.Rock,
					Color3.fromRGB(30, 31, 34)
				)
			end
		end
	end

	for index, module in caveModules do
		local center = centersByModule[index]
		if center then
			moveModule(module, center)
		end
	end

	table.clear(teleportModuleIndices)
	for _, index in layout.teleportModuleIndices do
		table.insert(teleportModuleIndices, index)
	end

	local function moduleCenter(index: number): Vector3
		return moduleCenters[index] + Vector3.new(0, 2, 0)
	end

	if monsterSpawn then
		moveMarker(monsterSpawn, moduleCenter(1) + Vector3.new(0, 1, 18))
	end
	for index, spawn in survivorSpawns do
		local moduleIndex = layout.cells[index + 1].moduleIndex
		moveMarker(spawn, moduleCenter(moduleIndex) + Vector3.new(0, 1, -18))
	end
	for index, marker in teleportMarkers do
		local moduleIndex = teleportModuleIndices[index]
		moveMarker(marker, moduleCenter(moduleIndex) + Vector3.new(0, 1, 0))
	end

	if exitDoor and exitZone then
		local exitPosition = moduleCenter(layout.cells[#layout.cells].moduleIndex) + Vector3.new(0, 0, -24)
		exitDoor.CFrame = CFrame.new(exitPosition + Vector3.new(0, 7, 0))
		exitZone.CFrame = CFrame.new(exitPosition + Vector3.new(0, 0, -6))
	end
end

function MapService.getHouseItemPositions(count: number): { Vector3 }
	local candidates = {
		Vector3.new(-72, 3, -180),
		Vector3.new(72, 3, -180),
		Vector3.new(-72, 3, -250),
		Vector3.new(72, 3, -250),
		Vector3.new(0, 3, -180),
		Vector3.new(0, 3, -250),
	}
	local positions: { Vector3 } = {}
	for index = 1, math.min(count, #candidates) do
		local selectedIndex = math.random(index, #candidates)
		candidates[index], candidates[selectedIndex] = candidates[selectedIndex], candidates[index]
		table.insert(positions, candidates[index] + Vector3.new(math.random(-8, 8), -1.25, math.random(-8, 8)))
	end
	return positions
end

function MapService.getCaveItemPositions(count: number): { Vector3 }
	local positions: { Vector3 } = {}
	for index = 1, math.min(count, #moduleCenters) do
		local moduleIndex = (index % #moduleCenters) + 1
		table.insert(
			positions,
			moduleCenters[moduleIndex] + Vector3.new(math.random(-18, 18), -0.75, math.random(-18, 18))
		)
	end
	return positions
end

function MapService.getBoxPosition(): Vector3
	return Vector3.new(0, 3, -175)
end

function MapService.getCaveSpawn(role: "Monster" | "Survivor", index: number?): BasePart
	if role == "Monster" then
		assert(monsterSpawn, "Cave monster spawn is not initialized")
		return monsterSpawn
	end
	local spawnIndex = math.clamp(index or 1, 1, #survivorSpawns)
	return survivorSpawns[spawnIndex]
end

function MapService.getTeleportDestination(index: number): BasePart?
	if index < 1 or index > #teleportMarkers then
		return nil
	end
	return teleportMarkers[index]
end

function MapService.start()
	local map = MapReferences.getMap()
	local manor = MapReferences.getManor(map)
	styleHouse(manor)

	local createdCaveFolder = Instance.new("Folder")
	createdCaveFolder.Name = "CaveModules"
	createdCaveFolder.Parent = manor
	caveFolder = createdCaveFolder
	local createdBoundaryFolder = Instance.new("Folder")
	createdBoundaryFolder.Name = "CaveBoundaries"
	createdBoundaryFolder.Parent = manor
	boundaryFolder = createdBoundaryFolder
	local createdMarkerFolder = Instance.new("Folder")
	createdMarkerFolder.Name = "CaveMarkers"
	createdMarkerFolder.Parent = manor

	for index = 1, 6 do
		caveModules[index] = createModule(index)
	end
	monsterSpawn = makeMarker(createdMarkerFolder, "MonsterSpawn", Vector3.zero)
	for index = 1, Config.MaxPlayers - 1 do
		table.insert(survivorSpawns, makeMarker(createdMarkerFolder, `Survivor{index}`, Vector3.zero))
	end
	for index = 1, 3 do
		table.insert(teleportMarkers, makeMarker(createdMarkerFolder, `Teleport{index}`, Vector3.zero))
	end

	local exit = manor:FindFirstChild("Exit")
	local geometry = manor:FindFirstChild("Geometry")
	local door = exit and exit:FindFirstChild("ExitDoor")
	local zone = geometry and geometry:FindFirstChild("ExitZone")
	assert(door and door:IsA("BasePart"), "Manor.Exit.ExitDoor must be a BasePart")
	assert(zone and zone:IsA("BasePart"), "Manor.Geometry.ExitZone must be a BasePart")
	exitDoor = door
	exitZone = zone

	MapService.prepareRound()
end

return MapService
