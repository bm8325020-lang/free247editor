--!nonstrict
-- Edit-time generator: item pickups, held weapons, rescue helicopter and zombie variants.
-- Run once in the place file (see tools/build.py). The game itself never runs this.
local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local M = Enum.Material
local V, C, A, rgb, rad = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB, math.rad

local function folder(parent, name)
	local old = parent:FindFirstChild(name)
	if old then old:Destroy() end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function part(model, name, size, cf, color, material, class)
	local p = Instance.new(if class == "Wedge" then "WedgePart" else "Part")
	p.Name = name
	if class == "Cyl" then p.Shape = Enum.PartType.Cylinder elseif class == "Ball" then p.Shape = Enum.PartType.Ball end
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material or M.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end
local UP = A(0, 0, rad(90)) -- cylinder axis X -> Y
local FWD = A(0, rad(90), 0) -- cylinder axis X -> Z
local function can(model, name, r, h, y, color, material)
	return part(model, name, V(h, r * 2, r * 2), C(0, y, 0) * UP, color, material, "Cyl")
end

------------------------------------------------------------------ items
local items = folder(RS, "ItemModels")
local function item(name, build)
	local model = Instance.new("Model")
	model.Name = name
	build(model)
	model.PrimaryPart = model:GetChildren()[1]
	model.Parent = items
	return model
end
local STEEL, DARK, WHITE, RED = rgb(150, 152, 155), rgb(34, 35, 37), rgb(226, 224, 216), rgb(168, 42, 36)

local function tin(label, stripe)
	return function(m)
		can(m, "Body", 0.34, 0.9, 0, label)
		can(m, "Band", 0.345, 0.3, 0.02, stripe)
		can(m, "Top", 0.35, 0.06, 0.45, STEEL, M.Metal)
		can(m, "Bottom", 0.35, 0.06, -0.45, STEEL, M.Metal)
	end
end
item("Beans", tin(rgb(148, 62, 34), rgb(224, 190, 120)))
item("Soup", tin(rgb(176, 36, 32), rgb(236, 232, 220)))
item("Soda", function(m)
	can(m, "Body", 0.24, 0.85, 0, rgb(36, 92, 78), M.Metal)
	can(m, "Band", 0.245, 0.34, 0, rgb(220, 214, 190))
	can(m, "Top", 0.2, 0.08, 0.45, STEEL, M.Metal)
end)
item("Water", function(m)
	local body = can(m, "Body", 0.28, 1, 0, rgb(150, 190, 206), M.Glass)
	body.Transparency = 0.35
	can(m, "Label", 0.285, 0.35, 0.05, rgb(70, 118, 160))
	can(m, "Neck", 0.13, 0.25, 0.6, rgb(170, 205, 216), M.Glass)
	can(m, "Cap", 0.14, 0.14, 0.78, rgb(50, 90, 140))
end)
item("Chips", function(m)
	part(m, "Bag", V(0.85, 1.05, 0.3), C(), rgb(196, 138, 42), M.Foil)
	part(m, "Label", V(0.6, 0.42, 0.32), C(0, 0.05, 0), rgb(146, 34, 30))
	part(m, "Seal", V(0.87, 0.1, 0.12), C(0, 0.55, 0), rgb(214, 170, 82), M.Foil)
end)
item("Bandage", function(m)
	part(m, "Roll", V(0.5, 0.62, 0.62), C(), WHITE, M.Fabric, "Cyl")
	part(m, "Core", V(0.52, 0.2, 0.2), C(), rgb(176, 168, 150), M.Fabric, "Cyl")
	part(m, "Tail", V(0.48, 0.05, 0.7), C(0, -0.29, 0.35), WHITE, M.Fabric)
end)
item("Medkit", function(m)
	part(m, "Case", V(1.5, 1, 0.6), C(), rgb(160, 38, 34))
	part(m, "Edge", V(1.54, 0.08, 0.64), C(0, 0.1, 0), DARK)
	part(m, "CrossA", V(0.56, 0.18, 0.64), C(0, -0.12, 0), WHITE)
	part(m, "CrossB", V(0.18, 0.56, 0.64), C(0, -0.12, 0), WHITE)
	part(m, "Handle", V(0.5, 0.12, 0.14), C(0, 0.62, 0), DARK)
	part(m, "HandleL", V(0.1, 0.16, 0.14), C(-0.22, 0.55, 0), DARK)
	part(m, "HandleR", V(0.1, 0.16, 0.14), C(0.22, 0.55, 0), DARK)
end)
item("Painkillers", function(m)
	can(m, "Bottle", 0.22, 0.5, 0, rgb(196, 104, 34), M.Glass)
	can(m, "Label", 0.225, 0.26, -0.02, WHITE)
	can(m, "Cap", 0.24, 0.16, 0.32, WHITE)
end)
local function ammoBox(color, tip, n, r)
	return function(m)
		part(m, "Box", V(0.9, 0.45, 0.65), C(), color, M.Cardboard)
		part(m, "Label", V(0.5, 0.2, 0.66), C(0, 0, 0), rgb(222, 212, 184))
		for i = 1, n do
			can(m, "Round" .. i, r, 0.3, 0.3, tip, M.Metal).CFrame = C(-0.32 + (i - 1) * (0.64 / (n - 1)), 0.3, 0) * UP
		end
	end
end
item("PistolAmmo", ammoBox(rgb(92, 84, 62), rgb(190, 148, 70), 5, 0.06))
item("Shells", ammoBox(rgb(64, 66, 62), rgb(164, 36, 30), 4, 0.09))
item("Cloth", function(m)
	part(m, "Fold1", V(0.95, 0.12, 0.7), C(), rgb(138, 130, 112), M.Fabric)
	part(m, "Fold2", V(0.88, 0.12, 0.64), C(0.02, 0.12, 0.01) * A(0, 0.08, 0), rgb(152, 144, 126), M.Fabric)
	part(m, "Fold3", V(0.8, 0.1, 0.58), C(-0.02, 0.23, 0) * A(0, -0.1, 0), rgb(128, 120, 104), M.Fabric)
end)
item("Backpack", function(m)
	part(m, "Body", V(1.3, 1.6, 0.7), C(), rgb(74, 78, 58), M.Fabric)
	part(m, "Pocket", V(1, 0.7, 0.3), C(0, -0.35, -0.48), rgb(64, 67, 50), M.Fabric)
	part(m, "Flap", V(1.34, 0.3, 0.76), C(0, 0.72, 0), rgb(60, 62, 46), M.Fabric)
	part(m, "StrapL", V(0.18, 1.3, 0.12), C(-0.4, 0, 0.42), DARK, M.Fabric)
	part(m, "StrapR", V(0.18, 1.3, 0.12), C(0.4, 0, 0.42), DARK, M.Fabric)
	part(m, "Roll", V(1.3, 0.36, 0.36), C(0, -0.95, 0), rgb(96, 88, 66), M.Fabric, "Cyl")
end)
item("Battery", function(m)
	part(m, "Case", V(1.5, 1, 0.9), C(), DARK)
	part(m, "Lid", V(1.54, 0.18, 0.94), C(0, 0.52, 0), rgb(150, 120, 34))
	can(m, "Plus", 0.1, 0.2, 0, rgb(180, 40, 34), M.Metal).CFrame = C(-0.5, 0.7, 0.2) * UP
	can(m, "Minus", 0.1, 0.2, 0, STEEL, M.Metal).CFrame = C(0.5, 0.7, 0.2) * UP
	part(m, "Label", V(0.9, 0.4, 0.92), C(0, -0.05, 0), rgb(206, 196, 168))
end)
item("Antenna", function(m)
	part(m, "Module", V(1.2, 0.5, 0.9), C(), rgb(92, 100, 96), M.Metal)
	part(m, "Panel", V(0.9, 0.3, 0.92), C(0, 0, 0), DARK)
	can(m, "Mast", 0.05, 1.6, 0, STEEL, M.Metal).CFrame = C(0.4, 1, 0) * UP
	for i = 1, 3 do
		part(m, "Rod" .. i, V(0.05, 0.05, 1.1 - i * 0.2), C(0.4, 0.8 + i * 0.28, 0), STEEL, M.Metal)
	end
	part(m, "Led", V(0.1, 0.1, 0.94), C(-0.35, 0.1, 0), rgb(90, 200, 90), M.Neon)
end)
item("Fuse", function(m)
	can(m, "Glass", 0.24, 0.9, 0, rgb(196, 190, 166), M.Glass)
	can(m, "CapA", 0.28, 0.3, 0.5, rgb(176, 120, 64), M.Metal)
	can(m, "CapB", 0.28, 0.3, -0.5, rgb(176, 120, 64), M.Metal)
	part(m, "BladeA", V(0.3, 0.3, 0.07), C(0, 0.75, 0), rgb(176, 120, 64), M.Metal)
	part(m, "BladeB", V(0.3, 0.3, 0.07), C(0, -0.75, 0), rgb(176, 120, 64), M.Metal)
end)

------------------------------------------------------------------ weapons (pivot = grip, -Z = business end)
local weapons = folder(RS, "WeaponModels")
local function weapon(name, build)
	local model = Instance.new("Model")
	model.Name = name
	build(model)
	model.PrimaryPart = model:GetChildren()[1]
	model.PrimaryPart.PivotOffset = model.PrimaryPart.CFrame:Inverse()
	model.Parent = weapons
	local pickup = model:Clone() -- lies on its side as a pickup
	pickup.PrimaryPart.PivotOffset = C()
	pickup.Parent = items
	for _, d in pickup:GetDescendants() do
		if d:IsA("Attachment") then d:Destroy() end
	end
	local cf = pickup:GetBoundingBox()
	pickup.PrimaryPart = nil
	pickup.WorldPivot = C(cf.Position) * A(0, 0, rad(-90))
	pickup:PivotTo(C())
end
local function muzzle(model, z, y)
	local a = Instance.new("Attachment")
	a.Name = "Muzzle"
	a.Parent = model:GetChildren()[1]
	a.WorldPosition = V(0, y, z)
end
local RUST, WOOD, GUN = rgb(112, 82, 64), rgb(122, 84, 50), rgb(40, 42, 45)

weapon("Pipe", function(m)
	part(m, "Shaft", V(3.4, 0.24, 0.24), C(0, 0, -1.3) * FWD, RUST, M.CorrodedMetal, "Cyl")
	part(m, "Elbow", V(0.5, 0.36, 0.36), C(0, 0, -2.95) * FWD, rgb(96, 76, 64), M.CorrodedMetal, "Cyl")
	part(m, "Tee", V(0.7, 0.28, 0.28), C(0, 0.25, -2.95) * UP, rgb(96, 76, 64), M.CorrodedMetal, "Cyl")
	part(m, "Wrap", V(0.9, 0.3, 0.3), C(0, 0, 0) * FWD, rgb(50, 46, 42), M.Fabric, "Cyl")
end)
weapon("Bat", function(m)
	part(m, "Handle", V(1.5, 0.2, 0.2), C(0, 0, -0.2) * FWD, WOOD, M.Wood, "Cyl")
	part(m, "Mid", V(0.9, 0.28, 0.28), C(0, 0, -1.3) * FWD, WOOD, M.Wood, "Cyl")
	part(m, "Barrel", V(1.6, 0.4, 0.4), C(0, 0, -2.4) * FWD, WOOD, M.Wood, "Cyl")
	part(m, "Knob", V(0.14, 0.34, 0.34), C(0, 0, 0.55) * FWD, WOOD, M.Wood, "Cyl")
	part(m, "Tape", V(0.8, 0.23, 0.23), C(0, 0, 0) * FWD, rgb(60, 54, 48), M.Fabric, "Cyl")
	part(m, "Stain", V(0.5, 0.41, 0.41), C(0, 0, -2.8) * FWD, rgb(74, 26, 20), M.Wood, "Cyl")
	for i = 0, 5 do
		part(m, "Nail" .. i, V(0.9, 0.05, 0.05), C(0, 0, -2 - i * 0.2) * A(0, 0, i * 1.1), STEEL, M.Metal)
	end
end)
weapon("Machete", function(m)
	part(m, "Blade", V(0.07, 0.42, 2.3), C(0, 0.03, -1.65), rgb(140, 142, 144), M.Metal)
	part(m, "Edge", V(0.03, 0.12, 2.25), C(0, -0.22, -1.63), rgb(196, 198, 200), M.Metal)
	part(m, "Tip", V(0.07, 0.42, 0.5), C(0, 0.03, -3.05), rgb(140, 142, 144), M.Metal, "Wedge")
	part(m, "Guard", V(0.16, 0.56, 0.1), C(0, 0, -0.48), GUN, M.Metal)
	part(m, "Grip", V(0.2, 0.3, 1), C(0, 0, 0.05), rgb(46, 38, 32), M.Wood)
	part(m, "Stain", V(0.075, 0.3, 0.9), C(0, -0.03, -2.3), rgb(84, 28, 22), M.Metal)
end)
weapon("Pistol", function(m)
	part(m, "Slide", V(0.24, 0.3, 1.45), C(0, 0.42, -0.45), GUN, M.Metal)
	part(m, "Frame", V(0.22, 0.16, 1.25), C(0, 0.22, -0.4), rgb(30, 31, 33), M.Metal)
	part(m, "Grip", V(0.24, 0.8, 0.42), C(0, -0.2, 0.08) * A(rad(-12), 0, 0), rgb(36, 33, 31))
	part(m, "Guard", V(0.08, 0.06, 0.4), C(0, -0.06, -0.35), rgb(30, 31, 33), M.Metal)
	part(m, "GuardF", V(0.08, 0.24, 0.06), C(0, 0.05, -0.55), rgb(30, 31, 33), M.Metal)
	part(m, "Barrel", V(0.16, 0.14, 0.14), C(0, 0.44, -1.2) * FWD, STEEL, M.Metal, "Cyl")
	part(m, "Port", V(0.25, 0.14, 0.34), C(0.01, 0.48, -0.35), rgb(92, 94, 97), M.Metal)
	part(m, "Sight", V(0.06, 0.08, 0.08), C(0, 0.6, -1.08), DARK)
	part(m, "RearSight", V(0.18, 0.08, 0.08), C(0, 0.6, 0.18), DARK)
	muzzle(m, -1.32, 0.44)
end)
weapon("Shotgun", function(m)
	part(m, "Receiver", V(0.3, 0.42, 1.25), C(0, 0.25, -0.5), GUN, M.Metal)
	part(m, "Barrel", V(3, 0.2, 0.2), C(0, 0.36, -2.5) * FWD, rgb(46, 48, 52), M.Metal, "Cyl")
	part(m, "Tube", V(2.4, 0.19, 0.19), C(0, 0.13, -2.2) * FWD, rgb(38, 40, 43), M.Metal, "Cyl")
	part(m, "Pump", V(0.95, 0.34, 0.34), C(0, 0.13, -2) * FWD, WOOD, M.Wood, "Cyl")
	part(m, "Grip", V(0.24, 0.62, 0.36), C(0, -0.14, 0.12) * A(rad(-28), 0, 0), WOOD, M.Wood)
	part(m, "Stock", V(0.26, 0.5, 1.5), C(0, 0.02, 0.95) * A(rad(7), 0, 0), WOOD, M.Wood)
	part(m, "Butt", V(0.28, 0.56, 0.12), C(0, -0.07, 1.72) * A(rad(7), 0, 0), DARK)
	part(m, "Port", V(0.31, 0.16, 0.5), C(0.01, 0.34, -0.5), rgb(96, 98, 102), M.Metal)
	part(m, "Guard", V(0.08, 0.06, 0.5), C(0, -0.1, -0.25), DARK, M.Metal)
	part(m, "Bead", V(0.07, 0.07, 0.07), C(0, 0.49, -3.9), rgb(196, 160, 80), M.Metal)
	muzzle(m, -4.05, 0.36)
end)

------------------------------------------------------------------ helicopter (pivot 9 studs above its skids)
do
	local old = RS:FindFirstChild("RescueHelicopter")
	if old then old:Destroy() end
	local m = Instance.new("Model")
	m.Name = "RescueHelicopter"
	local OLIVE, GLASS = rgb(74, 80, 62), rgb(40, 56, 62)
	local function p(name, size, cf, color, material, class)
		return part(m, name, size, cf * C(0, 0, 0), color, material, class)
	end
	local hull = p("Hull", V(8, 7, 13), C(0, -3, 0), OLIVE, M.Metal)
	p("Belly", V(7, 1.4, 12), C(0, -7, 0), rgb(60, 65, 50), M.Metal)
	p("NoseLow", V(8, 3, 5), C(0, -5, -9), OLIVE, M.Metal)
	local wind = p("Windshield", V(7.6, 4, 5), C(0, -1.5, -9), GLASS, M.Glass, "Wedge")
	wind.Transparency = 0.15
	p("DoorL", V(0.3, 5, 6), C(-4.05, -3, 0.5), rgb(22, 24, 22))
	p("DoorR", V(0.3, 5, 6), C(4.05, -3, 0.5), rgb(22, 24, 22))
	p("StripeL", V(0.32, 0.8, 12.6), C(-4.02, 0, 0), rgb(196, 150, 50))
	p("StripeR", V(0.32, 0.8, 12.6), C(4.02, 0, 0), rgb(196, 150, 50))
	p("Engine", V(5, 2.4, 9), C(0, 1.4, 1), rgb(62, 67, 53), M.Metal)
	p("Rear", V(7.8, 6.4, 6), C(0, -2.9, 9.4) * A(0, rad(180), 0) * A(0, 0, 0), OLIVE, M.Metal, "Wedge")
	p("Boom", V(16, 2.4, 2.4), C(0, -0.4, 17) * FWD, OLIVE, M.Metal, "Cyl")
	p("Fin", V(0.6, 7, 3.4), C(0, 2.6, 25), OLIVE, M.Metal)
	p("Stab", V(8, 0.4, 2), C(0, 0, 23), OLIVE, M.Metal)
	p("TailHub", V(0.8, 0.8, 0.8), C(0.7, 4, 25.2), DARK, M.Metal)
	p("TailBladeA", V(0.15, 5.6, 0.5), C(1, 4, 25.2), DARK, M.Metal)
	p("TailBladeB", V(0.15, 0.5, 5.6), C(1, 4, 25.2), DARK, M.Metal)
	p("Mast", V(1.6, 0.9, 0.9), C(0, 3.2, 0) * UP, DARK, M.Metal, "Cyl")
	for _, x in { -3.4, 3.4 } do
		p("Skid", V(15, 0.5, 0.5), C(x, -8.75, -1) * FWD, DARK, M.Metal, "Cyl")
		for _, z in { -4.5, 3 } do
			p("Strut", V(0.35, 2, 0.35), C(x * 0.95, -7.9, z), DARK, M.Metal)
		end
	end
	local rotor = p("Rotor", V(40, 0.16, 1.3), C(0, 4.1, 0), rgb(28, 29, 30), M.Metal)
	local cross = p("Cross", V(1.3, 0.16, 40), C(0, 4.1, 0), rgb(28, 29, 30), M.Metal)
	cross.Anchored, cross.Massless = false, true
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = rotor, cross, cross
	local beam = Instance.new("SpotLight")
	beam.Face, beam.Angle, beam.Range, beam.Brightness, beam.Color = Enum.NormalId.Bottom, 70, 60, 8, rgb(255, 244, 214)
	beam.Parent = hull
	local red = p("Beacon", V(0.6, 0.6, 0.6), C(0, 6.3, 25.6), rgb(255, 60, 40), M.Neon, "Ball")
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = rgb(255, 60, 40), 30, 4
	glow.Parent = red
	m.PrimaryPart = hull
	hull.PivotOffset = hull.CFrame:Inverse()
	m.Parent = RS
end

------------------------------------------------------------------ zombies
local source = SS.Packs.ZombieRthro
local zombies = folder(SS, "Zombies")
local SKIN = { Head = "skin", UpperTorso = "shirt", LowerTorso = "pants", RightUpperArm = "sleeve", LeftUpperArm = "sleeve", RightLowerArm = "skin", LeftLowerArm = "skin", RightHand = "skin", LeftHand = "skin",
	RightUpperLeg = "pants", LeftUpperLeg = "pants", RightLowerLeg = "pants", LeftLowerLeg = "pants", RightFoot = "shoe", LeftFoot = "shoe" }

local function attach(model, limb, name, size, offset, color, material, class)
	local host = model[limb]
	local p = part(model, name, size, host.CFrame * offset, color, material, class)
	p.Anchored, p.Massless, p.CanQuery = false, true, false
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = host, p, p
	return p
end

local function zombie(kind, name, look, scale, extras)
	local parent = zombies:FindFirstChild(kind) or folder(zombies, kind)
	local m = source:Clone()
	m.Name = name
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("Animation") or d:IsA("ValueBase") and not d:IsDescendantOf(m.Humanoid) and d.Name ~= "OriginalSize" and d.Name ~= "OriginalPosition" then
			d:Destroy()
		end
	end
	for _, c in m:GetChildren() do
		if c:IsA("Folder") or c:IsA("Configuration") then c:Destroy() end
	end
	local h = m:FindFirstChildOfClass("Humanoid")
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	if not h:FindFirstChildOfClass("Animator") then Instance.new("Animator").Parent = h end
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored = false
			if p.Name ~= "HumanoidRootPart" then p.CastShadow = true end
			if look and SKIN[p.Name] and p:IsA("MeshPart") then
				local slot = SKIN[p.Name]
				p.TextureID = ""
				p.Color = look[slot] or look.skin
				p.Material = if slot == "skin" then M.Slate elseif slot == "shoe" then M.Leather else M.Fabric
				for _, s in p:GetChildren() do
					if s:IsA("SurfaceAppearance") or s:IsA("Decal") then s:Destroy() end
				end
			end
		end
	end
	if extras then extras(m) end
	if scale ~= 1 then
		local hip = h.HipHeight
		m:ScaleTo(scale)
		if math.abs(h.HipHeight - hip) < 0.01 then h.HipHeight = hip * scale end
	end
	m:SetAttribute("BodyScale", scale)
	m.PrimaryPart = m.HumanoidRootPart
	m:PivotTo(C(0, 200, 0))
	m.Parent = parent
	return m
end
local function head(m) return m.Head.Size end
local function wounds(m)
	attach(m, "UpperTorso", "Wound", V(0.7, 0.5, 0.2), C(0.3, -0.1, -m.UpperTorso.Size.Z / 2), rgb(74, 14, 12), M.Slate)
end

zombie("Walker", "Classic", nil, 1)
zombie("Walker", "Worker", { skin = rgb(112, 120, 96), shirt = rgb(176, 104, 40), sleeve = rgb(150, 92, 40), pants = rgb(50, 54, 62), shoe = rgb(40, 32, 26) }, 1.03, function(m)
	wounds(m)
	local s = m.UpperTorso.Size
	attach(m, "UpperTorso", "Stripe", V(s.X * 0.96, 0.16, s.Z * 1.06), C(0, 0.1, 0), rgb(200, 196, 150), M.Fabric)
end)
zombie("Walker", "Nurse", { skin = rgb(126, 128, 112), shirt = rgb(116, 142, 146), sleeve = rgb(116, 142, 146), pants = rgb(104, 130, 136), shoe = rgb(190, 188, 180) }, 0.97, function(m)
	wounds(m)
	local s = m.UpperTorso.Size
	attach(m, "UpperTorso", "Blood", V(s.X * 0.7, s.Y * 0.5, 0.06), C(-0.1, -0.1, -s.Z / 2), rgb(92, 20, 18), M.Fabric)
end)
zombie("Walker", "Clerk", { skin = rgb(104, 112, 92), shirt = rgb(150, 146, 134), sleeve = rgb(150, 146, 134), pants = rgb(58, 50, 44), shoe = rgb(28, 24, 22) }, 1, function(m)
	wounds(m)
	local s = m.UpperTorso.Size
	attach(m, "UpperTorso", "Tie", V(0.22, 0.95, 0.08), C(0, -0.05, -s.Z / 2 - 0.02), rgb(96, 28, 30), M.Fabric)
end)
zombie("Runner", "Hoodie", { skin = rgb(128, 118, 104), shirt = rgb(52, 58, 66), sleeve = rgb(52, 58, 66), pants = rgb(70, 78, 92), shoe = rgb(160, 156, 148) }, 0.96, function(m)
	wounds(m)
	local s = head(m)
	attach(m, "Head", "Hood", V(s.X * 1.12, s.Y * 0.95, s.Z * 0.75), C(0, 0.1, s.Z * 0.22), rgb(46, 51, 59), M.Fabric)
end)
zombie("Runner", "Tracksuit", { skin = rgb(120, 110, 96), shirt = rgb(112, 38, 36), sleeve = rgb(112, 38, 36), pants = rgb(36, 36, 40), shoe = rgb(190, 186, 176) }, 0.95, wounds)
zombie("Brute", "Riot", { skin = rgb(98, 102, 84), shirt = rgb(38, 42, 48), sleeve = rgb(38, 42, 48), pants = rgb(36, 39, 44), shoe = rgb(22, 22, 22) }, 1.32, function(m)
	local s, t = head(m), m.UpperTorso.Size
	attach(m, "UpperTorso", "Vest", V(t.X * 1.12, t.Y * 0.95, t.Z * 1.35), C(), rgb(30, 33, 37), M.Fabric)
	attach(m, "UpperTorso", "Plate", V(t.X * 0.8, t.Y * 0.5, 0.15), C(0, 0.1, -t.Z * 0.7), rgb(24, 26, 29), M.Metal)
	attach(m, "Head", "Helmet", V(s.X * 1.3, s.Y * 0.8, s.Z * 1.3), C(0, s.Y * 0.28, 0.03), rgb(30, 33, 38), M.SmoothPlastic, "Ball")
	attach(m, "RightLowerLeg", "Guard", V(0.8, 1, 0.3), C(0, 0, -0.45), rgb(24, 26, 29))
	attach(m, "LeftLowerLeg", "Guard", V(0.8, 1, 0.3), C(0, 0, -0.45), rgb(24, 26, 29))
end)
zombie("Brute", "Butcher", { skin = rgb(116, 104, 90), shirt = rgb(150, 144, 130), sleeve = rgb(116, 104, 90), pants = rgb(54, 48, 44), shoe = rgb(26, 24, 22) }, 1.3, function(m)
	local t = m.UpperTorso.Size
	attach(m, "UpperTorso", "Belly", V(t.X * 1.05, t.Y * 1.05, t.Z * 1.5), C(0, -0.25, -0.1), rgb(146, 138, 122), M.Fabric, "Ball")
	attach(m, "UpperTorso", "Apron", V(t.X * 0.8, t.Y * 1.5, 0.08), C(0, -0.5, -t.Z * 0.86), rgb(104, 34, 28), M.Fabric)
end)
-- Listeners are bone-white, eyeless and bare: readable from afar as "crouch now"
zombie("Listener", "Pale", { skin = rgb(206, 202, 192), shirt = rgb(198, 192, 180), sleeve = rgb(206, 202, 192), pants = rgb(86, 82, 76), shoe = rgb(196, 190, 180) }, 1.05, function(m)
	local s = head(m)
	attach(m, "Head", "Blindfold", V(s.X * 1.03, s.Y * 0.24, s.Z * 1.03), C(0, s.Y * 0.12, 0), rgb(58, 16, 14), M.Fabric)
	attach(m, "Head", "Maw", V(s.X * 0.42, s.Y * 0.2, 0.1), C(0, -s.Y * 0.26, -s.Z * 0.49), rgb(40, 8, 8), M.Slate)
end)

local n = 0
for _, d in { items, weapons, zombies } do n += #d:GetDescendants() end
print("models ok", #items:GetChildren(), #weapons:GetChildren(), n)
