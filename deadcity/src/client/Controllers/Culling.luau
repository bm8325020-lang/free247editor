--!strict
-- Distance switch for the city. The map is sorted into cells (see tools/build_materials.luau); far cells are taken out of
-- the world on this client only. The server keeps everything, so zombies, loot and doors never notice.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Theme = require(script.Parent.Parent.UI.Theme)

local Culling = {}
type Cell = { folder: Folder, at: Vector2, range: number, shown: boolean }
-- studs, { phone, computer }. Small: bottles, papers. Large: crowns, awnings. Block: furniture, cars. Bulk: walls, floors.
-- Car: whole cars. Inner: seats and door linings. Mirror: the copy of the street under the puddles.
local RANGE = { Small = { 100, 210 }, Large = { 230, 420 }, Block = { 170, 360 }, Bulk = { 330, 620 }, Car = { 210, 460 }, Inner = { 55, 130 }, Mirror = { 95, 190 } }
local JUMP = 40 -- a move this long in one frame is a teleport: the ground there has to exist at once

function Culling.start()
	local map = workspace:WaitForChild("Map")
	local detail = map:WaitForChild("Detail", 10)
	if not detail then
		return
	end
	local device = if Theme.isTouch() then 1 else 2
	local cells: { Cell } = {}
	for _, folder in detail:GetChildren() do
		local range = RANGE[folder:GetAttribute("Class") :: string]
		if folder:IsA("Folder") and range then
			local at = folder:GetAttribute("At") :: Vector3
			table.insert(cells, { folder = folder, at = Vector2.new(at.X, at.Z), range = range[device], shown = true })
		end
	end
	local index = 0
	local lastEye, lastBody = Vector2.zero, Vector2.zero
	RunService.Heartbeat:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera or #cells == 0 then
			return
		end
		local eye = Vector2.new(camera.CFrame.Position.X, camera.CFrame.Position.Z)
		local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character.PrimaryPart
		local body = if root then Vector2.new(root.Position.X, root.Position.Z) else eye
		local jumped = (eye - lastEye).Magnitude > JUMP or (body - lastBody).Magnitude > JUMP
		lastEye, lastBody = eye, body
		-- a slice of the cells per frame and few switches at once, so that bringing them back is never felt
		local changed = 0
		for _ = 1, if jumped then #cells else math.min(#cells, 50) do
			index = index % #cells + 1
			local cell = cells[index]
			local distance = math.min((cell.at - eye).Magnitude, (cell.at - body).Magnitude)
			local want = distance < cell.range + (if cell.shown then 25 else 0)
			if want ~= cell.shown then
				cell.shown = want
				cell.folder.Parent = if want then detail else nil
				changed += 1
				if changed >= 3 and not jumped then
					break
				end
			end
		end
	end)
end

return Culling
