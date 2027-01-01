--!strict
-- Client entry point: starts each controller once. Order matters only for State.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local Client = script.Parent
local player = Players.LocalPlayer
player:WaitForChild("PlayerGui")

task.spawn(function()
	-- CoreGui may not be ready on the first frames
	for _ = 1, 20 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
			StarterGui:SetCore("ResetButtonCallback", true)
		end)
		if ok then
			break
		end
		task.wait(0.5)
	end
end)

for _, path in {
	"Controllers/SoundPlayer", "Controllers/Bodies", "Controllers/Pictures", "Controllers/RigAnimator", "Controllers/Effects", "Controllers/Ambience", "Controllers/Visuals", "Controllers/Culling",
	"Controllers/People", "Controllers/CameraRig", "Controllers/Weapon", "UI/Hud", "UI/Story", "UI/Inventory", "UI/Shop", "UI/Prompts", "UI/Touch", "UI/Screens", "Controllers/Input",
} do
	local folder, name = table.unpack(string.split(path, "/"))
	local module = require(Client:WaitForChild(folder):WaitForChild(name)) :: any
	module.start()
end
