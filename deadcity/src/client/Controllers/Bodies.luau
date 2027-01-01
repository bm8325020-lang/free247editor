--!strict
-- Turns the text in ReplicatedStorage.Bodies into human bodies: one small mesh per limb, sharing one picture per person.
-- Looks only. Hits, doors and pathfinding use the plain rig underneath, which simply stays visible if a body cannot be made.
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Unpack = require(ReplicatedStorage.Shared.Unpack)

local Bodies = {}
local LIMBS = { "LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }
local JOINT = {
	LowerTorso = "Root", UpperTorso = "Waist", Head = "Neck", LeftUpperArm = "LeftShoulder", LeftLowerArm = "LeftElbow", LeftHand = "LeftWrist",
	RightUpperArm = "RightShoulder", RightLowerArm = "RightElbow", RightHand = "RightWrist", LeftUpperLeg = "LeftHip", LeftLowerLeg = "LeftKnee",
	LeftFoot = "LeftAnkle", RightUpperLeg = "RightHip", RightLowerLeg = "RightKnee", RightFoot = "RightAnkle",
}
-- most needed first: weak devices may run out of room for the last ones
local LOAD = { "neighbor", "Neto", "jogger", "secretary", "executive", "Celia", "listener", "brute", "cook", "mechanic", "student", "Rocha", "Livia", "Guard" }
local STAND_IN = { Celia = "Neto", Rocha = "Neto", Livia = "Celia", Guard = "Neto", student = "jogger", mechanic = "neighbor", cook = "neighbor", executive = "neighbor", secretary = "neighbor", jogger = "neighbor", brute = "neighbor", listener = "neighbor" }
local WIDTH, HEIGHT = 512, 256

type Piece = { part: MeshPart, offset: Vector3 }
local shapes: { [string]: { [string]: { content: any, offset: Vector3 } } } = {}
local looks: { [string]: { [string]: Piece } } = {}
local failed: { [string]: boolean } = {}
local finished = false
local kept = {} -- meshes and pictures have to stay referenced

local function buildShape(name: string, store: Instance): { [string]: { content: any, offset: Vector3 } }
	if shapes[name] then
		return shapes[name]
	end
	local data = Unpack.bytes((store:FindFirstChild("Mesh_" .. name) :: StringValue).Value)
	local at = 0
	local shape = {}
	local since = os.clock()
	for _, limb in LIMBS do
		local vertices, faces = buffer.readu16(data, at), buffer.readu16(data, at + 2)
		at += 4
		local low, high = Vector3.one * 99, Vector3.one * -99
		local points, normals, uvs = table.create(vertices), table.create(vertices), table.create(vertices)
		for i = 1, vertices do
			local p = Vector3.new(buffer.readi16(data, at), buffer.readi16(data, at + 2), buffer.readi16(data, at + 4)) / 4096
			low, high = low:Min(p), high:Max(p)
			points[i] = p
			normals[i] = Vector3.new(buffer.readi8(data, at + 6), buffer.readi8(data, at + 7), buffer.readi8(data, at + 8)) / 127
			uvs[i] = Vector2.new(buffer.readu16(data, at + 10), buffer.readu16(data, at + 12)) / 65535
			at += 14
		end
		if faces > 0 then
			local middle = (low + high) / 2
			local mesh = AssetService:CreateEditableMesh()
			local v, n, u = table.create(vertices), table.create(vertices), table.create(vertices)
			for i = 1, vertices do
				v[i], n[i], u[i] = mesh:AddVertex(points[i] - middle), mesh:AddNormal(normals[i]), mesh:AddUV(uvs[i])
			end
			for _ = 1, faces do
				local a, b, c = buffer.readu16(data, at) + 1, buffer.readu16(data, at + 2) + 1, buffer.readu16(data, at + 4) + 1
				at += 6
				local face = mesh:AddTriangle(v[a], v[b], v[c])
				mesh:SetFaceNormals(face, { n[a], n[b], n[c] })
				mesh:SetFaceUVs(face, { u[a], u[b], u[c] })
			end
			local fixed = AssetService:CreateEditableMeshAsync(Content.fromObject(mesh), { FixedSize = true })
			mesh:Destroy()
			table.insert(kept, fixed)
			shape[limb] = { content = Content.fromObject(fixed), offset = middle }
		end
		since = Unpack.breathe(since)
	end
	shapes[name] = shape
	return shape
end

local function buildLook(name: string, store: Instance)
	local value = store:FindFirstChild("Look_" .. name) :: StringValue
	local shape = buildShape(value:GetAttribute("Mesh") :: string, store)
	local data = Unpack.bytes(value.Value)
	local pixels = Unpack.pixels(data, 600, WIDTH * HEIGHT, Unpack.palette(data))
	local picture = AssetService:CreateEditableImage({ Size = Vector2.new(WIDTH, HEIGHT) })
	picture:WritePixelsBuffer(Vector2.zero, Vector2.new(WIDTH, HEIGHT), pixels)
	table.insert(kept, picture)
	local look: { [string]: Piece } = {}
	for limb, item in shape do
		local part = AssetService:CreateMeshPartAsync(item.content, { CollisionFidelity = Enum.CollisionFidelity.Box }) :: MeshPart
		part.Name = "Skin" .. limb;
		(part :: any).TextureContent = Content.fromObject(picture)
		part.Color = Color3.new(1, 1, 1)
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow, part.Massless = false, false, false, false, false, true
		look[limb] = { part = part, offset = item.offset }
	end
	looks[name] = look
end

-- Waits for the body asked for, or for the nearest thing to it.
local function find(name: string): { [string]: Piece }?
	while not looks[name] and not failed[name] and not finished do
		task.wait(0.2)
	end
	local tried = name
	for _ = 1, 4 do
		if looks[tried] then
			return looks[tried]
		end
		tried = STAND_IN[tried] or "neighbor"
	end
	return looks.neighbor
end

function Bodies.wear(model: Instance)
	local name = model:GetAttribute("Body") :: string?
	if not model:IsA("Model") or not name or model:GetAttribute("Dressed") then
		return
	end
	model:SetAttribute("Dressed", true)
	local look = find(name)
	if not look or not model.Parent then
		return
	end
	for limb, piece in look do
		local host = model:FindFirstChild(limb)
		local joint = host and host:FindFirstChild(JOINT[limb])
		if host and host:IsA("BasePart") and joint and joint:IsA("Motor6D") then
			local skin = piece.part:Clone()
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = host, skin
			weld.C0 = CFrame.new(joint.C1.Position + piece.offset)
			weld.Parent = skin
			skin.CFrame = host.CFrame * weld.C0
			skin.Parent = host
			host.Transparency = 1
		end
	end
end

-- One arm for the first-person view, as loose parts hanging from their joints.
function Bodies.arm(side: string): { [string]: { part: BasePart, offset: Vector3, length: number } }?
	local look = looks.Neto
	local store = ReplicatedStorage:FindFirstChild("Bodies")
	local rest = store and store:FindFirstChild("Mesh_survivor")
	if not look or not rest then
		return nil
	end
	local function joint(name: string): Vector3
		return rest:GetAttribute(side .. name) :: Vector3
	end
	local function piece(name: string, length: number)
		local item = look[side .. name]
		return { part = item.part:Clone(), offset = item.offset, length = length }
	end
	return { hand = piece("Hand", 0), lower = piece("LowerArm", (joint("Elbow") - joint("Wrist")).Magnitude), upper = piece("UpperArm", (joint("Shoulder") - joint("Elbow")).Magnitude) }
end

function Bodies.start()
	local store = ReplicatedStorage:WaitForChild("Bodies", 20)
	if not store then
		finished = true
		return
	end
	task.spawn(function()
		for _, name in LOAD do
			local ok, problem = pcall(buildLook, name, store)
			if not ok then
				failed[name] = true
				warn("Bodies:", name, problem)
			end
			task.wait()
		end
		finished = true
	end)
	local function dress(model: Instance)
		task.spawn(Bodies.wear, model)
	end
	for _, tag in { "Zombie", "Survivor" } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(dress)
		for _, model in CollectionService:GetTagged(tag) do
			dress(model)
		end
	end
	for _, item in workspace:GetDescendants() do
		if item:IsA("Model") and item:GetAttribute("Body") then
			dress(item)
		end
	end
end

return Bodies
