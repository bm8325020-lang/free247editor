------------------------------------------------------------------ hero street: the block the run starts on, built to a higher standard than the rest
-- Uses its own random stream so that the rest of the city stays exactly as it was tested.
section("Hero")
local hr = Random.new(907)
local function H(a, b) return hr:NextNumber(a, b) end
local HX1, HX2 = -404, -268 -- stretch of the z = 0 street in front of the first house
local HOUSE = site(-317, 82)
local SUN = V(0.624, -0.2585, 0.737) -- direction the afternoon light travels

-- 1. open the ground: visual asphalt becomes a thin sheet, an invisible slab keeps the collision
for _, d in Map.Streets:GetChildren() do
	if d.Name == "Earth" then
		local y, sy, e = d.Position.Y, d.Size.Y, d.Size.X / 2
		for _, s in { { -e, HX1, -e, e }, { HX2, e, -e, e }, { HX1, HX2, -e, -96 }, { HX1, HX2, 96, e } } do
			part(V(s[2] - s[1], sy, s[4] - s[3]), C((s[1] + s[2]) / 2, y, (s[3] + s[4]) / 2), d.Color, d.Material, { name = "Earth", parent = d.Parent, shadow = false })
		end
		d:Destroy()
	elseif d.Name == "Road" and math.abs(d.Position.Z) < 1 and math.abs(d.Position.X + 359) < 2 and d.Size.X > 100 then
		local x1 = d.Position.X - d.Size.X / 2
		part(V(HX1 - x1, 1, 46), C((x1 + HX1) / 2, -0.2, 0), d.Color, d.Material, { name = "Road", parent = d.Parent })
		d:Destroy()
	end
end
local ROAD = rgb(68, 68, 70)
local collider = part(V(HX2 - HX1, 1, 46), C((HX1 + HX2) / 2, -0.2, 0), ROAD, M.Asphalt, { name = "RoadCollider", alpha = 1, shadow = false })
collider.CanQuery = true

-- 2. puddles: irregular holes in the sheet with water a little below it
local TH = 0.06
local function triangle(a, b, c) -- two thin wedges, corners on the y = top plane
	local ab, ac, bc = b - a, c - a, c - b
	if ab:Dot(ab) > ac:Dot(ac) and ab:Dot(ab) > bc:Dot(bc) then c, a = a, c elseif ac:Dot(ac) > bc:Dot(bc) and ac:Dot(ac) > ab:Dot(ab) then a, b = b, a end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up, back = bc:Cross(right).Unit, bc.Unit
	local height = math.abs(ab:Dot(up))
	if height < 0.02 then return end
	local shift = V(0, -TH / 2, 0)
	for _, w in { { V(TH, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2 + shift, right, up, back) }, { V(TH, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2 + shift, -right, up, -back) } } do
		if w[1].Z > 0.02 then
			local p = part(w[1], w[2], ROAD, M.Asphalt, { wedge = true, shadow = false, name = "RoadSheet" })
			p.CanCollide = false
		end
	end
end
local PUDDLES = { { -327, 7, 13, 7 }, { -296, -6, 11, 6.5 }, { -352, -7, 15, 7.5 }, { -381, 9, 10, 6 } } -- x, z, half width, half depth
local TOP = 0.3
local function sheet(x1, x2, z1, z2)
	if x2 - x1 > 0.05 and z2 - z1 > 0.05 then
		local p = part(V(x2 - x1, TH, z2 - z1), C((x1 + x2) / 2, TOP - TH / 2, (z1 + z2) / 2), ROAD, M.Asphalt, { shadow = false, name = "RoadSheet" })
		p.CanCollide = false
	end
end
table.sort(PUDDLES, function(a, b) return a[1] < b[1] end)
local at = HX1
for _, q in PUDDLES do
	local x, z, w, d = q[1], q[2], q[3], q[4]
	sheet(at, x - w, -23, 23)
	sheet(x - w, x + w, -23, z - d)
	sheet(x - w, x + w, z + d, 23)
	at = x + w
	-- outline: lobed blob; the ring between it and the rectangle is filled with triangles
	local n, seed = 28, H(0, 90)
	local inner, outer = {}, {}
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local c, s = math.cos(a), math.sin(a)
		local k = math.clamp(0.72 + math.noise(c * 1.3 + seed, s * 1.3, 0.5) * 0.5 + math.noise(c * 4 + seed, s * 4, 7) * 0.14, 0.35, 0.94)
		inner[i] = V(x + c * w * k, TOP, z + s * d * k)
		local m = math.max(math.abs(c), math.abs(s))
		outer[i] = V(x + c / m * w, TOP, z + s / m * d)
	end
	for i = 0, n - 1 do
		local j = (i + 1) % n
		triangle(inner[i], outer[i], outer[j])
		triangle(inner[i], outer[j], inner[j])
		-- a rectangle corner lies between two rays
		local a, b = outer[i], outer[j]
		if math.abs(a.X - b.X) > 0.05 and math.abs(a.Z - b.Z) > 0.05 then
			local corner = V(if math.abs(a.X - x) > w - 0.05 then a.X else b.X, TOP, if math.abs(a.Z - z) > d - 0.05 then a.Z else b.Z)
			triangle(a, corner, b)
		end
	end
	local water = part(V(w * 2, 0.05, d * 2), C(x, TOP - 0.1, z), rgb(30, 34, 38), M.Glass, { alpha = 0.72, shadow = false, name = "Water" })
	water.CanCollide, water.Reflectance = false, 0.08
	water:AddTag("Puddle")
	for _ = 1, 5 do -- leaves and grit stranded at the rim
		local i = hr:NextInteger(0, n - 1)
		part(V(H(0.3, 0.6), 0.03, H(0.3, 0.6)), C(inner[i] + V(H(-0.6, 0.6), 0.03, H(-0.6, 0.6))) * A(0, H(0, 6), 0), rgb(122, 92, 54), M.LeafyGrass, { ghost = true, shadow = false })
	end
end
sheet(at, HX2, -23, 23)
-- bitumen seal over every joint between sheets, like a road that was patched for years
local function seal(x1, z1, x2, z2)
	local a, b = V(x1, TOP + 0.008, z1), V(x2, TOP + 0.008, z2)
	local n = math.max(1, math.floor((b - a).Magnitude / 3))
	for i = 1, n do
		local p, q = a:Lerp(b, (i - 1) / n), a:Lerp(b, i / n)
		part(V(H(0.14, 0.34), 0.02, (q - p).Magnitude + 0.3), CFrame.lookAt((p + q) / 2, q) * C(H(-0.1, 0.1), 0, 0) * A(0, H(-0.05, 0.05), 0), rgb(34, 34, 35), M.Asphalt, { ghost = true, shadow = false, name = "Seal" })
	end
end
for _, q in PUDDLES do
	local x, z, w, d = q[1], q[2], q[3], q[4]
	seal(x - w, -23, x - w, 23)
	seal(x + w, -23, x + w, 23)
	seal(x - w, z - d, x + w, z - d)
	seal(x - w, z + d, x + w, z + d)
end
seal(HX1, -23, HX1, 23)

-- 3. set dressing -------------------------------------------------------------------------------
local function lampCone(top, length, w0, w1, color, alpha, tag) -- soft volumetric cone made of nested camera-facing beams
	local anchor = part(V(0.2, 0.2, 0.2), C(top), color, M.SmoothPlastic, { ghost = true, alpha = 1, shadow = false, name = "LightShaft" })
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	b.Position = length
	a.Parent, b.Parent = anchor, anchor
	for _, k in { 1, 0.84, 0.69, 0.54, 0.4, 0.27 } do -- many faint layers: the edge disappears
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments = a, b, true, 1
		beam.Width0, beam.Width1 = w0 * k, w1 * k
		beam.Color, beam.LightEmission, beam.LightInfluence = ColorSequence.new(color), 1, 0
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, alpha), NumberSequenceKeypoint.new(0.55, alpha + (1 - alpha) * 0.55), NumberSequenceKeypoint.new(1, 1) })
		beam:SetAttribute("Alpha", alpha)
		beam:AddTag(tag)
		beam.Parent = anchor
	end
	return anchor
end
for _, l in { { -336, 27, 0 }, { -290, -27, 180 }, { -382, 27, 0 } } do
	streetLight(l[1], l[2], l[3], true)
	local head = C(l[1], 0.9, l[2]) * A(0, rad(l[3]), 0) * V(0, 24.3, -6.8)
	lampCone(head, V(0, -23, 0), 1.6, 20, rgb(255, 214, 150), 0.93, "LampCone")
end
-- crash in front of the house: police car against an abandoned sedan, light bar still running
car("police", -301, 9, 62, { loot = true })
car(3, -289, 13, 148, { burnt = true })
local bar = part(V(0.5, 0.35, 0.9), C(-301, 5.6, 9) * A(0, rad(62), 0) * C(-0.9, 0, 0), rgb(255, 40, 34), M.Neon, { ghost = true, shadow = false, name = "Beacon" })
local bar2 = part(V(0.5, 0.35, 0.9), C(-301, 5.6, 9) * A(0, rad(62), 0) * C(0.9, 0, 0), rgb(50, 90, 255), M.Neon, { ghost = true, shadow = false, name = "Beacon" })
for _, b in { bar, bar2 } do
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Parent = b.Color, 26, 0, b
	b:AddTag("Beacon")
end
local function smoke(p, size, rise, color, rate)
	local anchor = part(V(1.5, 0.2, 1.5), C(p), color, M.SmoothPlastic, { ghost = true, alpha = 1, shadow = false, name = "Smoke" })
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color, e.LightInfluence = ColorSequence.new(color), 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size * 2.4) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.72), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime, e.Speed, e.Rate = NumberRange.new(4, 7), NumberRange.new(rise * 0.7, rise), rate
	e.Rotation, e.RotSpeed, e.SpreadAngle = NumberRange.new(0, 360), NumberRange.new(-14, 14), Vector2.new(9, 9)
	e.Acceleration = V(0.5, 0.2, 0.3)
	e:AddTag("Atmospheric")
	e.Parent = anchor
end
smoke(V(-289, 4.4, 13), 2.4, 4, rgb(52, 50, 48), 7)
smoke(V(-341, 0.5, -3), 2, 2.4, rgb(190, 192, 196), 4) -- steam from the drain
decal("CityRoad/Manhole_Roblox_01_A", -341, -3, 0.31, 0.7)
-- improvised roadblock and what was left at it
for i, j in { { -268, -9, 84 }, { -268.5, 1, 92 } } do jersey(j[1] - 2, j[2], j[3], 0.3, if i == 2 then 4 else 0) end
sandbags(-281, -18, 12, 4, 0.3)
crate(-276, -19, 24, 2.6, 0.3, "House")
-- torn cordon tape between the lamp and the car
local function strip(a, b, sag, color)
	local n, last = 9, a
	for i = 1, n do
		local t = i / n
		local p = a:Lerp(b, t) - V(0, math.sin(t * math.pi) * sag, 0)
		part(V(0.03, 0.34, (p - last).Magnitude + 0.05), CFrame.lookAt((p + last) / 2, p) * A(0, 0, H(-0.5, 0.5)), if i % 2 == 0 then rgb(36, 34, 32) else color, M.SmoothPlastic, { ghost = true, shadow = false })
		last = p
	end
end
strip(V(-336, 4.6, 27), V(-308, 3.8, 24.4), 1.3, rgb(214, 170, 48))
-- sagging cables over the street
for _, k in { -372, -318 } do
	local a, b, last = V(k, 27, -30), V(k + 9, 25, 30), nil
	for i = 0, 10 do
		local t = i / 10
		local p = a:Lerp(b, t) - V(0, math.sin(t * math.pi) * 4, 0)
		if last then part(V(0.12, 0.12, (p - last).Magnitude + 0.05), CFrame.lookAt((p + last) / 2, p), rgb(24, 24, 25), M.SmoothPlastic, { ghost = true, shadow = false }) end
		last = p
	end
end
-- gutters: drifts of leaves, grit and paper along both kerbs
for _ = 1, 90 do
	local side = if H(0, 1) < 0.5 then -1 else 1
	local x, z = H(HX1, HX2), side * (23 - math.abs(H(-1, 1) * H(0, 1)) * 5)
	part(V(H(0.5, 1.8), 0.04, H(0.4, 1.2)), C(x, 0.32, z) * A(0, H(0, 6), 0), pick({ rgb(126, 92, 52), rgb(104, 78, 46), rgb(140, 112, 64) }), M.LeafyGrass, { ghost = true, shadow = false })
end
-- suitcases and clothes dropped on the path: the family did not make it to the car
for i, p in { V(-320, 0.9, 42), V(-323.5, 0.9, 37), V(-318, 0.9, 30) } do
	part(V(2.1, 1.5, 0.8), C(p + V(0, 0.45, 0)) * A(rad(90), H(0, 6), 0), ({ rgb(120, 52, 44), rgb(58, 74, 92), rgb(112, 96, 62) })[i], M.Fabric, { ghost = true })
	for _ = 1, 4 do part(V(H(0.9, 1.7), 0.06, H(0.8, 1.5)), C(p + V(H(-2, 2), 0.06, H(-2, 2))) * A(0, H(0, 6), 0), pick({ rgb(150, 146, 136), rgb(92, 104, 120), rgb(138, 84, 74) }), M.Fabric, { ghost = true, shadow = false }) end
end

-- 4. the first house -----------------------------------------------------------------------------
for _, d in Map:GetDescendants() do
	if d:IsA("Model") and d.Name == "Door" and d.PrimaryPart then
		local l = HOUSE.cf:PointToObjectSpace(d.PrimaryPart.Position)
		if math.abs(l.X) < 24 and math.abs(l.Z) < 20 then
			if math.abs(l.Z + 18) < 1 then -- front door: closed, boarded from the inside
				d:SetAttribute("StartOpen", nil)
				d:SetAttribute("Health", 72)
				d:AddTag("OpeningDoor")
				for i, y in { 2.4, 0.1, -2.3 } do
					local b = part(V(6.6, 0.85, 0.28), HOUSE.cf * C(-4, 5.1 + y, -17.15) * A(0, 0, rad(({ 5, -7, 3 })[i])), rgb(128, 102, 74), M.WoodPlanks, { ghost = true, name = "Board", parent = d })
					b:SetAttribute("Order", i)
				end
			elseif math.abs(l.Z - 18) < 1 then
				d:SetAttribute("StartOpen", nil) -- back door: closed but not barricaded
			elseif math.abs(l.Z - 1) < 1 then
				d:SetAttribute("StartOpen", true)
			end
		end
	end
end
-- windows: planks nailed inside with gaps the sun gets through
local WINDOWS = { { -16, -18, 7, 0 }, { 13, -18, 7, 0 }, { -23, -10, 6, 90 }, { 23, -8, 6, 90 } }
for _, w in WINDOWS do
	local face = HOUSE.cf * C(w[1], 6.6, w[2]) * A(0, rad(w[4]), 0)
	local inward = if w[4] == 0 then 1 else (if w[1] < 0 then 1 else -1)
	for i, y in { -1.55, 0.25, 1.9 } do
		part(V(w[3] + 1.4, 0.95, 0.26), face * C(0, y, 0.75 * inward) * A(0, 0, rad(({ 4, -5, 2 })[i])), rgb(124, 100, 74), M.WoodPlanks, { ghost = true, name = "Plank" })
	end
	if w[2] < 0 and w[1] < 20 then -- shafts of low sun
		for _, o in { -2.2, 0, 2.2 } do
			local from = (HOUSE.cf * C(w[1], 7.2, w[2]) * A(0, rad(w[4]), 0) * C(o, 0, 0.6 * inward)).Position
			lampCone(from, SUN * 20, 1.6, 2.6, rgb(255, 214, 160), 0.955, "SunShaft")
		end
	end
end
-- lived-in siege: candles, mattress, cans, radio on the table, tally on the wall
local function candle(x, y, z)
	part(V(0.5, 0.22, 0.22), HOUSE:at(x, y + 0.25, z) * A(0, 0, rad(90)), rgb(222, 210, 180), M.SmoothPlastic, { cyl = true, ghost = true, shadow = false })
	local f = part(V(0.12, 0.26, 0.12), HOUSE:at(x, y + 0.66, z), rgb(255, 186, 92), M.Neon, { ghost = true, shadow = false, name = "Flame" })
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows, l.Parent = rgb(255, 176, 108), 13, 0.7, true, f
	l:AddTag("Candle")
end
candle(-11, 2.9, -7)
candle(-19.6, 1.05, -2.4)
candle(-0.4, 1.05, 13.5)
candle(11, 4.3, -12)
part(V(4, 0.7, 7.4), HOUSE:at(-20.3, 1.4, 12 - 24), rgb(150, 142, 124), M.Fabric, { ghost = true })
part(V(3.6, 0.3, 4.4), HOUSE:at(-20.3, 1.85, -11) * A(0, 0.1, 0), rgb(84, 92, 98), M.Fabric, { ghost = true, shadow = false })
for _ = 1, 9 do part(V(0.5, 0.4, 0.4), HOUSE:at(H(-17, -8), 1.22, H(-4, -1)) * A(H(0, 1) > 0.5 and 0 or 1.57, H(0, 6), rad(90)), pick({ rgb(150, 148, 140), rgb(142, 70, 52), rgb(94, 110, 84) }), M.Metal, { cyl = true, ghost = true, shadow = false }) end
local radio = part(V(1.5, 0.9, 0.5), HOUSE:at(-12.6, 3.4, -8.4, 24), rgb(62, 58, 52), M.Metal, { ghost = true, shadow = false, name = "HouseRadio" })
radio:AddTag("OpeningRadio")
part(V(0.5, 0.14, 0.04), radio.CFrame * C(0.3, 0.2, -0.27), rgb(255, 176, 74), M.Neon, { ghost = true, shadow = false })
part(V(0.04, 1.8, 0.04), radio.CFrame * C(-0.6, 1.2, 0) * A(0, 0, 0.3), rgb(150, 150, 150), M.Metal, { ghost = true, shadow = false })
graffiti(HOUSE:at(-7.5, 7.6, 0.36, 0), 8, 1.8, "DIA 41", rgb(66, 58, 52))
HOUSE:loot(-0.2, 0.3, 15.6, "Pipe")
HOUSE:loot(1, 0.3, 4, "Water")
for i, p in { V(-3.2, 1, -5.6), V(-9.5, 1, -3), V(0.6, 1, -6), V(-2, 1, 4) } do
	marker("OpeningSpawn", V(3, 1, 3), HOUSE.cf * CFrame.lookAt(p, V(-4, 1, -18)), {}, "Opening" .. i)
end
marker("OpeningZombie", V(2, 1, 2), HOUSE.cf * CFrame.lookAt(V(-4, 1, -21.6), V(-4, 1, 0)), {}, "Porch")

-- 5. planar reflection: everything that can be seen in the water is mirrored below it -------------
local mirrorFolder = Instance.new("Folder")
mirrorFolder.Name, mirrorFolder.Parent = "Mirror", group
local mirrored = 0
local function flipY(v) return V(v.X, -v.Y, v.Z) end
for _, d in Map:GetDescendants() do
	if d:IsA("BasePart") and not d:IsDescendantOf(mirrorFolder) then
		local p, s = d.Position, d.Size
		local inside = p.X > HX1 - 6 and p.X < HX2 + 26 and math.abs(p.Z) < 92
		-- ground has nothing visible under it except the mirror world, which needs the same sun as the real one
		if d.Name == "Lawn" or d.Name == "Sidewalk" or d.Name == "Road" or d.Name == "Earth" or d.Name == "Path" or d.Name == "Driveway" or d.Name == "Lot" then d.CastShadow = false end
		local shell = math.abs(p.Z) < 62 or d.Name == "Wall" or d.Name == "Roof" or d.Name == "Gable" or d.Name == "Glass"
		if inside and shell and d.Transparency < 0.9 and s.Magnitude > 2.4 and p.Y + s.Magnitude / 2 > 1.6 and p.Y > 0.9 and d.Name ~= "Panel" and d.Name ~= "RoadSheet" and not (math.abs(p.Z) > 62 and s.Y < 2 and d.Name ~= "Roof") then
			local m = d:Clone()
			for _, c in m:GetDescendants() do if not (c:IsA("SurfaceAppearance") or c:IsA("DataModelMesh")) then c:Destroy() end end
			for _, t in m:GetTags() do m:RemoveTag(t) end
			for k in m:GetAttributes() do m:SetAttribute(k, nil) end
			local cf = d.CFrame
			m.CFrame = CFrame.fromMatrix(V(p.X, TOP * 2 - 0.2 - p.Y, p.Z), -flipY(cf.RightVector), flipY(cf.UpVector), flipY(-cf.LookVector))
			m.Anchored, m.CanCollide, m.CanQuery, m.CanTouch, m.CastShadow, m.Name = true, false, false, false, false, "Mirror"
			m.Color = m.Color:Lerp(rgb(255, 255, 255), 0.18) -- the water on top darkens it again
			m.Parent = mirrorFolder
			mirrored += 1
		end
	end
end
print("hero: mirrored", mirrored)
