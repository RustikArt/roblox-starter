--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameRules = require(ReplicatedStorage.Shared.GameRules)
local Network = require(ReplicatedStorage.Shared.Network)

local MonsterService = {}

local round: any = nil
local attackReadyAt: { [Player]: number } = {}
local transformReadyAt: { [Player]: number } = {}
local transformEndAt: { [Player]: number } = {}
local terrorGrace: { [Player]: number } = {}

local function setHumanoidSpeed(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		if round.isRole(player, "Monster") then
			humanoid.WalkSpeed = if player:GetAttribute("Sprinting") == true
				then Config.MonsterSprintSpeed
				else Config.MonsterWalkSpeed
		else
			humanoid.WalkSpeed = if player:GetAttribute("Sprinting") == true
				then Config.SprintSpeed
				else Config.WalkSpeed
		end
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

local function setTransformed(player: Player, enabled: boolean)
	if not round.isRole(player, "Monster") or round.getState() ~= "Playing" then
		return
	end
	player:SetAttribute("Transformed", enabled)
	setHighlight(player, enabled)
	setHumanoidSpeed(player)
end

local function raycastLine(origin: Vector3, target: Vector3, ignored: Instance): RaycastResult?
	local direction = target - origin
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ignored }
	params.IgnoreWater = true
	return workspace:Raycast(origin, direction, params)
end

function MonsterService.start(roundService: any)
	round = roundService

	Network.get("RequestTransform").OnServerEvent:Connect(function(player)
		if round.getState() ~= "Playing" or not round.isRole(player, "Monster") then
			return
		end
		local now = workspace:GetServerTimeNow()
		if player:GetAttribute("Transformed") == true then
			setTransformed(player, false)
			transformReadyAt[player] = now + Config.TransformCooldown
			return
		end
		if now < (transformReadyAt[player] or 0) then
			Network.get("Toast"):FireClient(player, "Transformation en recharge.")
			return
		end
		setTransformed(player, true)
		transformEndAt[player] = now + Config.TransformDuration
		transformReadyAt[player] = now + Config.TransformCooldown
	end)

	Network.get("RequestSprint").OnServerEvent:Connect(function(player, sprinting: unknown)
		if typeof(sprinting) ~= "boolean" or round.getState() == "Waiting" then
			return
		end
		local stamina = tonumber(player:GetAttribute("Stamina")) or Config.MaxStamina
		if sprinting and stamina <= 0 then
			sprinting = false
		end
		player:SetAttribute("Sprinting", sprinting)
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
		local monsterRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not monsterRoot or not monsterRoot:IsA("BasePart") then
			return
		end
		attackReadyAt[player] = now + Config.MonsterAttackCooldown
		for _, survivor in Players:GetPlayers() do
			if
				round.isRole(survivor, "Survivor")
				and round.isAlive(survivor)
				and survivor:GetAttribute("Escaped") ~= true
			then
				local survivorRoot = survivor.Character and survivor.Character:FindFirstChild("HumanoidRootPart")
				if survivorRoot and survivorRoot:IsA("BasePart") then
					local distance = (survivorRoot.Position - monsterRoot.Position).Magnitude
					if distance <= Config.MonsterAttackRange then
						local monsterCharacter = player.Character
						if not monsterCharacter then
							continue
						end
						local attackResult = raycastLine(monsterRoot.Position, survivorRoot.Position, monsterCharacter)
						if attackResult == nil or attackResult.Instance:IsDescendantOf(survivor.Character) then
							survivor:SetAttribute("Alive", false)
							survivor:SetAttribute("Terror", 0)
							local humanoid = survivor.Character and survivor.Character:FindFirstChildOfClass("Humanoid")
							if humanoid then
								humanoid.Health = 0
							end
							Network.get("Toast"):FireClient(survivor, "Vous avez été éliminé.")
						end
					end
				end
			end
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("Transformed", false)
		player:SetAttribute("Sprinting", false)
	end)
	Players.PlayerRemoving:Connect(function(player)
		attackReadyAt[player] = nil
		transformReadyAt[player] = nil
		transformEndAt[player] = nil
		terrorGrace[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(0.1)
			local now = workspace:GetServerTimeNow()
			if round.getState() ~= "Playing" then
				continue
			end

			for player, endAt in transformEndAt do
				if endAt <= now then
					transformEndAt[player] = nil
					setTransformed(player, false)
				end
			end

			local monster = round.getMonster()
			if monster and monster.Character then
				local monsterHead = monster.Character:FindFirstChild("Head")
				local monsterRoot = monster.Character:FindFirstChild("HumanoidRootPart")
				if monsterHead and monsterHead:IsA("BasePart") and monsterRoot and monsterRoot:IsA("BasePart") then
					if monster:GetAttribute("Transformed") == true then
						for _, survivor in Players:GetPlayers() do
							if round.isRole(survivor, "Survivor") and round.isAlive(survivor) then
								local character = survivor.Character
								local head = character and character:FindFirstChild("Head")
								local root = character and character:FindFirstChild("HumanoidRootPart")
								if head and head:IsA("BasePart") and root and root:IsA("BasePart") then
									local fromMonster = monsterRoot.Position
									local fromHead = head.Position
									local toMonster = (fromMonster - fromHead)
									local distance = toMonster.Magnitude
									local looking = false
									if distance <= Config.TerrorMaxDistance and distance > 0 then
										local viewDirection = head.CFrame.LookVector
										local viewToMonster = toMonster.Unit
										local dot = viewDirection:Dot(viewToMonster)
										if dot >= math.cos(Config.TerrorViewAngle) then
											local result = raycastLine(fromHead, fromMonster, character)
											looking = result == nil or result.Instance:IsDescendantOf(monster.Character)
										end
									end

									local current = tonumber(survivor:GetAttribute("Terror")) or 0
									local grace = terrorGrace[survivor] or 0
									if looking then
										terrorGrace[survivor] = Config.TerrorGrace
										current = GameRules.nextTerror(
											current,
											true,
											0.1,
											Config.TerrorRate,
											Config.TerrorDecay,
											0
										)
									else
										if grace > 0 then
											terrorGrace[survivor] = grace - 0.1
										end
										current = GameRules.nextTerror(
											current,
											false,
											0.1,
											Config.TerrorRate,
											Config.TerrorDecay,
											terrorGrace[survivor] or 0
										)
									end
									survivor:SetAttribute("Terror", math.floor(current))
									if current >= 100 then
										survivor:SetAttribute("Alive", false)
										local humanoid = character:FindFirstChildOfClass("Humanoid")
										if humanoid then
											humanoid.Health = 0
										end
										Network.get("Toast"):FireClient(survivor, "La terreur vous a consumé.")
									end
								end
							end
						end
					end
				end
			end

			for _, player in Players:GetPlayers() do
				local stamina = tonumber(player:GetAttribute("Stamina")) or Config.MaxStamina
				if player:GetAttribute("Sprinting") == true and player:GetAttribute("Alive") ~= false then
					stamina = math.max(0, stamina - Config.SprintDrain * 0.1)
				else
					stamina = math.min(Config.MaxStamina, stamina + Config.SprintRegen * 0.1)
				end
				player:SetAttribute("Stamina", math.floor(stamina))
				setHumanoidSpeed(player)
			end
		end
	end)
end

return MonsterService
