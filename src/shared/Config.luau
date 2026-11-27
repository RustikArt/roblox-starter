--!strict
-- Central game configuration. Keep tunables here (data, not code) so they can be rebalanced quickly.

local Config = {
	GameName = "Manor of Whispers",
	Version = "0.2.0",
	MinPlayers = 3,
	MaxPlayers = 5,
	LobbyCountdown = 20,
	PreparationSeconds = 12,
	RoundSeconds = 720,
	EndSeconds = 12,
	WalkSpeed = 14,
	SprintSpeed = 22,
	MonsterWalkSpeed = 18,
	MonsterSprintSpeed = 27,
	MonsterAttackRange = 6,
	MonsterAttackCooldown = 1.25,
	TransformDuration = 18,
	TransformCooldown = 22,
	TerrorRate = 18,
	TerrorDecay = 12,
	TerrorGrace = 0.8,
	TerrorMaxDistance = 30,
	TerrorViewAngle = 0.78,
	MaxStamina = 100,
	SprintDrain = 24,
	SprintRegen = 18,
	RoomTransformDelay = 25,
	RoomMinimumInterval = 35,
	RoomCheckInterval = 2,
}

return Config
