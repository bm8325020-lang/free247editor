------------------------------------------------------------------ look pass: stock Roblox materials, one hand-picked palette
-- No uploaded image anywhere: what you see here is what every device shows. Stock materials already bring their own
-- normal and roughness maps; this pass only decides which material and which colour each surface gets.
local MS, LightingService = game:GetService("MaterialService"), game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")
for _, old in MS:GetChildren() do old:Destroy() end
local E = Enum.Material
local rgb = Color3.fromRGB
for _, material in { E.Grass, E.LeafyGrass, E.Ground, E.Mud } do
	pcall(function() MS:SetBaseMaterialOverride(material, "") end)
end

-- pull every colour towards a warm, dusty key and keep it inside a readable range: no chalk white, no black holes
local DUST = rgb(138, 122, 98)
-- material -> share of dust, saturation, value floor, value ceiling
local TUNE = {
	[E.Concrete] = { 0.22, 0.95, 0.26, 0.62 }, [E.Plaster] = { 0.16, 1.1, 0.3, 0.72 }, [E.Brick] = { 0.12, 1.1, 0.28, 0.6 }, [E.Asphalt] = { 0.1, 0.9, 0.22, 0.34 },
	[E.WoodPlanks] = { 0.1, 1, 0.26, 0.62 }, [E.Wood] = { 0.08, 1, 0.24, 0.66 }, [E.Metal] = { 0.12, 0.95, 0.18, 0.62 }, [E.CorrodedMetal] = { 0.1, 1, 0.24, 0.55 },
	[E.Grass] = { 0.1, 0.95, 0.34, 0.5 }, [E.LeafyGrass] = { 0.12, 0.85, 0.32, 0.5 }, [E.Ground] = { 0.1, 0.9, 0.3, 0.5 }, [E.Mud] = { 0.1, 0.9, 0.28, 0.45 },
	[E.Slate] = { 0.15, 0.95, 0.22, 0.5 }, [E.CeramicTiles] = { 0.15, 0.9, 0.35, 0.7 }, [E.Fabric] = { 0.06, 1, 0.52, 0.95 }, [E.DiamondPlate] = { 0.15, 0.9, 0.2, 0.55 },
	[E.SmoothPlastic] = { 0.1, 0.95, 0.12, 0.8 }, [E.Plastic] = { 0.1, 0.95, 0.12, 0.78 },
}
local dressed = 0
local function dress(d)
	if not d:IsA("BasePart") or d:IsA("Terrain") or d.Transparency >= 1 then return end
	d.MaterialVariant = ""
	if d:GetAttribute("Lit") then return end
	local t = TUNE[d.Material]
	if not t then return end
	local leaf = d:GetAttribute("Foliage")
	local h, s, v = d.Color:Lerp(DUST, t[1]):ToHSV()
	d.Color = Color3.fromHSV(h, math.min(1, s * t[2]), math.clamp(v, if leaf then 0.36 else t[3], t[4]))
	d:SetAttribute("Lit", true)
	dressed += 1
end
for _, d in workspace:GetDescendants() do dress(d) end

-- sky: the stock one behind warm haze and real cloud cover
for _, old in LightingService:GetChildren() do if old:IsA("Sky") then old:Destroy() end end
local skies = RS:FindFirstChild("Skies")
if skies then skies:Destroy() end
local sky = Instance.new("Sky")
sky.SunAngularSize, sky.MoonAngularSize, sky.StarCount = 10, 9, 2200
sky.Parent = LightingService
for _, old in workspace.Terrain:GetChildren() do if old:IsA("Clouds") then old:Destroy() end end
local clouds = Instance.new("Clouds")
clouds.Cover, clouds.Density, clouds.Color = 0.62, 0.55, rgb(232, 214, 196)
clouds.Parent = workspace.Terrain
sky.SunAngularSize = 6
if not LightingService:FindFirstChildOfClass("Atmosphere") then Instance.new("Atmosphere", LightingService) end

------------------------------------------------------------------ weight: shadows only where they shape the picture, clutter sorted into cells
-- Phones were drawing 5,000 shadows and every bottle in the city. Small things lose their shadow, and everything that is
-- pure decoration goes to Map.Detail/<size>/<cell>, so the client can switch whole cells off by distance (see Culling).
local map = workspace.Map
local shadows, kept = 0, 0
for _, d in map:GetDescendants() do
	if d:IsA("BasePart") and d.CastShadow then
		local s = d.Size
		local biggest, smallest = math.max(s.X, s.Y, s.Z), math.min(s.X, s.Y, s.Z)
		local middle = s.X + s.Y + s.Z - biggest - smallest
		if d.Transparency >= 1 or biggest < 5.5 or middle < 2.2 or s.Y < 0.8 and d.Position.Y < 1.5 then d.CastShadow = false else kept += 1 end
		shadows += 1
	end
end
local CS = game:GetService("CollectionService")
local detail = Instance.new("Folder")
detail.Name = "Detail"
local cells = {}
local CELL = 60
local VENDOR = { NoHighlight = true, NotGrabbable = true } -- left over from the furniture pack, read by nothing here
local function plain(d) -- nothing in it that a script looks for
	for _, tag in CS:GetTags(d) do if tag ~= "Container" then return false end end -- searching is the server's business: it keeps every cell
	for _, x in d:GetDescendants() do
		for _, tag in CS:GetTags(x) do if not VENDOR[tag] then return false end end
		if x:IsA("ProximityPrompt") or x:IsA("Light") or x:IsA("ParticleEmitter") or x:IsA("Beam") then return false end
	end
	for key in d:GetAttributes() do if not (key == "Lit" or key == "SeeThrough" or key == "Foliage" or key == "Label" or key == "Loot" or key == "PromptAt") then return false end end
	return true
end
local function solid(d)
	if d:IsA("BasePart") then return d.CanCollide end
	for _, x in d:GetDescendants() do if x:IsA("BasePart") and x.CanCollide then return true end end
	return false
end
local moved = { Small = 0, Large = 0, Block = 0, Bulk = 0, Car = 0, Inner = 0, Mirror = 0 }
local function file(d, class, at)
	local key = string.format("%s:%d:%d", class, at.X // CELL, at.Z // CELL)
	local cell = cells[key]
	if not cell then
		cell = Instance.new("Folder")
		cell.Name = key
		cell:SetAttribute("At", Vector3.new((at.X // CELL + 0.5) * CELL, 0, (at.Z // CELL + 0.5) * CELL))
		cell:SetAttribute("Class", class)
		cell.Parent = detail
		cells[key] = cell
	end
	d.Parent = cell
	moved[class] += 1
end
-- what can only be seen with your nose against the car window
local function inner(name) return name:find("_int$") or name:find("interior") or name:find("_mirror") or name:find("wheel_trim") or name:find("tail_glass") end
for _, section in map:GetChildren() do
	for _, d in section:GetChildren() do
		local isModel = d:IsA("Model")
		if (isModel or d:IsA("BasePart") and d.Transparency < 1) and plain(d) then
			local size, at
			if isModel then local cf, s = d:GetBoundingBox() size, at = s, cf.Position else size, at = d.Size, d.Position end
			if math.abs(at.X) < 520 and math.abs(at.Z) < 520 and size.Magnitude < 42 then
				local class = if solid(d) then (if size.Magnitude < 17 then "Block" else "Bulk") elseif size.Magnitude < 9 then "Small" else "Large"
				if isModel and (d.Name == "Body" or d:FindFirstChild("Body")) then
					class = if solid(d) then "Car" else class
					for _, x in d:GetDescendants() do if x:IsA("MeshPart") and inner(x.Name) then file(x, "Inner", at) end end
				end
				file(d, class, at)
			end
		end
	end
end
-- the upside-down copy of the street only matters to somebody standing near the water
for _, mirror in map:GetDescendants() do
	if mirror.Name == "Mirror" and mirror:IsA("Folder") then
		for _, d in mirror:GetChildren() do
			local at = if d:IsA("Model") then d:GetPivot().Position elseif d:IsA("BasePart") then d.Position else nil
			if at then file(d, "Mirror", at) end
		end
	end
end
detail.Parent = map
print("look: coloured", dressed, "shadows", shadows, "->", kept, "cells: small", moved.Small, "large", moved.Large, "block", moved.Block, "bulk", moved.Bulk, "car", moved.Car, "inner", moved.Inner, "mirror", moved.Mirror)
