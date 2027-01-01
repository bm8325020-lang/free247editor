------------------------------------------------------------------ rooms and furniture shared by every building
local FF, NICE = "Furniture/Furniture/", rgb(196, 186, 164)
local function shell(S, x, z, w, d, y0, h, color, material, skin, o)
	local function conv(list, f)
		local out = {}
		for _, e in list or {} do table.insert(out, { f(e[1]), e[2], e[3], e[4], e[5], e[6] }) end
		return out
	end
	local a, b = w / 2, d / 2
	S:wall(x - a, z - b, x + a, z - b, y0, h, color, material, conv(o.F, function(v) return v + a end), skin)
	S:wall(x + a, z + b, x - a, z + b, y0, h, color, material, conv(o.B, function(v) return a - v end), skin)
	S:wall(x + a, z - b, x + a, z + b, y0, h, color, material, conv(o.R, function(v) return v + b end), skin)
	S:wall(x - a, z + b, x - a, z - b, y0, h, color, material, conv(o.L, function(v) return b - v end), skin)
end
local function win(v, w, kind) return { v, w or 6, 3.2, 4.8, "window", kind } end
local function door(v, opts, w) return { v, w or 5, 0, 8.2, "door", opts } end
local function gap(v, w, h) return { v, w, 0, h or 9, "open" } end

local function desk(S, x, z, r, loot, pc)
	local m = Instance.new("Model")
	m.Name = "Desk"
	local cf = S:at(x, S.floor, z, r)
	local top = part(V(6.4, 0.3, 3), cf * C(0, 2.9, 0), rgb(112, 92, 70), M.Wood, { parent = m })
	part(V(1.6, 2.75, 2.7), cf * C(2.2, 1.4, 0), rgb(92, 94, 92), M.Metal, { parent = m })
	part(V(0.3, 2.75, 2.7), cf * C(-3, 1.4, 0), rgb(92, 94, 92), M.Metal, { parent = m })
	if pc then
		part(V(2, 1.4, 0.18), cf * C(-0.6, 4.1, 0.5) * A(0, R(-0.4, 0.4), 0), rgb(26, 27, 29), M.SmoothPlastic, { parent = m, ghost = true })
		part(V(0.5, 0.8, 0.4), cf * C(-0.6, 3.4, 0.6), rgb(26, 27, 29), M.SmoothPlastic, { parent = m, ghost = true })
		part(V(1.7, 0.1, 0.6), cf * C(-0.6, 3.1, -0.6), rgb(40, 41, 43), M.SmoothPlastic, { parent = m, ghost = true })
	end
	m.PrimaryPart = top
	m.Parent = group
	if loot then
		m:SetAttribute("Loot", loot)
		m:SetAttribute("Label", "Gaveta")
		m:SetAttribute("PromptAt", (cf * C(0, 2.6, 1.8)).Position)
		m:AddTag("Container")
	end
end
local GOODS = { rgb(150, 58, 40), rgb(190, 150, 70), rgb(70, 96, 110), rgb(96, 112, 70), rgb(170, 164, 148), rgb(112, 70, 96) }
local function shelf(S, x, z, r, loot, label, w, fill, tipped)
	w = w or 9
	local m = Instance.new("Model")
	m.Name = "Shelf"
	local cf = S:at(x, S.floor, z, r) * (if tipped then C(0, 1.2, 0) * A(rad(72), 0, 0) else C())
	local back = part(V(w, 7, 0.25), cf * C(0, 3.5, 1), rgb(122, 126, 122), M.Metal, { parent = m })
	for i = 0, 3 do part(V(w, 0.2, 2.2), cf * C(0, 0.5 + i * 2, 0), rgb(150, 152, 146), M.Metal, { parent = m, shadow = false }) end
	for _, s in { -1, 1 } do part(V(0.2, 7, 2.2), cf * C(s * w / 2, 3.5, 0), rgb(104, 108, 106), M.Metal, { parent = m, shadow = false }) end
	for _ = 1, fill or 7 do
		local a, h = R(0.6, 1.8), R(0.6, 1.3)
		part(V(a, h, R(0.6, 1.3)), cf * C(R(-w / 2 + 1, w / 2 - 1), 0.6 + RI(0, 3) * 2 + h / 2, R(-0.4, 0.3)) * A(0, R(-0.4, 0.4), 0), pick(GOODS):Lerp(rgb(70, 66, 60), R(0.1, 0.5)), M.Cardboard, { parent = m, ghost = true, shadow = false })
	end
	m.PrimaryPart = back
	m.Parent = group
	m:SetAttribute("Loot", loot)
	m:SetAttribute("Label", label)
	m:SetAttribute("PromptAt", (cf * C(0, 3.4, -1.4)).Position)
	m:AddTag("Container")
end
local function medBed(S, x, z, r, loot)
	local cf = S:at(x, S.floor, z, r)
	part(V(3.4, 0.5, 7), cf * C(0, 2.1, 0), rgb(182, 180, 170), M.Fabric)
	part(V(3.6, 0.3, 7.3), cf * C(0, 1.7, 0), rgb(128, 134, 136), M.Metal)
	part(V(3.6, 2.4, 0.2), cf * C(0, 2.6, 3.6), rgb(128, 134, 136), M.Metal, { ghost = true })
	part(V(3, 0.5, 1.4), cf * C(0, 2.5, 2.6) * A(0, R(-0.2, 0.2), 0), rgb(200, 198, 188), M.Fabric, { ghost = true })
	part(V(3.2, 1.5, 0.2), cf * C(0, 0.8, 3.2), rgb(110, 114, 116), M.Metal, { ghost = true })
	part(V(3.2, 1.5, 0.2), cf * C(0, 0.8, -3.2), rgb(110, 114, 116), M.Metal, { ghost = true })
	if R(0, 1) < 0.5 then part(V(R(1, 2.4), 0.05, R(1, 3)), cf * C(0, 2.38, R(-1, 1)), rgb(70, 62, 48), M.Fabric, { ghost = true, shadow = false }) end
	if loot then marker("LootSpot", V(1, 1, 1), cf * C(0, 3, -1), { Loot = loot }) end
end
local function cabinet(S, x, z, r, loot, label, color)
	local m = Instance.new("Model")
	m.Name = "Cabinet"
	local cf = S:at(x, S.floor, z, r)
	local body = part(V(4, 7, 1.8), cf * C(0, 3.5, 0), color or rgb(138, 144, 140), M.Metal, { parent = m })
	part(V(0.08, 6.6, 0.1), cf * C(0, 3.5, -0.9), rgb(50, 52, 52), M.Metal, { parent = m, ghost = true })
	part(V(0.12, 0.9, 0.2), cf * C(-0.4, 3.6, -1), rgb(60, 62, 62), M.Metal, { parent = m, ghost = true })
	part(V(0.12, 0.9, 0.2), cf * C(0.4, 3.6, -1), rgb(60, 62, 62), M.Metal, { parent = m, ghost = true })
	m.PrimaryPart = body
	m.Parent = group
	m:SetAttribute("Loot", loot)
	m:SetAttribute("Label", label)
	m:SetAttribute("PromptAt", (cf * C(0, 3.5, -1.2)).Position)
	m:AddTag("Container")
end
local function blood(S, x, z, s)
	part(V(s, 0.04, s * 0.8), S:at(x, S.floor + 0.03, z, R(0, 360)), rgb(58, 46, 38), M.Concrete, { ghost = true, shadow = false, alpha = 0.15, cyl = false })
	part(V(s * 0.6, 0.04, s * 1.3), S:at(x + s * 0.3, S.floor + 0.035, z + s * 0.4, R(0, 360)), rgb(50, 40, 34), M.Concrete, { ghost = true, shadow = false, alpha = 0.2 })
end
local function facade(S, x, z, w, d, y, floors, color, material) -- sealed upper storeys with dark window bays
	local h = floors * 12
	S:box(x, y + h / 2, z, w, h, d, color, material, { name = "Upper" })
	for f = 0, floors - 1 do
		S:box(x, y + f * 12 + 6.4, z, w + 0.5, 5.4, d * 0.86, rgb(38, 46, 50), M.Glass, { ghost = true, shadow = false })
		S:box(x, y + f * 12 + 6.4, z, w * 0.9, 5.4, d + 0.5, rgb(38, 46, 50), M.Glass, { ghost = true, shadow = false })
		S:box(x, y + f * 12 + 0.4, z, w + 1.4, 0.9, d + 1.4, color:Lerp(rgb(0, 0, 0), 0.2), M.Concrete, { ghost = true })
	end
	for i = 0, math.floor(w / 9) do
		local px = x - w / 2 + i * w / math.floor(w / 9)
		for _, s in { -1, 1 } do S:box(px, y + h / 2, z + s * (d / 2 + 0.2), 2.4, h, 0.9, color, material, { ghost = true }) end
	end
	for i = 0, math.floor(d / 9) do
		local pz = z - d / 2 + i * d / math.floor(d / 9)
		for _, s in { -1, 1 } do S:box(x + s * (w / 2 + 0.2), y + h / 2, pz, 0.9, h, 2.4, color, material, { ghost = true }) end
	end
	S:flatRoof(x, z, w + 1.5, d + 1.5, y + h, color:Lerp(rgb(0, 0, 0), 0.25), M.Concrete)
	place("CityProps/AC_Unit_01_A", S:at(x + w * 0.2, y + h + 1, z), { scale = 0.8 })
end

------------------------------------------------------------------ houses
local STYLES = {
	{ wall = rgb(150, 140, 118), mat = M.WoodPlanks, roof = rgb(74, 66, 62), inner = rgb(158, 148, 124) },
	{ wall = rgb(118, 70, 56), mat = M.Brick, roof = rgb(62, 60, 62), inner = rgb(146, 150, 138) },
	{ wall = rgb(104, 116, 112), mat = M.WoodPlanks, roof = rgb(70, 58, 52), inner = rgb(164, 146, 130) },
	{ wall = rgb(160, 152, 138), mat = M.Plaster, roof = rgb(112, 64, 48), inner = rgb(138, 134, 120) },
	{ wall = rgb(126, 108, 82), mat = M.Wood, roof = rgb(58, 62, 58), inner = rgb(150, 138, 118) },
}
local TILE = rgb(150, 148, 138)
local function bedroom(S, x, z, r, big)
	local cf = S:at(x, 0, z, r)
	local sub = setmetatable({ cf = cf, floor = S.floor }, Site)
	sub:put(FF .. (if big then "Bedroom/Furniture_ParentsBedroom_KingBedFrame" else "Bedroom/Furniture_SonsBedroom_FullBed"), 0, 2.5, 0, { scale = 0.72, solid = 0.9, solidY = 0.45 })
	sub:put(FF .. "Bedroom/Furniture_ParentsRoom_Nightstand", 5.6, 5, 0, { scale = 0.8, solid = 0.9 })
	sub:put(FF .. "Bedroom/Furniture_KidsRoom_WideDresser", -5.2, -4.5, 90, { scale = 0.9, solid = 0.95, container = { "House", "Cômoda" } })
end
local function porch(S, x, z, w)
	S:box(x, 0.4, z - 4, w, 0.9, 8, rgb(120, 104, 84), M.WoodPlanks)
	for _, s in { -1, 1 } do S:box(x + s * (w / 2 - 0.6), 5.5, z - 7.3, 0.7, 9.6, 0.7, FRAME, M.Wood) end
	S:box(x, 10.6, z - 4, w + 1.5, 0.5, 9, rgb(72, 64, 60), M.Slate, { rot = A(rad(-6), 0, 0) })
end
local function bungalow(S, st, o)
	o = o or {}
	local skin = { side = 1, color = st.inner }
	S:box(0, 0.5, 0, 47, 1, 37, rgb(106, 84, 62), M.WoodPlanks, { name = "Floor" })
	S:box(0, 13.25, 0, 46, 0.5, 36, rgb(176, 170, 156), M.Plaster, { name = "Ceiling" })
	shell(S, 0, 0, 46, 36, 1, 12, st.wall, st.mat, skin, {
		F = { win(-16, 7), door(-4), win(13, 7) }, B = { win(-15), door(-2), win(8, 3), win(18, 5) }, L = { win(-9), win(10) }, R = { win(-8), win(9, 5) },
	})
	local inner = st.inner:Lerp(rgb(255, 255, 255), 0.06)
	S:wall(-23, 1, 23, 1, 1, 12, inner, M.Plaster, { door(8), gap(21, 6), door(39.4) }, nil, 0.6)
	S:wall(3, -18, 3, 1, 1, 12, inner, M.Plaster, { gap(11, 8) }, nil, 0.6)
	S:wall(-7, 1, -7, 18, 1, 12, inner, M.Plaster, {}, nil, 0.6)
	S:wall(3, 1, 3, 18, 1, 12, inner, M.Plaster, { door(9) }, nil, 0.6)
	S:wall(13, 1, 13, 18, 1, 12, inner, M.Plaster, {}, nil, 0.6)
	S:gable(46, 36, 13.4, 11, st.roof, M.Slate, st.wall, st.mat)
	S:interior(0, 0, 45, 35, 12)
	porch(S, -4, -18.4, 14)
	-- living
	S:put("Couch", -18, -8, -90, { scale = 0.85, solid = 0.9, solidY = 0.6, each = function(d) d.Color = pick({ rgb(92, 74, 62), rgb(84, 88, 78) }) d.Material = M.Fabric end })
	S:put(FF .. "Tables|Desks/Furniture_CoffeeTable", -12, -8, 90, { solid = 0.9 })
	S:put(FF .. "Shelves/Furniture_Bookshelf_B", -20, -0.6, 0, { solid = 0.95, container = { "House", "Estante" } })
	S:put(FF .. "Chairs/ArmChair", -6, -5, 30, { solid = 0.8, solidY = 0.5 })
	S:loot(-12, 2, -8, "#House")
	-- kitchen
	S:put(FF .. "Kitchen/Furniture_Kitchen_Oven", 20.8, -5.8, 90, { solid = 0.95 })
	S:put(FF .. "Kitchen/Furniture_Kitchen_LowerCabinetDoors_Sink", 20.8, -10.4, 90, { solid = 0.95, container = { "Kitchen", "Armário da pia" } })
	S:put(FF .. "Kitchen/LowerCabinetMicrowave", 20.8, -14.4, 90, { solid = 0.95 })
	S:put("Fridge", 9, -1.2, 0, { scale = 0.9, solid = 0.95, container = { "Kitchen", "Geladeira" }, each = function(d) d.Color = rgb(170, 168, 156) end })
	S:put(FF .. "Tables|Desks/Kitchen_DiningTable", 10.5, -11, 90, { scale = 0.85, solid = 0.9 })
	S:put(FF .. "Chairs/Kitchen_DiningChair", 7.5, -10, -80, {})
	S:put(FF .. "Chairs/Kitchen_DiningChair", 14.5, -13, 120, {})
	S:loot(10.5, 3, -11, "#Kitchen")
	-- bedrooms, bath
	bedroom(S, -15, 9, 0, true)
	S:put(FF .. "Bedroom/Amoire_A", -20.5, 3.2, 90, { solid = 0.95, container = { "House", "Armário" } })
	bedroom(S, 18.5, 10, 0, false)
	S:put("Toilet", 10.5, 15, 180, { scale = 0.85, solid = 0.8, each = function(d) d.Color = rgb(176, 172, 158) end })
	S:put("Sink", 5.5, 16, 0, { scale = 0.85, solid = 0.8, container = { "Medical", "Armário do banheiro" }, each = function(d) d.Color = rgb(176, 172, 158) end })
	S:box(8, 1.05, 9.5, 9.6, 0.12, 16.4, TILE, M.CeramicTiles, { ghost = true, shadow = false })
	S:box(13, 1.05, -8.5, 19.6, 0.12, 18.4, rgb(138, 132, 116), M.CeramicTiles, { ghost = true, shadow = false })
	if o.zombies then S:zombies(-14, -4, o.zombies, o.kinds, true) end
	if R(0, 1) < 0.6 then blood(S, R(-10, 0), R(-10, 12), R(2, 5)) end
	litter(0, 0, 0, 0, 0, 1)
end
local function twoStorey(S, st, o)
	o = o or {}
	local skin = { side = 1, color = st.inner }
	local inner = st.inner:Lerp(rgb(255, 255, 255), 0.06)
	S:box(0, 0.5, 0, 41, 1, 41, rgb(98, 78, 58), M.WoodPlanks, { name = "Floor" })
	shell(S, 0, 0, 40, 40, 1, 12, st.wall, st.mat, skin, { F = { win(-13, 7), door(0), win(10, 5) }, B = { win(-12), door(3) }, L = { win(-10), win(9) }, R = { win(14, 5) } })
	shell(S, 0, 0, 40, 40, 13, 11, st.wall, st.mat, skin, { F = { win(-12), win(6) }, B = { win(-12), win(8) }, L = { win(-10), win(10) }, R = { win(13, 4), win(-10, 4) } })
	S:box(-4.5, 12.6, 0, 31, 0.8, 40, rgb(110, 88, 64), M.WoodPlanks, { name = "Floor" })
	S:box(15.5, 12.6, 13, 9, 0.8, 14, rgb(110, 88, 64), M.WoodPlanks, { name = "Floor" })
	S:box(15.5, 12.6, -17, 9, 0.8, 6, rgb(110, 88, 64), M.WoodPlanks, { name = "Floor" })
	S:box(0, 24.2, 0, 40, 0.5, 40, rgb(170, 164, 150), M.Plaster)
	S:stairs(16.5, -14, 1, 5.5, 1, 12, 20, rgb(104, 80, 56))
	S:box(11.2, 15, -4, 0.3, 3.2, 20, rgb(120, 96, 70), M.Wood, { name = "Rail", through = true })
	S:wall(-20, 4, 6, 4, 1, 11.2, inner, M.Plaster, { gap(20, 8) }, nil, 0.6)
	S:wall(-20, 2, 11, 2, 13, 11, inner, M.Plaster, { door(24) }, nil, 0.6)
	S:gable(40, 40, 24.3, 12, st.roof, M.Slate, st.wall, st.mat)
	S:interior(0, 0, 39, 39, 23)
	porch(S, 0, -20.4, 12)
	S:put("Couch", -16, -8, -90, { scale = 0.85, solid = 0.9, solidY = 0.6, each = function(d) d.Color = rgb(74, 80, 86) d.Material = M.Fabric end })
	S:put(FF .. "Tables|Desks/Furniture_CoffeeTable", -10, -8, 90, { solid = 0.9 })
	S:put(FF .. "Shelves/Furniture_Bookshelf_B", -12, 2.4, 0, { solid = 0.95, container = { "House", "Estante" } })
	S:loot(-10, 2, -8, "#House")
	S:put(FF .. "Kitchen/Furniture_Kitchen_Oven", -6, 17.5, 180, { solid = 0.95 })
	S:put(FF .. "Kitchen/Furniture_Kitchen_LowerCabinetDoors_Sink", -11, 17.5, 180, { solid = 0.95, container = { "Kitchen", "Armário da pia" } })
	S:put("Fridge", -17.5, 16.5, 180, { scale = 0.9, solid = 0.95, container = { "Kitchen", "Geladeira" }, each = function(d) d.Color = rgb(170, 168, 156) end })
	S:put(FF .. "Tables|Desks/Kitchen_DiningTable", -9, 9, 0, { scale = 0.8, solid = 0.9 })
	S:loot(-9, 3, 9, "#Kitchen")
	S.floor = 13
	bedroom(S, -11, -9, 180, true)
	S:put(FF .. "Bedroom/Amoire_A", -3.6, 0.4, 0, { solid = 0.95, container = { "House", "Armário" } })
	bedroom(S, -12, 11, 0, false)
	S:loot(4, 0, 10, "#House")
	if o.upstairs then S:zombies(2, 12, o.upstairs, o.kinds, true) end
	S.floor = 1
	if o.zombies then S:zombies(-6, -2, o.zombies, o.kinds, true) end
	blood(S, 4, 8, 4)
end
-- A house with its yard. front = direction of the street (rot of the site)
local styleIndex = 0
local function home(x, z, rot, kind, o)
	styleIndex += 1
	local st = STYLES[styleIndex % #STYLES + 1]
	local S = site(x, z, rot)
	section("House" .. styleIndex)
	if kind == 2 then twoStorey(S, st, o) else bungalow(S, st, o) end
	local dx = if kind == 2 then 0 else -4
	S:box(dx, 0.2, -33, 5, 0.5, 24, rgb(138, 134, 124), M.Concrete, { name = "Path" })
	S:box(30, 0.15, -28, 13, 0.4, 36, rgb(112, 110, 104), M.Concrete, { name = "Driveway" })
	if R(0, 1) < 0.75 then
		local p = S.cf * V(30, 0, -28)
		car(RI(1, 9), p.X, p.Z, rot + R(-8, 8) + pick({ 0, 180 }))
	end
	local mail = S.cf * C(dx + 5, 0, -43)
	place("CityProps/Mailbox_01_A", mail, { scale = 0.8, solid = 0.8 })
	for _ = 1, 9 do
		local p = S.cf * V(R(-40, 24), 0, pick({ R(-42, -26), R(24, 46) }))
		weeds(p.X - 4, p.Z - 4, p.X + 4, p.Z + 4, 3, 0)
	end
	for _ = 1, 4 do
		local p = S.cf * V(pick({ R(-36, -27), R(40, 46) }), 0, R(-40, 30))
		bush(p.X, p.Z, R(0.3, 0.55))
	end
	local t = S.cf * V(R(-38, -20), 0, 42)
	tree(t.X, t.Z, R(0.7, 1))
	local a, b = S.cf * V(-44, 0, -8), S.cf * V(-44, 0, 52)
	woodFence(a.X, a.Z, b.X, b.Z)
	ivy(S:at(if kind == 2 then 20.5 else 23.5, 7, R(-6, 6), -90), 14, 8)
	ivy(S:at(R(-10, 10), 6, if kind == 2 then 20.5 else 18.5, 180), 18, 7)
	return S
end

