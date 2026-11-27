--!strict

local GameRules = {}

export type RoundState = "Waiting" | "Countdown" | "Preparing" | "Playing" | "Ended"

function GameRules.canStart(playerCount: number, minPlayers: number): boolean
	return playerCount >= minPlayers
end

function GameRules.chooseMonsterIndex(playerCount: number, randomValue: number): number
	if playerCount <= 0 then
		return 0
	end
	local clamped = math.clamp(randomValue, 0, 0.999999)
	return math.floor(clamped * playerCount) + 1
end

function GameRules.nextTerror(
	current: number,
	looking: boolean,
	deltaTime: number,
	increaseRate: number,
	decayRate: number,
	graceElapsed: number
): number
	if looking then
		return math.clamp(current + increaseRate * deltaTime, 0, 100)
	end
	if graceElapsed > 0 then
		return current
	end
	return math.clamp(current - decayRate * deltaTime, 0, 100)
end

function GameRules.hasEscaped(aliveSurvivors: number, escapedSurvivors: number): boolean
	return aliveSurvivors > 0 and escapedSurvivors >= aliveSurvivors
end

return GameRules
