--!strict
-- Small flying things (door planks, chips, casings) and bullet holes. Simulated by hand on this client only:
-- no physics parts, so nothing can push a player or cost the server anything.
local RunService = game:GetService("RunService")

local Debris3D = {}
type Piece = { part: Part, velocity: Vector3, spin: Vector3, floor: number, flat: number, until_: number, resting: boolean }
local pieces: { Piece } = {}
local holes: { Part } = {}
local nextHole = 1
local folder: Folder
local MAX, GRAVITY = 70, 62
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include

local function make(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow = size.Magnitude > 2
	part.Size, part.CFrame, part.Color, part.Material = size, cf, color, material
	part.Parent = folder
	return part
end

local function launch(part: Part, velocity: Vector3, spin: Vector3, life: number)
	if #pieces >= MAX then
		local oldest = table.remove(pieces, 1)
		if oldest then
			oldest.part:Destroy()
		end
	end
	local from = part.Position
	local map = workspace:FindFirstChild("Map")
	params.FilterDescendantsInstances = if map then { map, workspace.Terrain } else { workspace.Terrain }
	-- stop short of walls, then find the floor under the landing point
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local wall = workspace:Raycast(from, flat * 0.7, params)
	if wall then
		velocity = flat * (math.max(0, wall.Distance - 0.6) / math.max(0.1, flat.Magnitude * 0.7)) + Vector3.new(0, velocity.Y, 0)
		flat = Vector3.new(velocity.X, 0, velocity.Z)
	end
	local ground = workspace:Raycast(from + flat * 0.45 + Vector3.new(0, 1, 0), Vector3.new(0, -16, 0), params)
	local thin = math.min(part.Size.X, part.Size.Y, part.Size.Z) / 2
	table.insert(pieces, {
		part = part, velocity = velocity, spin = spin, floor = (if ground then ground.Position.Y else from.Y - 4) + thin + 0.02,
		flat = thin, until_ = os.clock() + life, resting = false,
	})
end

local function random(k: number): Vector3
	return Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * k
end

function Debris3D.throw(cf: CFrame, size: Vector3, color: Color3, velocity: Vector3)
	launch(make(size, cf, color, Enum.Material.WoodPlanks), velocity, random(7), 14)
end

function Debris3D.chips(position: Vector3, direction: Vector3, color: Color3, count: number)
	for _ = 1, count do
		local size = Vector3.new(0.06 + math.random() * 0.1, 0.05, 0.12 + math.random() * 0.3)
		launch(make(size, CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), color, Enum.Material.Wood), direction * (4 + math.random() * 9) + random(5) + Vector3.new(0, 4, 0), random(16), 5)
	end
end

function Debris3D.casing(position: Vector3, right: Vector3, shell: boolean)
	local part = make(if shell then Vector3.new(0.34, 0.15, 0.15) else Vector3.new(0.18, 0.08, 0.08), CFrame.new(position), if shell then Color3.fromRGB(150, 40, 34) else Color3.fromRGB(196, 158, 78), Enum.Material.Metal)
	part.Shape = Enum.PartType.Cylinder
	launch(part, right * (6 + math.random() * 3) + Vector3.new(0, 8 + math.random() * 3, 0), random(22), 9)
end

function Debris3D.hole(position: Vector3, normal: Vector3)
	local part = holes[nextHole]
	if not part then
		part = make(Vector3.new(0.03, 0.17, 0.17), CFrame.identity, Color3.fromRGB(14, 13, 12), Enum.Material.SmoothPlastic)
		part.Shape = Enum.PartType.Cylinder
		holes[nextHole] = part
	end
	nextHole = nextHole % 40 + 1
	part.CFrame = CFrame.lookAlong(position + normal * 0.01, normal) * CFrame.Angles(0, math.pi / 2, 0)
end

local function step(dt: number)
	local now = os.clock()
	for index = #pieces, 1, -1 do
		local piece = pieces[index]
		if now > piece.until_ then
			piece.part:Destroy()
			table.remove(pieces, index)
		elseif not piece.resting then
			piece.velocity -= Vector3.new(0, GRAVITY * dt, 0)
			local cf = piece.part.CFrame
			local position = cf.Position + piece.velocity * dt
			local rotation = cf.Rotation * CFrame.Angles(piece.spin.X * dt, piece.spin.Y * dt, piece.spin.Z * dt)
			if position.Y <= piece.floor and piece.velocity.Y < 0 then
				position = Vector3.new(position.X, piece.floor, position.Z)
				if piece.velocity.Y > -9 then
					-- settle on the widest face
					piece.resting = true
					local size = piece.part.Size
					local _, yaw = rotation:ToOrientation()
					rotation = CFrame.Angles(0, yaw, 0) * (if size.Z <= size.X and size.Z <= size.Y then CFrame.Angles(math.pi / 2, 0, 0) elseif size.X <= size.Y and size.X <= size.Z then CFrame.Angles(0, 0, math.pi / 2) else CFrame.identity)
				else
					piece.velocity = Vector3.new(piece.velocity.X * 0.45, -piece.velocity.Y * 0.28, piece.velocity.Z * 0.45)
					piece.spin *= 0.45
				end
			end
			piece.part.CFrame = CFrame.new(position) * rotation
		end
	end
end

function Debris3D.start()
	folder = Instance.new("Folder")
	folder.Name = "ClientDebris"
	folder.Parent = workspace.Terrain
	RunService.Heartbeat:Connect(function(dt)
		if #pieces > 0 then
			step(math.min(dt, 0.05))
		end
	end)
end

return Debris3D
