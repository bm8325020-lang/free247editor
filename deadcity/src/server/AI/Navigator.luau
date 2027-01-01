--!strict
-- Moves one agent. Walks straight when the way is clear, otherwise follows a PathfindingService path.
-- Detects being stuck and reports closed doors in the way. Never teleports, never ignores walls.
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Doors = require(script.Parent.Parent.Services.Doors)

local Navigator = {}
Navigator.__index = Navigator

local MAX_CONCURRENT = 5
local REPATH_MIN = 0.7
local running = 0
Navigator.computed = 0 -- diagnostics for tests

local mapParams = RaycastParams.new()
mapParams.FilterType = Enum.RaycastFilterType.Include
mapParams.RespectCanCollide = true

function Navigator.setup()
	mapParams.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }
end

export type Navigator = typeof(setmetatable(
	{} :: {
		model: Model,
		humanoid: Humanoid,
		root: BasePart,
		path: { Vector3 }?,
		index: number,
		goal: Vector3?,
		pathGoal: Vector3?,
		computing: boolean,
		nextCompute: number,
		failures: number,
		progressAt: number,
		progressFrom: Vector3,
		stuck: number,
		sidestepUntil: number,
		mode: string,
		dead: boolean,
	},
	Navigator
))

function Navigator.new(model: Model, humanoid: Humanoid, root: BasePart): Navigator
	return setmetatable({
		model = model,
		humanoid = humanoid,
		root = root,
		path = nil,
		index = 1,
		goal = nil,
		pathGoal = nil,
		computing = false,
		nextCompute = 0,
		failures = 0,
		progressAt = os.clock(),
		progressFrom = root.Position,
		stuck = 0,
		sidestepUntil = 0,
		mode = "idle",
		dead = false,
	}, Navigator)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- True when a body-wide box can be swept to the target without touching the map, over continuous ground.
function Navigator.clearWalk(from: Vector3, to: Vector3): boolean
	local delta = flat(to - from)
	local distance = delta.Magnitude
	if distance < 0.5 then
		return true
	end
	if distance > 70 or math.abs(to.Y - from.Y) > 3 then
		return false
	end
	local dir = delta.Unit
	-- a shape cast ignores whatever it already touches, so someone leaning on a wall would see "clear": ask with a ray first
	if workspace:Raycast(from + Vector3.new(0, 0.9, 0), dir * distance, mapParams) then
		return false
	end
	-- box starts above step height, so curbs do not count as walls
	if workspace:Blockcast(CFrame.lookAlong(from + Vector3.new(0, 0.9, 0), dir), Vector3.new(2.4, 2.6, 0.6), dir * distance, mapParams) then
		return false
	end
	-- there must be floor at mid points (no gaps, pits or ledges)
	for step = 8, distance, 8 do
		if not workspace:Raycast(from + dir * step + Vector3.new(0, 1, 0), Vector3.new(0, -7, 0), mapParams) then
			return false
		end
	end
	return true
end

-- First map part straight ahead, used to find a door panel blocking the way.
function Navigator.obstacleAhead(self: Navigator, reach: number): BasePart?
	local target = self.path and self.path[self.index] and self.path[self.index] or self.goal
	local dir = if target then flat(target - self.root.Position) else flat(self.root.CFrame.LookVector)
	if dir.Magnitude < 0.1 then
		dir = flat(self.root.CFrame.LookVector)
	end
	for _, direction in { dir.Unit, flat(self.root.CFrame.LookVector).Unit } do
		local hit = workspace:Raycast(self.root.Position + Vector3.new(0, 0.6, 0), direction * reach, mapParams)
		if hit then
			return hit.Instance :: BasePart
		end
	end
	return nil
end

-- Route points, with every doorway crossed through its middle instead of along the frame.
local function centred(waypoints: { PathWaypoint }): { Vector3 }
	local points: { Vector3 } = {}
	for index, waypoint in waypoints do
		local to = waypoint.Position
		local from = if index > 1 then waypoints[index - 1].Position else to
		for _, opening in Doors.openings do
			if math.abs(opening.center.Y - to.Y) < 6 and flat(opening.center - to).Magnitude < 12 then
				local a, b = flat(from - opening.center):Dot(opening.normal), flat(to - opening.center):Dot(opening.normal)
				if a * b < 0 or (a ~= 0 and b == 0) then
					local crossing = from:Lerp(to, a / (a - b))
					if flat(crossing - opening.center).Magnitude < opening.half + 2.5 then
						local side = opening.normal * (if a > 0 then 2.6 else -2.6)
						local middle = Vector3.new(opening.center.X, to.Y, opening.center.Z)
						table.insert(points, middle + side)
						table.insert(points, middle - side)
					end
				end
			end
		end
		table.insert(points, to)
	end
	return points
end

function Navigator.compute(self: Navigator, goal: Vector3)
	local now = os.clock()
	if self.computing or now < self.nextCompute or running >= MAX_CONCURRENT then
		return
	end
	self.computing = true
	self.nextCompute = now + REPATH_MIN + math.min(self.failures, 5) * 0.8 + math.random() * 0.3
	running += 1
	Navigator.computed += 1
	task.spawn(function()
		local path = PathfindingService:CreatePath({
			AgentRadius = Config.Zombies.AgentRadius,
			AgentHeight = Config.Zombies.AgentHeight,
			AgentCanJump = false,
			WaypointSpacing = 6,
			Costs = { Door = 6 },
		})
		local ok = pcall(path.ComputeAsync, path, self.root.Position, goal)
		running -= 1
		self.computing = false
		if self.dead then
			return
		end
		if ok and path.Status == Enum.PathStatus.Success then
			self.path = centred(path:GetWaypoints())
			self.index = 2
			self.pathGoal = goal
			self.failures = 0
		else
			self.failures += 1
			self.path = nil
		end
	end)
end

function Navigator.stop(self: Navigator)
	self.goal = nil
	self.path = nil
	self.mode = "idle"
	self.progressAt = os.clock()
	self.progressFrom = self.root.Position
	self.humanoid:Move(Vector3.zero)
	self.humanoid:MoveTo(self.root.Position)
end

-- Called on every think. Returns "moving", "arrived" or "blocked" (no route right now).
function Navigator.goTo(self: Navigator, goal: Vector3, arriveDistance: number): string
	local now = os.clock()
	local position = self.root.Position
	if flat(goal - position).Magnitude <= arriveDistance and math.abs(goal.Y - position.Y) < 6 then
		self:stop()
		return "arrived"
	end
	if not self.goal then
		self.progressAt = now
		self.progressFrom = position
	end
	self.goal = goal

	-- stuck detection: little movement over 0.9s while we wanted to move
	if now - self.progressAt > 0.9 then
		if flat(position - self.progressFrom).Magnitude < 1.1 then
			self.stuck += 1
			self.path = nil
			if self.stuck >= 2 then
				-- shuffle sideways to get off a corner or another zombie
				local right = self.root.CFrame.RightVector * (if math.random() < 0.5 then 1 else -1)
				self.humanoid:MoveTo(position + right * 5 - self.root.CFrame.LookVector * 2)
				self.sidestepUntil = now + 0.55
			end
		else
			self.stuck = 0
		end
		self.progressAt = now
		self.progressFrom = position
	end
	if now < self.sidestepUntil then
		return "moving"
	end

	if self.stuck == 0 and Navigator.clearWalk(position, goal) then
		self.mode = "direct"
		self.path = nil
		self.humanoid:MoveTo(goal)
		return "moving"
	end

	self.mode = "path"
	if not self.path or (self.pathGoal and (self.pathGoal - goal).Magnitude > 7) then
		self:compute(goal)
	end
	local path = self.path
	if not path then
		if self.failures >= 2 then
			return "blocked"
		end
		return "moving"
	end
	local waypoint = path[self.index]
	while waypoint and flat(waypoint - position).Magnitude < 2.4 do
		self.index += 1
		waypoint = path[self.index]
	end
	if not waypoint then
		self.path = nil
		return "moving"
	end
	self.humanoid:MoveTo(waypoint)
	return "moving"
end

function Navigator.destroy(self: Navigator)
	self.dead = true
	self.path = nil
end

return Navigator
