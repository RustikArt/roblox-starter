--!strict

local MapRules = require("../src/shared/MapRules")

local spec = {}

spec["map layouts are deterministic and contain every module once"] = function(t: any)
	local first = MapRules.createLayout(12345)
	local repeated = MapRules.createLayout(12345)
	t.equal(first.variant, repeated.variant)
	t.equal(#first.cells, 6)
	t.equal(first.cells[1].moduleIndex, repeated.cells[1].moduleIndex)

	local seen = {}
	for _, cell in first.cells do
		t.truthy(not seen[cell.moduleIndex])
		seen[cell.moduleIndex] = true
	end
end

spec["teleport destinations are unique modules in the selected layout"] = function(t: any)
	local layout = MapRules.createLayout(9876)
	local seen = {}
	for _, moduleIndex in layout.teleportModuleIndices do
		t.truthy(not seen[moduleIndex])
		seen[moduleIndex] = true
	end
	t.equal(#layout.teleportModuleIndices, 3)
end

spec["different seeds can produce different cave layouts"] = function(t: any)
	local first = MapRules.createLayout(12345)
	local changed = false
	for seed = 12346, 12360 do
		local nextLayout = MapRules.createLayout(seed)
		if first.variant ~= nextLayout.variant or first.cells[1].moduleIndex ~= nextLayout.cells[1].moduleIndex then
			changed = true
			break
		end
	end
	t.truthy(changed)
end

return spec
