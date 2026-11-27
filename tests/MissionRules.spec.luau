--!strict

local MissionRules = require("../src/shared/MissionRules")

local spec = {}

spec["house items must be collected before packing the box"] = function(t: any)
	local state = MissionRules.newState()
	t.truthy(not MissionRules.packBox(state, 3))

	for _ = 1, 3 do
		t.truthy(MissionRules.collectHouseItem(state, 3))
	end
	t.truthy(not MissionRules.collectHouseItem(state, 3))
	t.truthy(MissionRules.packBox(state, 3))
	t.truthy(not MissionRules.packBox(state, 3))
end

spec["cave items remain locked until the box is packed"] = function(t: any)
	local state = MissionRules.newState()
	t.truthy(not MissionRules.collectCaveArtifact(state))
	t.truthy(not MissionRules.collectCaveItem(state, 3))

	for _ = 1, 3 do
		MissionRules.collectHouseItem(state, 3)
	end
	t.truthy(MissionRules.packBox(state, 3))
	t.truthy(MissionRules.collectCaveArtifact(state))
	for _ = 1, 3 do
		t.truthy(MissionRules.collectCaveItem(state, 3))
	end
	t.truthy(MissionRules.isCaveObjectiveComplete(state, 3))
	t.truthy(not MissionRules.collectCaveItem(state, 3))
	t.truthy(not MissionRules.collectCaveArtifact(state))
end

return spec
