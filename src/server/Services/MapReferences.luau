--!strict

local MapReferences = {}

local function findFolderWithChildren(parent: Instance, name: string, requiredChildren: { string }): Folder
	local matches = {}
	for _, child in parent:GetChildren() do
		if child.Name == name and child:IsA("Folder") then
			local hasRequiredChildren = true
			for _, requiredName in requiredChildren do
				if not child:FindFirstChild(requiredName) then
					hasRequiredChildren = false
					break
				end
			end
			if hasRequiredChildren then
				table.insert(matches, child)
			end
		end
	end
	assert(#matches == 1, `Expected exactly one {name} folder with the required map children, found {#matches}`)
	return matches[1]
end

function MapReferences.getMap(): Folder
	local map = workspace:FindFirstChild("Map")
	assert(map and map:IsA("Folder"), "Workspace.Map must be a Folder")
	return map
end

function MapReferences.getLobby(map: Folder): Folder
	return findFolderWithChildren(map, "Lobby", { "Spawn" })
end

function MapReferences.getManor(map: Folder): Folder
	local matches = {}
	for _, child in map:GetChildren() do
		if child.Name == "Manor" and child:IsA("Folder") then
			local geometry = child:FindFirstChild("Geometry")
			local spawns = child:FindFirstChild("Spawns")
			local exit = child:FindFirstChild("Exit")
			local hall = child:FindFirstChild("Hall")
			local monsterSpawn = spawns and spawns:FindFirstChild("Monster")
			if
				geometry
				and geometry:IsA("Folder")
				and spawns
				and spawns:IsA("Folder")
				and monsterSpawn
				and monsterSpawn:IsA("BasePart")
				and exit
				and exit:IsA("Folder")
				and hall
				and hall:IsA("Folder")
			then
				table.insert(matches, child)
			end
		end
	end
	assert(#matches == 1, `Expected exactly one complete Manor folder, found {#matches}`)
	return matches[1]
end

return MapReferences
