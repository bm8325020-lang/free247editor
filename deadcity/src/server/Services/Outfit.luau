--!strict
-- Survivor look. Avatars that come without clothes get a full outfit; dressed avatars are left as they are.
-- The backpack is shown on everyone who carries one.
local Outfit = {}

local JACKET, SLEEVE = Color3.fromRGB(108, 104, 84), Color3.fromRGB(94, 90, 74)
local JEANS, BOOTS = Color3.fromRGB(70, 76, 88), Color3.fromRGB(70, 54, 44)
local UP = CFrame.Angles(0, 0, math.pi / 2)
local COLORS = {
	UpperTorso = JACKET, LeftUpperArm = JACKET, RightUpperArm = JACKET, LeftLowerArm = SLEEVE, RightLowerArm = SLEEVE,
	LowerTorso = Color3.fromRGB(66, 62, 60), LeftUpperLeg = JEANS, RightUpperLeg = JEANS, LeftLowerLeg = JEANS, RightLowerLeg = JEANS,
	LeftFoot = BOOTS, RightFoot = BOOTS,
}

local function attach(character: Model, to: string, name: string, size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?)
	local limb = character:FindFirstChild(to)
	if not limb or not limb:IsA("BasePart") then
		return
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	if shape then
		part.Shape = shape
	end
	part.CFrame = limb.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = limb, part
	weld.Parent = part
	part.Parent = character
end

function Outfit.backpack(character: Model)
	if character:FindFirstChild("Pack") then
		return
	end
	local canvas, strap = Color3.fromRGB(104, 84, 58), Color3.fromRGB(58, 50, 42)
	attach(character, "UpperTorso", "Pack", Vector3.new(1.5, 1.7, 0.8), CFrame.new(0, 0, 0.9), canvas)
	attach(character, "UpperTorso", "PackPocket", Vector3.new(1.1, 0.7, 0.3), CFrame.new(0, -0.4, 1.4), strap)
	attach(character, "UpperTorso", "PackRoll", Vector3.new(1.8, 0.55, 0.55), CFrame.new(0, 1.05, 0.9), Color3.fromRGB(124, 126, 102), Enum.PartType.Cylinder)
end

-- Realistic cycles instead of the cartoon default ones. Same published Roblox animations any avatar can wear.
local CYCLES = { idle = 2510196951, walk = 2510202577, run = 2510198475 }
local function walkCycles(character: Model)
	local animate = character:FindFirstChild("Animate")
	for name, id in CYCLES do
		local set = animate and animate:FindFirstChild(name)
		for _, animation in if set then set:GetChildren() else {} do
			if animation:IsA("Animation") then
				animation.AnimationId = "rbxassetid://" .. id
			end
		end
	end
end

function Outfit.dress(character: Model)
	walkCycles(character)
	if character:FindFirstChildOfClass("Shirt") or character:FindFirstChildOfClass("Pants") then
		return
	end
	local colors = character:FindFirstChildOfClass("BodyColors")
	if colors then
		colors:Destroy()
	end
	for name, color in COLORS do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Color = color
		end
	end
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		for _, name in { "Head", "LeftHand", "RightHand" } do
			local skin = character:FindFirstChild(name)
			if skin and skin:IsA("BasePart") then
				skin.Color = Color3.fromRGB(204, 158, 124)
			end
		end
		local wool = Color3.fromRGB(104, 62, 54)
		attach(character, "Head", "Beanie", Vector3.new(0.62, 1.34, 1.34), CFrame.new(0, 0.44, 0) * UP, wool, Enum.PartType.Cylinder)
		attach(character, "Head", "BeanieFold", Vector3.new(0.3, 1.42, 1.42), CFrame.new(0, 0.22, 0) * UP, Color3.fromRGB(84, 50, 44), Enum.PartType.Cylinder)
	end
end

return Outfit
