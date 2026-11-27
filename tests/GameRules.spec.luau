--!strict

local GameRules = require("../src/shared/GameRules")

local spec = {}

spec["minimum player count starts only at threshold"] = function(t: any)
	t.truthy(GameRules.canStart(3, 3))
	t.truthy(not GameRules.canStart(2, 3))
end

spec["monster selection stays in player range"] = function(t: any)
	t.equal(GameRules.chooseMonsterIndex(5, 0), 1)
	t.equal(GameRules.chooseMonsterIndex(5, 0.999), 5)
	t.equal(GameRules.chooseMonsterIndex(0, 0.5), 0)
end

spec["terror increases and decays"] = function(t: any)
	t.equal(GameRules.nextTerror(10, true, 1, 18, 12, 0), 28)
	t.equal(GameRules.nextTerror(10, false, 1, 18, 12, 0), 0)
	t.equal(GameRules.nextTerror(10, false, 1, 18, 12, 1), 10)
end

spec["escape requires every currently alive survivor"] = function(t: any)
	t.truthy(GameRules.hasEscaped(3, 3))
	t.truthy(not GameRules.hasEscaped(3, 2))
	t.truthy(not GameRules.hasEscaped(2, 1))
	t.truthy(not GameRules.hasEscaped(3, 0))
	t.truthy(not GameRules.hasEscaped(0, 0))
end

return spec
