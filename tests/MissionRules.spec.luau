--!strict

local MissionRules = require("../src/shared/MissionRules")

local spec = {}

spec["missions enforce the ordered cooperative path"] = function(t: any)
	local state = MissionRules.newState()
	t.truthy(not MissionRules.collect(state, "Card", 3))

	for _ = 1, 3 do
		t.truthy(MissionRules.collect(state, "Fuse", 3))
	end
	t.truthy(not MissionRules.collect(state, "Fuse", 3))
	t.truthy(MissionRules.activate(state, "FusePanel", 3))
	t.truthy(state.powerRestored)

	for _ = 1, 3 do
		t.truthy(MissionRules.collect(state, "Card", 3))
	end
	t.truthy(MissionRules.activate(state, "VaultPanel", 3))
	t.truthy(state.vaultUnlocked)

	for _ = 1, 3 do
		t.truthy(MissionRules.collect(state, "Core", 3))
	end
	t.truthy(MissionRules.activate(state, "ExitTerminal", 3))
	t.truthy(MissionRules.isExitUnlocked(state))
end

spec["stations reject missing prerequisites or duplicate activation"] = function(t: any)
	local state = MissionRules.newState()
	t.truthy(not MissionRules.activate(state, "VaultPanel", 3))
	t.truthy(not MissionRules.activate(state, "ExitTerminal", 3))
	t.truthy(not MissionRules.activate(state, "FusePanel", 3))
	for _ = 1, 3 do
		MissionRules.collect(state, "Fuse", 3)
	end
	t.truthy(MissionRules.activate(state, "FusePanel", 3))
	t.truthy(not MissionRules.activate(state, "FusePanel", 3))
end

spec["installed items are consumed from shared inventory"] = function(t: any)
	local state = MissionRules.newState()
	for _ = 1, 3 do
		MissionRules.collect(state, "Fuse", 3)
	end
	t.truthy(MissionRules.activate(state, "FusePanel", 3))
	t.equal(state.fuseInventory, 0)
	t.equal(state.fusesCollected, 3)
end

spec["shared collection can be contributed across players"] = function(t: any)
	local sharedState = MissionRules.newState()
	t.truthy(MissionRules.collect(sharedState, "Fuse", 3))
	t.truthy(MissionRules.collect(sharedState, "Fuse", 3))
	t.truthy(MissionRules.collect(sharedState, "Fuse", 3))
	t.equal(sharedState.fuseInventory, 3)
	t.truthy(MissionRules.activate(sharedState, "FusePanel", 3))
end

return spec
