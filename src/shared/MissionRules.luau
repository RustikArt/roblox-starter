--!strict

local MissionRules = {}

export type MissionState = {
	houseItemsCollected: number,
	boxPacked: boolean,
	caveArtifactCollected: boolean,
	caveItemsCollected: number,
}

function MissionRules.newState(): MissionState
	return {
		houseItemsCollected = 0,
		boxPacked = false,
		caveArtifactCollected = false,
		caveItemsCollected = 0,
	}
end

function MissionRules.collectHouseItem(state: MissionState, requiredCount: number): boolean
	if state.boxPacked or state.houseItemsCollected >= requiredCount then
		return false
	end
	state.houseItemsCollected += 1
	return true
end

function MissionRules.packBox(state: MissionState, requiredCount: number): boolean
	if state.boxPacked or state.houseItemsCollected < requiredCount then
		return false
	end
	state.boxPacked = true
	return true
end

function MissionRules.collectCaveArtifact(state: MissionState): boolean
	if not state.boxPacked or state.caveArtifactCollected then
		return false
	end
	state.caveArtifactCollected = true
	return true
end

function MissionRules.collectCaveItem(state: MissionState, requiredCount: number): boolean
	if not state.boxPacked or state.caveItemsCollected >= requiredCount then
		return false
	end
	state.caveItemsCollected += 1
	return true
end

function MissionRules.isCaveObjectiveComplete(state: MissionState, requiredCount: number): boolean
	return state.boxPacked and state.caveArtifactCollected and state.caveItemsCollected >= requiredCount
end

return MissionRules
