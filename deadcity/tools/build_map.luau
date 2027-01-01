--!nonstrict
-- Edit-time generator for the whole city. Run by tools/build.py inside the place, never by the game.
-- Axes: +X east, -Z north, 1 stud = 0.28 m. Streets sit at y 0.3, sidewalks at 0.9, floors at 1.
local CS, Lighting, SS = game:GetService("CollectionService"), game:GetService("Lighting"), game:GetService("ServerStorage")
local Packs = SS.Packs
local M, T = Enum.Material, workspace.Terrain
local V, C, A, rgb, rad = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB, math.rad
local rng = Random.new(41)
local function R(a, b) return rng:NextNumber(a, b) end
local function RI(a, b) return rng:NextInteger(a, b) end
local function pick(list) return list[RI(1, #list)] end
local BAD = {}
for id in string.gmatch([[@BAD_IDS@]], "%d+") do BAD[id] = true end

for _, name in { "Map", "Dynamic" } do
	local old = workspace:FindFirstChild(name)
	if old then old:Destroy() end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = workspace
end
for _, name in { "Baseplate", "SpawnLocation" } do
	local old = workspace:FindFirstChild(name)
	if old then old:Destroy() end
end
T:Clear()
local Map = workspace.Map
local group = Map
local function section(name)
	group = Instance.new("Folder")
	group.Name = name
	group.Parent = Map
end

------------------------------------------------------------------ primitives
local function part(size, cf, color, material, opts)
	opts = opts or {}
	local p = Instance.new(if opts.wedge then "WedgePart" else "Part")
	if opts.cyl then p.Shape = Enum.PartType.Cylinder end
	p.Anchored = true
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Name = opts.name or "Part"
	p.CanTouch = false
	if opts.ghost then p.CanCollide, p.CanQuery = false, false end
	if opts.through then p:SetAttribute("SeeThrough", true) end
	p.Transparency = opts.alpha or 0
	p.CastShadow = if opts.shadow ~= nil then opts.shadow else math.max(size.X, size.Y, size.Z) > 3 and not opts.alpha
	p.Parent = opts.parent or group
	return p
end
local function marker(tag, size, cf, attrs, name)
	local p = part(size, cf, rgb(255, 0, 255), M.SmoothPlastic, { ghost = true, alpha = 1, name = name or tag, shadow = false })
	p:AddTag(tag)
	for k, v in attrs or {} do p:SetAttribute(k, v) end
	return p
end
local function text(p, face, str, color, size, font)
	local g = Instance.new("SurfaceGui")
	g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence = face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 24, 1
	local l = Instance.new("TextLabel")
	l.Size, l.BackgroundTransparency, l.Text, l.TextColor3 = UDim2.fromScale(1, 1), 1, str, color
	l.TextScaled, l.FontFace = true, Font.fromEnum(font or Enum.Font.Oswald)
	if size then l.Rotation = size end
	l.Parent = g
	g.Parent = p
end
local function graffiti(cf, w, h, str, color)
	text(part(V(w, h, 0.05), cf, rgb(0, 0, 0), M.SmoothPlastic, { ghost = true, alpha = 1, shadow = false, name = "Graffiti" }), Enum.NormalId.Front, str, color or rgb(140, 30, 26), R(-4, 4), Enum.Font.PermanentMarker)
end

------------------------------------------------------------------ pack assets
local prepared = {}
local function find(path)
	local i = Packs
	for _, n in string.split(path, "/") do
		i = i and i:FindFirstChild(n)
	end
	return i
end
-- Strips scripts, joints, invisible and unavailable pieces; returns a flat Model pivoted at its bottom centre.
local function prepare(path, minSize)
	if prepared[path] then return prepared[path] end
	local source = find(path)
	if not source then
		warn("missing asset", path)
		return nil
	end
	source = source:Clone()
	local model = Instance.new("Model")
	model.Name = string.match(path, "[^/]+$")
	local list = source:GetDescendants()
	table.insert(list, source)
	local keep = {}
	for _, d in list do
		if d:IsA("BasePart") and d.Transparency < 0.97 and d.Size.Magnitude > (minSize or 0.3) then
			if not (d:IsA("MeshPart") and BAD[string.match(d.MeshId, "%d+$") or ""]) then table.insert(keep, d) end
		end
	end
	local base = if source:IsA("Model") then source:GetPivot().Rotation elseif source:IsA("BasePart") then source.CFrame.Rotation else C()
	for _, d in keep do d.Parent = model end -- flatten first: kept parts may be nested in discarded ones
	for _, d in keep do
		for _, c in d:GetChildren() do
			if not (c:IsA("SurfaceAppearance") or c:IsA("Decal") or c:IsA("SpecialMesh") or c:IsA("BlockMesh") or c:IsA("CylinderMesh")) then c:Destroy() end
		end
	end
	local lo, hi = V(1e9, 1e9, 1e9), V(-1e9, -1e9, -1e9)
	for _, d in keep do
		d.CFrame = base:Inverse() * d.CFrame
		local cf, s = d.CFrame, d.Size
		local function e(f) return math.abs(cf.RightVector[f]) * s.X + math.abs(cf.UpVector[f]) * s.Y + math.abs(cf.LookVector[f]) * s.Z end
		local half = V(e("X"), e("Y"), e("Z")) / 2
		lo, hi = lo:Min(cf.Position - half), hi:Max(cf.Position + half)
	end
	local origin = C((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
	for _, d in keep do
		d.CFrame = origin:Inverse() * d.CFrame
		d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
		d.CastShadow = d.Size.Magnitude > 3.5
		if d:IsA("Seat") or d:IsA("VehicleSeat") then d.Disabled = true end
	end
	if not table.find(keep, source) then source:Destroy() end
	model.WorldPivot = C()
	prepared[path] = { model = model, size = hi - lo }
	return prepared[path]
end
-- opts: solid (collision box scale), scale, tint, query, container = {loot, label, front}
local function place(path, cf, opts)
	opts = opts or {}
	local entry = prepare(path, opts.min)
	if not entry then return nil end
	local m = entry.model:Clone()
	local s = entry.size
	if opts.scale then
		m:ScaleTo(opts.scale)
		s *= opts.scale
	end
	m:PivotTo(cf)
	m.Parent = opts.parent or group
	if opts.query then
		for _, d in m:GetChildren() do d.CanQuery = true end
	end
	if opts.solid then
		local k = opts.solid
		local box = part(V(s.X * k, s.Y * (opts.solidY or 0.95), s.Z * k), cf * C(0, s.Y * (opts.solidY or 0.95) / 2, 0), rgb(0, 0, 0), M.SmoothPlastic, { alpha = 1, shadow = false, name = "Solid", parent = m, through = true })
		box.CanCollide = true
	end
	if opts.each then
		for _, d in m:GetChildren() do opts.each(d) end
	end
	if opts.container then
		local c = opts.container
		m:SetAttribute("Loot", c[1])
		m:SetAttribute("Label", c[2])
		m:SetAttribute("PromptAt", (cf * C(0, math.min(s.Y * 0.6, 4), -(s.Z / 2) * (c[3] or 1))).Position)
		m.PrimaryPart = m:FindFirstChild("Solid") or m:FindFirstChildWhichIsA("BasePart")
		m.PrimaryPart.PivotOffset = C()
		m:AddTag("Container")
	end
	return m, s
end

------------------------------------------------------------------ building kit
-- A Site is a local frame: x right, z back (front faces -Z), y up from the ground.
local Site = {}
Site.__index = Site
local function site(x, z, rot)
	return setmetatable({ cf = C(x, 0, z) * A(0, rad(rot or 0), 0), floor = 1 }, Site)
end
function Site:at(x, y, z, r) return self.cf * C(x, y, z) * A(0, rad(r or 0), 0) end
function Site:box(x, y, z, sx, sy, sz, color, material, opts) return part(V(sx, sy, sz), self.cf * C(x, y, z) * ((opts and opts.rot) or C()), color, material, opts) end

local GLASS, FRAME, PLANK = rgb(120, 136, 138), rgb(196, 190, 176), rgb(116, 92, 66)
function Site:window(cf, w, h, t, style)
	style = style or pick({ "glass", "dirty", "broken", "boarded", "glass", "broken" })
	part(V(w + 0.5, 0.35, t + 0.5), cf * C(0, -h / 2, 0), FRAME, M.Wood, { shadow = false })
	part(V(w, 0.25, t * 0.4), cf * C(0, 0, 0), FRAME, M.Wood, { ghost = true, shadow = false })
	part(V(0.25, h, t * 0.4), cf, FRAME, M.Wood, { ghost = true, shadow = false })
	if style == "glass" or style == "dirty" then
		part(V(w, h, 0.15), cf, if style == "glass" then GLASS else rgb(96, 98, 86), M.Glass, { alpha = if style == "glass" then 0.55 else 0.3, through = true, name = "Glass" })
	elseif style == "boarded" then
		part(V(w, h, 0.1), cf, rgb(20, 20, 20), M.SmoothPlastic, { alpha = 0.3, through = true })
		for i = -1, 1 do
			part(V(w + 1, h * 0.24, 0.25), cf * C(0, i * h * 0.3, -t * 0.55) * A(0, 0, rad(R(-7, 7))), PLANK:Lerp(rgb(70, 60, 50), R(0, 0.6)), M.WoodPlanks, { ghost = true, shadow = false })
		end
	else
		part(V(w * 0.45, h * 0.5, 0.12), cf * C(-w * 0.27, -h * 0.25, 0), GLASS, M.Glass, { alpha = 0.5, ghost = true, wedge = false })
	end
end
function Site:door(cf, w, h, opts)
	opts = opts or {}
	local model = Instance.new("Model")
	model.Name = "Door"
	local panel = part(V(w - 0.2, h - 0.15, 0.35), cf, opts.color or pick({ rgb(104, 76, 52), rgb(92, 88, 76), rgb(74, 84, 80) }), opts.material or M.Wood, { name = "Panel", parent = model })
	local mod = Instance.new("PathfindingModifier")
	mod.Label, mod.PassThrough, mod.Parent = "Door", true, panel
	for _, z in { -0.3, 0.3 } do
		local knob = part(V(0.28, 0.28, 0.28), cf * C(w / 2 - 0.55, -0.4, z), rgb(150, 130, 84), M.Metal, { parent = model, ghost = true, shadow = false, name = "Knob" })
		knob.Anchored, knob.Massless = false, true
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = panel, knob, knob
	end
	model.PrimaryPart = panel
	model:SetAttribute("Health", opts.health or 110)
	if opts.open or opts.open == nil and R(0, 1) < 0.35 then model:SetAttribute("StartOpen", true) end
	model.Parent = group
	model:AddTag("Door")
end
-- Wall from (x1,z1) to (x2,z2). openings: {t, w, sill, h, kind, extra}. `skin` is an optional inner finish.
function Site:wall(x1, z1, x2, z2, y0, h, color, material, openings, skin, thick)
	local d = V(x2 - x1, 0, z2 - z1)
	-- never under 1.1: thinner walls can slip between the samples of a coarse navmesh, and agents then route through them
	local len, t = d.Magnitude, math.max(thick or 0, 1.1)
	local base = self.cf * CFrame.lookAt(V(x1, y0, z1), V(x2, y0, z2)) * A(0, rad(-90), 0) -- local X runs along the wall, +Z is its left side
	base = self.cf * (CFrame.fromMatrix(V(x1, y0, z1), d.Unit, V(0, 1, 0)))
	local function slab(a, b, lo, hi)
		if b - a < 0.05 or hi - lo < 0.05 then return end
		part(V(b - a, hi - lo, t), base * C((a + b) / 2, (lo + hi) / 2, 0), color, material, { name = "Wall" })
		if skin then
			part(V(b - a, hi - lo, 0.12), base * C((a + b) / 2, (lo + hi) / 2, skin.side * (t / 2 + 0.05)), skin.color, skin.material or M.Plaster, { ghost = true, shadow = false, name = "Skin" })
		end
	end
	openings = openings or {}
	table.sort(openings, function(a, b) return a[1] < b[1] end)
	local at = 0
	for _, o in openings do
		local c, w, sill, oh, kind, extra = o[1], o[2], o[3], o[4], o[5], o[6]
		slab(at, c - w / 2, 0, h)
		slab(c - w / 2, c + w / 2, 0, sill)
		slab(c - w / 2, c + w / 2, sill + oh, h)
		at = c + w / 2
		local cf = base * C(c, sill + oh / 2, 0)
		if kind == "window" then self:window(cf, w, oh, t, extra) elseif kind == "door" then self:door(cf, w, oh, extra) end
	end
	slab(at, len, 0, h)
end
function Site:interior(x, z, w, d, h) marker("Interior", V(w, h, d), self.cf * C(x, 1 + h / 2, z)) end
function Site:put(path, x, z, r, opts)
	opts = opts or {}
	return place(path, self:at(x, self.floor + (opts.y or 0), z, r), opts)
end
function Site:loot(x, y, z, id, n) marker("LootSpot", V(1, 1, 1), self.cf * C(x, self.floor + y + 0.6, z), if string.sub(id, 1, 1) == "#" then { Loot = string.sub(id, 2) } else { Item = id, Amount = n or 1 }) end
function Site:quest(x, y, z, id) marker("QuestSpot", V(1, 1, 1), self.cf * C(x, self.floor + y + 0.6, z), { Item = id }) end
function Site:zombies(x, z, size, kinds, dormant) marker("ZombieSpawn", V(2, 1, 2), self.cf * C(x, self.floor + 1, z), { Size = size, Roam = 14, Kinds = kinds, Dormant = dormant or false, Indoor = true }) end
function Site:lamp(x, y, z, color, range, flicker)
	local p = part(V(2.4, 0.2, 0.7), self.cf * C(x, y, z), color or rgb(236, 240, 220), M.Neon, { ghost = true, shadow = false, name = "Lamp" })
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = p.Color, range or 22, 1.5, false
	l.Parent = p
	if flicker then l:AddTag("Flicker") end
end
function Site:gable(w, d, y, rise, color, material, wallColor, wallMaterial)
	local over, half = 2, d / 2 + 2
	local pitch = math.atan2(rise, d / 2)
	local len = half / math.cos(pitch)
	for _, s in { -1, 1 } do
		-- the ridge is at z 0; each slab falls towards its side
		local mid = V(0, y + rise - math.sin(pitch) * len / 2 + 0.4, s * math.cos(pitch) * len / 2)
		part(V(w + over * 2, 0.7, len), self.cf * C(mid) * A(s * pitch, 0, 0), color, material, { name = "Roof" })
		for _, x in { -w / 2 + 0.45, w / 2 - 0.45 } do
			part(V(0.9, rise, d / 2), self.cf * C(x, y + rise / 2, s * d / 4) * A(0, if s < 0 then 0 else math.pi, 0), wallColor, wallMaterial, { wedge = true, name = "Gable" })
		end
	end
	part(V(w + over * 2, 0.5, 1.2), self.cf * C(0, y + rise + 0.6, 0), color:Lerp(rgb(0, 0, 0), 0.25), material, { ghost = true })
end
function Site:flatRoof(x, z, w, d, y, color, material)
	self:box(x, y + 0.5, z, w, 1, d, color, material)
	for _, e in { { 0, -d / 2 + 0.5, w, 1 }, { 0, d / 2 - 0.5, w, 1 }, { -w / 2 + 0.5, 0, 1, d }, { w / 2 - 0.5, 0, 1, d } } do
		self:box(x + e[1], y + 1.9, z + e[2], e[3], 1.8, e[4], color, material)
	end
end
function Site:stairs(x, z, dir, w, y0, rise, run, color) -- climbs along +z*dir
	local n = math.ceil(rise / 1)
	for i = 1, n do
		self:box(x, y0 + i * rise / n - rise / n / 2 - 0.2, z + dir * (i - 0.5) * run / n, w, rise / n + 0.4, run / n + 0.05, color, M.WoodPlanks, { shadow = i % 3 == 0 })
	end
end

------------------------------------------------------------------ vegetation and dirt
local GREEN = { rgb(74, 86, 50), rgb(88, 92, 54), rgb(64, 78, 46), rgb(104, 98, 60) }
local LEAF = "Forest/DenseLeafPatch"
local function ivy(cf, w, h) -- flat leaf sheets hung on a wall; cf faces outwards along -Z
	for _ = 1, math.ceil(w * h / 90) do
		local entry = prepare(LEAF)
		local leaf = entry.model:Clone()
		leaf:PivotTo(cf * C(R(-w / 2, w / 2), R(-h / 2, h / 2), -0.25 - R(0, 0.3)) * A(rad(-90), R(0, 6.28), 0))
		leaf:ScaleTo(R(0.55, 1))
		for _, d in leaf:GetChildren() do d.Color = pick(GREEN) end
		leaf.Parent = group
	end
end
local function tree(x, z, scale, y)
	local m = place("Forest/MapleLeafTreeVar01", C(x, (y or 0) - 0.6, z) * A(0, R(0, 6.28), 0), { scale = scale })
	-- full canopy shadows turn whole blocks black and are expensive, so only some crowns cast them
	if m and R(0, 1) < 0.65 then
		for _, d in (if m:IsA("BasePart") then { m } else m:GetDescendants()) do if d:IsA("BasePart") and d.Size.Y > 4 then d.CastShadow = false end end
	end
	if m then part(V(20 * scale, 2.6 * scale, 2.6 * scale), C(x, 10 * scale, z) * A(0, 0, rad(90)), rgb(80, 64, 48), M.Wood, { cyl = true, alpha = 1, shadow = false, through = true, name = "Trunk" }) end
end
local function plant(path, x, z, y, a, b)
	place(path, C(x, y or 0, z) * A(0, R(0, 6.28), 0), { scale = R(a or 0.8, b or 1.3) })
end
local WEEDS = { "Landscaping/Plants/WeedBunch_2", "Landscaping/Plants/WeedBunch_3", "Landscaping/Plants/WeedBunch_5", "Landscaping/Plants/WeedBunch_6", "Landscaping/Plants/WeedBunch_7", "Landscaping/Plants/WeedsBunch_1" }
local function weeds(x1, z1, x2, z2, n, y)
	for _ = 1, n do plant(pick(WEEDS), R(x1, x2), R(z1, z2), y, 1.2, 2.4) end
end
local function bush(x, z, s) plant("Forest/Fern_Var01", x, z, 0, (s or 0.5) * 0.8, (s or 0.5) * 1.2) end
local function decal(path, x, z, y, s) place(path, C(x, y, z) * A(0, R(0, 6.28), 0), { scale = s or R(0.8, 1.6) }) end
local function litter(x1, z1, x2, z2, n, y)
	for _ = 1, n do
		local x, z = R(x1, x2), R(z1, z2)
		local k = RI(1, 5)
		if k <= 2 then part(V(0.9, 0.03, 0.65), C(x, y + 0.03, z) * A(0, R(0, 6), 0), rgb(188, 182, 164), M.SmoothPlastic, { ghost = true, shadow = false }) -- a loose sheet
		elseif k == 3 then part(V(1.1, 0.04, 0.8), C(x, y + 0.04, z) * A(0, R(0, 6), 0), rgb(176, 170, 152), M.Cardboard, { ghost = true, shadow = false })
		elseif k == 4 then part(V(R(1, 2), R(0.8, 1.6), R(1, 2)), C(x, y + 0.5, z) * A(R(-0.1, 0.1), R(0, 6), R(-0.1, 0.1)), rgb(140, 112, 78), M.Cardboard, { shadow = false, ghost = true })
		else decal("Landscaping/Surfaces/LeafOverlay_Small_A", x, z, y + 0.03, 0.6) end
	end
end
local function trash(x, z, n, y) -- garbage bags
	for _ = 1, n do
		local s = R(1.2, 2.2)
		local b = part(V(s, s * 0.8, s), C(x + R(-2, 2), (y or 0.9) + s * 0.35, z + R(-2, 2)) * A(R(-0.3, 0.3), R(0, 6), R(-0.3, 0.3)), rgb(28, 29, 31), M.Plastic, { ghost = true, shadow = false, name = "Bag" })
		Instance.new("SpecialMesh", b).MeshType = Enum.MeshType.Sphere
	end
end

------------------------------------------------------------------ vehicles
local CARS = {
	{ "Pickup/Pickup Truck (blue)/Body", 0.78 }, { "Pickup/Pickup Truck (white)/Body", 0.78 }, { "Pickup/Pickup Truck (bronze)/Body", 0.78 },
	{ "SportsCar/Sports Car (blue)/Body", 0.92 }, { "SportsCar/Sports Car (white)/Body", 0.92 }, { "SportsCar/Sports Car (red)/Body", 0.92 },
	{ "Van/Van (white)/Body", 0.8 }, { "Van/Van (pro)/Body", 0.8 }, { "Van/Van (1970)/Body", 0.8 },
}
local RUSTY, CHAR = rgb(104, 72, 52), rgb(30, 27, 25)
local function car(kind, x, z, rot, opts)
	opts = opts or {}
	if type(kind) == "number" and kind >= 4 and kind <= 6 then kind = ({ 9, 7, 2 })[kind - 3] end -- nobody left a shiny coupe behind
	local def = if type(kind) == "number" then CARS[kind] elseif kind == "police" then { "PoliceCar/Body", 0.85 } else { "Bus", 1 }
	local burnt, age = opts.burnt, R(0.45, 0.8)
	local m, s = place(def[1], C(x, (opts.y or 0.3) - R(0.15, 0.5), z) * A(rad(R(-1.5, 1.5)), rad(rot), rad(opts.roll or R(-3, 3))), {
		scale = def[2], min = 0.9, query = true,
		each = function(d)
			if d.Material == M.Neon then d.Material = M.SmoothPlastic d.Color = rgb(60, 30, 26) end
			if d.Transparency > 0.15 or d.Material == M.Glass then
				d:SetAttribute("SeeThrough", true)
				d.Color = rgb(70, 76, 74)
				return
			end
			if burnt then
				d.Color, d.Material = CHAR:Lerp(rgb(104, 62, 42), R(0.1, 0.7)), M.Metal
				if d:IsA("MeshPart") then d.TextureID = "" end
			else
				local bright = (d.Color.R + d.Color.G + d.Color.B) / 3
				d.Color = d.Color:Lerp(RUSTY, if bright > 0.25 then age else age * 0.4):Lerp(rgb(104, 92, 76), 0.25)
				if bright > 0.25 and d.Size.Magnitude > 6 then d.Material = M.Metal end
			end
		end,
	})
	if not m then return end
	local cf = C(x, 0.3, z) * A(0, rad(rot), 0)
	for _, b in { { s.Y * 0.55, 0.97, 0 }, { s.Y * 0.88, 0.5, 0 } } do
		part(V(s.X * 0.88, b[1], s.Z * b[2]), cf * C(0, b[1] / 2, 0), rgb(0, 0, 0), M.Metal, { alpha = 1, shadow = false, through = true, name = "Solid", parent = m })
	end
	if not burnt and opts.loot ~= false then
		m:SetAttribute("Loot", if kind == "police" then "Police" else "Trunk")
		m:SetAttribute("Label", if kind == "police" then "Viatura" elseif kind == "bus" then "Ônibus" else "Porta-malas")
		m:SetAttribute("PromptAt", (cf * C(0, 3, s.Z / 2 + 0.3)).Position)
		m.PrimaryPart = m:FindFirstChild("Solid")
		m:AddTag("Container")
	end
	if burnt then decal("Landscaping/Surfaces/DirtScattered_Large", x, z, 0.36, 2.2) end
	return m
end

------------------------------------------------------------------ street furniture and barricades
local CONC = rgb(132, 130, 123)
local function jersey(x, z, rot, y, roll)
	local cf = C(x, y or 0.3, z) * A(0, rad(rot), rad(roll or 0))
	part(V(9, 1.2, 2.6), cf * C(0, 0.6, 0), CONC, M.Concrete)
	part(V(9, 2.6, 1.2), cf * C(0, 2.4, 0), CONC, M.Concrete)
	part(V(9, 0.5, 1.22), cf * C(0, 3, 0), rgb(168, 128, 44), M.Concrete, { ghost = true, shadow = false })
end
local function sandbags(x, z, rot, n, y)
	local cf = C(x, y or 0.9, z) * A(0, rad(rot), 0)
	for row = 0, 2 do
		for i = 1, n - row % 2 do
			part(V(2.5, 1.05, 1.5), cf * C((i - (n - row % 2 + 1) / 2) * 2.4, 0.5 + row * 0.95, 0) * A(0, R(-0.08, 0.08), 0), rgb(168, 148, 108):Lerp(rgb(136, 122, 90), R(0, 1)), M.Sand, { shadow = row == 2 })
		end
	end
end
local function crate(x, z, rot, s, y, loot)
	local m = Instance.new("Model")
	m.Name = "Crate"
	local cf = C(x, (y or 0.9) + s / 2, z) * A(0, rad(rot), 0)
	part(V(s * 1.3, s, s), cf, rgb(78, 84, 58), M.WoodPlanks, { parent = m })
	part(V(s * 1.34, 0.25, s * 1.04), cf * C(0, s * 0.3, 0), rgb(52, 56, 42), M.Metal, { parent = m, ghost = true })
	part(V(0.3, s * 1.02, s * 1.04), cf * C(s * 0.45, 0, 0), rgb(52, 56, 42), M.Metal, { parent = m, ghost = true })
	part(V(0.3, s * 1.02, s * 1.04), cf * C(-s * 0.45, 0, 0), rgb(52, 56, 42), M.Metal, { parent = m, ghost = true })
	m.PrimaryPart = m:GetChildren()[1]
	m.Parent = group
	if loot then
		m:SetAttribute("Loot", loot)
		m:SetAttribute("Label", if loot == "Military" then "Caixa militar" else "Caixote")
		m:AddTag("Container")
	end
end
local function fireBarrel(x, z, y)
	part(V(3.8, 2.6, 2.6), C(x, (y or 0.9) + 1.9, z) * A(0, 0, rad(90)), rgb(66, 54, 48), M.Metal, { cyl = true, name = "Barrel" })
	for _, h in { 0.5, 1.9, 3.3 } do part(V(0.2, 2.75, 2.75), C(x, (y or 0.9) + h, z) * A(0, 0, rad(90)), rgb(66, 48, 40), M.Metal, { cyl = true, ghost = true, shadow = false }) end
	local p = part(V(1.6, 0.3, 1.6), C(x, (y or 0.9) + 3.9, z), rgb(255, 130, 50), M.Neon, { ghost = true, alpha = 0.4, shadow = false })
	local f = Instance.new("Fire")
	f.Size, f.Heat, f.Color, f.SecondaryColor, f.Parent = 2.6, 5, rgb(255, 150, 60), rgb(120, 40, 20), p
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows, l.Parent = rgb(255, 168, 96), 26, 1.5, true, p
	l:AddTag("Flicker")
end
local function streetLight(x, z, rot, lit)
	local cf = C(x, 0.9, z) * A(0, rad(rot), 0)
	part(V(25, 0.6, 0.6), cf * C(0, 12.5, 0) * A(0, 0, rad(90)), rgb(72, 76, 76), M.Metal, { cyl = true })
	part(V(0.4, 0.4, 7), cf * C(0, 24.6, -3.3), rgb(72, 76, 76), M.Metal, { ghost = true })
	local head = part(V(1, 0.35, 2.4), cf * C(0, 24.5, -6.8), if lit then rgb(255, 226, 170) else rgb(60, 62, 60), if lit then M.Neon else M.Metal, { ghost = true, shadow = false })
	if lit then
		local l = Instance.new("SpotLight")
		l.Face, l.Angle, l.Range, l.Brightness, l.Color, l.Shadows, l.Parent = Enum.NormalId.Bottom, 105, 44, 3, rgb(255, 214, 150), false, head
		l:AddTag("Flicker")
	end
end
local function fence(x1, z1, x2, z2, h, y)
	local a, b = V(x1, y or 0, z1), V(x2, y or 0, z2)
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt(a:Lerp(b, 0.5), b)
	local n = math.max(1, math.floor(len / 12))
	for i = 0, n do
		part(V(0.35, h + 0.4, 0.35), C(a:Lerp(b, i / n) + V(0, h / 2, 0)), rgb(112, 116, 114), M.Metal, { ghost = true, shadow = false })
	end
	part(V(0.25, 0.25, len), cf * C(0, h, 0), rgb(112, 116, 114), M.Metal, { ghost = true })
	part(V(0.12, h, len), cf * C(0, h / 2, 0), rgb(128, 134, 132), M.DiamondPlate, { alpha = 0.68, ghost = true, shadow = false, name = "Mesh" })
	part(V(1.1, h, len), cf * C(0, h / 2, 0), rgb(128, 134, 132), M.SmoothPlastic, { alpha = 1, through = true, shadow = false, name = "FenceBlock" })
end
local function woodFence(x1, z1, x2, z2)
	local a, b = V(x1, 0, z1), V(x2, 0, z2)
	local len = (b - a).Magnitude
	local n = math.floor(len / 10)
	for i = 0, n - 1 do
		local mid = a:Lerp(b, (i + 0.5) / n)
		if R(0, 1) < 0.88 then
			part(V(1.1, 7, len / n), CFrame.lookAt(mid + V(0, 3, 0), b + V(0, 3, 0)), rgb(110, 100, 80), M.SmoothPlastic, { alpha = 1, shadow = false, name = "FenceBlock" })
			part(V(0.4, R(5.4, 6.3), len / n - 0.1), CFrame.lookAt(mid + V(0, 2.9, 0), b + V(0, 2.9, 0)) * A(0, 0, rad(R(-4, 4))), rgb(118, 100, 78):Lerp(rgb(84, 78, 68), R(0, 1)), M.WoodPlanks, { ghost = true, name = "Fence" })
		end
	end
end
local function street(tag, x, z, size, roam, kinds, dormant) marker("ZombieSpawn", V(2, 1, 2), C(x, 2, z), { Size = size, Roam = roam or 45, Kinds = kinds, Dormant = dormant or false }, tag) end

------------------------------------------------------------------ ground, streets, sidewalks
local EDGE = 450
local AVENUES = { { -250, 36 }, { 0, 52 }, { 250, 36 } } -- north-south: x, width
local STREETS = { { -230, 38 }, { 0, 46 }, { 230, 38 } } -- east-west: z, width
section("Streets")
-- Play area uses parts (exact heights); terrain only forms the hills outside it.
part(V(EDGE * 2 + 20, 4, EDGE * 2 + 20), C(0, -2.35, 0), rgb(84, 76, 58), M.Ground, { name = "Earth" })
for _, e in { { 0, -560, 1600, 200 }, { 0, 560, 1600, 200 }, { -560, 0, 200, 920 }, { 560, 0, 200, 920 } } do
	T:FillBlock(C(e[1], -12, e[2]), V(e[3], 16, e[4]), M.Grass)
end
local ASPHALT, PAINT, YELLOW = rgb(68, 68, 70), rgb(170, 168, 158), rgb(164, 130, 56)
for _, a in AVENUES do part(V(a[2], 1, EDGE * 2), C(a[1], -0.2, 0), ASPHALT, M.Asphalt, { name = "Road" }) end
for _, s in STREETS do
	local x = -EDGE
	for _, a in { AVENUES[1], AVENUES[2], AVENUES[3], { EDGE + 0.01, 0 } } do
		local stop = a[1] - a[2] / 2
		part(V(stop - x, 1, s[2]), C((x + stop) / 2, -0.2, s[1]), ASPHALT, M.Asphalt, { name = "Road" })
		x = a[1] + a[2] / 2
	end
end
local function nearCross(list, v, pad)
	for _, s in list do if math.abs(v - s[1]) < s[2] / 2 + pad then return true end end
	return false
end
local function paint(size, cf, color) part(size, cf, color, M.Concrete, { ghost = true, shadow = false, alpha = R(0.25, 0.55), name = "Paint" }) end
for _, a in AVENUES do
	for z = -EDGE + 10, EDGE - 10, 22 do
		if not nearCross(STREETS, z, 12) and R(0, 1) < 0.85 then
			paint(V(0.5, 0.04, 9), C(a[1], 0.32, z), YELLOW)
			if a[2] > 40 then paint(V(0.5, 0.04, 9), C(a[1] - 13, 0.32, z), PAINT) paint(V(0.5, 0.04, 9), C(a[1] + 13, 0.32, z), PAINT) end
		end
	end
end
for _, s in STREETS do
	for x = -EDGE + 10, EDGE - 10, 22 do
		if not nearCross(AVENUES, x, 12) and R(0, 1) < 0.85 then paint(V(9, 0.04, 0.5), C(x, 0.32, s[1]), YELLOW) end
	end
end
for _, a in AVENUES do for _, s in STREETS do -- zebra crossings on two sides of every junction
	for i = -a[2] / 2 + 3, a[2] / 2 - 3, 4 do paint(V(1.8, 0.04, 8), C(a[1] + i, 0.32, s[1] + s[2] / 2 + 7), PAINT) end
	for i = -s[2] / 2 + 3, s[2] / 2 - 3, 4 do paint(V(8, 0.04, 1.8), C(a[1] - a[2] / 2 - 7, 0.32, s[1] + i), PAINT) end
end end
for _ = 1, 60 do -- patches, stains, puddles
	local alongX = R(0, 1) < 0.5
	local r = pick(if alongX then STREETS else AVENUES)
	local off, run = R(-r[2] / 2 + 5, r[2] / 2 - 5), R(-EDGE + 20, EDGE - 20)
	local x, z = if alongX then run else r[1] + off, if alongX then r[1] + off else run
	local k = RI(1, 6)
	if k <= 2 then part(V(R(6, 18), 0.05, R(5, 12)), C(x, 0.31, z) * A(0, R(-0.1, 0.1), 0), ASPHALT:Lerp(rgb(36, 36, 38), R(0.3, 0.9)), M.Asphalt, { ghost = true, shadow = false })
	elseif k == 3 then decal("CityRoad/Manhole_Roblox_01_A", x, z, 0.3, 0.7)
	elseif k == 4 then part(V(R(3, 9), 0.05, R(0.3, 0.6)), C(x, 0.31, z) * A(0, R(0, 3), 0), rgb(34, 33, 34), M.Asphalt, { ghost = true, shadow = false, name = "Crack" })
	else litter(x - 6, z - 6, x + 6, z + 6, 3, 0.3) end
end
local COLS = { { -450, -268 }, { -232, -26 }, { 26, 232 }, { 268, 450 } }
local ROWS = { { -450, -249 }, { -211, -23 }, { 23, 211 }, { 249, 450 } }
local WALK = rgb(134, 131, 124)
local function block(c, r, ground)
	local x1, x2, z1, z2 = COLS[c][1], COLS[c][2], ROWS[r][1], ROWS[r][2]
	local w, cx, cz = 11, (x1 + x2) / 2, (z1 + z2) / 2
	part(V(x2 - x1, 1.4, w), C(cx, 0.2, z1 + w / 2), WALK, M.Concrete, { name = "Sidewalk" })
	part(V(x2 - x1, 1.4, w), C(cx, 0.2, z2 - w / 2), WALK, M.Concrete, { name = "Sidewalk" })
	part(V(w, 1.4, z2 - z1 - w * 2), C(x1 + w / 2, 0.2, cz), WALK, M.Concrete, { name = "Sidewalk" })
	part(V(w, 1.4, z2 - z1 - w * 2), C(x2 - w / 2, 0.2, cz), WALK, M.Concrete, { name = "Sidewalk" })
	if ground then
		part(V(x2 - x1 - w * 2, 1, z2 - z1 - w * 2), C(cx, 0.1, cz), ground[1], ground[2], { name = "Lot" })
	else
		part(V(x2 - x1 - w * 2, 1, z2 - z1 - w * 2), C(cx, -0.5, cz), rgb(112, 118, 76), M.Grass, { name = "Lawn" })
		for i = 1, 7 do -- worn ground breaks up the lawn without reading as holes
			local r = R(14, 34)
			part(V(0.06, r, r * R(0.6, 1)), C(R(x1 + w + 18, x2 - w - 18), 0.02 + i * 0.002, R(z1 + w + 18, z2 - w - 18)) * A(0, R(0, 6), rad(90)), pick({ rgb(122, 118, 80), rgb(126, 122, 82), rgb(106, 114, 72) }), M.Grass, { cyl = true, ghost = true, shadow = false, name = "Patch" })
		end
	end
	weeds(x1 + 1, z1 + w - 1, x2 - 1, z1 + w + 1, 7, 0.8)
	weeds(x1 + 1, z2 - w - 1, x2 - 1, z2 - w + 1, 7, 0.8)
	weeds(x1 - 0.8, z1, x1 + 0.6, z2, 7, 0.3)
	weeds(x2 - 0.6, z1, x2 + 0.8, z2, 7, 0.3)
	litter(x1 + 2, z1 + 2, x2 - 2, z1 + 9, 4, 0.9)
	litter(x1 + 2, z2 - 9, x2 - 2, z2 - 2, 4, 0.9)
	return cx, cz
end
for _, a in AVENUES do for _, s in STREETS do
	local dx, dz = a[2] / 2 + 3, s[2] / 2 + 3
	place("CityProps/Traffic_Light_02", C(a[1] + dx, 0.9, s[1] + dz) * A(0, rad(180), 0), { each = function(d) if d.Material == M.Neon then d.Material = M.SmoothPlastic d.Color = rgb(40, 40, 40) end end })
	place("CityProps/Traffic_Light_01", C(a[1] - dx + 14, 0.9, s[1] - dz), { each = function(d) if d.Material == M.Neon then d.Material = M.SmoothPlastic d.Color = rgb(40, 40, 40) end end })
end end
local lit = 0
for _, a in AVENUES do for z = -420, 420, 84 do
	if not nearCross(STREETS, z, 14) then
		lit += 1
		streetLight(a[1] - a[2] / 2 - 2.5, z, -90, lit % 4 == 0)
		if a[2] > 40 then streetLight(a[1] + a[2] / 2 + 2.5, z + 30, 90, lit % 5 == 2) end
	end
end end
for x = -430, 430, 110 do
	if not nearCross(AVENUES, x, 16) then place("CityProps/Telephone_Pole_01_A", C(x, 0.9, -207) * A(0, rad(90), 0), {}) end
	if not nearCross(AVENUES, x + 30, 16) then place("CityProps/Telephone_Pole_01_A", C(x + 30, 0.9, 207) * A(0, rad(90), 0), {}) end
end
--@DISTRICTS@
