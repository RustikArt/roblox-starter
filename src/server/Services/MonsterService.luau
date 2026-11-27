--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameRules = require(ReplicatedStorage.Shared.GameRules)
local Network = require(ReplicatedStorage.Shared.Network)
local RemoteGuard = require(ReplicatedStorage.Shared.RemoteGuard)

local MonsterService = {}

local round: any = nil
local attackReadyAt: { [Player]: number } = {}
local transformReadyAt: { [Player]: number } = {}
local transformEndAt: { [Player]: number } = {}
local sprintRequestAt: { [Player]: number } = {}
local lookUpdateAt: { [Player]: number } = {}
local terrorGrace: { [Player]: number } = {}

local function setNumberAttribute(player: Player, name: string, value: number)
	player:SetAttribute(name, value)
end

local function setHumanoidSpeed(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if not round.isAlive(player) or player:GetAttribute("Escaped") == true then
		humanoid.WalkSpeed = 0
	elseif round.getState() ~= "Playing" then
		humanoid.WalkSpeed = Config.WalkSpeed
	elseif round.isRole(player, "Monster") then
		humanoid.WalkSpeed = if player:GetAttribute("Sprinting") == true
			then Config.MonsterSprintSpeed
			else Config.MonsterWalkSpeed
	else
		humanoid.WalkSpeed = if player:GetAttribute("Sprinting") == true then Config.SprintSpeed else Config.WalkSpeed
	end
end

local function setHighlight(player: Player, enabled: boolean)
	local character = player.Character
	if not character then
		return
	end
	local existing = character:FindFirstChild("MonsterHighlight")
	if enabled and not existing then
		local highlight = Instance.new("Highlight")
		highlight.Name = "MonsterHighlight"
		highlight.FillColor = Color3.fromRGB(155, 20, 20)
		highlight.FillTransparency = 0.45
		highlight.OutlineColor = Color3.fromRGB(255, 80, 80)
		highlight.Parent = character
	elseif existing and not enabled then
		existing:Destroy()
	end
end

local function raycastLine(origin: Vector3, target: Vector3, ignored: Instance): RaycastResult?
	local direction = target - origin
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ignored }
	params.IgnoreWater = true
	return workspace:Raycast(origin, direction, params)
end

local function validLookingDirection(player: Player, value: unknown): Vector3?
	if not RemoteGuard.isFiniteVector3(value) then
		return nil
	end
	local direction = value :: Vector3
	local magnitude = direction.Magnitude
	if magnitude < 0.8 or magnitude > 1.2 then
		return nil
	end
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not head or not head:IsA("BasePart") or not root or not root:IsA("BasePart") then
		return nil
	end
	if direction.Unit:Dot(root.CFrame.LookVector) < -0.75 then
		return nil
	end
	return direction.Unit
end

local function updateTerror(survivor: Player, monster: Player?, deltaTime: number)
	if not round.isAlive(survivor) or survivor:GetAttribute("Escaped") == true then
		return
	end

	local current = tonumber(survivor:GetAttribute("Terror")) or 0
	local looking = false
	local character = survivor.Character
	if not character then
		return
	end
	local head = character and character:FindFirstChild("Head")
	local monsterCharacter = if monster then monster.Character else nil
	if
		monster
		and monster:GetAttribute("Transformed") == true
		and monsterCharacter
		and head
		and head:IsA("BasePart")
	then
		local monsterHead = monsterCharacter:FindFirstChild("Head")
		if monsterHead and monsterHead:IsA("BasePart") then
			local toMonster = monsterHead.Position - head.Position
			local distance = toMonster.Magnitude
			if distance > 0 and distance <= Config.TerrorMaxDistance then
				local direction = round.getLookDirection(survivor) or head.CFrame.LookVector
				if direction:Dot(toMonster.Unit) >= math.cos(Config.TerrorViewAngle) then
					local result = raycastLine(head.Position, monsterHead.Position, character)
					looking = result == nil or result.Instance:IsDescendantOf(monsterCharacter)
				end
			end
		end
	end

	local grace = terrorGrace[survivor] or 0
	if looking then
		terrorGrace[survivor] = Config.TerrorGrace
		current = GameRules.nextTerror(current, true, deltaTime, Config.TerrorRate, Config.TerrorDecay, 0)
	else
		grace = math.max(0, grace - deltaTime)
		terrorGrace[survivor] = grace
		current = GameRules.nextTerror(current, false, deltaTime, Config.TerrorRate, Config.TerrorDecay, grace)
	end

	survivor:SetAttribute("Terror", math.floor(current))
	if current >= 100 then
		survivor:SetAttribute("Alive", false)
		survivor:SetAttribute("Sprinting", false)
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Health = 0
		end
		Network.get("Toast"):FireClient(survivor, "La terreur vous a consumé.")
	end
end

local function clearRoundAbilities()
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Transformed", false)
		player:SetAttribute("Sprinting", false)
		setHighlight(player, false)
		setHumanoidSpeed(player)
	end
	table.clear(attackReadyAt)
	table.clear(transformReadyAt)
	table.clear(transformEndAt)
	table.clear(terrorGrace)
	table.clear(lookUpdateAt)
	table.clear(sprintRequestAt)
end

function MonsterService.start(roundService: any)
	round = roundService

	Network.get("RequestTransform").OnServerEvent:Connect(function(player)
		if round.getState() ~= "Playing" or not round.isRole(player, "Monster") or not round.isAlive(player) then
			return
		end
		local now = workspace:GetServerTimeNow()
		if player:GetAttribute("Transformed") == true then
			player:SetAttribute("Transformed", false)
			transformEndAt[player] = nil
			transformReadyAt[player] = now + Config.TransformCooldown
			setHighlight(player, false)
			setHumanoidSpeed(player)
			return
		end
		if now < (transformReadyAt[player] or 0) then
			Network.get("Toast"):FireClient(player, "Transformation en recharge.")
			return
		end
		player:SetAttribute("Transformed", true)
		transformEndAt[player] = now + Config.TransformDuration
		transformReadyAt[player] = now + Config.TransformCooldown
		setHighlight(player, true)
		setHumanoidSpeed(player)
	end)

	Network.get("RequestSprint").OnServerEvent:Connect(function(player, sprinting: unknown)
		if not RemoteGuard.isBoolean(sprinting) then
			return
		end
		if
			round.getState() ~= "Playing"
			or (not round.isRole(player, "Monster") and not round.isRole(player, "Survivor"))
			or not round.isAlive(player)
			or player:GetAttribute("Escaped") == true
		then
			player:SetAttribute("Sprinting", false)
			setHumanoidSpeed(player)
			return
		end

		local now = workspace:GetServerTimeNow()
		if sprinting and now - (sprintRequestAt[player] or 0) < Config.SprintRequestInterval then
			return
		end
		if sprinting then
			sprintRequestAt[player] = now
		end
		local stamina = tonumber(player:GetAttribute("Stamina")) or Config.MaxStamina
		player:SetAttribute("Sprinting", sprinting and stamina > 0)
		setHumanoidSpeed(player)
	end)

	Network.get("RequestAttack").OnServerEvent:Connect(function(player)
		if
			round.getState() ~= "Playing"
			or not round.isRole(player, "Monster")
			or player:GetAttribute("Transformed") ~= true
			or not round.isAlive(player)
		then
			return
		end
		local now = workspace:GetServerTimeNow()
		if now < (attackReadyAt[player] or 0) then
			return
		end

		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local head = character and character:FindFirstChild("Head")
		if not character or not root or not root:IsA("BasePart") or not head or not head:IsA("BasePart") then
			return
		end
		attackReadyAt[player] = now + Config.MonsterAttackCooldown

		for _, survivor in Players:GetPlayers() do
			if
				round.isRole(survivor, "Survivor")
				and round.isAlive(survivor)
				and survivor:GetAttribute("Escaped") ~= true
			then
				local targetCharacter = survivor.Character
				local targetRoot = targetCharacter and targetCharacter:FindFirstChild("HumanoidRootPart")
				if targetCharacter and targetRoot and targetRoot:IsA("BasePart") then
					local offset = targetRoot.Position - root.Position
					if
						offset.Magnitude <= Config.MonsterAttackRange
						and head.CFrame.LookVector:Dot(offset.Unit) >= 0.1
					then
						local result = raycastLine(head.Position, targetRoot.Position, character)
						if result == nil or (targetCharacter and result.Instance:IsDescendantOf(targetCharacter)) then
							survivor:SetAttribute("Alive", false)
							survivor:SetAttribute("Sprinting", false)
							setNumberAttribute(survivor, "Terror", 0)
							local humanoid = survivor.Character and survivor.Character:FindFirstChildOfClass("Humanoid")
							if humanoid then
								humanoid.Health = 0
							end
							Network.get("Toast"):FireClient(survivor, "Vous avez été éliminé.")
							break
						end
					end
				end
			end
		end
	end)

	Network.get("UpdateLookDirection").OnServerEvent:Connect(function(player, value: unknown)
		if round.getState() ~= "Playing" or not round.isRole(player, "Survivor") or not round.isAlive(player) then
			return
		end
		local now = workspace:GetServerTimeNow()
		if now - (lookUpdateAt[player] or 0) < 0.08 then
			return
		end
		local direction = validLookingDirection(player, value)
		if not direction then
			return
		end
		lookUpdateAt[player] = now
		round.setLookDirection(player, direction)
	end)

	Players.PlayerRemoving:Connect(function(player)
		attackReadyAt[player] = nil
		transformReadyAt[player] = nil
		transformEndAt[player] = nil
		sprintRequestAt[player] = nil
		lookUpdateAt[player] = nil
		terrorGrace[player] = nil
	end)

	task.spawn(function()
		local wasPlaying = false
		while true do
			task.wait(Config.GameplayStep)
			local playing = round.getState() == "Playing"
			if not playing then
				if wasPlaying then
					clearRoundAbilities()
				end
				wasPlaying = false
				continue
			end
			if not wasPlaying then
				table.clear(attackReadyAt)
				table.clear(transformReadyAt)
				table.clear(transformEndAt)
				table.clear(terrorGrace)
				table.clear(lookUpdateAt)
				table.clear(sprintRequestAt)
				wasPlaying = true
			end

			local now = workspace:GetServerTimeNow()
			for player, endAt in transformEndAt do
				if endAt <= now then
					transformEndAt[player] = nil
					player:SetAttribute("Transformed", false)
					setHighlight(player, false)
					setHumanoidSpeed(player)
				end
			end

			local monster = round.getMonster()
			for _, player in Players:GetPlayers() do
				if round.isRole(player, "Survivor") then
					updateTerror(player, monster, Config.GameplayStep)
				end

				local stamina = tonumber(player:GetAttribute("Stamina")) or Config.MaxStamina
				if
					player:GetAttribute("Sprinting") == true
					and round.isAlive(player)
					and player:GetAttribute("Escaped") ~= true
				then
					stamina = math.max(0, stamina - Config.SprintDrain * Config.GameplayStep)
					if stamina <= 0 then
						player:SetAttribute("Sprinting", false)
					end
				else
					stamina = math.min(Config.MaxStamina, stamina + Config.SprintRegen * Config.GameplayStep)
				end
				player:SetAttribute("Stamina", math.floor(stamina))
				setHumanoidSpeed(player)
			end
		end
	end)
end

return MonsterService
