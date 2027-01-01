--!strict
-- Distance switch for decoration. The map keeps clutter in cells (see tools/build_materials.luau); far cells are taken out
-- of the world on this client only. Nothing in them collides, holds loot or is looked up by a script.
local RunService = game:GetService("RunService")
local Theme = require(script.Parent.Parent.UI.Theme)

local Culling = {}
type Cell = { folder: Folder, at: Vector3, range: number, shown: boolean }

function Culling.start()
	local map = workspace:WaitForChild("Map")
	local detail = map:WaitForChild("Detail", 10)
	if not detail then
		return
	end
	local phone = Theme.isTouch()
	local small, large = if phone then 120 else 210, if phone then 250 else 420
	local cells: { Cell } = {}
	for _, folder in detail:GetChildren() do
		if folder:IsA("Folder") then
			table.insert(cells, { folder = folder, at = folder:GetAttribute("At") :: Vector3, range = if folder:GetAttribute("Small") then small else large, shown = true })
		end
	end
	local index = 0
	RunService.Heartbeat:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local changed = 0
		-- a slice of the cells per frame, and few switches at once, so that turning them on is never felt
		for _ = 1, math.min(#cells, 40) do
			index = index % #cells + 1
			local cell = cells[index]
			local distance = Vector2.new(cell.at.X - eye.X, cell.at.Z - eye.Z).Magnitude
			local want = distance < cell.range + (if cell.shown then 20 else 0)
			if want ~= cell.shown then
				cell.shown = want
				cell.folder.Parent = if want then detail else nil
				changed += 1
				if changed >= 3 then
					break
				end
			end
		end
	end)
end

return Culling
