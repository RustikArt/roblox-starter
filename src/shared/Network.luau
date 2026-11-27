--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Network = {}

local REMOTE_NAMES = {
	"State",
	"Toast",
	"MissionState",
	"RequestTransform",
	"RequestSprint",
	"RequestAttack",
	"UpdateLookDirection",
}

function Network.getFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing then
		assert(existing:IsA("Folder"), "ReplicatedStorage.Remotes must be a Folder")
		return existing
	end

	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
	return folder
end

function Network.ensureRemotes(): Folder
	assert(RunService:IsServer(), "Only the server may create remotes")
	local folder = Network.getFolder()
	for _, name in REMOTE_NAMES do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
	return folder
end

function Network.get(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local remote = folder:WaitForChild(name)
	assert(remote and remote:IsA("RemoteEvent"), `Missing remote: {name}`)
	return remote
end

return Network
