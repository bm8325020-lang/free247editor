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

section("Suburb")
local bx, bz = block(1, 2)
home(bx - 44, -211 + 11 + 48, 0, 1, { zombies = 2 })
home(bx + 42, -211 + 11 + 48, 0, 2, { zombies = 1, upstairs = 1 })
home(bx - 42, -23 - 11 - 48, 180, 2, { upstairs = 2, kinds = "Listener" })
home(bx + 44, -23 - 11 - 48, 180, 1, {})
bx, bz = block(1, 3)
home(bx - 44, 23 + 11 + 48, 0, 2, { zombies = 2 })
home(bx + 42, 23 + 11 + 48, 0, 1, {}) -- the run starts here (see build_hero.luau)
local S = home(bx - 42, 211 - 11 - 48, 180, 1, { zombies = 1 })
S:quest(-20, 0.4, -1.5, "Fuse")
S = home(bx + 44, 211 - 11 - 48, 180, 2, { zombies = 2, upstairs = 1, kinds = "Walker,Listener" })
S.floor = 13
S:quest(8, 0, 14, "Battery")
S:loot(-16, 0, -2, "Bat")

section("Woods") -- SW: spawn cabin among trees
bx, bz = block(1, 4)
S = home(bx + 40, 249 + 11 + 48, 0, 1, { zombies = 1 })
for _ = 1, 30 do
	local x, z = R(-436, -282), R(345, 436)
	-- keep the camp clear and leave an opening towards the city
	if (V(x, 0, z) - V(-340, 0, 392)).Magnitude > 50 and not (z < 392 and math.abs(x + 332) < 22) then tree(x, z, R(0.75, 1.25)) end
end
for _ = 1, 40 do bush(R(-436, -284), R(262, 436), R(0.35, 0.8)) end
for _ = 1, 40 do weeds(R(-430, -290), R(262, 430), R(-430, -290), R(262, 430), 2, 0) end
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

------------------------------------------------------------------ radio hill (NW)
section("RadioHill")
bx, bz = block(1, 1)
place("CityProps/Powerline_01_A", C(bx, -1, bz - 14), { query = false })
local beacon = part(V(2, 2, 2), C(bx, 160, bz - 14), rgb(255, 50, 36), M.Neon, { ghost = true, shadow = false })
local bl = Instance.new("PointLight")
bl.Color, bl.Range, bl.Brightness, bl.Parent = rgb(255, 50, 36), 60, 6, beacon
bl:AddTag("Flicker")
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
S:loot(11, 0, 4, "Medkit")
S:loot(12, 0, 8, "Shells", 6)
S:lamp(0, 11.7, 0, rgb(255, 226, 186), 24, true)
fence(bx - 74, bz - 74, bx + 74, bz - 74, 8)
fence(bx - 74, bz - 74, bx - 74, bz + 74, 8)
fence(bx + 74, bz - 74, bx + 74, bz + 10, 8)
fence(bx + 74, bz + 30, bx + 74, bz + 74, 8)
fence(bx - 74, bz + 74, bx - 12, bz + 74, 8)
fence(bx + 12, bz + 74, bx + 74, bz + 74, 8)
sandbags(bx - 14, bz + 42, 0, 6, 0)
sandbags(bx + 14, bz + 42, 0, 6, 0)
sandbags(bx + 40, bz + 18, 90, 6, 0)
jersey(bx - 30, bz + 62, 10, 0)
jersey(bx + 26, bz + 60, -14, 0)
crate(bx - 26, bz + 24, 15, 3, 0, "Military")
crate(bx - 31, bz + 26, -10, 3, 0)
fireBarrel(bx + 24, bz + 30, 0)
car("police", bx + 46, bz + 46, 30)
car(8, bx - 48, bz + 30, 200, { burnt = true })
for _ = 1, 20 do bush(R(bx - 72, bx + 72), R(bz - 72, bz - 30), R(0.3, 0.7)) end
weeds(bx - 72, bz - 72, bx + 72, bz + 72, 40, 0)
for _ = 1, 7 do tree(R(bx - 70, bx - 46), R(bz - 70, bz + 70), R(0.7, 1.1)) end
street("Radio", bx + 50, bz - 40, 3, 30)

------------------------------------------------------------------ downtown blocks with sealed towers
local function tower(path, x, z, rot, scale)
	local m, s = place("CityBuildings/" .. path, C(x, 0.6, z) * A(0, rad(rot or 0), 0), { query = true, scale = scale, each = function(d)
		if d.Transparency > 0.05 or d.Material == M.Glass then d.Color = d.Color:Lerp(rgb(40, 46, 48), 0.5) else d.Color = d.Color:Lerp(rgb(104, 98, 88), 0.3) end
		if d.Material == M.Neon then d.Material = M.SmoothPlastic end
	end })
	if m then
		local b = part(V(s.X * 0.97, 40, s.Z * 0.97), C(x, 20, z) * A(0, rad(rot or 0), 0), rgb(0, 0, 0), M.Concrete, { alpha = 1, shadow = false, name = "Solid", parent = m })
		b.CanQuery = false
	end
	return s
end
section("Downtown")
bx, bz = block(2, 1, { rgb(112, 110, 104), M.Concrete })
tower("building_01", bx - 10, bz - 10, 0)
ivy(C(bx - 30, 14, bz - 83.5), 40, 24)
place("CityProps/Garbage_Bin_01", C(bx + 74, 0.9, bz + 20) * A(0, 1.5, 0), { scale = 0.6, solid = 0.9, container = { "Trash", "Caçamba" } })
trash(bx + 74, bz + 32, 6)
car(3, bx + 76, bz - 40, 8)
litter(bx - 90, bz + 66, bx + 90, bz + 86, 14, 0.6)
S = site(bx, bz)
S:loot(70, 0, 60, "#Trash")
street("Downtown", bx + 20, bz + 78, 3)
street("Alley", bx + 76, bz, 2, 20, "Walker,Runner")
bx, bz = block(2, 4, { rgb(104, 102, 98), M.Asphalt })
tower("building_08", bx - 26, bz + 4, 0, 0.8)
for i = 0, 5 do
	paint(V(0.5, 0.04, 20), C(bx + 84, 0.64, bz - 66 + i * 14) * A(0, rad(90), 0), PAINT)
	if R(0, 1) < 0.7 then car(RI(1, 9), bx + 72, bz - 59 + i * 14, 90 + R(-5, 5), { y = 0.6, burnt = R(0, 1) < 0.25 }) end
end
street("Tower", bx + 50, bz + 60, 3, 40)
street("Parking", bx + 58, bz - 40, 2, 30)
bx, bz = block(3, 4, { rgb(108, 106, 100), M.Concrete })
tower("building_03", bx, bz + 18, 0)
car("bus", bx - 20, bz - 74, 76, { y = 0.9, roll = 0 })
blood(site(bx, bz), -34, -70, 6)
car(1, bx + 24, bz - 66, 20, { burnt = true })
street("Bus", bx, bz - 84, 4, 35)

------------------------------------------------------------------ shops (B2)
section("Shops")
bx, bz = block(2, 2, { rgb(92, 92, 92), M.Asphalt })
S = site(bx - 34, bz - 40, 180) -- market faces the south parking lot
do
	local w, d = 84, 54
	S:box(0, 0.5, 0, w + 1, 1, d + 1, rgb(146, 142, 130), M.CeramicTiles)
	shell(S, 0, 0, w, d, 1, 15, rgb(138, 126, 104), M.Brick, { side = 1, color = rgb(160, 158, 146) }, {
		F = { { -30, 14, 1.4, 9, "window", "dirty" }, { -12, 14, 1.4, 9, "window", "broken" }, gap(3, 8, 10), { 20, 16, 1.4, 9, "window", "boarded" } }, B = { door(34, { color = rgb(90, 96, 92), material = M.Metal }) }, L = {}, R = {} })
	S:wall(-42, 12, 42, 12, 1, 15, rgb(150, 148, 138), M.Plaster, { gap(14, 7), door(70) }, nil, 0.7)
	S:flatRoof(0, 0, w + 2, d + 2, 16, rgb(104, 102, 96), M.Concrete)
	S:interior(0, 0, w - 1, d - 1, 15)
	text(part(V(44, 5, 0.6), S:at(0, 16.4, -28), rgb(112, 40, 32), M.Metal), Enum.NormalId.Front, "MERCADO SÃO JORGE", rgb(226, 214, 180))
	S:box(0, 12, -31, 70, 0.5, 7, rgb(92, 40, 34), M.Metal, { rot = A(rad(8), 0, 0) })
	for i = 0, 4 do
		for j = 0, 1 do shelf(S, -32 + i * 12, -10 + j * 13, 90, "Market", "Prateleira", 10, 7, i == 3 and j == 0) end
	end
	for i = 0, 2 do
		S:box(24 + i * 6, 2.6, -18, 2.4, 3.2, 7, rgb(112, 108, 98), M.Metal)
		S:box(24 + i * 6, 4.4, -19, 1.6, 0.9, 1.6, rgb(34, 35, 37), M.SmoothPlastic, { ghost = true })
	end
	for i = 0, 4 do S:put("Fridge", 39, -10 + i * 4.5, 90, { scale = 0.95, solid = 0.95, container = if i % 2 == 0 then { "Market", "Refrigerador" } else nil, each = function(p) p.Color = rgb(150, 156, 156) end }) end
	for i = 0, 3 do shelf(S, -36 + i * 11, 25, 0, "Market", "Estoque", 9, 9) end
	S:box(22, 2.6, 21, 9, 3.2, 6, rgb(140, 112, 78), M.Cardboard)
	S:loot(22, 3.2, 21, "Backpack")
	S:loot(-20, 0, 18, "Water", 2)
	S:quest(10, 0.5, 23, "Battery")
	S:lamp(-14, 15.4, -6, nil, 30, true)
	S:lamp(18, 15.4, 2, nil, 26, true)
	S:zombies(-8, -4, 4, nil, false)
	S:zombies(0, 20, 2, "Listener", true)
	blood(S, 6, -14, 6)
	blood(S, -20, 2, 5)
	local p = S.cf * V(0, 0, 0)
	litter(p.X - 38, p.Z - 24, p.X + 38, p.Z + 24, 12, 1)
	ivy(S:at(-42.6, 9, 4, 90), 30, 12)
	graffiti(S:at(34, 6, -27.6), 12, 5, "ELES OUVEM", rgb(150, 30, 24))
end
S = site(bx + 62, bz - 46, 180) -- pharmacy
do
	local w, d = 40, 42
	S:box(0, 0.5, 0, w + 1, 1, d + 1, rgb(152, 154, 148), M.CeramicTiles)
	shell(S, 0, 0, w, d, 1, 13, rgb(146, 148, 140), M.Plaster, { side = 1, color = rgb(150, 160, 154) }, { F = { { -11, 12, 1.4, 8, "window", "broken" }, door(3), { 13, 9, 1.4, 8, "window", "dirty" } }, B = { door(12) }, L = { win(0) }, R = {} })
	S:wall(-20, 9, 20, 9, 1, 13, rgb(156, 160, 152), M.Plaster, { door(30) }, nil, 0.6)
	S:interior(0, 0, w - 1, d - 1, 13)
	text(part(V(26, 4, 0.5), S:at(0, 12.2, -21.8), rgb(40, 84, 62), M.Metal), Enum.NormalId.Front, "FARMÁCIA CENTRAL", rgb(222, 224, 208))
	for _, a in { { 4, 1.2 }, { 1.2, 4 } } do S:box(15, 17, -22.6, a[1], a[2], 0.6, rgb(70, 170, 100), M.Neon, { ghost = true }) end
	for i = 0, 2 do shelf(S, -12 + i * 9, -4, 90, "Medical", "Prateleira", 9, 7) end
	S:box(4, 2.6, 4, 22, 3.2, 2.4, rgb(132, 130, 120), M.Wood)
	cabinet(S, -14, 19, 180, "Medical", "Armário de remédios")
	cabinet(S, -8, 19, 180, "Medical", "Armário de remédios")
	S:loot(4, 3.2, 4, "Painkillers")
	S:loot(-2, 0, 16, "Medkit")
	S:lamp(0, 13.5, -4, rgb(200, 236, 220), 24, true)
	S:zombies(2, -12, 2, "Walker,Walker,Runner")
	facade(S, 0, 0, w, d, 14, 3, rgb(128, 116, 98), M.Brick)
	blood(S, -4, 12, 5)
end
for i = 0, 7 do
	paint(V(0.5, 0.04, 20), C(bx - 84 + i * 15, 0.64, bz + 40), PAINT)
	if i ~= 3 and i ~= 6 then car(RI(1, 9), bx - 76 + i * 15, bz + 42, 180 + R(-7, 7), { y = 0.6, burnt = i == 4 }) end
end
place("CityProps/Kiosk_01_A", C(bx + 78, 0.9, bz + 50), { solid = 0.9 })
place("CityProps/Garbage_Bin_01", C(bx + 84, 0.7, bz + 20) * A(0, 1.57, 0), { scale = 0.6, solid = 0.9, container = { "Trash", "Caçamba" } })
trash(bx + 84, bz + 30, 5, 0.6)
street("Lot", bx - 20, bz + 30, 4, 40)
street("Shops", bx + 50, bz + 60, 2, 40, "Runner,Walker")

------------------------------------------------------------------ gas station (B3)
section("GasStation")
bx, bz = block(2, 3, { rgb(112, 112, 108), M.Concrete })
S = site(bx + 10, bz - 20)
S:box(0, 20, 0, 74, 2.4, 40, rgb(178, 168, 146), M.Metal, { name = "Canopy" })
S:box(0, 20, 0, 75, 1, 41, rgb(150, 52, 36), M.Metal, { ghost = true })
text(part(V(40, 2.6, 0.3), S:at(0, 20, -20.8), rgb(150, 52, 36), M.Metal, { ghost = true }), Enum.NormalId.Front, "POSTO 41", rgb(232, 222, 192))
for _, x in { -26, 26 } do for _, z in { -11, 11 } do S:box(x, 9.9, z, 1.8, 18, 1.8, rgb(150, 146, 134), M.Metal) end end
for _, x in { -14, 14 } do
	S:box(x, 0.9, 0, 5, 0.8, 22, rgb(140, 138, 130), M.Concrete)
	for _, z in { -6, 6 } do
		S:box(x, 4.2, z, 2.8, 6, 2, rgb(146, 50, 38), M.Metal)
		S:box(x, 5.4, z, 2.9, 1.6, 1.6, rgb(30, 32, 32), M.Glass, { ghost = true })
		S:box(x + 1.6, 3.4, z, 0.3, 2.6, 0.3, rgb(30, 30, 30), M.Rubber, { ghost = true })
	end
end
local pc = S.cf * V(-4, 0, -2)
car(7, pc.X, pc.Z, 176, { y = 0.6 })
pc = S.cf * V(24, 0, 4)
car(4, pc.X, pc.Z, 12, { y = 0.6, burnt = true })
S:lamp(-10, 18.6, 0, rgb(250, 236, 200), 34, true)
S = site(bx - 30, bz + 52)
do
	local w, d = 52, 34
	S:box(0, 0.5, 0, w + 1, 1, d + 1, rgb(138, 134, 122), M.CeramicTiles)
	shell(S, 0, 0, w, d, 1, 12, rgb(150, 144, 128), M.Plaster, { side = 1, color = rgb(154, 150, 138) }, { F = { { -15, 14, 1.4, 7.5, "window", "broken" }, door(2), { 15, 12, 1.4, 7.5, "window", "dirty" } }, B = { door(-3) }, L = { win(0) }, R = { win(6, 5) } })
	S:wall(10, 17, 10, -17, 1, 12, rgb(150, 148, 136), M.Plaster, { door(10) }, nil, 0.6)
	S:flatRoof(0, 0, w + 2, d + 2, 13, rgb(118, 54, 42), M.Concrete)
	S:interior(0, 0, w - 1, d - 1, 12)
	text(part(V(22, 3, 0.5), S:at(-8, 12, -18), rgb(150, 52, 36), M.Metal), Enum.NormalId.Front, "CONVENIÊNCIA", rgb(232, 222, 192))
	shelf(S, -18, -4, 90, "Market", "Prateleira")
	shelf(S, -9, -4, 90, "Market", "Prateleira")
	shelf(S, -14, 15, 180, "Market", "Prateleira")
	S:box(4, 2.6, 8, 3, 3.2, 12, rgb(112, 92, 70), M.Wood)
	S:loot(4, 3.2, 6, "#Market")
	S:loot(7.5, 0, 12, "Pistol")
	S:loot(7.5, 0, 9, "PistolAmmo", 12)
	desk(S, 20, 10, 180, "Office", true)
	cabinet(S, 23, -12, -90, "Trunk", "Armário de ferramentas", rgb(120, 60, 44))
	S:quest(17, 0.4, -12, "Battery")
	S:zombies(-2, -8, 2)
	S:lamp(-8, 12.4, 0, nil, 24, true)
	graffiti(S:at(26.6, 6, 4, -90), 14, 5, "SEM COMIDA", rgb(60, 60, 58))
end
S = site(bx + 60, bz + 56) -- workshop
do
	S:box(0, 0.5, 0, 53, 1, 41, rgb(104, 102, 98), M.Concrete)
	shell(S, 0, 0, 52, 40, 1, 14, rgb(116, 108, 98), M.Brick, nil, { F = { { -12, 16, 0, 11, "open" }, { 13, 16, 0, 11, "open" } }, B = { door(18), win(-10) }, L = { win(0) }, R = { win(0) } })
	S:flatRoof(0, 0, 54, 42, 15, rgb(104, 92, 82), M.Metal)
	S:interior(0, 0, 51, 39, 14)
	text(part(V(30, 3.4, 0.5), S:at(0, 14, -20.8), rgb(58, 70, 82), M.Metal), Enum.NormalId.Front, "OFICINA DO NETO", rgb(222, 212, 184))
	local p = S.cf * V(-12, 0, -2)
	car(5, p.X, p.Z, 182, { y = 1 })
	cabinet(S, -2, 18.6, 180, "Trunk", "Armário de ferramentas", rgb(140, 56, 40))
	shelf(S, 8, 18, 180, "Trunk", "Peças usadas", 9, 8)
	S:put("CityProps/StreeBarrel_01_A", 20, 14, 0, { solid = 0.9 })
	S:put("CityProps/StreeBarrel_01_A", 23, 11, 0, { solid = 0.9 })
	S:loot(4, 0, 10, "Machete")
	S:quest(18, 0.4, 4, "Battery")
	S:quest(-22, 0.4, 14, "Fuse")
	S:zombies(10, 4, 2, "Walker,Brute")
end
place("CityProps/Garbage_Bin_01", C(bx + 20, 0.7, bz + 76), { scale = 0.6, solid = 0.9, container = { "Trash", "Caçamba" } })
street("Station", bx - 50, bz - 50, 3, 40)
street("Canopy", bx + 50, bz - 40, 3, 35, "Walker,Walker,Runner")

------------------------------------------------------------------ police (C2)
section("Police")
bx, bz = block(3, 2, { rgb(104, 103, 99), M.Concrete })
S = site(bx - 14, bz - 30, 180)
do
	local w, d = 92, 58
	local wallc, skin = rgb(124, 122, 112), { side = 1, color = rgb(138, 142, 136) }
	S:box(0, 0.5, 0, w + 1, 1, d + 1, rgb(122, 122, 116), M.Concrete)
	S:box(0, 13.3, 0, w, 0.6, d, rgb(150, 148, 140), M.Plaster)
	shell(S, 0, 0, w, d, 1, 12, wallc, M.Limestone, skin, { F = { win(-36, 7, "boarded"), win(-22, 7), gap(0, 9, 9.5), win(20, 7, "broken"), win(36, 7) }, B = { door(-10, { health = 200, material = M.Metal }), win(3, 5), win(30, 5, "boarded") }, L = { win(-16), win(12) }, R = { win(-14, 6, "boarded") } })
	local ic = rgb(146, 148, 140)
	S:wall(-46, -4, 46, -4, 1, 12, ic, M.Plaster, { door(14), gap(46, 8), door(78) }, nil, 0.7)
	S:wall(-18, -29, -18, -4, 1, 12, ic, M.Plaster, { gap(16, 7) }, nil, 0.7)
	S:wall(18, -29, 18, -4, 1, 12, ic, M.Plaster, { door(16) }, nil, 0.7)
	S:wall(-16, -4, -16, 29, 1, 12, ic, M.Plaster, { gap(8, 6) }, nil, 0.7)
	S:wall(16, -4, 16, 29, 1, 12, ic, M.Plaster, { door(8, { health = 300, material = M.Metal, open = false }) }, nil, 0.7)
	S:interior(0, 0, w - 1, d - 1, 12)
	text(part(V(40, 4, 0.6), S:at(0, 15.6, -30), rgb(38, 48, 60), M.Metal), Enum.NormalId.Front, "DELEGACIA  12º DP", rgb(216, 212, 194))
	facade(S, 0, 2, w, d - 4, 13.6, 1, wallc, M.Limestone)
	S:box(0, 2.6, -14, 16, 3.4, 2.6, rgb(104, 82, 58), M.Wood) -- reception
	S:loot(2, 3.4, -14, "#Police")
	for _, x in { -12, 12 } do S:put(FF .. "Chairs/Bench", x, -24, 90, { solid = 0.9, solidY = 0.5 }) end
	for i = 0, 2 do desk(S, -38 + i * 8, -18 + (i % 2) * 7, 0, if i < 2 then "Police" else "Office", true) S:put(FF .. "Chairs/Study_OfficeChair", -38 + i * 8, -14 + (i % 2) * 7, R(0, 360), {}) end
	desk(S, 32, -18, 180, "Office", true)
	S:put(FF .. "Tables|Desks/Furniture_FilingCabinet", 42, -24, 180, { solid = 0.95, container = { "Office", "Arquivo" } })
	for i = 0, 3 do -- cells
		local x = -42 + i * 8.5
		if i > 0 then S:box(x - 4, 7, 22, 1.1, 12, 14, rgb(112, 112, 106), M.Concrete) end
		for b = -3, 3 do if not (i == 1 and math.abs(b) < 2) then S:box(x + b * 1.1, 7, 15, 0.25, 12, 0.25, rgb(70, 74, 74), M.Metal, { shadow = false, ghost = b % 3 ~= 0 }) end end
		S:put("Bed", x, 24, 0, { scale = 0.62, solid = 0.8, solidY = 0.5, each = function(p) p.Color = p.Color:Lerp(rgb(92, 88, 78), 0.7) end })
	end
	S:zombies(-34, 20, 2, "Listener", true)
	for i = 0, 2 do cabinet(S, 22 + i * 6, 27.6, 180, "Police", "Armário de armas", rgb(72, 80, 84)) end
	shelf(S, 42, 8, -90, "Police", "Prateleira do arsenal", 9, 6)
	S:box(30, 2.6, 12, 10, 3.2, 4, rgb(86, 90, 88), M.Metal)
	S:loot(28, 3.2, 12, "Shotgun")
	S:loot(31, 3.2, 12, "Shells", 8)
	S:loot(34, 3.2, 12, "PistolAmmo", 16)
	S:quest(20, 0.4, 20, "Antenna")
	S:quest(-40, 0.4, -26, "Fuse")
	S:zombies(0, 8, 3)
	S:zombies(30, -12, 1, "Brute", true)
	S:lamp(0, 12.8, -14, rgb(226, 236, 240), 28, true)
	S:lamp(30, 12.8, 14, rgb(255, 190, 150), 24, true)
	blood(S, 2, 2, 7)
	blood(S, -30, 8, 5)
	graffiti(S:at(-32, 7, -29.7), 14, 6, "NÃO SAIAM", rgb(146, 28, 22))
end
for i = 0, 3 do car("police", bx - 60 + i * 20, bz + 46 + R(-3, 3), R(-16, 16), { y = 0.6, burnt = i == 2 }) end
sandbags(bx - 14, bz + 22, 0, 7, 0.6)
jersey(bx + 20, bz + 66, 12, 0.6)
jersey(bx + 31, bz + 62, 24, 0.6)
fireBarrel(bx + 70, bz + 20, 0.6)
ivy(C(bx - 60.6, 12, bz - 30) * A(0, rad(90), 0), 26, 16)
fence(bx + 52, bz - 80, bx + 52, bz + 10, 9, 0.6)
crate(bx + 72, bz - 50, 10, 3, 0.6, "Police")
car(9, bx + 74, bz - 20, 4, { y = 0.6 })
street("PoliceLot", bx + 30, bz + 50, 4, 35)
street("PoliceBack", bx + 72, bz - 66, 2, 20)

------------------------------------------------------------------ hospital (D2)
section("Hospital")
bx, bz = block(4, 2, { rgb(112, 112, 108), M.Concrete })
S = site(bx, bz - 22, 180)
do
	local w, d = 120, 76
	local white, ic = rgb(166, 166, 156), rgb(158, 166, 160)
	S:box(0, 0.5, 0, w + 1, 1, d + 1, rgb(150, 154, 148), M.CeramicTiles)
	S:box(0, 13.3, 0, w, 0.6, d, rgb(160, 160, 152), M.Plaster)
	shell(S, 0, 0, w, d, 1, 12, white, M.Plaster, { side = 1, color = ic }, {
		F = { win(-48, 8), win(-32, 8, "broken"), { 0, 20, 0, 10, "open" }, win(30, 8, "boarded"), win(48, 8) }, B = { win(-46), door(-26.3, { material = M.Metal }), win(10), win(44) },
		L = { win(-22), win(20, 6, "broken") }, R = { win(-20), door(-1, { material = M.Metal }), win(26) } })
	S:wall(-60, -8, 60, -8, 1, 12, ic, M.Plaster, { door(16), gap(60, 12), door(100) }, nil, 0.7)
	S:wall(-60, 6, 60, 6, 1, 12, ic, M.Plaster, { door(14), door(44), gap(74, 6), door(104) }, nil, 0.7)
	S:wall(-22, -38, -22, -8, 1, 12, ic, M.Plaster, { gap(20, 7) }, nil, 0.7)
	S:wall(22, -38, 22, -8, 1, 12, ic, M.Plaster, { gap(20, 7) }, nil, 0.7)
	for _, x in { -30, 0, 28 } do S:wall(x, 6, x, 38, 1, 12, ic, M.Plaster, if x == 0 then { door(20) } else {}, nil, 0.7) end
	S:interior(0, 0, w - 1, d - 1, 12)
	facade(S, 0, 6, w, d - 12, 13.6, 4, white, M.Plaster)
	text(part(V(56, 5, 0.6), S:at(0, 16, -33), rgb(44, 78, 84), M.Metal), Enum.NormalId.Front, "HOSPITAL MUNICIPAL", rgb(226, 226, 212))
	for _, a in { { 10, 3 }, { 3, 10 } } do S:box(-44, 44, -33, a[1], a[2], 1.4, rgb(150, 36, 32), M.SmoothPlastic, { ghost = true }) end
	S:box(0, 12, -44, 30, 1, 14, rgb(140, 140, 132), M.Concrete)
	for _, x in { -13, 13 } do S:box(x, 6, -49, 1.4, 11.5, 1.4, rgb(140, 140, 132), M.Concrete) end
	S:box(0, 2.6, -18, 18, 3.4, 3, rgb(124, 132, 126), M.Wood)
	S:loot(-3, 3.4, -18, "#Medical")
	for i = 0, 3 do S:put(FF .. "Chairs/Bench", -12 + i * 8, -32, 0, { scale = 0.9, solid = 0.9, solidY = 0.5 }) end
	for i = 0, 3 do medBed(S, -54 + i * 9, -28, 180, if i == 1 then "Medical" else nil) end
	for i = 0, 3 do medBed(S, 28 + i * 9, -28, 180, if i == 2 then "Medical" else nil) end
	cabinet(S, -56, -12, 90, "Medical", "Armário de remédios")
	cabinet(S, 56, -14, -90, "Medical", "Armário de remédios")
	for i = 0, 2 do medBed(S, -54 + i * 8, 30, 0, if i == 0 then "Medical" else nil) end
	shelf(S, -18, 36, 180, "Medical", "Suprimentos", 10, 8)
	shelf(S, -6, 36, 180, "Medical", "Suprimentos", 10, 8)
	cabinet(S, -27, 22, -90, "Medical", "Armário refrigerado", rgb(160, 168, 170))
	S:loot(-14, 0, 16, "Medkit")
	desk(S, 12, 30, 180, "Office", true)
	S:put(FF .. "Tables|Desks/Furniture_FilingCabinet", 24, 34, 180, { solid = 0.95, container = { "Office", "Arquivo" } })
	part(V(4, 0.6, 9), S:at(44, 4, 22, 0), rgb(120, 126, 128), M.Metal)
	S:box(44, 2.4, 22, 2, 3, 4, rgb(96, 100, 102), M.Metal)
	S:lamp(44, 9.5, 22, rgb(220, 244, 255), 22, true)
	blood(S, 44, 16, 6)
	S:quest(54, 0.4, 32, "Antenna")
	S:quest(-56, 0.4, 14, "Fuse")
	S:loot(50, 0, 12, "Backpack")
	S:lamp(0, 12.8, -20, rgb(206, 232, 236), 30, true)
	S:lamp(-30, 12.8, -1, rgb(206, 232, 236), 24, true)
	S:lamp(36, 12.8, -1, rgb(206, 232, 236), 24, true)
	S:zombies(-36, -20, 3)
	S:zombies(10, 0, 3, "Walker,Listener")
	S:zombies(44, 28, 2, "Listener", true)
	S:zombies(-14, 26, 1, "Brute", true)
	blood(S, 0, -2, 8)
	blood(S, -40, -22, 6)
	local p = S.cf * V(0, 0, 0)
	litter(p.X - 56, p.Z - 34, p.X + 56, p.Z + 34, 14, 1)
	graffiti(S:at(20, 7, -38.7), 14, 6, "SILÊNCIO = VIDA", rgb(140, 26, 22))
	ivy(S:at(60.6, 14, 10, -90), 40, 20)
end
car(8, bx - 30, bz + 56, 100, { y = 0.6 })
car(8, bx + 26, bz + 50, 70, { y = 0.6 })
car(2, bx + 62, bz + 60, 10, { y = 0.6, burnt = true })
jersey(bx - 8, bz + 66, 4, 0.6)
jersey(bx + 4, bz + 68, -6, 0.6)
for i = 0, 2 do -- triage tents
	local x, z = bx - 62 + i * 18, bz + 36
	part(V(0.3, 9, 14), C(x - 3.2, 4, z) * A(0, 0, rad(-38)), rgb(150, 152, 140), M.Fabric)
	part(V(0.3, 9, 14), C(x + 3.2, 4, z) * A(0, 0, rad(38)), rgb(140, 142, 130), M.Fabric)
	medBed(site(x, z), 0, 0, 0, if i == 1 then "Medical" else nil)
end
street("Triage", bx - 40, bz + 40, 4, 35)
street("Ambulance", bx + 50, bz + 40, 2, 35, "Runner,Walker")

------------------------------------------------------------------ park (C3)
section("Park")
bx, bz = block(3, 3)
for _ = 1, 20 do
	local a = R(0, 6.28)
	local r = R(38, 82)
	tree(bx + math.cos(a) * r, bz + math.sin(a) * r * 0.9, R(0.8, 1.35))
end
for _ = 1, 34 do bush(R(bx - 84, bx + 84), R(bz - 76, bz + 76), R(0.35, 0.8)) end
weeds(bx - 84, bz - 76, bx + 84, bz + 76, 70, 0)
for _, r in { 0, 90 } do part(V(9, 0.5, 168), C(bx, 0.1, bz) * A(0, rad(r), 0), rgb(122, 112, 92), M.Cobblestone) end
part(V(1.4, 34, 34), C(bx, 0.4, bz) * A(0, 0, rad(90)), rgb(126, 122, 112), M.Cobblestone, { cyl = true })
part(V(2.4, 20, 20), C(bx, 1.8, bz) * A(0, 0, rad(90)), rgb(112, 110, 104), M.Limestone, { cyl = true })
part(V(0.4, 17, 17), C(bx, 3, bz) * A(0, 0, rad(90)), rgb(52, 62, 46), M.Mud, { cyl = true, ghost = true })
place("CityProps/Pedestal_01_A", C(bx, 1, bz), { scale = 0.5, solid = 0.9 })
for i = 0, 5 do
	local a = i * 1.047
	place("CityProps/MetalBench_01_A", CFrame.lookAt(V(bx + math.cos(a) * 24, 0.5, bz + math.sin(a) * 24), V(bx, 0.5, bz)) * A(0, rad(90), 0), { scale = 0.8, solid = 0.8, solidY = 0.5 })
end
do -- playground
	local x, z = bx + 52, bz - 46
	for _, s in { -7, 7 } do for _, k in { -1, 1 } do part(V(0.5, 11, 0.5), C(x + s, 5, z + k * 2.4) * A(rad(k * -24), 0, 0), rgb(120, 60, 44), M.Metal) end end
	part(V(16, 0.5, 0.5), C(x, 10, z), rgb(120, 60, 44), M.Metal)
	for _, s in { -3, 3 } do
		part(V(2, 0.25, 1), C(x + s, 2.4, z) * A(rad(s * 4), 0, 0), rgb(60, 56, 50), M.Rubber, { ghost = true })
		for _, k in { -0.8, 0.8 } do part(V(0.1, 7.5, 0.1), C(x + s + k, 6.2, z), rgb(90, 90, 86), M.Metal, { ghost = true, shadow = false }) end
	end
	part(V(3, 0.3, 14), C(x + 20, 4.4, z) * A(rad(34), 0, 0), rgb(146, 110, 48), M.Metal)
	part(V(4, 0.4, 4), C(x + 20, 8.2, z - 7.4), rgb(104, 62, 48), M.Metal)
	for _, a in { { -1.8, -1.8 }, { 1.8, -1.8 }, { -1.8, 1.8 }, { 1.8, 1.8 } } do part(V(0.4, 8, 0.4), C(x + 20 + a[1], 4, z - 7.4 + a[2]), rgb(104, 62, 48), M.Metal, { ghost = true }) end
end
for i = 0, 11 do -- mass graves: the part of the park nobody mows
	local x, z = bx - 76 + i % 6 * 8, bz + 44 + math.floor(i / 6) * 13
	part(V(3.6, 1, 8), C(x, 0.3, z) * A(0, R(-0.1, 0.1), 0), rgb(86, 70, 52), M.Ground)
	part(V(0.4, 4, 0.5), C(x, 2, z + 4.4) * A(R(-0.1, 0.1), 0, R(-0.12, 0.12)), rgb(110, 92, 70), M.Wood, { ghost = true })
	part(V(2, 0.4, 0.5), C(x, 2.9, z + 4.4), rgb(110, 92, 70), M.Wood, { ghost = true })
end
S = site(bx, bz)
S.floor = 0
S:loot(-56, 0.3, 50, "Cloth", 2)
S:loot(12, 1, 16, "#Trash")
S:loot(70, 0, -38, "Bandage")
S:quest(-36, 0.4, 62, "Fuse")
street("Fountain", bx + 10, bz + 26, 4, 40)
street("Graves", bx - 54, bz + 50, 3, 25, "Listener,Walker")
street("Playground", bx + 50, bz - 30, 3, 30, "Runner,Walker")

------------------------------------------------------------------ military camp and helipad (C1)
section("Military")
bx, bz = block(3, 1, { rgb(102, 102, 96), M.Concrete })
part(V(1, 50, 50), C(bx + 34, 0.5, bz - 34) * A(0, 0, rad(90)), rgb(78, 80, 78), M.Concrete, { cyl = true, name = "Helipad" })
part(V(1.05, 42, 42), C(bx + 34, 0.5, bz - 34) * A(0, 0, rad(90)), rgb(168, 160, 130), M.Concrete, { cyl = true, ghost = true })
part(V(1.1, 39, 39), C(bx + 34, 0.5, bz - 34) * A(0, 0, rad(90)), rgb(82, 84, 82), M.Concrete, { cyl = true, ghost = true })
for _, a in { { -6, 3, 20 }, { 6, 3, 20 }, { 0, 10, 3 } } do part(V(a[2], 0.1, a[3]), C(bx + 34 + a[1], 1.08, bz - 34), rgb(176, 168, 138), M.Concrete, { ghost = true, shadow = false }) end
marker("Extraction", V(44, 1, 44), C(bx + 34, 1.3, bz - 34), {})
for i = 0, 7 do
	local a = i * math.pi / 4
	part(V(0.9, 0.5, 0.9), C(bx + 34 + math.cos(a) * 24, 1.2, bz - 34 + math.sin(a) * 24), rgb(255, 120, 50), M.Neon, { ghost = true, shadow = false })
end
local OLIVE = rgb(84, 90, 66)
local function tent(x, z, r, inside)
	local s = site(x, z, r)
	s.floor = 0.6
	for _, k in { -1, 1 } do
		s:box(k * 7.2, 3.6, 0, 0.3, 6, 26, OLIVE, M.Fabric)
		s:box(k * 3.8, 8.6, 0, 0.3, 8.6, 26, OLIVE:Lerp(rgb(0, 0, 0), 0.08), M.Fabric, { rot = A(0, 0, rad(k * 62)) })
	end
	s:box(0, 5.4, 12.9, 14.4, 10, 0.3, OLIVE, M.Fabric)
	s:interior(0, 0, 14, 25, 9)
	inside(s)
end
tent(bx - 62, bz - 44, 180, function(s)
	for i = 0, 2 do medBed(s, -4.5, -6 + i * 8, 90, if i == 0 then "Medical" else nil) end
	s:loot(4, 0, 6, "Medkit")
	s:zombies(3, -4, 2)
end)
tent(bx - 36, bz - 44, 180, function(s)
	cabinet(s, -5, 8, 90, "Military", "Armário militar", rgb(78, 86, 64))
	desk(s, 3, 4, 90, "Military", true)
	s:quest(4, 0.4, 10, "Antenna")
	s:loot(0, 0, 8, "Shells", 8)
end)
tent(bx - 62, bz + 4, 0, function(s)
	for i = 0, 2 do medBed(s, -4.5, -6 + i * 8, 90) end
	s:loot(3, 0, 8, "Backpack")
	s:zombies(3, 0, 2, "Listener", true)
end)
crate(bx - 20, bz - 10, 12, 3.4, 0.6, "Military")
crate(bx - 14, bz - 12, -8, 3.4, 0.6)
crate(bx - 17, bz - 11, 4, 2.6, 4, nil)
crate(bx + 70, bz + 20, 40, 3.4, 0.6, "Military")
fence(bx - 90, bz + 70, bx - 20, bz + 70, 10, 0.6)
fence(bx + 20, bz + 70, bx + 90, bz + 70, 10, 0.6)
fence(bx - 90, bz - 86, bx - 90, bz + 70, 10, 0.6)
fence(bx + 90, bz - 86, bx + 90, bz + 20, 10, 0.6)
for i = 0, 3 do jersey(bx - 26 + i * 17, bz + 58 + (i % 2) * 10, i * 9 - 14, 0.6) end
sandbags(bx - 24, bz + 48, 0, 6, 0.6)
sandbags(bx + 24, bz + 48, 0, 6, 0.6)
for _, x in { -80, 80 } do -- watchtowers
	S = site(bx + x, bz + 58)
	for _, a in { { -3, -3 }, { 3, -3 }, { -3, 3 }, { 3, 3 } } do S:box(a[1], 9, a[2], 0.7, 18, 0.7, rgb(96, 80, 60), M.Wood) end
	S:box(0, 17, 0, 9, 0.6, 9, rgb(104, 88, 66), M.WoodPlanks)
	S:box(0, 19, -4.3, 9, 3, 0.3, rgb(104, 88, 66), M.WoodPlanks)
	S:box(0, 24.5, 0, 10.5, 0.5, 10.5, rgb(74, 76, 70), M.Metal)
	for _, a in { { -4, -4 }, { 4, 4 }, { -4, 4 }, { 4, -4 } } do S:box(a[1], 21, a[2], 0.4, 7, 0.4, rgb(96, 80, 60), M.Wood, { ghost = true }) end
end
text(part(V(18, 7, 0.3), C(bx - 34, 6, bz + 71) * A(0, rad(180), 0), rgb(150, 142, 116), M.Metal), Enum.NormalId.Front, "ZONA DE QUARENTENA\nMANTENHA DISTÂNCIA", rgb(130, 30, 24))
fireBarrel(bx - 4, bz + 30, 0.6)
car(9, bx + 60, bz + 44, 60, { y = 0.6 })
car(2, bx - 50, bz + 46, 100, { y = 0.6 })
street("Camp", bx, bz + 20, 4, 40, "Walker,Walker,Brute")
street("Helipad", bx + 60, bz - 60, 2, 30, "Walker,Runner")

------------------------------------------------------------------ abandoned construction (D1)
section("Construction")
bx, bz = block(4, 1)
S = site(bx - 6, bz - 8)
local RAW = rgb(128, 125, 117)
for f = 0, 3 do
	local y = f * 13
	if f == 0 then S:box(0, 0.5, 0, 92, 1, 74, RAW, M.Concrete) else
		S:box(-5.5, y + 0.5, 0, 81, 1, 74, RAW, M.Concrete) -- leaves the stair bay open on the east side
		S:box(40.5, y + 0.5, -27, 11, 1, 20, RAW, M.Concrete)
		S:box(40.5, y + 0.5, 23, 11, 1, 28, RAW, M.Concrete)
	end
	if f < 3 then
		for ix = -2, 2 do for iz = -1, 1 do S:box(ix * 21, y + 7, iz * 33, 2.4, 12, 2.4, RAW, M.Concrete) end end
		if f < 2 then S:stairs(41, -16, 1, 8, y + 1, 13, 25, RAW) end
		for ix = -2, 1 do if R(0, 1) < 0.5 then S:box(ix * 21 + 10.5, y + 4, 33, 18, 6, 0.8, rgb(122, 84, 66), M.Brick) end end
		for iz = -1, 0 do if R(0, 1) < 0.7 then S:box(-42, y + 4.5, iz * 33 + 16.5, 0.8, 7, 30, rgb(122, 84, 66), M.Brick) end end
	end
end
for i = 0, 11 do S:box(-40 + i * 7.5, 43, R(-32, 32), 0.3, 7, 0.3, rgb(104, 74, 56), M.Metal, { ghost = true, shadow = false }) end
S:interior(0, 0, 90, 72, 11)
S:put("CityProps/StreeBarrel_01_A", -30, -20, 0, { solid = 0.9 })
shelf(S, -36, 26, 90, "Trunk", "Material de obra", 9, 8)
S:loot(-20, 0, 10, "Pipe")
S:zombies(0, 10, 3)
S.floor = 14
S:loot(-30, 0, -20, "#Military")
S:quest(-36, 0.4, 28, "Antenna")
S:zombies(-10, 0, 3, "Walker,Runner")
S.floor = 27
crate((S.cf * V(-20, 0, 10)).X, (S.cf * V(-20, 0, 10)).Z, 20, 3, 27, "Military")
S:loot(10, 0, -20, "Machete")
S:zombies(0, 10, 1, "Brute", true)
S.floor = 1
part(V(5, 120, 5), C(bx + 66, 60, bz - 60), rgb(168, 128, 44), M.DiamondPlate, { name = "Crane" })
part(V(120, 4, 4), C(bx + 30, 121, bz - 60) * A(0, 0.3, 0), rgb(168, 128, 44), M.DiamondPlate, { name = "Crane" })
part(V(8, 7, 8), C(bx + 84, 117, bz - 76), rgb(120, 118, 110), M.Concrete)
part(V(0.3, 60, 0.3), C(bx - 10, 90, bz - 48), rgb(40, 40, 40), M.Metal, { ghost = true })
for i = 0, 5 do part(V(3, 3, 14), C(bx - 70 + i * 3.1, 1.6, bz + 66) * A(0, rad(90), 0) * C(0, 0, 0), rgb(120, 118, 112), M.Concrete, { cyl = true, shadow = i % 2 == 0 }) end
for _ = 1, 6 do part(V(R(6, 12), R(2, 5), R(6, 12)), C(R(bx - 78, bx + 78), 0.6, R(bz + 46, bz + 82)) * A(R(-0.2, 0.2), R(0, 6), R(-0.2, 0.2)), rgb(112, 96, 76), M.Ground) end
fence(bx - 80, bz + 88, bx - 20, bz + 88, 8)
fence(bx + 10, bz + 88, bx + 80, bz + 88, 8)
weeds(bx - 80, bz + 32, bx + 80, bz + 88, 30, 0)
text(part(V(20, 8, 0.4), C(bx - 50, 7, bz + 89) * A(0, rad(180), 0), rgb(160, 150, 124), M.Metal), Enum.NormalId.Front, "RESIDENCIAL AURORA\nENTREGA EM 2026", rgb(50, 62, 74))
car(7, bx + 50, bz + 62, 40, {})
street("Site", bx - 20, bz + 64, 3, 40)

------------------------------------------------------------------ apartments (D3)
section("Apartments")
bx, bz = block(4, 3, { rgb(108, 106, 100), M.Concrete })
S = site(bx - 10, bz - 24)
do
	local w, d = 96, 56
	local brick, ic = rgb(110, 68, 56), rgb(140, 136, 118)
	local function level(f)
		local y = f * 12
		S.floor = y + 1
		shell(S, 0, 0, w, d, y + 1, 11.4, brick, M.Brick, { side = 1, color = ic }, {
			F = { win(-36), win(-20), if f == 0 then gap(0, 9, 9) else win(0), win(20), win(36) }, B = { win(-36), win(-18), if f == 0 then door(0) else win(0, 5), win(20), win(38) }, L = { win(-16), win(16) }, R = { win(-16) } })
		-- central hall runs front to back; a flat on each side, split in two rooms
		S:wall(-8, -28, -8, 28, y + 1, 11.4, ic, M.Plaster, { door(14), door(42) }, nil, 0.7)
		S:wall(10, 28, 10, -28, y + 1, 11.4, ic, M.Plaster, { door(14), door(52) }, nil, 0.7)
		S:wall(-48, 0, -8, 0, y + 1, 11.4, ic, M.Plaster, { door(30) }, nil, 0.6)
		S:wall(10, 0, 48, 0, y + 1, 11.4, ic, M.Plaster, { gap(10, 7) }, nil, 0.6)
		bedroom(S, -40, -14, 0, f == 1)
		S:put("Couch", -44, 14, -90, { scale = 0.85, solid = 0.9, solidY = 0.6, each = function(p) p.Color = pick({ rgb(86, 62, 54), rgb(70, 78, 84) }) p.Material = M.Fabric end })
		S:put(FF .. "Kitchen/Furniture_Kitchen_LowerCabinetDoors_Sink", -20, 26, 180, { solid = 0.95, container = { "Kitchen", "Armário da pia" } })
		S:put("Fridge", -14, 25.4, 180, { scale = 0.9, solid = 0.95, container = { "Kitchen", "Geladeira" }, each = function(p) p.Color = rgb(168, 166, 154) end })
		S:put(FF .. "Kitchen/Furniture_Kitchen_Oven", -26, 26, 180, { solid = 0.95 })
		bedroom(S, 38, 14, 0, f == 0)
		S:put(FF .. "Tables|Desks/Kitchen_DiningTable", 34, -14, 0, { scale = 0.85, solid = 0.9 })
		S:put(FF .. "Chairs/Kitchen_DiningChair", 32, -10, 160, {})
		S:put(FF .. "Shelves/Furniture_Bookshelf_B", 24, -2, 0, { solid = 0.95, container = { "House", "Estante" } })
		S:put(FF .. "Kitchen/LowerCabinetMicrowave", 45.5, -22, 90, { solid = 0.95, container = { "Kitchen", "Armário" } })
		S:loot(34, 3, -14, "#Kitchen")
		S:loot(-36, 0, 20, "#House")
	end
	S:box(0, 0.5, 0, w + 1, 1, d + 1, rgb(112, 92, 72), M.WoodPlanks)
	level(0)
	-- upper floor slab with an opening over the stairs, which sit in the hall
	S:box(-28, 12.6, 0, 40, 0.8, d, rgb(112, 92, 72), M.WoodPlanks)
	S:box(29, 12.6, 0, 38, 0.8, d, rgb(112, 92, 72), M.WoodPlanks)
	S:box(1, 12.6, -24, 18, 0.8, 8, rgb(112, 92, 72), M.WoodPlanks)
	S:box(-3.5, 12.6, 4, 9, 0.8, 48, rgb(112, 92, 72), M.WoodPlanks)
	S:box(5.5, 12.6, 14, 9, 0.8, 28, rgb(112, 92, 72), M.WoodPlanks)
	S:stairs(6.6, -20, 1, 6, 1, 12, 20, rgb(100, 82, 62))
	level(1)
	S:quest(20, 0.4, 20, "Fuse")
	S:quest(-30, 0.4, -4, "Battery")
	S:loot(40, 0, -24, "Pistol")
	S:loot(42, 0, -22, "PistolAmmo", 8)
	S:zombies(-28, 12, 2, nil, true)
	S:zombies(28, -12, 2, "Listener", true)
	S:zombies(-2, 18, 2, "Runner")
	S.floor = 1
	S:zombies(-30, 14, 2, nil, true)
	S:zombies(30, 12, 2, nil, true)
	S:interior(0, 0, w - 1, d - 1, 24)
	S:box(0, 25, 0, w, 0.8, d, rgb(150, 146, 134), M.Plaster)
	facade(S, 0, 0, w, d, 25.2, 3, brick, M.Brick)
	text(part(V(24, 2.6, 0.4), S:at(0, 12.4, -28.8), rgb(60, 54, 48), M.Metal), Enum.NormalId.Front, "EDIFÍCIO AURORA", rgb(214, 200, 166))
	S:lamp(0, 12, -10, rgb(255, 214, 160), 20, true)
	ivy(S:at(-48.6, 20, 0, 90), 40, 34)
	ivy(S:at(20, 10, 28.6, 180), 50, 14)
	graffiti(S:at(-28, 4.5, -28.7), 16, 4, "MORTOS DENTRO", rgb(150, 30, 24))
end
for i = 0, 2 do car(RI(1, 9), bx - 50 + i * 26, bz + 46, 90 + R(-10, 10), { y = 0.6, burnt = i == 1 }) end
tree(bx + 66, bz + 50, 1)
tree(bx - 70, bz + 24, 0.9)
place("CityProps/Garbage_Bin_01", C(bx + 60, 0.7, bz - 30) * A(0, 1.57, 0), { scale = 0.6, solid = 0.9, container = { "Trash", "Caçamba" } })
trash(bx + 62, bz - 18, 6, 0.6)
street("Flats", bx + 10, bz + 40, 4, 40)

------------------------------------------------------------------ depot (D4)
section("Depot")
bx, bz = block(4, 4, { rgb(104, 103, 99), M.Concrete })
S = site(bx, bz - 10)
do
	local w, d = 110, 70
	S:box(0, 0.5, 0, w + 1, 1, d + 1, rgb(112, 110, 104), M.Concrete)
	shell(S, 0, 0, w, d, 1, 24, rgb(112, 122, 122), M.Metal, nil, {
		F = { { -32, 18, 0, 15, "open" }, door(-8, { material = M.Metal }), { 14, 18, 0, 15, "open" }, win(40, 8) }, B = { door(30, { material = M.Metal }), { -20, 10, 12, 5, "window", "broken" }, { 10, 10, 12, 5, "window", "dirty" } }, L = { { 0, 12, 12, 5, "window", "broken" } }, R = { { 0, 12, 12, 5, "window", "dirty" } } })
	S:gable(w, d, 25, 10, rgb(104, 92, 82), M.Metal, rgb(112, 122, 122), M.Metal)
	S:interior(0, 0, w - 1, d - 1, 24)
	text(part(V(40, 4, 0.5), S:at(0, 21, -35.8), rgb(60, 72, 78), M.Metal), Enum.NormalId.Front, "DEPÓSITO ALIANÇA", rgb(216, 208, 180))
	-- sheet-metal ribs, a rusty foot and a few tags so the big sides do not read as blank boxes
	local RIB, FOOT = rgb(94, 102, 102), rgb(104, 74, 56)
	for i = -7, 7 do for _, side in { -1, 1 } do S:box(side * (w / 2 + 0.6), 13, i * 4.8, 0.3, 24, 0.5, RIB, M.Metal, { ghost = true, shadow = false }) end end
	for i = -11, 11 do
		S:box(i * 4.9, 20, -d / 2 - 0.6, 0.5, 9, 0.3, RIB, M.Metal, { ghost = true, shadow = false })
		if math.abs(i * 4.9 - 30) > 4 then S:box(i * 4.9, 13, d / 2 + 0.6, 0.5, 24, 0.3, RIB, M.Metal, { ghost = true, shadow = false }) end
	end
	for _, side in { -1, 1 } do S:box(side * (w / 2 + 0.55), 2.2, 0, 0.3, 2.6, d, FOOT, M.Metal, { ghost = true, shadow = false }) end
	graffiti(S:at(-w / 2 - 0.9, 7, 14, 90), 18, 5, "NINGUÉM VEM", rgb(150, 36, 30))
	graffiti(S:at(w / 2 + 0.9, 7, -12, -90), 18, 5, "DEUS NOS OUVE?", rgb(40, 44, 46))
	for i = 0, 3 do for j = 0, 1 do
		shelf(S, -40 + i * 12, 6 + j * 16, 90, if i == 2 then "Military" else "Trunk", "Prateleira", 11, 8)
	end end
	for _, c in { { 24, 20, 0, rgb(112, 58, 44) }, { 36, 16, 8, rgb(52, 78, 88) }, { 24, 2, 90, rgb(128, 104, 50) } } do
		S:box(c[1], 5.6, c[2], 9, 9, 22, c[4], M.Metal, { rot = A(0, rad(c[3]), 0) })
	end
	S:box(24, 14.6, 20, 9, 9, 22, rgb(70, 88, 70), M.Metal, { rot = A(0, 0.1, 0) })
	for i = 1, 8 do crate((S.cf * V(R(-48, 10), 0, 0)).X, (S.cf * V(0, 0, R(-28, -6))).Z, R(0, 90), R(2.4, 3.6), 1, if i % 3 == 0 then "Trunk" else nil) end
	S:quest(48, 0.4, 28, "Battery")
	S:quest(-50, 0.4, 30, "Antenna")
	S:loot(-50, 0, -24, "Shells", 6)
	S:loot(44, 0, -24, "Bat")
	S:zombies(-10, -14, 4)
	S:zombies(40, 24, 2, "Runner,Listener", true)
	S:zombies(-44, 24, 1, "Brute", true)
	S:lamp(-10, 23, 0, rgb(255, 226, 180), 40, true)
end
for i = 0, 2 do
	local c = pick({ rgb(112, 58, 44), rgb(52, 78, 88), rgb(128, 104, 50), rgb(70, 88, 70) })
	part(V(9, 9, 24), C(bx - 72 + i * 11, 5.1, bz + 66), c, M.Metal)
end
car(7, bx + 20, bz + 64, 92, { y = 0.6 })
car(8, bx - 30, bz - 66, 176, { y = 0.6 })
street("Yard", bx + 40, bz + 64, 3, 35)
street("Dock", bx - 20, bz - 66, 3, 35)

------------------------------------------------------------------ wrecks and roadblocks on the streets
section("Roadside")
local WRECKS = {
	{ 1, -250, -120, 12 }, { 5, -242, -60, 170 }, { 8, -256, 60, 30, true }, { 4, -246, 130, 190 }, { 2, -254, 330, 70 },
	{ 7, 10, -330, 20 }, { 6, -14, -300, 165, true }, { 1, 16, -150, 184 }, { "police", -10, -120, 40 }, { 9, 14, -70, 200 }, { 5, -16, 70, 15 }, { 3, 8, 140, 95, true }, { 2, -10, 300, 176 }, { 8, 16, 370, 20 },
	{ 4, 254, -320, 10 }, { 7, 244, -110, 186 }, { 2, 256, 80, 24, true }, { 9, 246, 150, 172 }, { 6, 252, 340, 120 },
	{ 3, -340, -226, 80 }, { 9, -130, -236, 96, true }, { 6, 120, -224, 262 }, { 1, 350, -234, 100 },
	{ 2, -380, 6, 84 }, { 5, -170, -8, 270 }, { 7, -80, 10, 70, true }, { 8, 90, -10, 100 }, { 4, 170, 8, 250 }, { "police", 330, 6, 120 }, { 1, 400, -8, 82 },
	{ 6, -330, 226, 95 }, { 7, -120, 236, 80 }, { 2, 120, 224, 274, true }, { 9, 380, 234, 96 },
}
for _, w in WRECKS do car(w[1], w[2], w[3], w[4], { burnt = w[5] }) end
for _, c in { { 0, -250, 0 }, { -250, 20, 90 }, { 226, 0, 90 }, { 14, 214, 0 } } do -- improvised chokepoints, always passable on foot
	for i = -1, 1 do jersey(c[1] + (if c[3] == 0 then i * 13 else 0), c[2] + (if c[3] == 0 then 0 else i * 13), c[3] + R(-12, 12)) end
end
for _, p in { { -14, 24 }, { 262, -30 }, { -270, -240 } } do fireBarrel(p[1], p[2], 0.3) end
for i, p in { { -30, -60 }, { 22, 40 }, { 236, -100 }, { -228, 90 }, { 30, 260 }, { -30, -262 } } do
	place(if i % 2 == 0 then "CityProps/Newspaper_Stand_01_A" else "CityProps/FireHydrant_01_A", C(p[1], 0.9, p[2]), { solid = 0.9 })
end
place("CityProps/Bus_Stop_01_A", C(-30, 0.9, -96) * A(0, rad(180), 0), { scale = 0.85, each = function(d) d:SetAttribute("SeeThrough", true) end })
place("CityProps/Bus_Stop_01_A", C(30, 0.9, 84), { scale = 0.85, each = function(d) d:SetAttribute("SeeThrough", true) end })
place("CityProps/Bus_Stop_01_A", C(110, 0.9, 27) * A(0, rad(90), 0), { scale = 0.85 })
for _ = 1, 26 do -- saplings and ferns breaking through the asphalt
	local alongX = R(0, 1) < 0.5
	local r = pick(if alongX then STREETS else AVENUES)
	local run, off = R(-430, 430), pick({ -1, 1 }) * (r[2] / 2 - R(0.5, 3))
	plant("Forest/Fern_Var01", if alongX then run else r[1] + off, if alongX then r[1] + off else run, 0.2, 0.25, 0.5)
end
for _, p in { { 0, -60, 4 }, { 0, 120, 4 }, { -110, 0, 3 }, { 140, 0, 4 }, { 250, 110, 3 }, { -250, -150, 3 }, { 120, -230, 3 }, { -130, 230, 3 }, { 350, 0, 3 }, { -360, 0, 2 }, { 0, 380, 3 }, { 0, -390, 3 }, { 250, -360, 2 }, { 140, 230, 3 }, { -360, 230, 2 }, { 360, 230, 3 }, { 360, -230, 2 } } do
	street("Street", p[1], p[2], p[3], 60)
end

------------------------------------------------------------------ edge of the world: blocked exits, hills, skyline
section("Border")
for _, a in AVENUES do for _, s in { -1, 1 } do
	for i = -1, 1 do part(V(9, 9, 22), C(a[1] + i * 12, 4.8, s * 447) * A(0, rad(90 + R(-8, 8)), 0), pick({ rgb(112, 58, 44), rgb(52, 78, 88), rgb(70, 88, 70), rgb(96, 92, 84) }), M.Metal) end
	part(V(9, 9, 24), C(a[1] + 4, 13.9, s * 447) * A(0, rad(86), 0), rgb(104, 76, 58), M.Metal)
end end
for _, b in STREETS do for _, s in { -1, 1 } do
	for i = -1, 1 do part(V(9, 9, 22), C(s * 447, 4.8, b[1] + i * 13) * A(0, rad(R(-8, 8)), 0), pick({ rgb(112, 58, 44), rgb(52, 78, 88), rgb(70, 88, 70), rgb(96, 92, 84) }), M.Metal) end
end end
for _, e in { { 0, -452, 920, 2 }, { 0, 452, 920, 2 }, { -452, 0, 2, 920 }, { 452, 0, 2, 920 } } do
	local w = part(V(e[3], 200, e[4]), C(e[1], 90, e[2]), rgb(0, 0, 0), M.SmoothPlastic, { alpha = 1, shadow = false, name = "Boundary" })
	w.CanQuery = false
end
for i = 0, 22 do -- wooded hills to the west and north
	local t = -520 + i * 48
	T:FillBall(V(-540 - R(0, 40), -R(20, 50), t), R(70, 100), pick({ M.Grass, M.LeafyGrass, M.Ground }))
	T:FillBall(V(t, -R(20, 50), -540 - R(0, 40)), R(70, 100), pick({ M.Grass, M.LeafyGrass, M.Ground }))
end
for i = 0, 26 do
	local t = -450 + i * 35
	tree(-466 - R(0, 16), t, R(0.9, 1.5), R(4, 12))
	tree(t, -466 - R(0, 16), R(0.9, 1.5), R(4, 12))
	if i % 2 == 0 then
		tree(466 + R(0, 10), t, R(0.8, 1.2))
		tree(t, 466 + R(0, 10), R(0.8, 1.2))
	end
end
local SKY = { "building_05", "building_06", "building_11", "building_04", "building_02", "building_09", "building_07", "building_12", "building_10", "building_08", "building_03" }
for i, n in SKY do
	local k = (i - 1) % 6
	if i <= 6 then tower(n, 610 + R(0, 40), -400 + k * 165, 90, R(0.9, 1.25)) else tower(n, -360 + k * 185, 600 + R(0, 40), 0, R(0.9, 1.25)) end
end
for _, p in { { -300, "building_11" }, { 120, "building_05" }, { 380, "building_07" } } do tower(p[2], p[1], -720, 0, 1.1) end

------------------------------------------------------------------ places shown on the compass, menu cameras
for name, p in { HOSPITAL = V(359, 5, -117), DELEGACIA = V(129, 5, -117), MERCADO = V(-150, 5, -140), POSTO = V(-119, 5, 97), ["ACAMPAMENTO MILITAR"] = V(129, 5, -349), ["EDIFÍCIO AURORA"] = V(349, 5, 93), ["DEPÓSITO"] = V(359, 5, 340) } do
	marker("Landmark", V(1, 1, 1), C(p), {}, name)
end
marker("MenuShot", V(1, 1, 1), CFrame.lookAt(V(-343, 4.2, -15), V(-316, 6.5, 40)), {}, "0")
marker("MenuShot", V(1, 1, 1), CFrame.lookAt(V(-20, 5, 62), V(14, 12, -120)), {}, "1")
marker("MenuShot", V(1, 1, 1), CFrame.lookAt(V(-196, 9, 66), V(-90, 6, 130)), {}, "2")
marker("MenuShot", V(1, 1, 1), CFrame.lookAt(V(310, 7, -28), V(366, 20, -120)), {}, "3")
marker("MenuShot", V(1, 1, 1), CFrame.lookAt(V(-296, 6, 20), V(-380, 26, -300)), {}, "4")

------------------------------------------------------------------ interior dressing: signs of people who left in a hurry
section("Dressing")
local solid = RaycastParams.new()
solid.FilterType, solid.FilterDescendantsInstances, solid.RespectCanCollide = Enum.RaycastFilterType.Include, { Map }, true
local NOTES = { "PROCURA-SE\nMARINA, 9 ANOS", "TOQUE DE RECOLHER\n20H", "FERVA A ÁGUA", "EVACUAÇÃO\nPONTE NORTE", "NÃO ABRA\nA PORTA", "FIQUE EM\nSILÊNCIO", "VACINAÇÃO\nSUSPENSA" }
local WRITINGS = { "ELES OUVEM", "FOMOS PRO NORTE", "DIA 17", "NÃO FAÇA BARULHO", "PERDÃO", "TEM UM NO QUARTO", "89.7 FM" }
local PAPER, CARD, STAIN = rgb(206, 200, 180), rgb(146, 116, 80), rgb(74, 62, 50)
local function dressWall(cf) -- cf: on the wall, -Z pointing into the room
	local kind = R(0, 1)
	if kind < 0.24 then
		local n = part(V(R(1.6, 2.1), R(2.1, 2.7), 0.04), cf * A(0, 0, rad(R(-5, 5))), PAPER, M.SmoothPlastic, { ghost = true, shadow = false, name = "Notice" })
		text(n, Enum.NormalId.Front, pick(NOTES), rgb(50, 44, 40))
	elseif kind < 0.34 then
		graffiti(cf * C(0, 0.6, -0.03), 9, 2.2, pick(WRITINGS), rgb(126, 30, 26))
	elseif kind < 0.5 then -- crooked frame
		local f = cf * C(0, 0.8, -0.05) * A(0, 0, rad(R(-14, 14)))
		local w, h = R(1.6, 3), R(1.4, 2.4)
		part(V(w, h, 0.14), f, rgb(72, 52, 38), M.Wood, { ghost = true, shadow = false })
		part(V(w - 0.35, h - 0.35, 0.18), f, pick({ rgb(96, 110, 104), rgb(130, 112, 84), rgb(84, 92, 112) }), M.SmoothPlastic, { ghost = true, shadow = false })
	elseif kind < 0.72 then -- damp running down from the ceiling
		for _ = 1, RI(2, 4) do
			local h = R(2, 6)
			part(V(R(0.3, 1.5), h, 0.03), cf * C(R(-2.5, 2.5), 5 - h / 2, -0.01), STAIN, M.SmoothPlastic, { ghost = true, alpha = R(0.72, 0.86), shadow = false })
		end
	elseif kind < 0.86 then -- plaster gone, brick showing
		for _ = 1, RI(2, 3) do part(V(R(1.2, 3), R(0.8, 2.2), 0.04), cf * C(R(-1.6, 1.6), R(-1.5, 1.5), -0.01), rgb(118, 78, 62), M.Brick, { ghost = true, shadow = false }) end
	else -- sooty hand marks
		for _ = 1, RI(2, 5) do part(V(0.34, R(0.5, 1.8), 0.03), cf * C(R(-1, 1), R(-1.6, 0.6), -0.02) * A(0, 0, rad(R(-25, 25))), rgb(44, 38, 34), M.SmoothPlastic, { ghost = true, alpha = 0.25, shadow = false }) end
	end
end
local function dressFloor(x, y, z)
	local kind = R(0, 1)
	local turn = A(0, R(0, 6.28), 0)
	if kind < 0.45 then
		for _ = 1, RI(3, 6) do part(V(0.75, 0.03, 1), C(x + R(-2.4, 2.4), y + R(0.02, 0.05), z + R(-2.4, 2.4)) * A(0, R(0, 6.28), 0), PAPER:Lerp(STAIN, R(0, 0.4)), M.SmoothPlastic, { ghost = true, shadow = false }) end
	elseif kind < 0.65 then
		for i = 1, RI(1, 3) do local k = R(1.1, 1.9) part(V(k, k * 0.8, k), C(x + R(-1.2, 1.2), y + k * 0.4, z + R(-1.2, 1.2)) * A(0, R(0, 6.28), 0), CARD:Lerp(STAIN, R(0, 0.3)), M.Cardboard, { ghost = true, shadow = false }) end
	elseif kind < 0.8 then -- overturned chair
		local c = C(x, y + 1, z) * turn * A(rad(88), 0, rad(R(-8, 8)))
		part(V(1.9, 0.2, 1.9), c, rgb(104, 76, 54), M.Wood, { ghost = true })
		part(V(1.9, 2, 0.2), c * C(0, 1, 0.85), rgb(104, 76, 54), M.Wood, { ghost = true })
		for _, o in { V(-0.8, -0.95, -0.8), V(0.8, -0.95, -0.8), V(-0.8, -0.95, 0.8), V(0.8, -0.95, 0.8) } do part(V(0.2, 1.8, 0.2), c * C(o), rgb(88, 64, 46), M.Wood, { ghost = true, shadow = false }) end
	elseif kind < 0.92 then -- rubble
		for _ = 1, RI(3, 7) do local k = R(0.3, 1) part(V(k, k * 0.7, k), C(x + R(-1.8, 1.8), y + k * 0.25, z + R(-1.8, 1.8)) * A(R(0, 3), R(0, 3), 0), rgb(132, 126, 118), M.Concrete, { ghost = true, shadow = false }) end
	else
		part(V(0.04, R(3, 5), R(2.4, 4)), C(x, y + 0.03, z) * turn * A(0, 0, rad(90)), rgb(44, 40, 34), M.SmoothPlastic, { ghost = true, alpha = 0.3, cyl = true, shadow = false })
	end
end
for _, room in CS:GetTagged("Interior") do
	if room.Parent.Name ~= "Construction" then
		local size = room.Size
		for _ = 1, math.clamp(math.floor(size.X * size.Z / 75), 10, 46) do
			local from = (room.CFrame * C(R(-0.46, 0.46) * size.X, 0, R(-0.46, 0.46) * size.Z)).Position
			if size.Y > 20 and R(0, 1) < 0.5 then from = V(from.X, room.Position.Y + 5, from.Z) else from = V(from.X, room.Position.Y - size.Y / 2 + 5, from.Z) end
			local ground = workspace:Raycast(from, V(0, -7, 0), solid)
			if ground and ground.Normal.Y > 0.9 then
				if R(0, 1) < 0.5 then dressFloor(from.X, ground.Position.Y, from.Z) end
				local turn = RI(0, 3) * math.pi / 2
				local direction = (A(0, turn, 0) * V(0, 0, 1))
				local hit = workspace:Raycast(from, direction * 30, solid)
				-- only on real walls: wide enough on both sides, no glass, no doors
				if hit and math.abs(hit.Normal.Y) < 0.1 and hit.Instance.Name ~= "Panel" and hit.Instance.Transparency == 0 then
					local cf = CFrame.lookAlong(hit.Position + hit.Normal * 0.03, hit.Normal)
					local flat = true
					for _, o in { V(-2.6, 2, -1), V(2.6, 2, -1), V(-2.6, -2, -1), V(2.6, -2, -1) } do
						local probe = workspace:Raycast(cf * o, -hit.Normal * 1.4, solid)
						if not probe or probe.Instance.Name == "Panel" or (probe.Position - hit.Position):Dot(hit.Normal) > 0.1 then flat = false break end
					end
					if flat then dressWall(cf) end
				end
			end
		end
	end
end

------------------------------------------------------------------ exterior dressing: 41 days without anyone sweeping
section("StreetWear")
for _ = 1, 620 do
	local x, z = R(-440, 440), R(-440, 440)
	local hit = workspace:Raycast(V(x, 70, z), V(0, -80, 0), solid)
	if hit and hit.Normal.Y > 0.98 and hit.Position.Y < 1.6 and hit.Instance.Material ~= M.Grass and hit.Instance.Size.X > 8 then
		local y, kind = hit.Position.Y, R(0, 1)
		if kind < 0.3 then -- cracks, sometimes with something growing out of them
			local heading, at = R(0, 6.28), V(x, y + 0.02, z)
			for _ = 1, RI(3, 6) do
				heading += R(-0.7, 0.7)
				local length = R(1.6, 4)
				local cf = C(at) * A(0, heading, 0)
				part(V(R(0.12, 0.3), 0.03, length), cf * C(0, 0, -length / 2), rgb(26, 26, 27), M.SmoothPlastic, { ghost = true, shadow = false })
				at = (cf * C(0, 0, -length)).Position
			end
			if R(0, 1) < 0.5 then plant(pick(WEEDS), x, z, y, 0.9, 1.9) end
		elseif kind < 0.5 then
			for _ = 1, RI(3, 6) do part(V(0.75, 0.03, 1), C(x + R(-4, 4), y + 0.03, z + R(-4, 4)) * A(0, R(0, 6.28), 0), PAPER:Lerp(STAIN, R(0.1, 0.5)), M.SmoothPlastic, { ghost = true, shadow = false }) end
		elseif kind < 0.64 then
			for _ = 1, RI(3, 6) do local k = R(0.3, 1.2) part(V(k, k * 0.7, k), C(x + R(-2.5, 2.5), y + k * 0.25, z + R(-2.5, 2.5)) * A(R(0, 3), R(0, 3), 0), rgb(122, 118, 110), M.Concrete, { ghost = true, shadow = false }) end
		elseif kind < 0.78 then
			part(V(0.03, R(3, 8), R(3, 8)), C(x, y + 0.02, z) * A(0, R(0, 6.28), rad(90)), rgb(24, 23, 22), M.SmoothPlastic, { ghost = true, alpha = 0.5, cyl = true, shadow = false })
		elseif kind < 0.84 then
			part(V(0.03, R(3, 5), R(2, 4)), C(x, y + 0.03, z) * A(0, R(0, 6.28), rad(90)), rgb(46, 41, 34), M.SmoothPlastic, { ghost = true, alpha = 0.35, cyl = true, shadow = false })
		elseif kind < 0.94 then
			weeds(x - 3, z - 3, x + 3, z + 3, RI(2, 4), y)
		else
			trash(x, z, RI(1, 3), y)
		end
	end
end

--@HERO@
------------------------------------------------------------------ light, sky, air (the client grades it from here, see Ambience)
for _, c in Lighting:GetChildren() do c:Destroy() end
Lighting.ClockTime, Lighting.GeographicLatitude = 16.5, -24
Lighting.Brightness, Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 3.6, 1, 1
Lighting.GlobalShadows, Lighting.ShadowSoftness = true, 0.45
Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ColorShift_Top = rgb(62, 64, 72), rgb(128, 134, 150), rgb(255, 190, 120)
Lighting.ExposureCompensation = 0.35
pcall(function() Lighting.Technology = Enum.Technology.Future end)
pcall(function() (Lighting :: any).LightingStyle = (Enum :: any).LightingStyle.Realistic end)
local function fx(class, props, name)
	local i = Instance.new(class)
	for k, v in props do i[k] = v end
	i.Name = name or class
	i.Parent = Lighting
end
fx("Atmosphere", { Density = 0.3, Offset = 0.1, Color = rgb(206, 190, 164), Decay = rgb(128, 104, 80), Glare = 0.6, Haze = 1.5 })
fx("ColorCorrectionEffect", { Saturation = -0.06, Contrast = 0.12, TintColor = rgb(255, 248, 238) })
fx("BloomEffect", { Intensity = 0.5, Size = 30, Threshold = 1.3 })
fx("SunRaysEffect", { Intensity = 0.12, Spread = 0.8 })
fx("BlurEffect", { Size = 0 }, "MotionBlur")
fx("DepthOfFieldEffect", { FarIntensity = 0.12, NearIntensity = 0, FocusDistance = 30, InFocusRadius = 60 })
local clouds = T:FindFirstChildOfClass("Clouds")
if clouds then clouds:Destroy() end -- the HDRI sky already has them

local players, sp = game:GetService("Players"), game:GetService("StarterPlayer")
players.CharacterAutoLoads, players.RespawnTime = false, 3
sp.CharacterUseJumpPower, sp.CharacterJumpHeight, sp.CharacterWalkSpeed = false, 4.6, 11
sp.CameraMaxZoomDistance, sp.EnableMouseLockOption = 12, false
workspace.StreamingEnabled = false

-- decals that could not be loaded while testing are dropped, so the shipped look is the tested look
local lost = {}
for id in string.gmatch([[@BAD_DECALS@]], "%d+") do lost[id] = true end
for _, d in Map:GetDescendants() do
	if d:IsA("Decal") and lost[d.Texture:match("%d+") or ""] then d:Destroy() end
end
-- small pieces never cast: their shadows are invisible at play distance and cost a draw each
for _, d in Map:GetDescendants() do
	if d:IsA("BasePart") and d.CastShadow and math.max(d.Size.X, d.Size.Y, d.Size.Z) < 3.5 then d.CastShadow = false end
end

local parts, total = 0, 0
for _, d in Map:GetDescendants() do total += 1 if d:IsA("BasePart") then parts += 1 end end
print("map ok parts", parts, "instances", total)
for _, t in { "Door", "Container", "LootSpot", "QuestSpot", "ZombieSpawn", "Interior", "Flicker", "PlayerSpawn", "Radio", "Extraction", "MenuShot" } do print(t, #CS:GetTagged(t)) end
