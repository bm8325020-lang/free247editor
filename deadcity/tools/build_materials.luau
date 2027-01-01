------------------------------------------------------------------ PBR materials: photo-scanned maps + procedural grime, HDRI skies
-- Each material carries colour (with baked occlusion), normal and roughness maps. See visual_assets.json for the ids.
local VIS = game:GetService("HttpService"):JSONDecode([[@VISUAL@]])
local MS, LightingService = game:GetService("MaterialService"), game:GetService("Lighting")
for _, old in MS:GetChildren() do old:Destroy() end
local function id(name) return "rbxassetid://" .. VIS[name] end
local function variant(name, map, base, studs, metal)
	local v = Instance.new("MaterialVariant")
	v.Name, v.BaseMaterial, v.StudsPerTile, v.MaterialPattern = name, base, studs, Enum.MaterialPattern.Organic
	v.ColorMap, v.NormalMap, v.RoughnessMap = id(map .. "_c"), id(map .. "_n"), id(map .. "_r")
	if metal then v.CustomPhysicalProperties = PhysicalProperties.new(metal) end
	v:SetAttribute("Probe", id(map .. "_c")) -- scripts may not read ColorMap at run time
	v.Parent = MS
	return v
end
local E = Enum.Material
variant("Road", "asphalt", E.Asphalt, 15)
variant("RoadWorn", "roaddmg", E.Asphalt, 14)
variant("Cement", "concrete", E.Concrete, 13)
variant("Sidewalk", "pavement", E.Concrete, 11).MaterialPattern = Enum.MaterialPattern.Regular
variant("Render", "plaster", E.Plaster, 12)
variant("RenderPeeling", "crackwall", E.Plaster, 13)
variant("OldBrick", "brick", E.Brick, 9).MaterialPattern = Enum.MaterialPattern.Regular
variant("Boards", "planks", E.WoodPlanks, 9).MaterialPattern = Enum.MaterialPattern.Regular
variant("Timber", "wood", E.Wood, 7).MaterialPattern = Enum.MaterialPattern.Regular
variant("PaintedMetal", "paintmetal", E.Metal, 9)
variant("Rust", "rust", E.CorrodedMetal, 8)
variant("Lawn", "grass", E.Grass, 12)
variant("DeadLeaves", "leaves", E.LeafyGrass, 9)
variant("Soil", "mud", E.Ground, 13)
variant("WetMud", "mud", E.Mud, 11)
variant("RoofSlate", "slate", E.Slate, 12).MaterialPattern = Enum.MaterialPattern.Regular
variant("OldTiles", "tiles", E.CeramicTiles, 8).MaterialPattern = Enum.MaterialPattern.Regular
variant("Cloth", "fabric", E.Fabric, 6)
variant("TreadPlate", "plate", E.DiamondPlate, 5).MaterialPattern = Enum.MaterialPattern.Regular
local USE = {
	[E.Asphalt] = "Road", [E.Concrete] = "Cement", [E.Plaster] = "Render", [E.Brick] = "OldBrick", [E.WoodPlanks] = "Boards", [E.Wood] = "Timber",
	[E.Metal] = "PaintedMetal", [E.CorrodedMetal] = "Rust", [E.Grass] = "Lawn", [E.LeafyGrass] = "DeadLeaves", [E.Ground] = "Soil", [E.Mud] = "WetMud",
	[E.Slate] = "RoofSlate", [E.CeramicTiles] = "OldTiles", [E.Fabric] = "Cloth", [E.DiamondPlate] = "TreadPlate",
}
for material, name in { [E.Grass] = "Lawn", [E.LeafyGrass] = "DeadLeaves", [E.Ground] = "Soil", [E.Mud] = "WetMud" } do
	pcall(function() MS:SetBaseMaterialOverride(material, name) end)
end
local dressed = 0
local function dress(d)
	if not d:IsA("BasePart") or d:IsA("Terrain") or d.Transparency >= 1 then return end
	if d:IsA("MeshPart") and (d.TextureID ~= "" or d:FindFirstChildOfClass("SurfaceAppearance")) then return end
	local name = USE[d.Material]
	if not name then return end
	if d.Name == "Sidewalk" then name = "Sidewalk" elseif d.Name == "Lot" and d.Material == E.Asphalt then name = "RoadWorn" end
	d.MaterialVariant = name
	-- the scans already carry dirt and occlusion, so the tint on top has to be lighter than it was over flat materials
	if not d:GetAttribute("Lit") then
		local h, sat, v = d.Color:ToHSV()
		-- wood scans are already brown: tinting them fully turns them orange
		local wood = d.Material == E.WoodPlanks or d.Material == E.Wood
		local leaf = d.Material == E.LeafyGrass -- the scan is vivid orange: wet, trodden leaves are not
		d.Color = if leaf then Color3.fromHSV(h, sat * 0.35, v * 0.62) else Color3.fromHSV(h, sat * (if wood then 0.38 else 0.8), math.min(1, v ^ (if d.Material == E.Fabric then 0.9 else 0.62) * (if wood then 0.92 else 1.02)))
		d:SetAttribute("Lit", true)
	end
	dressed += 1
end
for _, root in { workspace, game:GetService("ReplicatedStorage"), game:GetService("ServerStorage") } do
	for _, d in root:GetDescendants() do dress(d) end
end

-- skies: same HDRI graded for afternoon and dusk, plus an overcast moonlit night; the client swaps them with the clock
for _, old in LightingService:GetChildren() do if old:IsA("Sky") then old:Destroy() end end
local skies = game:GetService("ReplicatedStorage"):FindFirstChild("Skies") or Instance.new("Folder")
skies.Name, skies.Parent = "Skies", game:GetService("ReplicatedStorage")
skies:ClearAllChildren()
for _, name in { "day", "dusk", "night" } do
	local s = Instance.new("Sky")
	s.Name = name
	for _, face in { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" } do (s :: any)["Skybox" .. face] = id("sky" .. name .. "_" .. face) end
	-- the engine dims any skybox at night, so the stars carry the night sky
	s.CelestialBodiesShown, s.StarCount = name == "night", if name == "night" then 2600 else 0
	s.SunAngularSize, s.MoonAngularSize = 0, 7
	s.Parent = skies
end
skies.day:Clone().Parent = LightingService
print("materials: dressed", dressed)
