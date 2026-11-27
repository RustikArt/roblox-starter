--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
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
	houseItemsCollected: number,
	houseItemsRequired: number,
	boxPacked: boolean,
	caveArtifactCollected: boolean,
	caveItemsCollected: number,
	caveItemsRequired: number,
	caveObjectiveComplete: boolean,
}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local roundState = "Waiting"
local currentRole = "Waiting"
local alive = true
local mapOpen = false
local missionState: MissionPayload = {
	houseItemsCollected = 0,
	houseItemsRequired = Config.HouseItemCount,
	boxPacked = false,
	caveArtifactCollected = false,
	caveItemsCollected = 0,
	caveItemsRequired = Config.CaveItemCount,
	caveObjectiveComplete = false,
}

local gui = Instance.new("ScreenGui")
gui.Name = "ManorHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

local moodGrade = Instance.new("ColorCorrectionEffect")
moodGrade.Name = "RoundMood"
moodGrade.Parent = Lighting
local homeMusic = Instance.new("Sound")
homeMusic.Name = "HomeMusic"
homeMusic.SoundId = Config.HomeMusicSoundId
homeMusic.Volume = 0.24
homeMusic.Looped = false
homeMusic.Parent = SoundService
local homeMusicPlayed = false
local lastMoodState = ""

local function updateMood()
	if lastMoodState == roundState then
		return
	end
	lastMoodState = roundState
	local target = if roundState == "Preparing"
		then {
			Brightness = 0.06,
			Contrast = -0.02,
			Saturation = 0.12,
			TintColor = Color3.fromRGB(255, 227, 187),
		}
		elseif roundState == "Playing" then {
			Brightness = -0.18,
			Contrast = 0.14,
			Saturation = -0.55,
			TintColor = Color3.fromRGB(186, 198, 211),
		}
		else {
			Brightness = 0,
			Contrast = 0,
			Saturation = 0,
			TintColor = Color3.new(1, 1, 1),
		}
	TweenService:Create(moodGrade, TweenInfo.new(1.5), target):Play()
	if roundState == "Preparing" and not homeMusicPlayed then
		homeMusicPlayed = true
		homeMusic:Play()
	elseif roundState == "Waiting" or roundState == "Countdown" or roundState == "Playing" or roundState == "Ended" then
		homeMusic:Stop()
		if roundState == "Waiting" or roundState == "Ended" then
			homeMusicPlayed = false
		end
	end
end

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
local mapButton = makeTouchButton("MapButton", "CARTE", 61)
local attackButton = makeTouchButton("AttackButton", "ATTAQUE", 122)

local mapPanel = Instance.new("Frame")
mapPanel.Name = "MonsterMap"
mapPanel.AnchorPoint = Vector2.new(0.5, 0.5)
mapPanel.Position = UDim2.fromScale(0.5, 0.52)
mapPanel.Size = UDim2.fromOffset(320, 190)
mapPanel.BackgroundColor3 = Color3.fromRGB(21, 22, 24)
mapPanel.BackgroundTransparency = 0.08
mapPanel.BorderSizePixel = 0
mapPanel.Visible = false
mapPanel.Parent = gui

local mapTitle = Instance.new("TextLabel")
mapTitle.Name = "Title"
mapTitle.Size = UDim2.new(1, -24, 0, 40)
mapTitle.Position = UDim2.fromOffset(12, 8)
mapTitle.BackgroundTransparency = 1
mapTitle.Font = Enum.Font.GothamBold
mapTitle.Text = "CAVE — POINT DE TÉLÉPORTATION"
mapTitle.TextColor3 = Color3.fromRGB(235, 230, 220)
mapTitle.TextSize = 14
mapTitle.Parent = mapPanel

for index, label in { "A", "B", "C" } do
	local destinationButton = Instance.new("TextButton")
	destinationButton.Name = `Destination{label}`
	destinationButton.Position = UDim2.fromOffset(18 + (index - 1) * 98, 70)
	destinationButton.Size = UDim2.fromOffset(86, 74)
	destinationButton.BackgroundColor3 = Color3.fromRGB(73, 78, 79)
	destinationButton.BorderSizePixel = 0
	destinationButton.Font = Enum.Font.GothamBold
	destinationButton.Text = `ZONE {label}`
	destinationButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	destinationButton.TextSize = 16
	destinationButton.Parent = mapPanel
	destinationButton.Activated:Connect(function()
		if currentRole == "Monster" and roundState == "Playing" then
			Network.get("RequestTeleport"):FireServer(index)
			mapPanel.Visible = false
			mapOpen = false
		end
	end)
end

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
local attackAction = gameplayInputs:WaitForChild("Attack") :: InputAction
local mapAction = gameplayInputs:WaitForChild("Map") :: InputAction

local sprintTouchBinding = sprintAction:WaitForChild("Touch") :: InputBinding
local attackTouchBinding = attackAction:WaitForChild("Touch") :: InputBinding
local mapTouchBinding = mapAction:WaitForChild("Touch") :: InputBinding
sprintTouchBinding.UIButton = sprintButton
attackTouchBinding.UIButton = attackButton
mapTouchBinding.UIButton = mapButton

local function updateHud(statePayload: RoundPayload?)
	local remaining = if statePayload then statePayload.remaining else 0
	if roundState == "Waiting" then
		statusLabel.Text = `Lobby — {#Players:GetPlayers()} joueur(s), minimum {Config.MinPlayers}`
	elseif roundState == "Countdown" then
		statusLabel.Text = `Début de partie dans {remaining}s`
	elseif roundState == "Preparing" then
		statusLabel.Text = `Maison — départ dans {remaining}s`
	elseif roundState == "Playing" then
		statusLabel.Text = `Cave — {remaining // 60}:{string.format("%02d", remaining % 60)}`
	elseif roundState == "Ended" then
		statusLabel.Text = `Manche terminée — retour au lobby dans {remaining}s`
	end

	if currentRole == "Monster" then
		roleLabel.Text = "MONSTRE — vous contrôlez la créature"
		objectivesLabel.Text = if roundState == "Playing"
			then `CHASSE\nSurvivants vivants: {statePayload and statePayload.aliveSurvivors or 0}\n\nClic / gâchette: attaquer\nM / CARTE: téléportation\nMaj / clic stick: sprint`
			else "Le carton se prépare. La chasse commence dans la cave."
	elseif currentRole == "Survivor" then
		roleLabel.Text = if alive
			then "SURVIVANT — trouvez les objets et évitez le regard"
			else "ÉLIMINÉ — vous observez les survivants"
		if roundState == "Preparing" then
			objectivesLabel.Text = `MAISON\n`
				.. `Objets: {missionState.houseItemsCollected}/{missionState.houseItemsRequired}\n`
				.. `Carton: {if missionState.boxPacked then "prêt" else "à remplir"}\n\n`
				.. `Récupérez les objets puis rangez-les dans le carton.`
		else
			objectivesLabel.Text = `CAVE\n`
				.. `Objet principal: {if missionState.caveArtifactCollected then "trouvé" else "à trouver"}\n`
				.. `Objets: {missionState.caveItemsCollected}/{missionState.caveItemsRequired}\n`
				.. `Sortie: {if missionState.caveObjectiveComplete then "ouverte" else "verrouillée"}\n\n`
				.. `ProximityPrompt: interagir`
		end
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
	mapButton.Visible = isPlayingMonster
	attackButton.Visible = isPlayingMonster
	mapPanel.Visible = mapOpen and isPlayingMonster
	if not isPlayingMonster then
		mapOpen = false
	end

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
	updateMood()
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
attackAction.Pressed:Connect(function()
	Network.get("RequestAttack"):FireServer()
end)
mapAction.Pressed:Connect(function()
	if currentRole == "Monster" and roundState == "Playing" then
		mapOpen = not mapOpen
		mapPanel.Visible = mapOpen
	end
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
