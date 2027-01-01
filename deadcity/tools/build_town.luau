------------------------------------------------------------------ the town: one main street, one avenue, everything within a minute on foot
-- North is -Z. Main street runs along X at z 0, the avenue along Z at x 0. Camp south, radio tower north, heliport east.
local EX, EZ = 246, 216
local ASPHALT, PAINT, WALK, DIRT = rgb(62, 64, 70), rgb(150, 150, 144), rgb(112, 114, 118), rgb(70, 74, 62)
local function skin(p, name, tile, faces, tint)
	for _, face in faces or { "Front", "Back", "Left", "Right" } do
		local t = Instance.new("Texture")
		t.Name, t.Face, t.StudsPerTileU, t.StudsPerTileV = "Photo", Enum.NormalId[face], tile, tile
		t.Color3 = tint or rgb(255, 255, 255)
		t:SetAttribute("Pic", name)
		t.Parent = p
	end
	return p
end
section("Streets")
part(V(EX * 2 + 120, 4, EZ * 2 + 120), C(0, -2.02, 0), DIRT, M.Grass, { name = "Earth", shadow = false })
skin(part(V(EX * 2, 1, 34), C(0, -0.2, 0), ASPHALT, M.Asphalt, { name = "Road", shadow = false }), "asphalt", 20, { "Top" })
for _, s in { -1, 1 } do skin(part(V(30, 1, EZ - 17), C(0, -0.2, s * (17 + (EZ - 17) / 2)), ASPHALT, M.Asphalt, { name = "Road", shadow = false }), "asphalt", 20, { "Top" }) end
for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do
	skin(part(V(EX - 15, 1.4, 9), C(sx * (15 + (EX - 15) / 2), 0.2, sz * 21.5), WALK, M.Concrete, { name = "Sidewalk", shadow = false }), "pavement", 9, { "Top" })
	skin(part(V(7, 1.4, 80), C(sx * 18.5, 0.2, sz * 66), WALK, M.Concrete, { name = "Sidewalk", shadow = false }), "pavement", 9, { "Top" })
	part(V(EX - 15, 1.5, 0.7), C(sx * (15 + (EX - 15) / 2), 0.2, sz * 17.2), rgb(150, 150, 146), M.Concrete, { name = "Curb", ghost = true, shadow = false })
end end
for x = -EX + 14, EX - 14, 26 do if math.abs(x) > 26 then part(V(10, 0.06, 0.6), C(x, 0.32, 0), PAINT, M.Concrete, { ghost = true, shadow = false, alpha = 0.3, name = "Paint" }) end end
for z = -EZ + 14, EZ - 14, 26 do if math.abs(z) > 30 then part(V(0.6, 0.06, 10), C(0, 0.32, z), PAINT, M.Concrete, { ghost = true, shadow = false, alpha = 0.3, name = "Paint" }) end end
for i = -12, 12, 4 do for _, s in { -1, 1 } do
	part(V(2, 0.06, 7), C(i, 0.32, s * 22), PAINT, M.Concrete, { ghost = true, shadow = false, alpha = 0.35, name = "Paint" })
	part(V(7, 0.06, 2), C(s * 20, 0.32, i), PAINT, M.Concrete, { ghost = true, shadow = false, alpha = 0.35, name = "Paint" })
end end

section("Edge") -- what closes the map: a wall, dark buildings behind it, and the fog in front
for _, e in { { 0, -EZ, EX * 2, 1.5 }, { 0, EZ, EX * 2, 1.5 }, { -EX, 0, 1.5, EZ * 2 }, { EX, 0, 1.5, EZ * 2 } } do
	skin(part(V(e[3], 13, e[4]), C(e[1], 6.3, e[2]), rgb(74, 70, 68), M.Brick, { name = "Wall", shadow = false }), "brick", 9)
	part(V(e[3], 80, e[4]), C(e[1], 50, e[2]), rgb(0, 0, 0), M.SmoothPlastic, { alpha = 1, shadow = false, name = "Limit" })
end
local function skyline(x, z, w, h, d)
	skin(part(V(w, h, d), C(x, h / 2, z), rgb(54, 56, 62), M.Concrete, { ghost = true, shadow = false, name = "Skyline" }), pick({ "tower", "office", "brickblock" }), 40, if math.abs(x) > math.abs(z) then { if x > 0 then "Left" else "Right" } else { if z > 0 then "Front" else "Back" })
	for _ = 1, 2 do
		local side = if math.abs(x) > math.abs(z) then V(-math.sign(x) * (w / 2 + 0.1), 0, R(-d / 3, d / 3)) else V(R(-w / 3, w / 3), 0, -math.sign(z) * (d / 2 + 0.1))
		part(V(2.4, 3, 2.4), C(x, h * R(0.45, 0.85), z) + side, rgb(255, 196, 120), M.Neon, { ghost = true, shadow = false, alpha = 0.35, name = "LitWindow" })
	end
end
for i = -3, 3 do
	skyline(i * 74 + R(-8, 8), -EZ - 30, R(52, 70), R(70, 130), 34)
	skyline(i * 74 + R(-8, 8), EZ + 30, R(52, 70), R(60, 110), 34)
end
for i = -2, 2 do
	skyline(-EX - 30, i * 82 + R(-8, 8), 34, R(70, 130), R(56, 74))
	skyline(EX + 30, i * 82 + R(-8, 8), 34, R(70, 130), R(56, 74))
end

------------------------------------------------------------------ buildings
local function sign(cf, w, h, str, back, color, lit)
	local p = part(V(w, h, 0.5), cf, back, M.Metal, { shadow = false, ghost = true, name = "Sign" })
	text(p, Enum.NormalId.Front, str, color)
	if lit then
		p:FindFirstChildOfClass("SurfaceGui").LightInfluence = 0
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows, l.Parent = lit, 30, 1.1, false, p
		l:AddTag("Flicker")
	end
end
local function upper(S, x, z, w, d, y, floors, photo) -- real storeys: a photographed facade, a cornice, a cluttered roof
	local h = floors * 12
	skin(S:box(x, y + h / 2, z, w, h, d, rgb(96, 90, 86), M.Concrete, { name = "Upper", shadow = false }), photo, 36)
	S:box(x, y + 0.2, z, w + 1.6, 1, d + 1.6, rgb(120, 116, 110), M.Concrete, { ghost = true, shadow = false })
	S:box(x, y + h + 0.6, z, w + 2, 1.6, d + 2, rgb(92, 88, 84), M.Concrete, { ghost = true, shadow = false })
	S:box(x + w * 0.2, y + h + 4, z, 9, 6, 8, rgb(78, 78, 78), M.Concrete, { ghost = true, shadow = false })
end
local function building(x, z, rot, w, d, h, wall, mat, inner, floorColor, floorMat, openings, photo, tint, storeys, storeysPhoto)
	local S = site(x, z, rot)
	S:box(0, 0.45, 0, w + 1, 1.1, d + 1, floorColor, floorMat, { name = "Floor", shadow = false })
	shell(S, 0, 0, w, d, 1, h, wall, mat, { side = 1, color = inner }, openings)
	S:flatRoof(0, 0, w + 2, d + 2, h + 1, wall:Lerp(rgb(0, 0, 0), 0.4), M.Concrete)
	S:interior(0, 0, w - 1, d - 1, h)
	for _, p in group:GetDescendants() do -- the street side of the outer walls
		if p:IsA("BasePart") and p.Name == "Wall" and p.Color == wall then skin(p, photo or "plaster", 12, { "Front", "Back", "Left", "Right" }, tint) end
	end
	if storeys then upper(S, 0, 0, w + 1, d + 1, h + 2, storeys, storeysPhoto or "brickblock") end
	return S
end
-- a building nobody can enter: two storeys, window bands, a boarded door
local function sealed(x, z, rot, w, d, floors, photo, name, awning)
	local S = site(x, z, rot)
	skin(S:box(0, 6, 0, w, 12, d, rgb(120, 114, 106), M.Concrete, { name = "Block", shadow = false }), "plaster", 12, { "Left", "Right", "Back" })
	skin(S:box(0, 6, -d / 2 - 0.1, w, 12, 0.3, rgb(120, 114, 106), M.Concrete, { name = "Front", ghost = true, shadow = false }), "brick", 9, { "Front" })
	upper(S, 0, 0, w, d, 12, floors - 1, photo)
	local n = math.max(1, math.floor(w / 15))
	for i = 1, n do -- roller shutters, one of them half torn open, a boarded shop window, a door
		local px = -w / 2 + (i - 0.5) * w / n
		if i % 3 == 1 then
			S:box(px, 4.9, -d / 2 - 0.35, 11, 8.4, 0.3, rgb(116, 120, 122), M.DiamondPlate, { ghost = true, shadow = false })
			for k = 1, 5 do S:box(px, 0.9 + k * 1.5, -d / 2 - 0.55, 11, 0.16, 0.2, rgb(70, 74, 76), M.Metal, { ghost = true, shadow = false }) end
		elseif i % 3 == 2 then
			S:box(px, 5.2, -d / 2 - 0.3, 10.4, 6.4, 0.3, rgb(24, 30, 34), M.Glass, { ghost = true, shadow = false })
			for k, y in { 3.6, 5.6, 7.4 } do S:box(px, y, -d / 2 - 0.6, 11.6, 1, 0.25, PLANK, M.WoodPlanks, { ghost = true, shadow = false, rot = A(0, 0, rad(k * 6 - 13)) }) end
		else
			S:box(px, 5, -d / 2 - 0.3, 5, 8.6, 0.3, rgb(58, 46, 40), M.Wood, { ghost = true, shadow = false })
			S:box(px + 5, 5.4, -d / 2 - 0.3, 3, 5, 0.3, rgb(24, 30, 34), M.Glass, { ghost = true, shadow = false })
		end
	end
	if awning then S:box(0, 10.4, -d / 2 - 2.4, w * 0.8, 0.25, 5, awning, M.Fabric, { ghost = true, shadow = false, rot = A(rad(-14), 0, 0) }) end
	if name then sign(S:at(0, 11.5, -d / 2 - 0.8, 0), math.min(w - 6, 24), 2.4, name, rgb(40, 44, 48), rgb(196, 190, 170)) end
	return S
end
local function counter(S, x, z, r, w, color)
	local cf = S:at(x, S.floor, z, r)
	part(V(w, 3.4, 2), cf * C(0, 1.7, 0), color, M.WoodPlanks, { shadow = false })
	part(V(w + 0.4, 0.3, 2.5), cf * C(0, 3.5, 0), color:Lerp(rgb(0, 0, 0), 0.4), M.Wood, { shadow = false })
end

-- posto (south-west of the crossing): a shop, a workshop, two pumps under a canopy -------------------------
section("Posto")
local S = building(-62, 68, 0, 52, 28, 11, rgb(168, 160, 146), M.Plaster, rgb(150, 146, 132), rgb(104, 102, 98), M.Concrete, {
	F = { win(-21, 6, "broken"), door(-10, { health = 130 }), { 15, 13, 0, 9, "open" } }, B = { door(-16, { health = 120 }) }, L = { win(0, 6, "boarded") },
}, "plaster", rgb(236, 226, 206))
S:wall(4, -14, 4, 14, 1, 11, rgb(150, 146, 132), M.Plaster, { door(20) }, nil, 0.6)
S:wall(-26, 4, 4, 4, 1, 11, rgb(150, 146, 132), M.Plaster, { door(22) }, nil, 0.6)
counter(S, -19, -5, 90, 8, rgb(126, 70, 48))
shelf(S, -3, 2.4, 0, "Kitchen", "Prateleira", 9, 6)
shelf(S, -14, 2.4, 0, "Kitchen", "Prateleira", 9, 6)
S:loot(-19, 3, -5, "#Kitchen")
cabinet(S, -22, 12.4, 0, "House", "Armário")
S:box(-8, 1.6, 11, 7, 1, 3.4, rgb(96, 104, 120), M.Fabric, { ghost = true, shadow = false })
cabinet(S, 23, 2, -90, "Office", "Armário de ferramentas", rgb(134, 54, 42))
desk(S, 14, 12, 0, "Office", false)
S:quest(20, 0.4, 9, "Battery")
S:loot(14, 3, 12, "PistolAmmo", 8)
S:lamp(-10, 11.6, -4, rgb(210, 226, 224), 26, true)
S:lamp(15, 11.6, 2, rgb(255, 200, 130), 26, true)
S:zombies(-10, -8, 1, "Walker", true)
S:zombies(14, 0, 1, "Walker", true)
car(4, -50, 66, 12, { loot = false, burnt = false })
for _, x in { -14, 14 } do S:box(x, 7, -27, 1.4, 14, 1.4, rgb(150, 150, 150), M.Metal, {}) end
S:box(0, 14.6, -27, 44, 1.8, 20, rgb(176, 58, 42), M.Metal, {})
S:box(0, 14.6, -37.1, 44.2, 0.8, 0.2, rgb(232, 224, 200), M.Metal, { ghost = true, shadow = false })
S:box(0, 13.6, -27, 10, 0.2, 3, rgb(214, 232, 236), M.Neon, { ghost = true, shadow = false })
do
	local l = Instance.new("SpotLight")
	l.Face, l.Angle, l.Range, l.Brightness, l.Color, l.Shadows = Enum.NormalId.Bottom, 130, 34, 2.4, rgb(206, 228, 236), false
	l.Parent = S:box(0, 13.4, -27, 1, 0.2, 1, rgb(214, 232, 236), M.Neon, { ghost = true, shadow = false })
	l:AddTag("Flicker")
end
for _, x in { -6, 6 } do
	S:box(x, 1, -27, 5, 1, 3, rgb(140, 140, 136), M.Concrete, { shadow = false })
	S:box(x, 4, -27, 2.6, 5.4, 1.8, rgb(188, 60, 44), M.Metal, {})
	S:box(x, 5, -27.95, 1.8, 1.2, 0.1, rgb(20, 24, 26), M.Glass, { ghost = true, shadow = false })
end
sign(S:at(-4, 10.4, -14.9, 0), 20, 2.6, "POSTO 24H", rgb(150, 44, 34), rgb(250, 236, 200), rgb(255, 120, 90))
car(1, -76, 40, 84, {})

-- delegacia ---------------------------------------------------------------------------------------------
section("Delegacia")
S = building(-146, -54, 180, 58, 44, 12, rgb(92, 100, 112), M.Brick, rgb(128, 136, 138), rgb(92, 96, 98), M.CeramicTiles, {
	F = { win(-20, 8, "boarded"), door(0, { health = 160, color = rgb(54, 66, 82), material = M.Metal }, 6), win(20, 8, "broken") }, B = { door(0, { health = 160 }) }, L = { win(-10, 6) }, R = { win(-10, 6, "boarded") },
}, "brick", rgb(190, 200, 220), 2, "office")
S:wall(-29, 0, 29, 0, 1, 12, rgb(128, 136, 138), M.Plaster, { door(13), gap(29, 7), door(45) }, nil, 0.6)
S:wall(-5, 0, -5, 22, 1, 12, rgb(128, 136, 138), M.Plaster, {}, nil, 0.6)
S:wall(6, 0, 6, 22, 1, 12, rgb(128, 136, 138), M.Plaster, {}, nil, 0.6)
counter(S, 0, -7, 0, 15, rgb(70, 82, 98))
desk(S, -19, -12, 90, "Office", true)
desk(S, 20, -12, -90, "Office", true)
S:loot(20, 3, -12, "PistolAmmo", 12)
cabinet(S, 26.8, 10, -90, "Police", "Armário do arsenal", rgb(60, 72, 66))
cabinet(S, 18, 20.6, 0, "Police", "Armário do arsenal", rgb(60, 72, 66))
cabinet(S, -27, -6, 90, "Office", "Arquivo")
for i = 0, 5 do S:box(-27.5 + i * 1.5, 6, 9, 0.3, 11, 0.3, rgb(120, 124, 126), M.Metal, { ghost = true, shadow = false }) end
S:quest(17, 0.4, 14, "Antenna")
S:loot(11, 0.3, 6, "Pistol")
S:lamp(0, 12.6, -11, rgb(206, 224, 236), 30, true)
S:lamp(17, 12.6, 11, rgb(255, 120, 96), 22, true)
S:lamp(-17, 12.6, 11, rgb(206, 224, 236), 22, false)
S:zombies(12, -14, 1, "Walker", true)
S:zombies(-12, -4, 1, "Walker,Runner", true)
sign(S:at(0, 11.4, -23, 0), 22, 3, "DELEGACIA", rgb(34, 50, 78), rgb(236, 240, 244), rgb(110, 160, 255))
car("police", -128, -12, 96, {})
car("police", -166, -8, 70, { loot = false })

-- mercado -----------------------------------------------------------------------------------------------
section("Mercado")
S = building(-62, -52, 180, 62, 42, 12, rgb(146, 132, 108), M.Brick, rgb(152, 150, 138), rgb(124, 122, 114), M.CeramicTiles, {
	F = { win(-20, 12, "broken"), { 0, 9, 0, 9, "open" }, win(20, 12, "glass") }, B = { door(-20, { health = 120 }) }, L = { win(6, 6, "boarded") }, R = {},
}, "brick", nil, 3, "brickblock")
for i, z in { -6, 3, 12 } do for _, x in { -14, 12 } do shelf(S, x, z, if i % 2 == 0 then 180 else 0, if i == 3 then "Medical" else "Kitchen", if i == 3 then "Farmácia" else "Prateleira", 15, 6, i == 2 and x > 0) end end
counter(S, 22, -13, 90, 9, rgb(132, 60, 44))
counter(S, 15, -13, 90, 9, rgb(132, 60, 44))
S:put("Fridge", -28.5, 4, 90, { scale = 1, solid = 0.95, container = { "Kitchen", "Geladeira" }, each = function(d) d.Color = rgb(170, 168, 156) end })
S:put("Fridge", -28.5, 9, 90, { scale = 1, solid = 0.95, container = { "Kitchen", "Geladeira" }, each = function(d) d.Color = rgb(170, 168, 156) end })
S:loot(22, 3, -13, "#Kitchen")
S:loot(-24, 0, 17, "Bat")
S:loot(26, 0, 16, "Backpack")
S:lamp(-14, 12.6, 0, rgb(214, 230, 220), 30, true)
S:lamp(16, 12.6, 8, rgb(214, 230, 220), 26, true)
S:zombies(0, 8, 2, "Walker", true)
S:zombies(-22, 14, 1, "Listener", true)
sign(S:at(0, 11.6, -22, 0), 30, 3.4, "MERCADO UNIÃO", rgb(44, 92, 62), rgb(250, 240, 210), rgb(140, 230, 160))

-- hospital ----------------------------------------------------------------------------------------------
section("Hospital")
S = building(82, -60, 180, 88, 58, 13, rgb(158, 164, 164), M.Concrete, rgb(150, 166, 160), rgb(132, 140, 138), M.CeramicTiles, {
	F = { win(-32, 10, "broken"), win(-16, 8, "dirty"), { 0, 10, 0, 9, "open" }, win(16, 8, "boarded"), win(32, 10, "dirty") }, B = { door(0, { health = 150 }) },
	L = { win(-14, 7, "dirty"), win(14, 7, "boarded") }, R = { win(-14, 7, "broken"), win(14, 7, "dirty") },
}, "plaster", rgb(214, 226, 226), 3, "pillars")
local HW = rgb(150, 166, 160)
S:wall(-44, -6, 44, -6, 1, 13, HW, M.Plaster, { door(16), gap(44, 9), door(72) }, nil, 0.6)
S:wall(-10, -6, -10, 29, 1, 13, HW, M.Plaster, { door(24) }, nil, 0.6)
S:wall(10, -6, 10, 29, 1, 13, HW, M.Plaster, { door(8) }, nil, 0.6)
counter(S, 0, -12, 0, 13, rgb(196, 204, 200))
for i, b in { { -38, 10, 90 }, { -38, 20, 90 }, { -18, 22, 180 }, { 18, 2, 0 }, { 38, 6, -90 }, { -34, -18, 90 }, { 22, -20, 0 } } do medBed(S, b[1], b[2], b[3], if i % 2 == 0 then "Medical" else nil) end
cabinet(S, 41.5, 20, -90, "Medical", "Armário médico", rgb(190, 198, 196))
cabinet(S, 20, 27.4, 0, "Medical", "Armário médico", rgb(190, 198, 196))
cabinet(S, -30, 27.4, 0, "Medical", "Armário médico", rgb(190, 198, 196))
cabinet(S, 41.5, -18, -90, "Medical", "Armário médico", rgb(190, 198, 196))
do -- generator room corner
	S:box(33, 3.4, 24, 9, 4.8, 5, rgb(92, 104, 78), M.Metal, {})
	S:box(33, 6.2, 24, 7, 0.8, 3.6, rgb(50, 54, 50), M.Metal, { ghost = true, shadow = false })
end
S:quest(30, 0.4, 17, "Fuse")
S:loot(0, 3, -12, "Medkit")
S:loot(-26, 0, 4, "Shells", 5)
S:lamp(0, 13.6, -18, rgb(206, 232, 226), 34, true)
S:lamp(-26, 13.6, 10, rgb(206, 232, 226), 30, false)
S:lamp(27, 13.6, 12, rgb(255, 110, 90), 28, true)
S:lamp(0, 13.6, 14, rgb(206, 232, 226), 24, true)
S:zombies(-24, -14, 2, "Walker", true)
S:zombies(24, 4, 1, "Walker,Listener", true)
S:zombies(0, 20, 1, "Runner,Walker", true)
sign(S:at(0, 12.4, -30, 0), 26, 3.6, "HOSPITAL", rgb(214, 220, 220), rgb(170, 36, 32), rgb(255, 130, 120))
S:box(20, 12.4, -30, 1.1, 3.4, 0.5, rgb(210, 44, 38), M.Neon, { ghost = true, shadow = false })
S:box(20, 12.4, -30, 3.4, 1.1, 0.5, rgb(210, 44, 38), M.Neon, { ghost = true, shadow = false })
car(7, 62, -9, 80, {})

-- houses ------------------------------------------------------------------------------------------------
local function yard(S, dx)
	S:box(dx, 0.2, -29, 5, 0.5, 20, rgb(112, 110, 106), M.Concrete, { name = "Path", shadow = false })
	local a, b = S.cf * V(-28, 0, -26), S.cf * V(-28, 0, 30)
	woodFence(a.X, a.Z, b.X, b.Z)
end
section("House1")
local HOUSE = site(-160, 66, 0)
bungalow(HOUSE, STYLES[1], {})
yard(HOUSE, -4)
section("House2")
S = site(64, 66, 0)
twoStorey(S, STYLES[2], { zombies = 1, upstairs = 1, kinds = "Walker" })
yard(S, 0)
S:loot(-12, 0.3, 10, "Machete")

section("Blocks")
sealed(170, -52, 180, 58, 42, 6, "pillars", "HOTEL AURORA", rgb(104, 40, 36))
sealed(-210, -52, 180, 52, 42, 5, "office", "BANCO")
sealed(222, -52, 180, 34, 42, 4, "brickblock")
sealed(-216, 58, 0, 44, 44, 5, "brickblock", "FARMÁCIA", rgb(48, 84, 66))
sealed(112, 58, 0, 42, 42, 6, "office", "GALERIA CENTRAL")
sealed(-4 - 108, 62, 0, 30, 46, 4, "pillars", "LIVRARIA", rgb(52, 62, 92))
sealed(44, -138, 90, 44, 32, 4, "brickblock", "OFICINA")
sealed(-44, -142, -90, 48, 32, 5, "pillars", "CINE LUX", rgb(112, 36, 40))
sealed(-46, 140, -90, 44, 32, 4, "office", "PADARIA", rgb(128, 84, 44))
sealed(52, 134, 90, 40, 30, 5, "brickblock", "LAVANDERIA")

-- heliport ----------------------------------------------------------------------------------------------
section("Heliport")
do
	local hx, hz = 204, 62
	part(V(0.5, 52, 52), C(hx, 0.25, hz) * A(0, 0, rad(90)), rgb(78, 82, 84), M.Concrete, { cyl = true, shadow = false, name = "Pad" })
	part(V(0.08, 44, 44), C(hx, 0.54, hz) * A(0, 0, rad(90)), rgb(206, 170, 64), M.Concrete, { cyl = true, ghost = true, shadow = false })
	part(V(0.08, 41, 41), C(hx, 0.58, hz) * A(0, 0, rad(90)), rgb(70, 74, 76), M.Concrete, { cyl = true, ghost = true, shadow = false })
	for _, b in { { -5, 0, 2.4, 18 }, { 5, 0, 2.4, 18 }, { 0, 0, 8, 2.4 } } do part(V(b[3], 0.1, b[4]), C(hx + b[1], 0.64, hz + b[2]), rgb(226, 224, 212), M.Concrete, { ghost = true, shadow = false }) end
	for i = 1, 8 do
		local a = i * math.pi / 4
		part(V(1, 0.7, 1), C(hx + math.cos(a) * 25, 0.8, hz + math.sin(a) * 25), rgb(96, 255, 150), M.Neon, { ghost = true, shadow = false })
	end
	fence(172, 28, 172, 96, 9)
	fence(172, 96, 240, 96, 9)
	sandbags(180, 34, 10, 4, 0)
	crate(228, 86, 14, 3, 0, "Military")
	crate(222, 90, -8, 3, 0, "Military")
	crate(182, 88, 30, 2.6, 0, "Military")
	marker("Extraction", V(44, 1, 44), C(hx, 1, hz), {})
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows, l.Parent = rgb(120, 255, 170), 34, 0.8, false, part(V(0.6, 0.6, 0.6), C(hx, 5, hz - 26), rgb(96, 255, 150), M.Neon, { ghost = true, shadow = false })
end

-- radio station at the top of the avenue ----------------------------------------------------------------
section("RadioHill")
local bx, bz = 0, -169
part(V(70, 1, 70), C(0, -0.15, -172), rgb(78, 80, 76), M.Concrete, { name = "Yard", shadow = false })
place("CityProps/Powerline_01_A", C(bx, -1, bz - 27), { query = false })
local beacon = part(V(3, 3, 3), C(bx, 92, bz - 27), rgb(255, 50, 36), M.Neon, { ghost = true, shadow = false })
beacon:AddTag("Beacon")
S = site(bx, bz + 4, 180)
S:box(0, 0.5, 0, 31, 1, 25, rgb(104, 104, 100), M.Concrete)
shell(S, 0, 0, 30, 24, 1, 11, rgb(120, 124, 116), M.Concrete, { side = 1, color = rgb(128, 134, 122) }, { F = { win(-9, 6, "broken"), door(3, { health = 340, color = rgb(84, 92, 88), material = M.Metal }) }, L = { win(0, 5, "boarded") }, R = { win(2, 6, "broken") }, B = { door(-9, { health = 340, color = rgb(84, 92, 88), material = M.Metal }) } })
S:flatRoof(0, 0, 32, 26, 12, rgb(96, 98, 92), M.Concrete)
S:interior(0, 0, 29, 23, 11)
text(part(V(18, 3, 0.3), S:at(-3, 11, -12.7), rgb(52, 58, 54), M.Metal, { shadow = false }), Enum.NormalId.Front, "ESTAÇÃO DE RÁDIO 89.7", rgb(206, 196, 160))
do -- transmitter console
	local c = S:at(3, 1, 9)
	local base = part(V(9, 3.2, 3), c * C(0, 1.6, 0), rgb(66, 74, 70), M.Metal)
	part(V(9, 5, 1.6), c * C(0, 5.7, 0.7), rgb(58, 64, 62), M.Metal)
	part(V(9, 0.2, 1.8), c * C(0, 3.5, -0.7) * A(rad(14), 0, 0), rgb(90, 96, 90), M.Metal, { ghost = true })
	for i = -3, 3 do
		part(V(0.5, 0.5, 0.2), c * C(i * 1.15, 6.8, -0.15), if i % 3 == 0 then rgb(214, 60, 40) elseif i % 2 == 0 then rgb(224, 170, 70) else rgb(60, 70, 66), if i % 3 == 0 then M.Neon else M.SmoothPlastic, { ghost = true, shadow = false })
	end
	part(V(3, 1.6, 0.2), c * C(-2.4, 5, -0.15), rgb(24, 60, 44), M.Neon, { ghost = true, shadow = false })
	part(V(3, 1.6, 0.2), c * C(2.4, 5, -0.15), rgb(28, 30, 30), M.Glass, { ghost = true, shadow = false })
	marker("Radio", V(2, 2, 2), c * C(0, 4, -1), {})
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Parent = rgb(150, 210, 180), 11, 0.7, base
end
desk(S, -10, -7, 0, "Office", true)
cabinet(S, -4, 10.6, 0, "Office", "Armário de ferramentas", rgb(112, 60, 48))
S:loot(-10, 3, -7, "PistolAmmo", 10)
S:lamp(-6, 11.6, 0, rgb(255, 196, 120), 26, false)
for _, s in { -1, 1 } do
	fence(s * 34, -206, s * 34, -138, 9)
	fence(s * 34, -138, s * 10, -138, 9)
	sandbags(s * 14, -142, s * 8, 4, 0)
end
fireBarrel(-16, -148, 0)

section("Camp")
--@CAMP@
-- the yard was drawn around another origin; bring the whole section home
for _, d in group:GetDescendants() do
	if d:IsA("BasePart") then d.Position += V(332, 0, -230) end
	local at = d:GetAttribute("PromptAt")
	if at then d:SetAttribute("PromptAt", at + V(332, 0, -230)) end
end
for _, d in group:GetDescendants() do if d:IsA("Model") and d.PrimaryPart == nil then d.WorldPivot = d:GetBoundingBox() end end

------------------------------------------------------------------ the street: wrecks, fires, lamps, trees
section("Props")
for _, c in {
	{ 2, -24, 9, 74 }, { 9, 30, -8, 100 }, { 3, 108, 8, 82 }, { 7, 146, -9, 96 }, { 1, -96, 8, 92 }, { 8, -196, 9, 78 }, { 2, 8, 62, 4 }, { 9, -9, 92, 172 },
	{ 3, 9, -66, 12 }, { 7, -8, -104, 176 }, { 1, 190, 9, 110 },
} do car(c[1], c[2], c[3], c[4], { burnt = c[1] == 9 }) end
car("bus", 46, 7, 96, { loot = false })
for _, j in { { -34, -12, 90 }, { 18, 40, 20 }, { -12, 44, -14 }, { 10, -42, 8 }, { -232, 6, 90 }, { -232, -6, 84 }, { 232, 6, 90 }, { 232, -6, 96 } } do jersey(j[1], j[2], j[3]) end
fireBarrel(-20, 28, 0.9)
fireBarrel(130, -20, 0.9)
fireBarrel(-108, 20, 0.9)
fireBarrel(30, 118, 0)
for _, l in { { -184, -18, 0, true }, { -112, 18, 180, false }, { -34, -18, 0, true }, { 22, 18, 180, true }, { 96, 18, 180, true }, { 132, -18, 0, false }, { 186, -18, 0, true }, { -18, 84, -90, true }, { 18, -84, 90, true }, { -18, -126, -90, false }, { -140, 18, 180, true } } do
	streetLight(l[1], l[2], l[3], l[4])
end
for _, t in { { -122, 44 }, { -184, 40 }, { 34, 46 }, { 158, 104 }, { 150, 46 }, { -86, 104 }, { -196, 110 }, { -110, 150 }, { -170, 160 }, { 90, 130 }, { 140, 160 }, { 200, 150 }, { -170, -120 }, { 100, -126 }, { 170, -130 }, { -90, -170 }, { 90, -180 } } do
	tree(t[1] + R(-3, 3), t[2] + R(-3, 3), R(0.75, 1.15))
end
for _ = 1, 26 do weeds(R(-230, 230), R(28, 34), R(-230, 230), R(28, 34), 1, 0) end
for _ = 1, 16 do
	local x, z = pick({ R(-220, -30), R(30, 220) }), pick({ R(96, 190), R(-190, -96) })
	bush(x, z, R(0.4, 0.8))
end
litter(-200, -15, 200, 15, 26, 0.3)
litter(-13, -130, 13, 130, 14, 0.3)
for _, t in { { -36, 24 }, { 30, -24 }, { 110, 24 }, { -98, -24 }, { 18, 60 } } do trash(t[1], t[2], 4, 0.9) end
for _, c in { { -104, 78, "House" }, { 34, 88, "House" }, { -98, -84, "House" }, { 138, -92, "House" }, { -30, -116, "Military" }, { 24, -104, "House" } } do crate(c[1], c[2], R(0, 90), 2.8, 0, c[3]) end
graffiti(C(-33.5, 7, -140) * A(0, rad(-90), 0) * C(0, 0, 0), 20, 5, "NÃO FAÇA BARULHO")
graffiti(C(-92.5, 6, 54.6 + 13) * A(0, rad(90), 0), 14, 4, "ELES OUVEM")

------------------------------------------------------------------ where the dead come from
for _, p in {
	{ -200, 0 }, { -116, -2 }, { -40, -4 }, { 84, 2 }, { 160, 2 }, { 224, 0 }, { 0, -60 }, { 2, -112 }, { 0, 70, "Walker" },
	{ -110, 108 }, { -190, 130 }, { -130, 180 }, { 92, 140 }, { 120, 120 }, { 180, 130 }, { 130, 190 },
	{ -96, -108 }, { -180, -110 }, { -130, -170 }, { 90, -120 }, { 170, -110 }, { 130, -180 }, { -60, -196 }, { 62, -200 }, { -86, 100 }, { 30, 88 }, { -104, -96 }, { 134, -96 },
} do street("Street", p[1], p[2], 2, 40, p[3]) end

for name, p in { HOSPITAL = V(82, 5, -60), DELEGACIA = V(-146, 5, -54), MERCADO = V(-62, 5, -52), POSTO = V(-62, 5, 60), ["HELIPONTO"] = V(204, 5, 62), ["TORRE DE RÁDIO"] = V(0, 5, -165) } do
	marker("Landmark", V(1, 1, 1), C(p), {}, name)
end
marker("MenuShot", V(1, 1, 1), CFrame.lookAt(V(-8, 4.4, 30), V(-46, 8, -30)), {}, "0")
marker("MenuShot", V(1, 1, 1), CFrame.lookAt(V(-116, 5, 4), V(-150, 8, -40)), {}, "1")
marker("MenuShot", V(1, 1, 1), CFrame.lookAt(V(26, 7, 8), V(92, 20, -40)), {}, "2")
marker("MenuShot", V(1, 1, 1), CFrame.lookAt(V(-4, 5, -92), V(0, 24, -180)), {}, "3")
--@OPENING@
