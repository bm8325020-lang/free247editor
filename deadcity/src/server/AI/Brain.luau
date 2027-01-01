--!strict
-- Finite state machine for one zombie.
--   Dormant -> Wander -> Investigate -> Chase -> Attack / Door -> Search -> Wander
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Services = script.Parent.Parent.Services
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Navigator = require(script.Parent.Navigator)
local Senses = require(script.Parent.Senses)
local Doors = require(Services.Doors)
local Survival = require(Services.Survival)

local Brain = {}
Brain.__index = Brain

export type Group = { members: { any }, home: Vector3, roam: number, goal: Vector3?, goalUntil: number }
export type Brain = typeof(setmetatable(
	{} :: {
		model: Model,
		humanoid: Humanoid,
		root: BasePart,
		head: BasePart,
		kindName: string,
		kind: any,
		nav: Navigator.Navigator,
		group: Group,
		state: string,
		stateAt: number,
		target: Senses.Target?,
		suspect: Player?,
		lastKnown: Vector3?,
		lastSeen: number,
		awareness: number,
		nextThink: number,
		lastThink: number,
		nextAttack: number,
		attacking: boolean,
		staggerUntil: number,
		downUntil: number,
		searchPoint: Vector3?,
		searchUntil: number,
		pauseUntil: number,
		offset: Vector3,
		home: Vector3,
		siege: boolean,
		alive: boolean,
		gaveUp: number,
	},
	Brain
))

function Brain.new(model: Model, kindName: string, group: Group, dormant: boolean): Brain
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local now = os.clock()
	local self = setmetatable({
		model = model,
		humanoid = humanoid,
		root = root,
		head = model:FindFirstChild("Head") :: BasePart,
		kindName = kindName,
		kind = Config.ZombieTypes[kindName],
		nav = Navigator.new(model, humanoid, root),
		group = group,
		state = "Wander",
		stateAt = now,
		target = nil,
		suspect = nil,
		lastKnown = nil,
		lastSeen = 0,
		awareness = 0,
		nextThink = now + math.random() * 0.4,
		lastThink = now,
		nextAttack = 0,
		attacking = false,
		staggerUntil = 0,
		downUntil = 0,
		searchPoint = nil,
		searchUntil = 0,
		pauseUntil = now + math.random() * 4,
		offset = Vector3.new(math.random(-7, 7), 0, math.random(-7, 7)),
		home = root.Position,
		siege = false,
		alive = true,
		gaveUp = 0,
	}, Brain)
	self:setState(if dormant then "Dormant" else "Wander")
	return self
end

function Brain.setState(self: Brain, state: string)
	if self.state == state and self.model:GetAttribute("State") == state then
		return
	end
	self.state = state
	self.stateAt = os.clock()
	self.model:SetAttribute("State", state)
	local fast = state == "Chase" or state == "Attack"
	self.humanoid.WalkSpeed = if fast then self.kind.ChaseSpeed elseif state == "Investigate" then (self.kind.WalkSpeed + self.kind.ChaseSpeed) / 2 else self.kind.WalkSpeed
end

-- Heard something: go and look. Louder than what we were doing wins, a visible target always wins.
function Brain.hear(self: Brain, position: Vector3, radius: number, source: Player?)
	if not self.alive then
		return
	end
	local distance = (position - self.root.Position).Magnitude
	if distance > radius * self.kind.Hearing * (if self.state == "Dormant" then 0.7 else 1) then
		return
	end
	if self.state == "Chase" or self.state == "Attack" or self.state == "Door" then
		-- hearing keeps the chase alive around corners, and is all a Listener has
		if self.target and source == self.target.player then
			self.lastKnown = position
			self.lastSeen = math.max(self.lastSeen, os.clock() - (if self.kind.Vision <= 0 then 0 else 2.5))
		end
		return
	end
	if self.kind.Vision <= 0 and source and distance < radius * self.kind.Hearing * 0.6 then
		for _, target in Senses.targets() do
			if target.player == source then
				self:engage(target)
				return
			end
		end
	end
	-- imprecise: the farther the sound, the worse the guess
	local error = math.min(12, distance * 0.12)
	self.lastKnown = position + Vector3.new((math.random() - 0.5) * 2 * error, 0, (math.random() - 0.5) * 2 * error)
	self.nextThink = math.min(self.nextThink, os.clock() + math.random() * 0.5)
	self.pauseUntil = os.clock() + 0.2 + math.random() * 0.7
	self:setState("Investigate")
end

function Brain.engage(self: Brain, target: Senses.Target)
	self.target = target
	self.lastKnown = target.root.Position
	self.lastSeen = os.clock()
	self.awareness = 1
	if self.state ~= "Chase" and self.state ~= "Attack" and self.state ~= "Door" then
		self:setState("Chase") -- before alerting the pack: two Listeners would otherwise wake each other forever
		Net.get("Effect"):FireAllClients("sound", { name = if self.kind.Vision <= 0 then "Listener" else "ZombieAlert", position = self.head.Position })
		-- its growl pulls in the rest of the pack
		for _, mate in self.group.members do
			if mate ~= self and mate.alive and (mate.root.Position - self.root.Position).Magnitude < 42 then
				mate:hear(target.root.Position, 90, target.player)
			end
		end
	end
end

local function roamPoint(center: Vector3, radius: number): Vector3
	local angle = math.random() * math.pi * 2
	local r = radius * (0.35 + math.random() * 0.65)
	return center + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
end

function Brain.look(self: Brain, dt: number): Senses.Target?
	local facing = self.root.CFrame.LookVector
	facing = Vector3.new(facing.X, 0, facing.Z).Unit
	local best, bestRate = nil, 0
	for _, target in Senses.targets() do
		if (target.root.Position - self.root.Position).Magnitude < 110 then
			local rate = Senses.sightRate(self.head, facing, self.kind, target, self.target ~= nil and self.target.player == target.player)
			if rate > bestRate then
				best, bestRate = target, rate
			end
		end
	end
	if best then
		self.awareness = math.min(1, self.awareness + bestRate * dt * (if self.state == "Dormant" then 0.5 else 1))
		self.suspect = best.player
	else
		self.awareness = math.max(0, self.awareness - dt * 0.35)
		if self.awareness <= 0 then
			self.suspect = nil
		end
	end
	return best
end

-- Wind-up, then the hit only lands if the victim is still in reach, in front and not behind a wall.
function Brain.strike(self: Brain, target: Senses.Target)
	self.attacking = true
	self.nextAttack = os.clock() + self.kind.AttackCooldown
	self:setState("Attack")
	self.nav:stop()
	self.model:SetAttribute("AttackId", ((self.model:GetAttribute("AttackId") :: number?) or 0) + 1)
	Net.get("Effect"):FireAllClients("sound", { name = "ZombieAttack", position = self.head.Position })
	task.delay(self.kind.Windup, function()
		self.attacking = false
		if not self.alive or os.clock() < self.staggerUntil or target.humanoid.Health <= 0 or not target.root.Parent then
			return
		end
		local offset = target.root.Position - self.root.Position
		local flatOffset = Vector3.new(offset.X, 0, offset.Z)
		local inFront = flatOffset.Magnitude < 1.5 or self.root.CFrame.LookVector:Dot(flatOffset.Unit) > 0.2
		if offset.Magnitude <= self.kind.AttackRange + 1.6 and inFront and Senses.lineOfSight(self.head.Position, target.root.Position) then
			Survival.damage(target.player, self.kind.Damage * (0.85 + math.random() * 0.3), self.kind.BleedChance, self.root.Position)
		end
	end)
end

function Brain.face(self: Brain, point: Vector3)
	local position = self.root.Position
	local dir = Vector3.new(point.X - position.X, 0, point.Z - position.Z)
	if dir.Magnitude > 0.3 then
		self.root.CFrame = self.root.CFrame:Lerp(CFrame.lookAlong(position, dir.Unit), 0.45)
	end
end

-- If a closed door is what stops us, pound on it.
function Brain.tryDoor(self: Brain): boolean
	local part = self.nav:obstacleAhead(4.5)
	local door = (part and Doors.get(part)) or (if self.nav.stuck > 0 then Doors.near(self.root.Position, 6) else nil)
	if not door then
		return false
	end
	if os.clock() >= self.nextAttack then
		self.nextAttack = os.clock() + self.kind.AttackCooldown
		self.nav:stop()
		self:face(door.panel.Position)
		self.model:SetAttribute("AttackId", ((self.model:GetAttribute("AttackId") :: number?) or 0) + 1)
		task.delay(self.kind.Windup, function()
			if self.alive then
				Doors.hit(door, self.kind.Damage * 1.1)
			end
		end)
	end
	return true
end

function Brain.chase(self: Brain, seen: Senses.Target?, now: number)
	local target = self.target
	if not target or target.humanoid.Health <= 0 or not target.root.Parent then
		self.target = nil
		self.awareness = 0
		self:setState("Search")
		self.searchUntil = now + 8
		return
	end
	if seen and seen.player == target.player then
		self.lastKnown = target.root.Position
		self.lastSeen = now
	elseif seen and (seen.root.Position - self.root.Position).Magnitude < 18 then
		self.target = seen
		target = seen
		self.lastKnown = seen.root.Position
		self.lastSeen = now
	end
	if self.siege then
		-- the horde never loses the trail, but still needs a door or a clear line to hurt anyone
		self.lastKnown = target.root.Position
		self.lastSeen = math.max(self.lastSeen, now - 1.5)
	end
	local visible = now - self.lastSeen < 0.6
	local offset = target.root.Position - self.root.Position
	if offset.Magnitude <= self.kind.AttackRange and visible then
		self:face(target.root.Position)
		if now >= self.nextAttack then
			self:strike(target)
		else
			self.nav:stop()
		end
		return
	end
	self:setState("Chase")
	local goal = self.lastKnown :: Vector3
	if visible then
		-- lead a running target a little so runners cut corners
		local velocity = target.root.AssemblyLinearVelocity
		goal = target.root.Position + Vector3.new(velocity.X, 0, velocity.Z) * math.clamp(offset.Magnitude / 60, 0, 0.5)
	end
	local result = self.nav:goTo(goal, if visible then 2.5 else 3.5)
	if result ~= "arrived" and (self.nav.stuck > 0 or self.nav.mode == "path") and self:tryDoor() then
		return
	end
	local lost = now - self.lastSeen
	if (result == "arrived" and not visible) or lost > 9 or (result == "blocked" and lost > 3) then
		self:setState("Search")
		self.searchUntil = now + 9 + math.random() * 6
		self.searchPoint = nil
	elseif result == "blocked" then
		-- target is somewhere unreachable: crowd below it instead of freezing
		self.nav.failures = 0
		self.nav:compute(target.root.Position - Vector3.new(0, target.root.Position.Y - self.root.Position.Y, 0))
	end
end

-- Nearest living player still defending the place under siege.
function Brain.siegeTarget(self: Brain): Senses.Target?
	local best, bestDistance = nil, math.huge
	for _, target in Senses.targets() do
		if target.humanoid.Health > 0 and (target.root.Position - self.group.home).Magnitude < 130 then
			local distance = (target.root.Position - self.root.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = target, distance
			end
		end
	end
	return best
end

function Brain.think(self: Brain, now: number)
	local dt = math.min(now - self.lastThink, 1)
	self.lastThink = now
	if not self.alive or self.attacking or now < self.staggerUntil then
		return
	end
	local seen = self:look(dt)
	if seen and self.awareness >= 1 and self.state ~= "Chase" and self.state ~= "Attack" then
		self:engage(seen)
	end

	if self.siege and self.state ~= "Chase" and self.state ~= "Attack" then
		local prey = self:siegeTarget()
		if prey then
			self:engage(prey)
		end
	end

	local state = self.state
	if state == "Chase" or state == "Attack" then
		self:chase(seen, now)
	elseif state == "Dormant" then
		if self.awareness > 0.3 and seen then
			self:face(seen.root.Position)
		end
	elseif state == "Investigate" then
		if seen and self.awareness > 0.25 then
			self.lastKnown = seen.root.Position
		end
		if now < self.pauseUntil then
			self.nav:stop()
			self:face(self.lastKnown :: Vector3)
			return
		end
		local result = self.nav:goTo(self.lastKnown :: Vector3, 5)
		if self.nav.stuck > 0 and self:tryDoor() then
			return
		end
		if result == "arrived" or result == "blocked" or now - self.stateAt > 28 then
			self:setState("Search")
			self.searchUntil = now + 7 + math.random() * 6
			self.searchPoint = nil
		end
	elseif state == "Search" then
		if now > self.searchUntil then
			self.target = nil
			self.lastKnown = nil
			self:setState("Wander")
			return
		end
		if now < self.pauseUntil then
			return
		end
		if not self.searchPoint then
			self.searchPoint = roamPoint(self.lastKnown or self.root.Position, 20)
		end
		local result = self.nav:goTo(self.searchPoint :: Vector3, 3)
		if result ~= "moving" or self.nav.stuck > 1 then
			self.searchPoint = nil
			self.pauseUntil = now + 0.8 + math.random() * 1.4
			self.nav:stop()
		end
	else -- Wander: the pack shares a destination, each keeps its own offset
		if seen and self.awareness > 0.3 then
			self.nav:stop()
			self:face(seen.root.Position)
			return
		end
		if now < self.pauseUntil then
			return
		end
		local group = self.group
		if not group.goal or now > group.goalUntil then
			group.goal = roamPoint(group.home, group.roam)
			group.goalUntil = now + 16 + math.random() * 14
		end
		local result = self.nav:goTo((group.goal :: Vector3) + self.offset, 4)
		if result ~= "moving" or self.nav.stuck > 2 then
			self.nav:stop()
			self.nav.stuck = 0
			self.pauseUntil = now + 2.5 + math.random() * 6
			if result == "blocked" then
				group.goalUntil = 0
				self.nav.failures = 0
			end
		end
	end
end

function Brain.stagger(self: Brain, duration: number)
	self.staggerUntil = math.max(self.staggerUntil, os.clock() + duration)
	self.nav:stop()
	self.model:SetAttribute("HitId", ((self.model:GetAttribute("HitId") :: number?) or 0) + 1)
end

-- Thrown to the ground: helpless for a moment, then gets up. Lying still also interrupts its attack.
function Brain.knockDown(self: Brain, push: Vector3)
	local now = os.clock()
	if now < self.downUntil then
		return
	end
	local duration = 2.1 + math.random() * 0.5
	self.downUntil = now + duration
	local side = if push.Magnitude > 0.1 then self.root.CFrame:VectorToObjectSpace(push.Unit).Z else 1
	self.model:SetAttribute("DownStyle", if side >= -0.2 then 1 else 2)
	self.model:SetAttribute("DownFor", duration)
	self.model:SetAttribute("DownId", ((self.model:GetAttribute("DownId") :: number?) or 0) + 1)
	self:stagger(duration)
end

function Brain.destroy(self: Brain)
	self.alive = false
	self.nav:destroy()
end

return Brain
