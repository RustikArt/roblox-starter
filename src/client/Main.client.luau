--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Network = require(ReplicatedStorage.Shared.Network)

type RoundPayload = {
	roundState: string,
	remaining: number,
	role: string,
	aliveSurvivors: number,
	escapedSurvivors: number,
	terror: number,
	stamina: number,
	isAlive: boolean,
}

type MissionPayload = {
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

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local roundState = "Waiting"
local currentRole = "Waiting"
local alive = true
local missionState: MissionPayload = {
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

local gui = Instance.new("ScreenGui")
gui.Name = "ManorHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

local function makeLabel(name: string, position: UDim2, size: UDim2, text: string, textSize: number): TextLabel
	local result = Instance.new("TextLabel")
	result.Name = name
	result.Position = position
	result.Size = size
	result.BackgroundColor3 = Color3.fromRGB(12, 12, 15)
	result.BackgroundTransparency = 0.22
	result.BorderSizePixel = 0
	result.Font = Enum.Font.GothamMedium
	result.TextColor3 = Color3.fromRGB(238, 238, 238)
	result.TextSize = textSize
	result.TextStrokeTransparency = 0.85
	result.TextWrapped = true
	result.TextXAlignment = Enum.TextXAlignment.Left
	result.TextYAlignment = Enum.TextYAlignment.Center
	result.Text = text
	result.Parent = gui
	return result
end

local statusLabel =
	makeLabel("Status", UDim2.fromScale(0.02, 0.025), UDim2.fromOffset(360, 42), "En attente de joueurs", 18)
local roleLabel = makeLabel("Role", UDim2.fromScale(0.02, 0.08), UDim2.fromOffset(360, 34), "", 15)
local objectivesLabel = makeLabel("Objectives", UDim2.fromScale(0.02, 0.13), UDim2.fromOffset(360, 166), "", 15)
objectivesLabel.TextYAlignment = Enum.TextYAlignment.Top
objectivesLabel.Text = "En attente d'une partie..."

local toastLabel = makeLabel("Toast", UDim2.new(0.5, -280, 0.12, 0), UDim2.fromOffset(560, 48), "", 21)
toastLabel.TextXAlignment = Enum.TextXAlignment.Center
toastLabel.BackgroundTransparency = 0.15
toastLabel.Visible = false

local function makeBar(name: string, position: UDim2, width: number, color: Color3): (Frame, Frame)
	local background = Instance.new("Frame")
	background.Name = name
	background.Position = position
	background.Size = UDim2.fromOffset(width, 15)
	background.BackgroundColor3 = Color3.fromRGB(27, 27, 31)
	background.BackgroundTransparency = 0.1
	background.BorderSizePixel = 0
	background.Parent = gui

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = background
	return fill, background
end

local terrorFill, terrorBar = makeBar("TerrorBar", UDim2.new(0.5, -150, 0.94, 0), 300, Color3.fromRGB(190, 32, 38))
local staminaFill, staminaBar = makeBar("StaminaBar", UDim2.new(0.5, -150, 0.97, 0), 300, Color3.fromRGB(55, 175, 125))

local touchPanel = Instance.new("Frame")
touchPanel.Name = "MobileActions"
touchPanel.AnchorPoint = Vector2.new(1, 1)
touchPanel.Position = UDim2.new(1, -14, 1, -68)
touchPanel.Size = UDim2.fromOffset(174, 48)
touchPanel.BackgroundTransparency = 1
touchPanel.Visible = UserInputService.TouchEnabled
touchPanel.Parent = gui

local function makeTouchButton(name: string, text: string, x: number): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Position = UDim2.fromOffset(x, 0)
	button.Size = UDim2.fromOffset(52, 40)
	button.BackgroundColor3 = Color3.fromRGB(28, 29, 34)
	button.BackgroundTransparency = 0.38
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.Text = text
	button.TextColor3 = Color3.fromRGB(240, 240, 240)
	button.TextSize = 11
	button.TextTransparency = 0.1
	button.AutoButtonColor = true
	button.Parent = touchPanel

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button
	return button
end

local sprintButton = makeTouchButton("SprintButton", "SPRINT", 0)
local transformButton = makeTouchButton("TransformButton", "FORM", 61)
local attackButton = makeTouchButton("AttackButton", "ATTAQUE", 122)

local function findGameplayContext(): InputContext?
	for _, folder in ReplicatedStorage:GetChildren() do
		if folder.Name == "Inputs" and folder:IsA("Folder") then
			local context = folder:FindFirstChild("Gameplay")
			if context and context:IsA("InputContext") then
				return context
			end
		end
	end
	return nil
end

local gameplayInputs = findGameplayContext()
local contextDeadline = os.clock() + 10
while not gameplayInputs and os.clock() < contextDeadline do
	task.wait(0.1)
	gameplayInputs = findGameplayContext()
end
assert(gameplayInputs, "ReplicatedStorage.Inputs.Gameplay InputContext is missing")

local sprintAction = gameplayInputs:WaitForChild("Sprint") :: InputAction
local transformAction = gameplayInputs:WaitForChild("Transform") :: InputAction
local attackAction = gameplayInputs:WaitForChild("Attack") :: InputAction

local sprintTouchBinding = sprintAction:WaitForChild("Touch") :: InputBinding
local transformTouchBinding = transformAction:WaitForChild("Touch") :: InputBinding
local attackTouchBinding = attackAction:WaitForChild("Touch") :: InputBinding
sprintTouchBinding.UIButton = sprintButton
transformTouchBinding.UIButton = transformButton
attackTouchBinding.UIButton = attackButton

local function missionStatus(done: boolean): string
	return if done then "✓ terminé" else "à faire"
end

local function updateHud(statePayload: RoundPayload?)
	local remaining = if statePayload then statePayload.remaining else 0
	if roundState == "Waiting" then
		statusLabel.Text = `Lobby — {#Players:GetPlayers()} joueur(s), minimum {Config.MinPlayers}`
	elseif roundState == "Countdown" then
		statusLabel.Text = `Début de partie dans {remaining}s`
	elseif roundState == "Preparing" then
		statusLabel.Text = `Préparation — {remaining}s`
	elseif roundState == "Playing" then
		statusLabel.Text = `Manoir — {remaining // 60}:{string.format("%02d", remaining % 60)}`
	elseif roundState == "Ended" then
		statusLabel.Text = `Manche terminée — retour au lobby dans {remaining}s`
	end

	if currentRole == "Monster" then
		roleLabel.Text = "MONSTRE — votre identité reste secrète sous forme humaine"
		objectivesLabel.Text = if roundState == "Playing"
			then `CHASSE\nSurvivants vivants: {statePayload and statePayload.aliveSurvivors or 0}\n\nT: transformation\nClic / gâchette: attaque\nMaj / clic stick: sprint`
			else "Votre rôle est caché jusqu'au début de la manche."
	elseif currentRole == "Survivor" then
		roleLabel.Text = if alive
			then "SURVIVANT — coopérez et gardez un œil sur les autres"
			else "ÉLIMINÉ — vous observez les survivants"
		objectivesLabel.Text = `OBJECTIFS PARTAGÉS\n`
			.. `1. Fusibles: {missionState.fusesCollected}/{Config.MissionItemCount} — {missionStatus(
				missionState.powerRestored
			)}\n`
			.. `   Dans l'inventaire: {missionState.fuseInventory}\n`
			.. `2. Cartes: {missionState.cardsCollected}/{Config.MissionItemCount} — {missionStatus(
				missionState.vaultUnlocked
			)}\n`
			.. `   Dans l'inventaire: {missionState.cardInventory}\n`
			.. `3. Modules: {missionState.coresCollected}/{Config.MissionItemCount} — {missionStatus(
				missionState.exitPowered
			)}\n`
			.. `   Dans l'inventaire: {missionState.coreInventory}\n`
			.. `ProximityPrompt: interagir`
	elseif currentRole == "Spectator" then
		roleLabel.Text = "SPECTATEUR — vous rejoindrez la prochaine manche"
		objectivesLabel.Text = "Vous pouvez observer le déroulement de la partie."
	else
		roleLabel.Text = "En attente de votre rôle..."
		objectivesLabel.Text = "Le manoir nécessite au moins 3 joueurs."
	end

	local isPlayingSurvivor = roundState == "Playing" and currentRole == "Survivor"
	local isPlayingMonster = roundState == "Playing" and currentRole == "Monster"
	terrorBar.Visible = isPlayingSurvivor and alive
	staminaBar.Visible = roundState == "Playing" and (currentRole == "Survivor" or currentRole == "Monster")
	sprintButton.Visible = isPlayingSurvivor or isPlayingMonster
	transformButton.Visible = isPlayingMonster
	attackButton.Visible = isPlayingMonster

	if statePayload then
		terrorFill.Size = UDim2.fromScale(math.clamp(statePayload.terror / 100, 0, 1), 1)
		staminaFill.Size = UDim2.fromScale(math.clamp(statePayload.stamina / Config.MaxStamina, 0, 1), 1)
	end
end

local currentStatePayload: RoundPayload? = nil
Network.get("State").OnClientEvent:Connect(function(payload: RoundPayload)
	currentStatePayload = payload
	roundState = payload.roundState
	currentRole = payload.role
	alive = payload.isAlive
	updateHud(payload)
end)

Network.get("MissionState").OnClientEvent:Connect(function(payload: MissionPayload)
	missionState = payload
	updateHud(currentStatePayload)
end)

local toastId = 0
Network.get("Toast").OnClientEvent:Connect(function(message: string)
	toastId += 1
	local currentToastId = toastId
	toastLabel.Text = message
	toastLabel.Visible = true
	task.delay(3, function()
		if toastId == currentToastId then
			toastLabel.Visible = false
		end
	end)
end)

sprintAction.Pressed:Connect(function()
	Network.get("RequestSprint"):FireServer(true)
end)
sprintAction.Released:Connect(function()
	Network.get("RequestSprint"):FireServer(false)
end)
transformAction.Pressed:Connect(function()
	Network.get("RequestTransform"):FireServer()
end)
attackAction.Pressed:Connect(function()
	Network.get("RequestAttack"):FireServer()
end)

local cameraUpdateElapsed = 0
RunService.Heartbeat:Connect(function(deltaTime)
	if roundState ~= "Playing" or currentRole ~= "Survivor" or not alive then
		return
	end
	cameraUpdateElapsed += deltaTime
	if cameraUpdateElapsed < Config.GameplayStep then
		return
	end
	cameraUpdateElapsed = 0
	local camera = workspace.CurrentCamera
	if camera then
		Network.get("UpdateLookDirection"):FireServer(camera.CFrame.LookVector)
	end
end)

local function updateCameraSubject()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local shouldSpectate = not alive or currentRole == "Spectator"
	if shouldSpectate then
		for _, otherPlayer in Players:GetPlayers() do
			if otherPlayer ~= player and otherPlayer:GetAttribute("Alive") == true then
				local character = otherPlayer.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					camera.CameraSubject = humanoid
					return
				end
			end
		end
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
end

player.CharacterAdded:Connect(function(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		updateCameraSubject()
	end
end)
player:GetAttributeChangedSignal("Alive"):Connect(function()
	alive = player:GetAttribute("Alive") ~= false
	updateHud(currentStatePayload)
	updateCameraSubject()
end)

task.spawn(function()
	while true do
		task.wait(1)
		updateCameraSubject()
		if roundState == "Waiting" then
			statusLabel.Text = `Lobby — {#Players:GetPlayers()} joueur(s), minimum {Config.MinPlayers}`
		end
	end
end)

updateHud(nil)
