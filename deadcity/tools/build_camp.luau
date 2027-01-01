do -- the camp: a yard walled with planks and sheet metal, a lookout by the gate, one station per survivor
	local GX, GZ = -340, 392
	marker("Camp", V(2, 2, 2), C(GX, 1, GZ), {})
	part(V(0.1, 76, 72), C(GX, 0.06, GZ) * A(0, 0, rad(90)), rgb(126, 108, 82), M.Ground, { cyl = true, ghost = true, shadow = false, name = "Yard" })
	local x1, x2, z1, z2 = GX - 33, GX + 33, GZ - 31, GZ + 33
	local GATE1, GATE2 = -339, -325
	local function wall(ax, az, bx2, bz2)
		local a, b = V(ax, 0, az), V(bx2, 0, bz2)
		local len = (b - a).Magnitude
		local n = math.max(1, math.floor(len / 5.5 + 0.5))
		for i = 1, n do
			local mid = a:Lerp(b, (i - 0.5) / n)
			local h = R(8.6, 10.2)
			local sheet = R(0, 1) < 0.35
			part(V(0.5, h, len / n + 0.05), CFrame.lookAt(mid + V(0, h / 2, 0), b + V(0, h / 2, 0)), if sheet then pick({ rgb(112, 92, 78), rgb(92, 100, 98), rgb(126, 82, 58) }) else rgb(120, 94, 66):Lerp(rgb(92, 78, 62), R(0, 1)), if sheet then M.Metal else M.WoodPlanks, { name = "CampWall" })
			part(V(0.9, h + 1, 0.9), C(a:Lerp(b, (i - 1) / n) + V(0, (h + 1) / 2, 0)), rgb(84, 66, 48), M.Wood, { ghost = true })
		end
	end
	wall(x1, z1, GATE1, z1)
	wall(GATE2, z1, x2, z1)
	wall(x2, z1, x2, z2)
	wall(x2, z2, x1, z2)
	wall(x1, z2, x1, z1)
	-- gate: posts, a beam with the name, sandbags that leave the way open
	for _, x in { GATE1, GATE2 } do part(V(1.4, 13, 1.4), C(x, 6.5, z1), rgb(84, 66, 48), M.Wood, {}) end
	text(part(V(15.4, 2.4, 0.6), C((GATE1 + GATE2) / 2, 12.4, z1), rgb(104, 78, 54), M.WoodPlanks, {}), Enum.NormalId.Front, "ABRIGO 89", rgb(232, 214, 170))
	sandbags(GATE1 - 7, z1 - 5, 20, 4, 0)
	sandbags(GATE2 + 7, z1 - 5, -20, 4, 0)
	-- lookout
	local TX, TZ, TY = GX + 26, z1 + 6, 15
	for _, x in { -3.4, 3.4 } do for _, z in { -3.4, 3.4 } do part(V(0.8, TY, 0.8), C(TX + x, TY / 2, TZ + z), rgb(92, 72, 52), M.Wood, {}) end end
	part(V(9, 0.6, 9), C(TX, TY, TZ), rgb(112, 88, 62), M.WoodPlanks, {})
	for _, s in { { 0, -4.3, 9, 0.3 }, { 0, 4.3, 9, 0.3 }, { -4.3, 0, 0.3, 9 }, { 4.3, 0, 0.3, 9 } } do part(V(s[3], 2.4, s[4]), C(TX + s[1], TY + 1.5, TZ + s[2]), rgb(120, 94, 66), M.WoodPlanks, { ghost = true }) end
	for _, x in { -4, 4 } do for _, z in { -4, 4 } do part(V(0.5, 7, 0.5), C(TX + x, TY + 3.8, TZ + z), rgb(92, 72, 52), M.Wood, { ghost = true }) end end
	part(V(10.4, 0.5, 10.4), C(TX, TY + 7.5, TZ) * A(rad(6), 0, 0), rgb(96, 92, 86), M.Metal, { ghost = true })
	for i = 1, 9 do part(V(2, 0.25, 0.25), C(TX, i * 1.6, TZ + 4.2), rgb(92, 72, 52), M.Wood, { ghost = true, shadow = false }) end
	marker("CampGuard", V(1, 1, 1), C(TX, TY + 10, TZ), {})
	local guard = game:GetService("ReplicatedStorage").Survivors.Guard:Clone()
	guard:PivotTo(CFrame.lookAt(V(TX, TY + 3.3, TZ - 1), V(TX - 8, TY + 3.3, TZ - 40)))
	for _, d in guard:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true end end
	guard.Parent = group
	-- fire in the middle, logs around it
	for i = 1, 8 do local a = i * math.pi / 4 part(V(1.1, 0.8, 1), C(-332 + math.cos(a) * 2.2, 0.4, 397 + math.sin(a) * 2.2) * A(0, a, 0), rgb(112, 108, 102), M.Slate, { ghost = true }) end
	for _, r in { 0.4, 1.7, 2.9 } do part(V(3, 0.6, 0.6), C(-332, 0.6, 397) * A(0, r, rad(14)), rgb(62, 46, 34), M.Wood, { ghost = true }) end
	do
		local p = part(V(1.4, 0.3, 1.4), C(-332, 0.8, 397), rgb(255, 130, 50), M.Neon, { ghost = true, alpha = 0.5, shadow = false })
		local f = Instance.new("Fire")
		f.Size, f.Heat, f.Color, f.SecondaryColor, f.Parent = 4, 7, rgb(255, 150, 60), rgb(120, 40, 20), p
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows, l.Parent = rgb(255, 176, 104), 34, 1.6, false, p
		l:AddTag("Flicker")
	end
	for _, s in { { -338, 399, 80 }, { -329, 403, -10 } } do part(V(6, 1.5, 1.5), C(s[1], 0.75, s[2]) * A(0, rad(s[3]), 0), rgb(98, 74, 52), M.Wood, { cyl = true }) end
	local function awning(x, z, w, d, color, y)
		for _, a in { -1, 1 } do for _, b in { -1, 1 } do part(V(0.4, 8, 0.4), C(x + a * (w / 2 - 0.4), 4, z + b * (d / 2 - 0.4)), rgb(92, 72, 52), M.Wood, { ghost = true }) end end
		part(V(w, 0.25, d), C(x, y or 8.2, z) * A(rad(4), 0, 0), color, M.Fabric, { ghost = true })
	end
	local function bench(x, z, r, color)
		local cf = C(x, 0, z) * A(0, rad(r), 0)
		part(V(8, 0.4, 2.8), cf * C(0, 3.2, 0), color, M.WoodPlanks, {})
		for _, a in { -3.6, 3.6 } do part(V(0.5, 3, 2.4), cf * C(a, 1.5, 0), rgb(84, 66, 48), M.Wood, { ghost = true }) end
		part(V(7, 0.3, 2.2), cf * C(0, 1, 0), color, M.WoodPlanks, { ghost = true, shadow = false })
		return cf
	end
	local function station(who, x, z, r, color, things)
		awning(x, z, 12, 9, color)
		local cf = bench(x, z, r, rgb(128, 100, 70))
		marker("CampSpot", V(1, 1, 1), cf * C(0, 1.4, -2.7) * A(0, math.pi, 0), {}, who)
		for i, t in things do part(t[1], cf * C(-3.6 + i * 1.3, 3.4 + t[1].Y / 2, R(-0.5, 0.5)) * A(0, R(-0.4, 0.4), 0), t[2], t[3] or M.SmoothPlastic, { ghost = true, shadow = false }) end
	end
	-- Celia runs supplies next to the radio; the others fill their benches once they are home
	station("Celia", -362, 384, 90, rgb(150, 92, 62), { { V(1, 1.3, 1), rgb(176, 64, 48) }, { V(0.8, 1, 0.8), rgb(196, 170, 96), M.Metal }, { V(1.8, 1.2, 1), rgb(62, 70, 66), M.Metal }, { V(0.7, 1.6, 0.7), rgb(110, 160, 180) }, { V(1, 0.8, 1), rgb(176, 64, 48) } })
	station("Neto", -318, 390, -90, rgb(92, 104, 124), { { V(1.6, 1, 0.9), rgb(168, 60, 40), M.Metal }, { V(0.3, 0.2, 1.8), rgb(160, 162, 160), M.Metal }, { V(1, 1.2, 1.2), rgb(72, 76, 76), M.Metal }, { V(1.2, 0.3, 1), rgb(206, 160, 60) } })
	station("Rocha", -318, 410, -90, rgb(88, 96, 66), { { V(1.5, 0.9, 1), rgb(78, 84, 58) }, { V(0.5, 0.4, 2.2), rgb(40, 40, 42), M.Metal }, { V(1, 0.7, 0.8), rgb(188, 148, 72) }, { V(0.9, 0.7, 0.8), rgb(188, 148, 72) } })
	station("Livia", -362, 408, 90, rgb(196, 192, 178), { { V(1.5, 1, 1), rgb(214, 210, 198) }, { V(0.5, 0.9, 0.5), rgb(120, 170, 160) }, { V(0.5, 0.7, 0.5), rgb(206, 150, 70) }, { V(1.2, 0.3, 1.4), rgb(196, 192, 178) } })
	-- bulbs on a wire across the yard
	for i = 0, 10 do
		local k = i / 10
		part(V(0.45, 0.45, 0.45), C(-372 + k * 64, 9.4 - math.sin(k * math.pi) * 1.6, 401 - k * 12), rgb(255, 214, 140), M.Neon, { ghost = true, shadow = false })
	end
	for _, x in { -355, -323 } do
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = rgb(255, 206, 140), 26, 0.9, false
		l.Parent = part(V(0.5, 0.5, 0.5), C(x, 8.4, 396), rgb(255, 214, 140), M.Neon, { ghost = true, shadow = false })
	end
	for _, t in { { -350, 418, 10 }, { -336, 419, -6 } } do -- tents
		local cf = C(t[1], 0, t[2]) * A(0, rad(t[3]), 0)
		for _, s in { -1, 1 } do part(V(0.25, 8, 9), cf * C(s * 2.7, 3.1, 0) * A(0, 0, rad(s * 42)), rgb(104, 112, 78), M.Fabric, {}) end
		part(V(4, 0.4, 7), cf * C(0, 0.3, 0), rgb(140, 116, 88), M.Fabric, { ghost = true })
	end
end
S = site(-340, 392)
S.floor = 0
S:loot(-8, 0, -6, "Water")
S:loot(-9, 0, -2, "Beans")
crate(-345, 378, 12, 2.6, 0, "House")
for i, p in { V(-340, 1, 404), V(-344, 1, 402), V(-345, 1, 398), V(-336, 1, 408) } do marker("PlayerSpawn", V(4, 1, 4), CFrame.lookAt(p, V(-330, 1, 330)), {}, "Spawn" .. i) end

