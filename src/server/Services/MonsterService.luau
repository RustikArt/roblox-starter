--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameRules = require(ReplicatedStorage.Shared.GameRules)
local Network = require(ReplicatedStorage.Shared.Network)
local RemoteGuard = require(ReplicatedStorage.Shared.RemoteGuard)

local MonsterService = {}

local round: any = nil
local mapService: any = nil
local attackReadyAt: { [Player]: number } = {}
local teleportReadyAt: { [Player]: number } = {}
local sprintRequestAt: { [Player]: number } = {}
local lookUpdateAt: { [Player]: number } = {}
local terrorGrace: { [Player]: number } = {}
local styledCharacters: { [Player]: Model } = {}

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
	local horizontalDirection = Vector3.new(direction.X, 0, direction.Z)
	local horizontalFacing = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if horizontalDirection.Magnitude < 0.25 or horizontalFacing.Magnitude < 0.25 then
		return nil
	end
	if horizontalDirection.Unit:Dot(horizontalFacing.Unit) < math.cos(Config.TerrorViewAngle * 0.5) then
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
	if monster and monsterCharacter and head and head:IsA("BasePart") then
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
		player:SetAttribute("Sprinting", false)
		setHumanoidSpeed(player)
	end
	table.clear(attackReadyAt)
	table.clear(teleportReadyAt)
	table.clear(terrorGrace)
	table.clear(lookUpdateAt)
	table.clear(sprintRequestAt)
end

local function styleMonster(player: Player)
	local character = player.Character
	if not character or styledCharacters[player] == character then
		return
	end
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end

	character:ScaleTo(Config.MonsterScale)
	local scaledHead = character:FindFirstChild("Head")
	if not scaledHead or not scaledHead:IsA("BasePart") then
		return
	end
	for index, side in { -1, 1 } do
		local eye = Instance.new("Part")
		eye.Name = `UnevenEye{index}`
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.new(0.22, 0.16, 0.12)
		eye.Material = Enum.Material.Neon
		eye.Color = if index == 1 then Color3.fromRGB(205, 48, 34) else Color3.fromRGB(184, 164, 119)
		eye.Anchored = false
		eye.Massless = true
		eye.CanCollide = false
		eye.CanQuery = false
		eye.CFrame = scaledHead.CFrame
			* CFrame.new(side * scaledHead.Size.X * 0.18, scaledHead.Size.Y * 0.08, -scaledHead.Size.Z * 0.52)
		eye.Parent = character
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = scaledHead
		weld.Part1 = eye
		weld.Parent = eye
	end
	styledCharacters[player] = character
end

function MonsterService.start(roundService: any, mapServiceInstance: any)
	round = roundService
	mapService = mapServiceInstance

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
		if round.getState() ~= "Playing" or not round.isRole(player, "Monster") or not round.isAlive(player) then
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

	Network.get("RequestTeleport").OnServerEvent:Connect(function(player, value: unknown)
		if
			round.getState() ~= "Playing"
			or not round.isRole(player, "Monster")
			or not round.isAlive(player)
			or not RemoteGuard.isIntegerInRange(value, 1, 3)
		then
			return
		end

		local now = workspace:GetServerTimeNow()
		if now < (teleportReadyAt[player] or 0) then
			Network.get("Toast"):FireClient(player, "Téléportation en recharge.")
			return
		end

		local destination = mapService.getTeleportDestination(value :: number)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not destination or not destination.Parent or not root or not root:IsA("BasePart") then
			return
		end

		teleportReadyAt[player] = now + Config.MonsterTeleportCooldown
		root.CFrame = destination.CFrame + Vector3.new(0, 3, 0)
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
		teleportReadyAt[player] = nil
		sprintRequestAt[player] = nil
		lookUpdateAt[player] = nil
		terrorGrace[player] = nil
		styledCharacters[player] = nil
	end)

	task.spawn(function()
		local wasPlaying = false
		while true do
			task.wait(Config.GameplayStep)
			local currentRoundState = round.getState()
			if currentRoundState == "Preparing" then
				local selectedMonster = round.getMonster()
				if selectedMonster then
					styleMonster(selectedMonster)
				end
			end
			local playing = currentRoundState == "Playing"
			if not playing then
				if wasPlaying then
					clearRoundAbilities()
				end
				wasPlaying = false
				continue
			end
			if not wasPlaying then
				table.clear(attackReadyAt)
				table.clear(teleportReadyAt)
				table.clear(terrorGrace)
				table.clear(lookUpdateAt)
				table.clear(sprintRequestAt)
				wasPlaying = true
			end

			local monster = round.getMonster()
			for _, player in Players:GetPlayers() do
				if round.isRole(player, "Monster") then
					styleMonster(player)
				end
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
