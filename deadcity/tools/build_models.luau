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

weapon("ChairLeg", function(m)
	part(m, "Leg", V(2.5, 0.26, 0.26), C(0, 0, -0.85) * FWD, rgb(112, 76, 46), M.Wood, "Cyl")
	part(m, "Ring", V(0.22, 0.38, 0.38), C(0, 0, -0.5) * FWD, rgb(96, 64, 40), M.Wood, "Cyl")
	part(m, "Ring2", V(0.14, 0.34, 0.34), C(0, 0, -0.9) * FWD, rgb(96, 64, 40), M.Wood, "Cyl")
	part(m, "Block", V(0.44, 0.44, 0.5), C(0, 0, -2.1), rgb(120, 84, 52), M.Wood)
	part(m, "Splinter", V(0.1, 0.12, 0.6), C(0.1, 0.08, -2.5) * A(0.16, 0.12, 0), rgb(186, 150, 104), M.Wood)
	part(m, "Splinter2", V(0.08, 0.1, 0.45), C(-0.12, -0.04, -2.45) * A(-0.1, -0.2, 0), rgb(180, 142, 98), M.Wood)
	part(m, "Screw", V(0.05, 0.05, 0.9), C(0, 0.1, -2.1) * A(0, 1.57, 0), STEEL, M.Metal)
end)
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
	part(m, "Stain", V(0.5, 0.41, 0.41), C(0, 0, -2.8) * FWD, rgb(52, 46, 36), M.Wood, "Cyl")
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
	part(m, "Stain", V(0.075, 0.3, 0.9), C(0, -0.03, -2.3), rgb(104, 78, 54), M.Metal)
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
	glow.Color, glow.Range, glow.Brightness = rgb(255, 60, 40), 18, 1
	glow.Parent = red
	m.PrimaryPart = hull
	hull.PivotOffset = hull.CFrame:Inverse()
	m.Parent = RS
end

------------------------------------------------------------------ zombies
-- Classic block bodies (Roblox's own default rig) dressed entirely with parts: no image, nothing to upload.
-- Each one must be recognisable by its silhouette alone, so every look has something on the head or the back.
local zombies = folder(SS, "Zombies")
local DEAD = { rgb(104, 148, 78), rgb(88, 130, 74), rgb(118, 148, 82), rgb(80, 118, 78), rgb(104, 134, 88) }
local INK, TOOTH, GRIME, RUST = rgb(16, 15, 14), rgb(196, 184, 142), rgb(58, 48, 38), rgb(74, 30, 24)
local ARMS, LEGS = { "RightUpperArm", "LeftUpperArm", "RightLowerArm", "LeftLowerArm" }, { "RightUpperLeg", "LeftUpperLeg", "RightLowerLeg", "LeftLowerLeg" }

-- the weave swallows light: dye stronger than the colour wanted
local function dyed(color, material)
	return if material == M.Fabric then Color3.new(math.min(1, color.R * 1.5), math.min(1, color.G * 1.5), math.min(1, color.B * 1.5)) else color
end
local BLOCK = {}
do
	local plain = game:GetService("Players"):CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	for _, d in plain:GetChildren() do if d:IsA("BasePart") then BLOCK[d.Name] = d.Size end end
	plain:Destroy()
end
-- Roblox's own realistic bodies (free, public meshes)
local MAN = { Torso = 86500008, RightArm = 86500036, LeftArm = 86500054, LeftLeg = 86500064, RightLeg = 86500078 }
local WOMAN = { Torso = 86499666, RightArm = 86499698, LeftArm = 86499716, LeftLeg = 86499753, RightLeg = 86499793 }
local function human(shape, thick)
	local d = Instance.new("HumanoidDescription")
	for k, id in shape do d[k] = id end
	d.BodyTypeScale, d.ProportionScale, d.HeightScale, d.WidthScale, d.DepthScale, d.HeadScale = 0.35, 0, 1.03, thick or 0.95, thick or 0.95, 0.98
	return d
end
local function attach(model, limb, name, size, offset, color, material, class)
	local host = model[limb]
	local round = class == "Oval"
	-- pieces were drawn on the blocky default body: shrink and move them with the limb they sit on
	local was = BLOCK[limb]
	if was then
		local k = V(host.Size.X / was.X, host.Size.Y / was.Y, host.Size.Z / was.Z)
		size = size * k
		offset = C(offset.Position * k) * offset.Rotation
	end
	local p = part(model, name, size, host.CFrame * offset, dyed(color, material), material or M.SmoothPlastic, if round then nil else class)
	if round then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Anchored, p.Massless, p.CanQuery, p.CanCollide, p.CanTouch = false, true, false, false, false
	p.CastShadow = size.X * size.Y * size.Z > 0.2
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = host, p, p
	return p
end

local R = math.rad
local UP = A(0, 0, R(90)) -- cylinders stand up

-- Faces are carved, not printed: dark hollows, loose teeth, one eye that no longer agrees with the other.
local function face(m, style, skin)
	local z = -0.5
	local shade = skin:Lerp(INK, 0.45)
	local function eye(x, y, w, h, tilt, lit)
		attach(m, "Head", "Socket", V(w * 1.5, h * 1.4, 0.16), C(x, y, z - 0.005) * A(0, 0, R(tilt)), shade, nil, "Oval")
		attach(m, "Head", "Eye", V(w, h, 0.18), C(x, y, z - 0.03) * A(0, 0, R(tilt)), INK, nil, "Oval")
		if lit then
			attach(m, "Head", "Pupil", V(0.055, 0.055, 0.06), C(x + 0.01, y - 0.01, z - 0.11), rgb(226, 214, 150), M.Neon, "Oval")
		end
	end
	local function mouth(y, w, h, tilt, teeth)
		attach(m, "Head", "Mouth", V(w, h, 0.18), C(0.02, y, z - 0.01) * A(0, 0, R(tilt)), INK, nil, "Oval")
		for i, t in teeth do
			attach(m, "Head", "Tooth", V(0.075, math.abs(t[2]), 0.05), C(0.02, y, z - 0.085) * A(0, 0, R(tilt)) * C(t[1], if t[2] > 0 then h * 0.36 else -h * 0.36, 0) * A(0, 0, R(i * 17 % 24 - 12)), TOOTH)
		end
	end
	if style == "stare" then
		eye(-0.23, 0.14, 0.15, 0.25, 6, true)
		eye(0.24, 0.1, 0.2, 0.2, -8, false)
		mouth(-0.27, 0.44, 0.2, -7, { { -0.11, 0.09 }, { 0.08, 0.07 }, { 0.02, -0.08 } })
		attach(m, "Head", "Drool", V(0.05, 0.2, 0.05), C(0.16, -0.43, z + 0.005), RUST)
	elseif style == "scream" then
		eye(-0.24, 0.2, 0.19, 0.16, 20, true)
		eye(0.24, 0.2, 0.19, 0.16, -20, true)
		mouth(-0.22, 0.36, 0.42, 3, { { -0.09, 0.1 }, { 0.03, 0.08 }, { 0.1, 0.11 }, { -0.04, -0.1 }, { 0.08, -0.08 } })
	elseif style == "scar" then
		eye(-0.23, 0.14, 0.17, 0.2, 0, true)
		attach(m, "Head", "Scar", V(0.07, 0.5, 0.12), C(0.25, 0.14, z + 0.02) * A(0, 0, R(24)), RUST)
		for i = -1, 1 do
			attach(m, "Head", "Stitch", V(0.24, 0.035, 0.1), C(0.25 - i * 0.07, 0.14 + i * 0.15, z - 0.01) * A(0, 0, R(18)), INK)
		end
		mouth(-0.27, 0.5, 0.13, 9, { { -0.14, 0.08 }, { -0.03, 0.06 }, { 0.12, 0.07 } })
	elseif style == "rage" then
		eye(-0.23, 0.1, 0.17, 0.15, 0, true)
		eye(0.23, 0.1, 0.17, 0.15, 0, true)
		attach(m, "Head", "Brow", V(0.34, 0.08, 0.16), C(-0.22, 0.24, z + 0.01) * A(0, 0, R(-20)), shade)
		attach(m, "Head", "Brow", V(0.34, 0.08, 0.16), C(0.22, 0.24, z + 0.01) * A(0, 0, R(20)), shade)
		mouth(-0.25, 0.52, 0.26, 0, { { -0.17, 0.1 }, { -0.06, 0.08 }, { 0.06, 0.1 }, { 0.17, 0.08 }, { -0.11, -0.09 }, { 0.1, -0.1 } })
	elseif style == "alive" then -- survivors: open eyes, level mouth
		for _, x in { -0.22, 0.22 } do
			attach(m, "Head", "White", V(0.2, 0.15, 0.1), C(x, 0.1, z - 0.01), rgb(214, 208, 196), nil, "Oval")
			attach(m, "Head", "Iris", V(0.09, 0.12, 0.08), C(x, 0.09, z - 0.05), rgb(44, 32, 26), nil, "Oval")
			attach(m, "Head", "Brow", V(0.26, 0.05, 0.08), C(x, 0.24, z - 0.01) * A(0, 0, R(x * 20)), skin:Lerp(INK, 0.7))
		end
		attach(m, "Head", "Nose", V(0.12, 0.2, 0.14), C(0, -0.05, z - 0.03), skin:Lerp(INK, 0.12))
		attach(m, "Head", "Lips", V(0.3, 0.05, 0.05), C(0, -0.28, z), skin:Lerp(rgb(110, 50, 44), 0.55))
	elseif style == "blind" then
		mouth(-0.2, 0.6, 0.34, 0, { { -0.2, 0.13 }, { -0.1, 0.1 }, { 0.01, 0.14 }, { 0.11, 0.1 }, { 0.2, 0.13 }, { -0.13, -0.12 }, { 0.05, -0.13 }, { 0.17, -0.1 } })
	end
end

-- A hole in the cloth: dark frayed edge, dead skin behind it. Sits on the front (1) or back (-1) of a limb.
local function tear(m, limb, x, y, w, h, turn, skin, side)
	local d = m[limb].Size.Z / 2
	local at = C(x, y, -(side or 1) * d) * A(0, 0, R(turn))
	attach(m, limb, "Fray", V(w * 1.25, h * 1.3, 0.03), at, GRIME)
	attach(m, limb, "Skin", V(w, h, 0.05), at * A(0, 0, R(9)), skin)
end
local function panel(m, limb, name, x, y, w, h, color, lift, turn)
	return attach(m, limb, name, V(w, h, 0.06 + (lift or 0)), C(x, y, -m[limb].Size.Z / 2) * A(0, 0, R(turn or 0)), color, M.Fabric)
end
local function cap(m, color, brim)
	attach(m, "Head", "Cap", V(1.24, 0.34, 1.24), C(0, 0.48, 0), color, M.Fabric)
	attach(m, "Head", "Crown", V(1.1, 0.16, 1.1), C(0, 0.72, 0), color, M.Fabric)
	attach(m, "Head", "Visor", V(1.06, 0.07, 0.62), C(0.06, 0.36, -0.82) * A(R(-10), R(8), 0), brim or color, M.Fabric)
end
local function belt(m, color, buckle)
	attach(m, "LowerTorso", "Belt", V(2.04, 0.17, 1.06), C(0, 0.13, 0), color)
	if buckle then
		attach(m, "LowerTorso", "Buckle", V(0.26, 0.2, 0.08), C(0, 0.13, -0.53), buckle, M.Metal)
	end
end

-- Moves the joints of a rig to where the realistic mesh has its shoulders, knees and so on. Returns the hip height.
local ORDER = { "Root", "Waist", "Neck", "LeftShoulder", "LeftElbow", "LeftWrist", "RightShoulder", "RightElbow", "RightWrist", "LeftHip", "LeftKnee", "LeftAnkle", "RightHip", "RightKnee", "RightAnkle" }
local function fit(m, body)
	local look = RS.Bodies["Look_" .. body]
	local rest = RS.Bodies["Mesh_" .. look:GetAttribute("Mesh")]
	local motors = {}
	for _, d in m:GetDescendants() do if d:IsA("Motor6D") then motors[d.Name] = d end end
	local root = m.HumanoidRootPart
	local hip = rest:GetAttribute("Root")
	local ground = root.Position - V(0, hip.Y + 1, 0) - V(hip.X, 0, hip.Z)
	local frames = { [root] = root.CFrame }
	for _, name in ORDER do
		local j = motors[name]
		local at = ground + rest:GetAttribute(name)
		j.C0 = C(frames[j.Part0]:PointToObjectSpace(at))
		j.C1 = C(j.C1.Position)
		frames[j.Part1] = frames[j.Part0] * j.C0 * j.C1:Inverse()
	end
	for part, cf in frames do part.CFrame = cf end
	m:SetAttribute("Body", body)
	return hip.Y
end

local made = 0
-- look: skin, shirt, sleeve (upper arm), cuff (lower arm), pants, shin, shoe. Missing colours show skin.
local function zombie(kind, name, scale, style, look, extras)
	local parent = zombies:FindFirstChild(kind) or folder(zombies, kind)
	made += 1
	local m = game:GetService("Players"):CreateHumanoidModelFromDescription(human(if look.woman then WOMAN else MAN, look.thick), Enum.HumanoidRigType.R15)
	m.Name = name
	local hips = m.HumanoidRootPart.Position.Y - m.HumanoidRootPart.Size.Y / 2 - (m.LeftFoot.Position.Y - m.LeftFoot.Size.Y / 2)
	local skin = look.skin or DEAD[made % #DEAD + 1]
	for _, d in m:GetDescendants() do
		-- one rigid assembly with plain motors: newer default rigs simulate every limb, far too dear for a horde
		if d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			local j = Instance.new("Motor6D")
			j.Name, j.Part0, j.Part1, j.C0, j.C1 = d.Name, d.Attachment0.Parent, d.Attachment1.Parent, d.Attachment0.CFrame, d.Attachment1.CFrame
			j.Parent = j.Part1
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Decal") or d:IsA("SurfaceAppearance") or d:IsA("BodyColors") or d:IsA("Sound") or d:IsA("Constraint") or d:IsA("NoCollisionConstraint") or d:IsA("WrapTarget") or d:IsA("ValueBase") then d:Destroy() end
	end
	m.Head.TextureID = ""
	local joints = 0
	for _, d in m:GetDescendants() do if d:IsA("Motor6D") then joints += 1 end end
	assert(joints == 15, "zombie rig has " .. joints .. " joints")
	local function dye(limbs, color)
		for _, n in limbs do
			m[n].Color, m[n].Material = if color then dyed(color, M.Fabric) else skin, if color then M.Fabric else M.SmoothPlastic
		end
	end
	dye({ "Head", "RightHand", "LeftHand" })
	dye({ "UpperTorso" }, look.shirt)
	dye({ "LowerTorso", "RightUpperLeg", "LeftUpperLeg" }, look.pants)
	dye({ "RightUpperArm", "LeftUpperArm" }, look.sleeve)
	dye({ "RightLowerArm", "LeftLowerArm" }, look.cuff)
	dye({ "RightLowerLeg", "LeftLowerLeg" }, look.shin)
	dye({ "RightFoot", "LeftFoot" }, look.shoe)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored, p.CastShadow = false, p.Name ~= "HumanoidRootPart"
		end
	end
	m:PivotTo(C(0, 200, 0))
	if look.body then
		hips = fit(m, look.body)
	else
		face(m, style, skin)
		extras(m, skin)
	end
	local h = m:FindFirstChildOfClass("Humanoid")
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	h.HipHeight = hips
	if not h:FindFirstChildOfClass("Animator") then Instance.new("Animator").Parent = h end
	if scale ~= 1 then
		m:ScaleTo(scale)
		h.HipHeight = hips * scale
	end
	m:SetAttribute("BodyScale", if look.body == "brute" then 1.3 else scale)
	m.PrimaryPart = m.HumanoidRootPart
	m:PivotTo(C(0, 200, 0))
	m.Parent = parent
	return m
end

local JEANS, BLACK, BOOT, CREAM = rgb(52, 62, 78), rgb(34, 33, 36), rgb(48, 36, 28), rgb(168, 158, 134)

zombie("Walker", "Neighbor", 1, "stare", { body = "neighbor", shirt = rgb(112, 44, 38), sleeve = rgb(112, 44, 38), pants = JEANS, shin = JEANS, shoe = BOOT }, function(m, skin)
	panel(m, "UpperTorso", "Vest", 0, 0, 0.74, 1.66, CREAM)
	for _, x in { -0.66, 0.66 } do panel(m, "UpperTorso", "Plaid", x, 0, 0.1, 1.68, rgb(58, 26, 26)) end
	for _, y in { -0.45, 0.1, 0.6 } do attach(m, "UpperTorso", "Plaid", V(1.97, 0.1, 0.9), C(0, y, 0.08), rgb(58, 26, 26), M.Fabric) end
	tear(m, "UpperTorso", 0.12, -0.35, 0.3, 0.34, 20, skin)
	tear(m, "RightUpperLeg", 0.1, -0.3, 0.44, 0.24, -8, skin)
	attach(m, "Head", "Hair", V(1.2, 0.24, 1.2), C(0, 0.56, 0.04), rgb(50, 38, 28), M.Fabric)
	attach(m, "Head", "Hair", V(1.2, 0.56, 0.3), C(0, 0.24, 0.5), rgb(50, 38, 28), M.Fabric)
	attach(m, "Head", "Tuft", V(0.5, 0.2, 0.4), C(-0.2, 0.7, -0.3) * A(0, R(20), R(12)), rgb(50, 38, 28), M.Fabric)
end)
zombie("Walker", "Mechanic", 1, "scar", { body = "mechanic", shirt = rgb(132, 124, 108), sleeve = rgb(132, 124, 108), pants = rgb(44, 58, 84), shin = rgb(44, 58, 84), shoe = BOOT }, function(m, skin)
	local denim = rgb(44, 58, 84)
	panel(m, "UpperTorso", "Bib", 0, -0.3, 1.2, 1.1, denim, 0.04)
	panel(m, "UpperTorso", "Pocket", 0.05, -0.2, 0.56, 0.42, rgb(34, 46, 68), 0.1)
	for _, x in { -0.5, 0.5 } do
		panel(m, "UpperTorso", "Strap", x, 0.5, 0.22, 0.72, denim, 0.04)
		attach(m, "UpperTorso", "Strap", V(0.22, 1.7, 0.08), C(x, 0, 0.5) * A(0, 0, R(x * 20)), denim, M.Fabric)
		attach(m, "UpperTorso", "Buckle", V(0.14, 0.14, 0.05), C(x, 0.2, -0.56), rgb(150, 142, 120), M.Metal)
	end
	tear(m, "LeftUpperLeg", -0.1, -0.35, 0.4, 0.3, 14, skin)
	panel(m, "RightUpperLeg", "Grease", 0.1, 0.1, 0.5, 0.4, rgb(24, 26, 30), 0, 24)
	cap(m, rgb(128, 46, 36), rgb(60, 26, 24))
end)
zombie("Walker", "Executive", 1, "stare", { body = "executive", shirt = BLACK, sleeve = BLACK, cuff = BLACK, pants = BLACK, shin = BLACK, shoe = rgb(20, 18, 18) }, function(m, skin)
	panel(m, "UpperTorso", "Shirt", 0, 0.2, 0.62, 1.28, CREAM)
	panel(m, "UpperTorso", "Tie", 0.05, 0.05, 0.2, 1.1, rgb(120, 32, 30), 0.06, 7)
	for _, s in { -1, 1 } do panel(m, "UpperTorso", "Lapel", s * 0.42, 0.28, 0.24, 1.1, rgb(52, 50, 54), 0.06, s * 14) end
	attach(m, "Head", "Hair", V(1.22, 0.36, 1.0), C(0, 0.06, 0.16), rgb(150, 148, 140), M.Fabric)
	tear(m, "RightUpperArm", 0, 0.1, 0.5, 0.4, 10, skin)
	tear(m, "LeftLowerLeg", 0, -0.1, 0.46, 0.5, -12, skin)
end)
zombie("Walker", "Clerk", 1, "scream", { body = "secretary", shirt = rgb(150, 74, 88), sleeve = rgb(150, 74, 88), pants = rgb(46, 42, 50), shoe = rgb(26, 22, 24) }, function(m, skin)
	local hair = rgb(74, 34, 24)
	attach(m, "LowerTorso", "Skirt", V(2.12, 1.1, 1.16), C(0, -0.35, 0), rgb(46, 42, 50), M.Fabric)
	panel(m, "UpperTorso", "Collar", 0, 0.6, 0.6, 0.44, CREAM)
	panel(m, "UpperTorso", "Badge", 0.5, 0.1, 0.32, 0.42, rgb(190, 184, 164), 0.06, -12)
	attach(m, "Head", "Hair", V(1.3, 0.3, 1.3), C(0, 0.56, 0.03), hair, M.Fabric)
	attach(m, "Head", "Hair", V(1.3, 1.2, 0.34), C(0, 0, 0.52), hair, M.Fabric)
	attach(m, "Head", "Hair", V(0.2, 1.05, 0.9), C(-0.6, 0.06, 0.12), hair, M.Fabric)
	attach(m, "Head", "Hair", V(0.2, 0.7, 0.9), C(0.6, 0.22, 0.12), hair, M.Fabric)
	tear(m, "UpperTorso", -0.4, -0.35, 0.4, 0.3, 16, skin)
end)
zombie("Walker", "RoadWorker", 1.04, "scar", { shirt = rgb(190, 92, 30), sleeve = rgb(96, 90, 78), pants = rgb(70, 62, 50), shin = rgb(70, 62, 50), shoe = BOOT }, function(m, skin)
	local glow = rgb(206, 202, 148)
	for _, y in { -0.3, 0.3 } do attach(m, "UpperTorso", "Stripe", V(2, 0.17, 1.06), C(0, y, 0), glow) end
	for _, x in { -0.62, 0.62 } do panel(m, "UpperTorso", "Stripe", x, 0.1, 0.16, 1.5, glow, 0.05) end
	panel(m, "UpperTorso", "Zip", 0, 0, 0.06, 1.66, INK, 0.08)
	attach(m, "Head", "Helmet", V(1.34, 0.86, 1.4), C(0, 0.42, 0.02), rgb(204, 160, 40), nil, "Oval")
	attach(m, "Head", "Brim", V(1.38, 0.07, 1.62), C(0, 0.36, -0.1), rgb(204, 160, 40))
	tear(m, "RightUpperLeg", 0.05, -0.2, 0.5, 0.36, 12, skin)
end)
zombie("Walker", "Cook", 1, "scream", { body = "cook", shirt = rgb(176, 170, 154), sleeve = rgb(176, 170, 154), cuff = rgb(176, 170, 154), pants = rgb(48, 48, 52), shin = rgb(48, 48, 52), shoe = BLACK }, function(m, skin)
	panel(m, "UpperTorso", "Apron", 0, -0.2, 1.3, 1.3, rgb(118, 112, 98), 0.05)
	attach(m, "LowerTorso", "Apron", V(1.5, 1.3, 0.08), C(0, -0.5, -0.58), rgb(118, 112, 98), M.Fabric)
	panel(m, "UpperTorso", "Stain", 0.1, -0.2, 0.62, 0.5, RUST, 0.09, 24)
	panel(m, "UpperTorso", "Stain", -0.25, -0.5, 0.36, 0.4, GRIME, 0.1, -16)
	attach(m, "Head", "HatBand", V(0.4, 1.2, 1.2), C(0, 0.66, 0) * UP, rgb(186, 180, 164), M.Fabric, "Cyl")
	attach(m, "Head", "HatTop", V(1.5, 0.66, 1.44), C(0.1, 1.02, 0.03) * A(0, 0, R(-12)), rgb(186, 180, 164), M.Fabric, "Oval")
	tear(m, "LeftLowerArm", 0, 0, 0.5, 0.4, 20, skin)
end)
zombie("Walker", "Officer", 1.02, "stare", { shirt = rgb(38, 48, 72), sleeve = rgb(38, 48, 72), cuff = rgb(38, 48, 72), pants = rgb(26, 30, 42), shin = rgb(26, 30, 42), shoe = rgb(18, 17, 18) }, function(m, skin)
	local gold = rgb(168, 138, 66)
	panel(m, "UpperTorso", "Tie", 0, 0.25, 0.18, 1.1, INK, 0.04)
	panel(m, "UpperTorso", "Badge", 0.5, 0.35, 0.24, 0.28, gold, 0.08).Material = M.Metal
	for _, x in { -0.5, 0.5 } do panel(m, "UpperTorso", "Pocket", x, 0, 0.5, 0.36, rgb(30, 38, 58), 0.05) end
	belt(m, INK, gold)
	attach(m, "LowerTorso", "Radio", V(0.24, 0.42, 0.3), C(-1.06, 0.1, 0), INK)
	attach(m, "Head", "CapBand", V(0.26, 1.24, 1.24), C(0, 0.5, 0) * UP, INK, nil, "Cyl")
	attach(m, "Head", "CapTop", V(0.24, 1.62, 1.56), C(0, 0.72, 0.02) * A(R(8), 0, 0) * UP, rgb(38, 48, 72), M.Fabric, "Cyl")
	attach(m, "Head", "Visor", V(1, 0.06, 0.4), C(0, 0.38, -0.7) * A(R(-16), 0, 0), INK)
	tear(m, "RightUpperArm", 0, -0.1, 0.52, 0.34, -14, skin)
	tear(m, "LeftUpperLeg", 0, -0.3, 0.42, 0.3, 10, skin)
end)
zombie("Walker", "Farmer", 1.05, "scar", { shirt = rgb(92, 84, 60), sleeve = rgb(92, 84, 60), pants = rgb(74, 52, 36), shin = rgb(74, 52, 36), shoe = BOOT }, function(m, skin)
	local straw = rgb(160, 130, 72)
	for _, x in { -0.5, 0.5 } do panel(m, "UpperTorso", "Brace", x, 0, 0.17, 1.68, rgb(54, 36, 26), 0.04) end
	belt(m, rgb(54, 36, 26), rgb(140, 120, 80))
	attach(m, "Head", "HatBrim", V(0.08, 2.3, 2.2), C(0, 0.42, 0) * A(R(5), 0, R(-5)) * UP, straw, M.Fabric, "Cyl")
	attach(m, "Head", "HatTop", V(0.5, 1.22, 1.22), C(0, 0.68, 0) * UP, straw, M.Fabric, "Cyl")
	attach(m, "Head", "HatRibbon", V(0.13, 1.26, 1.26), C(0, 0.52, 0) * UP, rgb(70, 30, 26), M.Fabric, "Cyl")
	attach(m, "Head", "Beard", V(0.86, 0.5, 0.2), C(0, -0.62, -0.42), rgb(112, 104, 92), M.Fabric)
	tear(m, "RightLowerLeg", 0, 0.1, 0.5, 0.44, 8, skin)
end)

zombie("Runner", "Jogger", 1, "scream", { body = "jogger", shirt = rgb(156, 46, 40), pants = rgb(30, 32, 40), shoe = rgb(170, 166, 156) }, function(m, skin)
	attach(m, "Head", "Band", V(1.24, 0.17, 1.24), C(0, 0.34, 0), rgb(186, 176, 150), M.Fabric)
	attach(m, "Head", "Hair", V(1.16, 0.28, 1.16), C(0, 0.55, 0), rgb(34, 26, 22), M.Fabric)
	attach(m, "Head", "Ponytail", V(0.28, 0.9, 0.28), C(0, 0.1, 0.78) * A(R(24), 0, 0), rgb(34, 26, 22), M.Fabric)
	panel(m, "UpperTorso", "Number", 0, 0.05, 0.8, 0.62, rgb(176, 168, 146), 0.04, -5)
	for _, n in { "RightLowerLeg", "LeftLowerLeg" } do attach(m, n, "Sock", V(1.02, 0.34, 1), C(0, -0.44, 0), rgb(160, 154, 140), M.Fabric) end
	tear(m, "UpperTorso", -0.5, -0.5, 0.4, 0.36, 18, skin)
end)
zombie("Runner", "Courier", 0.98, "rage", { shirt = rgb(36, 38, 44), sleeve = rgb(36, 38, 44), cuff = rgb(36, 38, 44), pants = JEANS, shin = JEANS, shoe = BLACK }, function(m, skin)
	attach(m, "UpperTorso", "Box", V(1.7, 1.6, 1.3), C(0, 0.15, 1.18), rgb(146, 38, 32))
	attach(m, "UpperTorso", "Lid", V(1.78, 0.16, 1.38), C(0, 0.98, 1.18) * A(R(-9), 0, 0), rgb(104, 28, 26))
	for _, x in { -0.55, 0.55 } do panel(m, "UpperTorso", "Strap", x, 0.1, 0.2, 1.5, rgb(104, 28, 26), 0.04) end
	attach(m, "Head", "Helmet", V(1.5, 1.2, 1.5), C(0, 0.3, 0.12), rgb(30, 32, 36), nil, "Oval")
	attach(m, "Head", "Trim", V(1.46, 0.12, 0.3), C(0, 0.38, -0.52) * A(R(20), 0, 0), rgb(146, 38, 32))
	tear(m, "LeftUpperLeg", 0, -0.2, 0.5, 0.36, -12, skin)
end)
zombie("Runner", "Student", 1, "stare", { body = "student", shirt = rgb(64, 84, 72), sleeve = rgb(64, 84, 72), cuff = rgb(64, 84, 72), pants = rgb(66, 62, 58), shin = rgb(66, 62, 58), shoe = rgb(150, 144, 132) }, function(m, skin)
	local cloth = rgb(64, 84, 72)
	attach(m, "Head", "Hood", V(1.34, 0.3, 1.3), C(0, 0.56, 0.08), cloth, M.Fabric)
	attach(m, "Head", "Hood", V(1.34, 1.24, 0.34), C(0, 0, 0.56), cloth, M.Fabric)
	for _, x in { -0.62, 0.62 } do attach(m, "Head", "Hood", V(0.16, 1.2, 1), C(x, 0.02, 0.12), cloth, M.Fabric) end
	panel(m, "UpperTorso", "Pouch", 0, -0.42, 1.1, 0.5, rgb(52, 68, 60), 0.06)
	attach(m, "UpperTorso", "Pack", V(1.4, 1.5, 0.7), C(0.12, -0.05, 0.84) * A(0, 0, R(-8)), rgb(182, 138, 44), M.Fabric)
	for _, x in { -0.6, 0.6 } do panel(m, "UpperTorso", "Strap", x, 0.2, 0.2, 1.3, rgb(140, 104, 34), 0.04) end
	tear(m, "RightUpperLeg", 0, -0.35, 0.48, 0.28, 8, skin)
end)

local function bulk(m, skin, color) -- shoulders and neck wider than a person's
	for _, s in { "Right", "Left" } do
		attach(m, s .. "UpperArm", "Shoulder", V(1.34, 1, 1.3), C(0, 0.24, 0), color or skin, if color then M.Fabric else M.SmoothPlastic, "Oval")
		attach(m, s .. "LowerArm", "Forearm", V(1.24, 1.16, 1.22), C(0, 0.05, 0), skin)
	end
	attach(m, "UpperTorso", "Gut", V(1.9, 1.3, 1.5), C(0, -0.4, -0.16), m.UpperTorso.Color, M.Fabric, "Oval").Color = m.UpperTorso.Color
end
zombie("Brute", "Butcher", 1, "rage", { body = "brute", shirt = rgb(128, 120, 104), pants = rgb(50, 44, 42), shin = rgb(50, 44, 42), shoe = BOOT }, function(m, skin)
	bulk(m, skin)
	local leather = rgb(84, 36, 28)
	attach(m, "UpperTorso", "Apron", V(1.4, 1.5, 0.1), C(0, -0.15, -0.9), leather, M.Fabric)
	attach(m, "LowerTorso", "Apron", V(1.7, 1.6, 0.1), C(0, -0.6, -0.72) * A(R(-4), 0, 0), leather, M.Fabric)
	attach(m, "UpperTorso", "Stain", V(0.7, 0.6, 0.04), C(0.2, -0.2, -0.96) * A(0, 0, R(30)), rgb(46, 18, 16))
	attach(m, "LowerTorso", "Rope", V(2.1, 0.16, 1.5), C(0, 0.1, -0.05), rgb(138, 118, 82), M.Fabric)
	attach(m, "Head", "Bandana", V(1.24, 0.34, 1.24), C(0, 0.46, 0), rgb(92, 30, 28), M.Fabric)
	attach(m, "Head", "Knot", V(0.3, 0.44, 0.2), C(0.16, 0.24, 0.7) * A(0, 0, R(20)), rgb(92, 30, 28), M.Fabric)
end)
zombie("Brute", "Riot", 1.32, "scar", { shirt = rgb(38, 42, 48), sleeve = rgb(38, 42, 48), pants = rgb(32, 35, 40), shin = rgb(32, 35, 40), shoe = INK }, function(m, skin)
	bulk(m, skin, rgb(38, 42, 48))
	local plate = rgb(56, 60, 64)
	attach(m, "UpperTorso", "Plate", V(1.6, 1.2, 0.24), C(0, 0.1, -0.84), plate, M.Metal)
	attach(m, "UpperTorso", "Plate", V(1.7, 1.4, 0.2), C(0, 0.1, 0.56), plate, M.Metal)
	for _, x in { -0.45, 0, 0.45 } do attach(m, "LowerTorso", "Pouch", V(0.36, 0.42, 0.3), C(x, 0.05, -0.66), rgb(44, 46, 42), M.Fabric) end
	for _, n in { "RightLowerLeg", "LeftLowerLeg" } do attach(m, n, "Shin", V(0.9, 1.1, 0.16), C(0, 0, -0.54), plate, M.Metal) end
	attach(m, "Head", "Helmet", V(1.56, 1.26, 1.6), C(0, 0.3, 0.1), rgb(30, 33, 38), nil, "Oval")
	attach(m, "Head", "VisorStub", V(0.56, 0.5, 0.05), C(-0.34, 0.1, -0.74) * A(R(-8), R(14), R(10)), rgb(120, 140, 142), M.Glass).Transparency = 0.45
end)
-- Listeners are bone-white and blindfolded: readable from afar as "crouch now"
zombie("Listener", "Patient", 1, "blind", { body = "listener", skin = rgb(186, 184, 168), shirt = rgb(126, 142, 140), sleeve = rgb(126, 142, 140) }, function(m, skin)
	attach(m, "LowerTorso", "Gown", V(2.1, 1.5, 1.14), C(0, -0.45, 0), rgb(126, 142, 140), M.Fabric)
	attach(m, "Head", "Blindfold", V(1.22, 0.34, 1.22), C(0, 0.18, 0) * A(0, 0, R(4)), rgb(104, 36, 30), M.Fabric)
	attach(m, "Head", "Knot", V(0.16, 0.7, 0.1), C(0.16, -0.12, 0.66) * A(0, 0, R(12)), rgb(104, 36, 30), M.Fabric)
	for _, x in { -1, 1 } do attach(m, "Head", "Ear", V(0.16, 0.6, 0.4), C(x * 0.62, 0.02, 0.1) * A(0, R(x * 24), R(-x * 14)), skin, nil, "Oval") end
	for _, n in { "RightLowerArm", "LeftLowerLeg" } do attach(m, n, "Bandage", V(1.05, 0.5, 1.05), C(0, 0.1, 0) * A(0, 0, R(5)), rgb(176, 166, 140), M.Fabric) end
	attach(m, "LeftHand", "Wristband", V(1.06, 0.1, 1.08), C(0, 0.14, 0), rgb(170, 190, 196))
end)

local n = 0
for _, d in { items, weapons, zombies } do n += #d:GetDescendants() end
print("models ok", #items:GetChildren(), #weapons:GetChildren(), n)

------------------------------------------------------------------ survivors: same block bodies, alive
for _, kind in zombies:GetChildren() do for _, z in kind:GetChildren() do if not z:GetAttribute("Body") then z:Destroy() end end end
local people = folder(RS, "Survivors")
local function survivor(name, skin, look, extras)
	look.skin = skin
	local m = zombie("People", name, 1, "alive", look, extras)
	m.Parent = people
	return m
end
local function hair(m, color, long)
	attach(m, "Head", "Hair", V(1.26, 0.36, 1.26), C(0, 0.5, 0.03), color)
	attach(m, "Head", "HairBack", V(1.26, if long then 1.2 else 0.7, 0.3), C(0, if long then -0.05 else 0.2, 0.55), color)
	for _, x in { -0.62, 0.62 } do attach(m, "Head", "HairSide", V(0.14, if long then 0.9 else 0.4, 0.9), C(x, if long then 0.1 else 0.3, 0.18), color) end
end
local OLIVE, NAVY, GREY = rgb(86, 92, 62), rgb(44, 54, 78), rgb(104, 102, 98)
survivor("Celia", rgb(168, 118, 86), { body = "Celia", shirt = rgb(132, 72, 52), sleeve = rgb(132, 72, 52), cuff = rgb(132, 72, 52), pants = GREY, shin = GREY, shoe = BOOT }, function(m)
	hair(m, rgb(112, 108, 104), true)
	panel(m, "UpperTorso", "Scarf", 0, 0.66, 1.2, 0.4, rgb(190, 152, 74), 0.12)
	belt(m, BOOT)
	attach(m, "LowerTorso", "Radio", V(0.3, 0.5, 0.2), C(1, 0.2, 0), BLACK)
	attach(m, "LowerTorso", "Aerial", V(0.05, 0.6, 0.05), C(1.08, 0.7, 0), BLACK, M.Metal)
end)
survivor("Neto", rgb(122, 82, 58), { body = "Neto", shirt = CREAM, sleeve = CREAM, pants = NAVY, shin = NAVY, shoe = BOOT }, function(m)
	cap(m, rgb(150, 54, 40), rgb(60, 32, 28))
	panel(m, "UpperTorso", "Bib", 0, -0.25, 1.2, 1.1, NAVY, 0.06)
	for _, x in { -0.5, 0.5 } do panel(m, "UpperTorso", "Strap", x, 0.5, 0.2, 0.6, NAVY, 0.04) end
	belt(m, BOOT, rgb(170, 150, 90))
	attach(m, "LowerTorso", "Wrench", V(0.14, 0.9, 0.1), C(-1.04, -0.1, 0) * A(R(8), 0, 0), rgb(150, 152, 150), M.Metal)
end)
survivor("Rocha", rgb(196, 148, 116), { body = "Rocha", shirt = NAVY, sleeve = NAVY, cuff = NAVY, pants = BLACK, shin = BLACK, shoe = BLACK }, function(m)
	hair(m, rgb(46, 38, 34), false)
	attach(m, "Head", "Stubble", V(1.0, 0.3, 0.06), C(0, -0.42, -0.5), rgb(120, 88, 72))
	attach(m, "UpperTorso", "Plate", V(1.7, 1.3, 0.3), C(0, 0, -0.5), rgb(38, 42, 46))
	attach(m, "UpperTorso", "PlateBack", V(1.7, 1.3, 0.3), C(0, 0, 0.5), rgb(38, 42, 46))
	attach(m, "UpperTorso", "Badge", V(0.24, 0.28, 0.06), C(0.45, 0.4, -0.67), rgb(206, 170, 84), M.Metal)
	for _, x in { -0.45, 0, 0.45 } do attach(m, "UpperTorso", "Pouch", V(0.36, 0.42, 0.2), C(x, -0.4, -0.72), rgb(52, 56, 58)) end
	belt(m, BLACK, rgb(150, 152, 150))
end)
survivor("Livia", rgb(108, 72, 52), { body = "Livia", shirt = rgb(206, 204, 194), sleeve = rgb(206, 204, 194), cuff = rgb(206, 204, 194), pants = rgb(78, 116, 112), shin = rgb(78, 116, 112), shoe = CREAM }, function(m)
	hair(m, rgb(34, 26, 24), true)
	panel(m, "UpperTorso", "Scrubs", 0, 0.1, 0.5, 1.4, rgb(78, 116, 112), 0.02)
	attach(m, "UpperTorso", "Cross", V(0.34, 0.1, 0.06), C(0.58, 0.4, -0.52), rgb(170, 48, 40))
	attach(m, "UpperTorso", "Cross", V(0.1, 0.34, 0.06), C(0.58, 0.4, -0.52), rgb(170, 48, 40))
	for _, x in { -0.24, 0.24 } do attach(m, "UpperTorso", "Tube", V(0.07, 0.7, 0.07), C(x, 0.5, -0.56) * A(0, 0, R(x * 40)), BLACK) end
	attach(m, "LowerTorso", "Coat", V(2.06, 0.8, 1.08), C(0, -0.35, 0.05), rgb(206, 204, 194), M.Fabric)
end)
survivor("Guard", rgb(150, 104, 76), { body = "Guard", shirt = OLIVE, sleeve = OLIVE, cuff = OLIVE, pants = rgb(70, 72, 52), shin = rgb(70, 72, 52), shoe = BLACK }, function(m)
	attach(m, "Head", "Hood", V(1.3, 0.5, 1.3), C(0, 0.44, 0.04), OLIVE, M.Fabric)
	attach(m, "UpperTorso", "Rifle", V(0.2, 0.3, 3.4), C(0.3, 0.1, -1.2), BLACK, M.Metal)
	attach(m, "UpperTorso", "Stock", V(0.22, 0.44, 0.9), C(0.3, 0, 0.4), rgb(92, 62, 40), M.Wood)
end)
print("survivors", #people:GetChildren())
