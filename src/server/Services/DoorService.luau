--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local MapReferences = require(script.Parent.MapReferences)

local DoorService = {}

local round: any = nil
local doors: { [BasePart]: { closedCFrame: CFrame, isOpen: boolean, prompt: ProximityPrompt } } = {}
local lastUseAt: { [Player]: number } = {}

local function setDoorOpen(door: BasePart, open: boolean, animate: boolean)
	local data = doors[door]
	if not data then
		return
	end
	data.isOpen = open
	data.prompt.ActionText = if open then "Fermer" else "Ouvrir"
	door.CanCollide = not open
	door.CanQuery = not open
	local target = if open then data.closedCFrame * CFrame.Angles(0, math.rad(90), 0) else data.closedCFrame
	if animate then
		TweenService:Create(
			door,
			TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CFrame = target, Transparency = if open then 0.15 else 0 }
		):Play()
	else
		door.CFrame = target
		door.Transparency = if open then 0.15 else 0
	end
end

local function canInteract(player: Player, door: BasePart): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return false
	end
	if (root.Position - door.Position).Magnitude > Config.InteractionDistance + 1 then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	local result = workspace:Raycast(root.Position, door.Position - root.Position, params)
	return result == nil or result.Instance == door or result.Instance:IsDescendantOf(door)
end

function DoorService.reset()
	for door in doors do
		setDoorOpen(door, false, false)
	end
	table.clear(lastUseAt)
end

function DoorService.start(roundService: any)
	round = roundService
	local manor = MapReferences.getManor(MapReferences.getMap())
	local geometry = manor:FindFirstChild("Geometry")
	assert(geometry and geometry:IsA("Folder"), "Manor.Geometry must be a Folder")

	for _, instance in geometry:GetChildren() do
		if instance:IsA("BasePart") and string.match(instance.Name, "^Door_") then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "DoorPrompt"
			prompt.ActionText = "Ouvrir"
			prompt.ObjectText = "Porte"
			prompt.HoldDuration = 0.15
			prompt.MaxActivationDistance = Config.InteractionDistance
			prompt.RequiresLineOfSight = true
			prompt.Parent = instance
			doors[instance] = {
				closedCFrame = instance.CFrame,
				isOpen = false,
				prompt = prompt,
			}
			prompt.Triggered:Connect(function(player)
				local state = round.getState()
				local inActivePhase = state == "Playing" or (state == "Preparing" and round.isRole(player, "Survivor"))
				if
					not inActivePhase
					or not round.isAlive(player)
					or (not round.isRole(player, "Survivor") and not round.isRole(player, "Monster"))
					or not canInteract(player, instance)
				then
					return
				end
				local now = workspace:GetServerTimeNow()
				if now - (lastUseAt[player] or 0) < 0.5 then
					return
				end
				lastUseAt[player] = now
				setDoorOpen(instance, not doors[instance].isOpen, true)
			end)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		lastUseAt[player] = nil
	end)
end

return DoorService
