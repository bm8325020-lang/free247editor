--!strict
-- The visible bodies: one skinned mesh per character, moved by the joints of the invisible R15 rig underneath.
-- Only looks live here. Hits, collisions and pathfinding keep using the rig, so a body that fails to load costs nothing:
-- the rig simply stays visible.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bodies = {}

export type Body = { model: Model, bones: { [string]: { Bone } }, hand: Bone?, grip: Weld?, gripBase: CFrame? }

-- joint of the rig -> bone it turns
local BONES = {
	Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head",
	RightShoulder = "RightUpperArm", RightElbow = "RightLowerArm", RightWrist = "RightHand",
	LeftShoulder = "LeftUpperArm", LeftElbow = "LeftLowerArm", LeftWrist = "LeftHand",
	RightHip = "RightUpperLeg", RightKnee = "RightLowerLeg", RightAnkle = "RightFoot",
	LeftHip = "LeftUpperLeg", LeftKnee = "LeftLowerLeg", LeftAnkle = "LeftFoot",
}
local KEEP = { HeldWeapon = true, Pack = true, PackPocket = true, PackRoll = true }

local ready: { [string]: boolean } = {}
local function usable(template: Model): boolean
	local known = ready[template.Name]
	if known == nil then
		known = true
		local meshes = {}
		for _, item in template:GetDescendants() do
			if item:IsA("MeshPart") or item:IsA("SurfaceAppearance") then
				table.insert(meshes, item)
			end
		end
		ContentProvider:PreloadAsync(meshes, function(_, status)
			if status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then
				known = false
			end
		end)
		ready[template.Name] = known :: boolean
	end
	return known :: boolean
end

local function hide(character: Model, item: Instance)
	if item:IsA("BasePart") or item:IsA("Decal") then
		for name in KEEP do
			local kept = character:FindFirstChild(name)
			if kept and (item == kept or item:IsDescendantOf(kept)) then
				return
			end
		end
		(item :: any).Transparency = 1
	end
end

-- Called from the menu, so that nobody walks in half dressed.
function Bodies.preload()
	local folder = ReplicatedStorage:WaitForChild("Bodies", 10)
	for _, template in if folder then folder:GetChildren() else {} do
		if template:IsA("Model") then
			task.spawn(usable, template)
		end
	end
end

-- Yields while the meshes load. Returns nil when this character keeps its plain rig.
function Bodies.wear(character: Model, name: string): Body?
	local folder = ReplicatedStorage:FindFirstChild("Bodies")
	local template = folder and folder:FindFirstChild(name)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not template or not template:IsA("Model") or not root or not root:IsA("BasePart") or not humanoid or not usable(template) then
		return nil
	end
	local model = template:Clone()
	model.Name = "Body"
	local ground = root.CFrame * CFrame.new(0, -root.Size.Y / 2 - humanoid.HipHeight, 0)
	local body: Body = { model = model, bones = {}, hand = nil, grip = nil, gripBase = nil }
	for joint in BONES do
		body.bones[joint] = {}
	end
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.CFrame = ground * part.CFrame
			part.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = root, part, part
			for joint, bone in BONES do
				local found = part:FindFirstChild(bone, true)
				if found and found:IsA("Bone") then
					table.insert(body.bones[joint], found)
				end
			end
		end
	end
	body.hand = body.bones.RightWrist[1]
	for _, item in character:GetDescendants() do
		hide(character, item)
	end
	character.DescendantAdded:Connect(function(item)
		if not item:IsDescendantOf(model) then
			task.defer(function()
				if item.Parent then
					hide(character, item)
				end
			end)
		end
	end)
	model.Parent = character
	return body
end

-- Copies this frame's pose, then puts the weapon back into the hand that is actually seen.
function Bodies.pose(character: Model, body: Body, joints: { [string]: any })
	for joint, bones in body.bones do
		local source = joints[joint]
		if source then
			local transform = source.Transform
			for _, bone in bones do
				bone.Transform = transform
			end
		end
	end
	local held = character:FindFirstChild("HeldWeapon")
	local hand = character:FindFirstChild("RightHand")
	if held and hand and hand:IsA("BasePart") and body.hand then
		local grip = held:FindFirstChild("Grip", true)
		if grip and grip:IsA("Weld") then
			if body.grip ~= grip then
				body.grip, body.gripBase = grip, grip.C0
			end
			grip.C0 = hand.CFrame:ToObjectSpace(body.hand.TransformedWorldCFrame) * (body.gripBase :: CFrame)
		end
	end
end

return Bodies
