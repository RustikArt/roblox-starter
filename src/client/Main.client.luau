--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Network = require(Shared:WaitForChild("Network"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local gui = Instance.new("ScreenGui")
gui.Name = "ManorHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function label(name: string, position: UDim2, size: UDim2, text: string)
	local result = Instance.new("TextLabel")
	result.Name = name
	result.Position = position
	result.Size = size
	result.BackgroundColor3 = Color3.fromRGB(12, 12, 14)
	result.BackgroundTransparency = 0.25
	result.BorderSizePixel = 0
	result.Font = Enum.Font.Gotham
	result.TextColor3 = Color3.fromRGB(235, 235, 235)
	result.TextStrokeTransparency = 0.7
	result.TextWrapped = true
	result.Text = text
	result.Parent = gui
	return result
end

local status = label("Status", UDim2.fromScale(0.02, 0.03), UDim2.fromOffset(330, 56), "En attente de joueurs")
local objectives = label("Objectives", UDim2.fromScale(0.02, 0.12), UDim2.fromOffset(330, 170), "")
local action = label("Action", UDim2.new(0.5, -180, 0.82, 0), UDim2.fromOffset(360, 48), "")
local bar = Instance.new("Frame")
bar.Name = "TerrorBar"
bar.Position = UDim2.new(0.5, -150, 0.93, 0)
bar.Size = UDim2.fromOffset(300, 16)
bar.BackgroundColor3 = Color3.fromRGB(30, 30, 32)
bar.BorderSizePixel = 0
bar.Parent = gui

local terrorFill = Instance.new("Frame")
terrorFill.Name = "Fill"
terrorFill.Size = UDim2.fromScale(0, 1)
terrorFill.BackgroundColor3 = Color3.fromRGB(180, 25, 25)
terrorFill.BorderSizePixel = 0
terrorFill.Parent = bar

local toast = label("Toast", UDim2.new(0.5, -300, 0.08, 0), UDim2.fromOffset(600, 52), "")
toast.BackgroundTransparency = 1
toast.TextSize = 24
toast.Visible = false

local currentRole = "None"
local missionText = ""

local function updateObjectiveText()
	local progress = tostring(player:GetAttribute("MissionProgress") or "0|0|0|0|0|0")
	local parts = string.split(progress, "|")
	local fuses = parts[1] or "0"
	local cards = parts[2] or "0"
	local cores = parts[3] or "0"
	if currentRole == "Monster" then
		local survivors = tonumber(player:GetAttribute("AliveSurvivors")) or 0
		missionText = `CHASSE\nSurvivants restants: {survivors}\n\nT / X: transformation\nE: attaque\nMaj: course`
	else
		missionText = `OBJECTIFS\n`
			.. `1. Fusibles: {fuses}/3\n`
			.. `2. Cartes: {cards}/3\n`
			.. `3. Modules: {cores}/3\n\n`
			.. `Maj: courir`
	end
	objectives.Text = missionText
end

Network.get("State").OnClientEvent:Connect(function(payload: string)
	local parts = string.split(payload, "|")
	local roundState = parts[1] or "Waiting"
	local remaining = tonumber(parts[2]) or 0
	currentRole = parts[3] or "None"
	local alive = tonumber(parts[4]) or 0
	local escaped = tonumber(parts[5]) or 0
	local terror = tonumber(parts[6]) or 0
	local stamina = tonumber(parts[7]) or Config.MaxStamina

	player:SetAttribute("AliveSurvivors", alive)
	if roundState == "Waiting" then
		status.Text = "En attente: minimum 3 joueurs"
	elseif roundState == "Countdown" then
		status.Text = `Début dans {remaining}s`
	elseif roundState == "Preparing" then
		status.Text = "Préparation: explorez le manoir"
	elseif roundState == "Playing" then
		status.Text = `Temps: {remaining}s  |  Échappés: {escaped}`
	elseif roundState == "Ended" then
		status.Text = "Fin de partie"
	end
	terrorFill.Size = UDim2.fromScale(math.clamp(terror / 100, 0, 1), 1)
	bar.Visible = currentRole == "Survivor"
	updateObjectiveText()
	if currentRole == "Survivor" and player:GetAttribute("Alive") == false then
		action.Text = "Vous êtes spectateur"
	else
		action.Text = `Endurance: {stamina}`
	end
end)

Network.get("Toast").OnClientEvent:Connect(function(message: string)
	toast.Text = message
	toast.Visible = true
	task.delay(3, function()
		toast.Visible = false
	end)
end)

Network.get("Prompt").OnClientEvent:Connect(function(message: string)
	action.Text = message
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		Network.get("RequestSprint"):FireServer(true)
	elseif input.KeyCode == Enum.KeyCode.T or input.KeyCode == Enum.KeyCode.X then
		Network.get("RequestTransform"):FireServer()
	elseif input.KeyCode == Enum.KeyCode.E then
		Network.get("RequestAttack"):FireServer()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		Network.get("RequestSprint"):FireServer(false)
	end
end)

Network.get("RequestInteract").OnClientEvent:Connect(function(_kind: string)
	Network.get("RequestInteract"):FireServer()
end)

task.spawn(function()
	while true do
		task.wait(1)
		if player:GetAttribute("Alive") == false then
			for _, survivor in Players:GetPlayers() do
				if survivor ~= player and survivor:GetAttribute("Alive") ~= false then
					local character = survivor.Character
					local head = character and character:FindFirstChild("Head")
					if head and head:IsA("BasePart") then
						camera.CameraSubject = head
						break
					end
				end
			end
		else
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				camera.CameraSubject = humanoid
			end
		end
		updateObjectiveText()
	end
end)

print(`[{Config.GameName}] client started`)
