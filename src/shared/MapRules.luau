--!strict

local MapRules = {}

export type Cell = {
	moduleIndex: number,
	x: number,
	z: number,
}

export type Layout = {
	variant: number,
	cells: { Cell },
	teleportModuleIndices: { number },
}

local layoutCoordinates = {
	{
		{ 0, 0 },
		{ 1, 0 },
		{ 2, 0 },
		{ 0, 1 },
		{ 1, 1 },
		{ 2, 1 },
	},
	{
		{ 0, 0 },
		{ 1, 0 },
		{ 1, 1 },
		{ 2, 1 },
		{ 2, 2 },
		{ 3, 2 },
	},
}

local function nextRandom(state: number): (number, number)
	local nextState = (state * 48271) % 2147483647
	return nextState, nextState / 2147483647
end

function MapRules.createLayout(seed: number): Layout
	local state = math.floor(math.abs(seed)) % 2147483646 + 1
	local randomValue: number
	state, randomValue = nextRandom(state)
	local variant = math.floor(randomValue * #layoutCoordinates) + 1

	local moduleIndices = { 1, 2, 3, 4, 5, 6 }
	for index = #moduleIndices, 2, -1 do
		local swapValue: number
		state, swapValue = nextRandom(state)
		local swapIndex = math.floor(swapValue * index) + 1
		moduleIndices[index], moduleIndices[swapIndex] = moduleIndices[swapIndex], moduleIndices[index]
	end

	local cells: { Cell } = {}
	for index, coordinate in layoutCoordinates[variant] do
		table.insert(cells, {
			moduleIndex = moduleIndices[index],
			x = coordinate[1],
			z = coordinate[2],
		})
	end

	local teleportModuleIndices: { number } = {}
	for index = 1, 3 do
		table.insert(teleportModuleIndices, moduleIndices[index])
	end

	return {
		variant = variant,
		cells = cells,
		teleportModuleIndices = teleportModuleIndices,
	}
end

return MapRules
