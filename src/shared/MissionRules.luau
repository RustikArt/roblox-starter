--!strict

local MissionRules = {}

export type ItemKind = "Fuse" | "Card" | "Core"
export type StationKind = "FusePanel" | "VaultPanel" | "ExitTerminal"
export type MissionState = {
	fuseInventory: number,
	cardInventory: number,
	coreInventory: number,
	fusesCollected: number,
	cardsCollected: number,
	coresCollected: number,
	powerRestored: boolean,
	vaultUnlocked: boolean,
	exitPowered: boolean,
}

function MissionRules.newState(): MissionState
	return {
		fuseInventory = 0,
		cardInventory = 0,
		coreInventory = 0,
		fusesCollected = 0,
		cardsCollected = 0,
		coresCollected = 0,
		powerRestored = false,
		vaultUnlocked = false,
		exitPowered = false,
	}
end

function MissionRules.collect(state: MissionState, itemKind: ItemKind, requiredCount: number): boolean
	if state.exitPowered then
		return false
	end

	if itemKind == "Fuse" then
		if state.fusesCollected >= requiredCount then
			return false
		end
		state.fusesCollected += 1
		state.fuseInventory += 1
	elseif itemKind == "Card" then
		if not state.powerRestored or state.cardsCollected >= requiredCount then
			return false
		end
		state.cardsCollected += 1
		state.cardInventory += 1
	elseif itemKind == "Core" then
		if not state.vaultUnlocked or state.coresCollected >= requiredCount then
			return false
		end
		state.coresCollected += 1
		state.coreInventory += 1
	else
		return false
	end
	return true
end

function MissionRules.activate(state: MissionState, stationKind: StationKind, requiredCount: number): boolean
	if stationKind == "FusePanel" then
		if state.powerRestored or state.fuseInventory < requiredCount then
			return false
		end
		state.fuseInventory -= requiredCount
		state.powerRestored = true
	elseif stationKind == "VaultPanel" then
		if not state.powerRestored or state.vaultUnlocked or state.cardInventory < requiredCount then
			return false
		end
		state.cardInventory -= requiredCount
		state.vaultUnlocked = true
	elseif stationKind == "ExitTerminal" then
		if not state.vaultUnlocked or state.exitPowered or state.coreInventory < requiredCount then
			return false
		end
		state.coreInventory -= requiredCount
		state.exitPowered = true
	else
		return false
	end
	return true
end

function MissionRules.isExitUnlocked(state: MissionState): boolean
	return state.exitPowered
end

return MissionRules
