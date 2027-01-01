--!strict
-- Boots every service in dependency order. Services never require each other in a cycle.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net")) -- creates the remotes first

local Services = script.Parent:WaitForChild("Services")
local ORDER = { "PlayerData", "Survival", "Doors", "Loot", "Zombies", "Combat", "Survivors", "Objective", "Camp", "World", "Opening", "Session" }

for _, name in ORDER do
	local service = require(Services:WaitForChild(name)) :: any
	if service.start then
		service.start()
	end
end
workspace:SetAttribute("ServerReady", true)
