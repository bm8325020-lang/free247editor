-- Edit-time generator: ReplicatedStorage.Bodies, one skinned body per character. @BODIES@ = JSON from tools/characters/pack.py.
-- The R15 rig stays the physical body (hits, doors, pathfinding); these meshes are what the player sees.
local B = game:GetService("HttpService"):JSONDecode([==[@BODIES@]==])
local RS = game:GetService("ReplicatedStorage")
local old = RS:FindFirstChild("Bodies")
if old then old:Destroy() end
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "Bodies", RS
local count = 0
for name, body in B do
	local model = Instance.new("Model")
	model.Name = name
	for _, m in body.meshes do
		local part = game:GetService("InsertService"):CreateMeshPartAsync("rbxassetid://" .. m.id, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Automatic)
		part.Name = m.name
		part.Size = Vector3.new(table.unpack(m.size))
		part.CFrame = CFrame.new(table.unpack(m.center))
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = true, false, false, false, true
		-- seen only until the textures arrive: a dark silhouette, never a pale mannequin
		part.Color = if m.name == "Skin" then Color3.fromRGB(74, 62, 56) else Color3.fromRGB(38, 36, 34)
		part.DoubleSided = m.name ~= "Skin"
		local look = Instance.new("SurfaceAppearance")
		look.ColorMap = "rbxassetid://" .. m.color
		if m.normal then look.NormalMap = "rbxassetid://" .. m.normal end
		if m.rough then look.RoughnessMap = "rbxassetid://" .. m.rough end
		if m.name == "Hair" then look.AlphaMode = Enum.AlphaMode.Transparency end
		look.Parent = part
		for _, b in part:GetDescendants() do if b:IsA("Bone") then b:Destroy() end end
		local bones = {}
		for i, b in body.bones do
			local bone = Instance.new("Bone")
			bone.Name = b.name
			local parent = if b.parent then body.bones[b.parent + 1] else nil
			local from = if parent then Vector3.new(table.unpack(parent.pos)) else Vector3.new(table.unpack(m.center))
			bone.CFrame = CFrame.new(Vector3.new(table.unpack(b.pos)) - from)
			bone.Parent = if parent then bones[b.parent + 1] else part
			bones[i] = bone
		end
		part.Parent = model
	end
	model.Parent = folder
	count += 1
end
print("bodies", count)
