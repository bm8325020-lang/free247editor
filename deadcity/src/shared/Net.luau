--!strict
-- Single place where remotes are declared. The server creates them, clients wait for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = {
	-- client -> server
	"Spawn", "Stance", "Fire", "Melee", "Shove", "Reload", "Equip", "UseItem", "DropItem", "Craft", "Flashlight", "Buy",
	-- server -> client
	"Inventory", "Notify", "Effect", "Objective", "Death", "Victory", "Progress", "Say", "Banner", "Shop",
}

local Net = {}

local folder: Folder
if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in EVENTS do
		local event = Instance.new("RemoteEvent")
		event.Name = name
		event.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Net.get(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

return Net
