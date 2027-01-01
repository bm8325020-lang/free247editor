local function H(a, b) return rng:NextNumber(a, b) end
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
