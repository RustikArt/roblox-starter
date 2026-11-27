--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Network = {}

local REMOTE_NAMES = {
	"State",
	"Toast",
	"RequestTransform",
	"RequestSprint",
	"RequestAttack",
	"RequestInteract",
	"Prompt",
}

function Network.getFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing and existing:IsA("Folder") then
		return existing
	end

	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
	return folder
end

function Network.ensureRemotes(): Folder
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
	local folder = Network.ensureRemotes()
	local remote = folder:FindFirstChild(name)
	assert(remote and remote:IsA("RemoteEvent"), `Missing remote: {name}`)
	return remote
end

return Network
