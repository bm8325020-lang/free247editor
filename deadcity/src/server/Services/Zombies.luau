--!strict
-- Population: where, when and how many zombies exist; damage and death; the AI scheduler.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local AI = script.Parent.Parent.AI
local Brain = require(AI.Brain)
local Navigator = require(AI.Navigator)
local Senses = require(AI.Senses)
local Noise = require(script.Parent.Noise)
local PlayerData = require(script.Parent.PlayerData)

local Z = Config.Zombies
local Zombies = {}

type SpawnPoint = { position: Vector3, size: number, roam: number, kinds: string?, dormant: boolean, readyAt: number, group: Brain.Group?, indoor: boolean }
local points: { SpawnPoint } = {}
local active: { [Model]: Brain.Brain } = {}
local count = 0
local folder: Folder
Zombies.enabled = true
local quiet: { center: Vector3, radius: number, untilTime: number }? = nil

-- Nobody new appears around `center` for a while: a scripted scene is going on there.
function Zombies.quiet(center: Vector3?, radius: number?, seconds: number?)
	quiet = if center then { center = center, radius = radius or 100, untilTime = os.clock() + (seconds or 60) } else nil
end

local function pickKind(allowed: string?): string
	if allowed and allowed ~= "" then
		local options = string.split(allowed, ",")
		return options[math.random(#options)]
	end
	local night = Senses.isNight()
	local total, weights = 0, {}
	for name, kind in Config.ZombieTypes do
		local weight = kind.Weight * (if night and name == "Runner" then 2 elseif night and name == "Listener" then 1.5 else 1)
		weights[name] = weight
		total += weight
	end
	local pick = math.random() * total
	for name, weight in weights do
		pick -= weight
		if pick <= 0 then
			return name
		end
	end
	return "Walker"
end

local DISABLED = {
	Enum.HumanoidStateType.Climbing, Enum.HumanoidStateType.Swimming, Enum.HumanoidStateType.Seated,
	Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Flying,
	Enum.HumanoidStateType.PlatformStanding, Enum.HumanoidStateType.Jumping,
}

function Zombies.spawn(position: Vector3, kindName: string, group: Brain.Group, dormant: boolean): Brain.Brain?
	local templates = (ServerStorage :: any).Zombies:FindFirstChild(kindName)
	local variants = templates and templates:GetChildren()
	if not variants or #variants == 0 then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }
	local ground = workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), params)
	if not ground then
		return nil
	end
	local kind = Config.ZombieTypes[kindName]
	local model = variants[math.random(#variants)]:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.MaxHealth = kind.Health
	humanoid.Health = kind.Health
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	for _, state in DISABLED do
		humanoid:SetStateEnabled(state, false)
	end
	model:SetAttribute("Kind", kindName)
	model:SetAttribute("Seed", math.random() * 100) -- its own way of walking, the same for everyone watching
	model.Name = "Zombie"
	local height = humanoid.HipHeight + root.Size.Y / 2
	model:PivotTo(CFrame.new(ground.Position + Vector3.new(0, height + 0.1, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
	model:AddTag("Zombie")
	model.Parent = folder
	root:SetNetworkOwner(nil)
	local brain = Brain.new(model, kindName, group, dormant)
	table.insert(group.members, brain)
	active[model] = brain
	count += 1
	return brain
end

local function remove(brain: Brain.Brain)
	if active[brain.model] then
		active[brain.model] = nil
		count -= 1
	end
	local index = table.find(brain.group.members, brain)
	if index then
		table.remove(brain.group.members, index)
	end
	brain:destroy()
end

local function die(brain: Brain.Brain, killer: Player?, direction: Vector3?, force: number?)
	local model = brain.model
	remove(brain)
	model:RemoveTag("Zombie")
	-- it falls the way it was hit: struck from the front it goes onto its back, from behind onto its face
	local push = Vector3.new(if direction then direction.X else 0, 0, if direction then direction.Z else 0)
	local style = math.random(1, 3)
	if push.Magnitude > 0.1 then
		push = brain.root.CFrame:VectorToObjectSpace(push.Unit)
		style = if push.Z > 0.45 then 1 elseif push.Z < -0.45 then 2 else 3
	end
	model:SetAttribute("DeathStyle", style)
	model:SetAttribute("DeathPush", push * math.clamp((force or 12) / 9, 0.6, 3.4))
	model:SetAttribute("State", "Dead") -- last: clients start the fall on this
	-- freeze the corpse where it stands; the fall itself is animated on the clients
	brain.root.Anchored = true
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	Net.get("Effect"):FireAllClients("sound", { name = "ZombieDeath", position = brain.head.Position })
	if killer then
		local profile = PlayerData.get(killer)
		if profile then
			profile.kills += 1
			PlayerData.progress(killer).kills += 1
			PlayerData.addScrap(killer, Config.Scrap.Kill[brain.kindName] or 5)
			killer:SetAttribute("Kills", profile.kills)
		end
	end
	task.delay(Z.CorpseTime, function()
		model:Destroy()
	end)
end

function Zombies.fromPart(part: Instance): Brain.Brain?
	local model = part:FindFirstAncestorOfClass("Model")
	while model and not active[model] do
		model = model:FindFirstAncestorOfClass("Model")
	end
	return if model then active[model] else nil
end

function Zombies.all(): { [Model]: Brain.Brain }
	return active
end

function Zombies.count(): number
	return count
end

-- Shove or blow that only moves: no damage, interrupts whatever it was doing.
function Zombies.push(brain: Brain.Brain, direction: Vector3, knockback: number, stagger: number, floor: boolean)
	if not brain.alive then
		return
	end
	local push = Vector3.new(direction.X, 0, direction.Z)
	if push.Magnitude > 0.01 then
		brain.root.AssemblyLinearVelocity += push.Unit * knockback / brain.kind.Scale ^ 2
		brain.model:SetAttribute("HitFrom", brain.root.CFrame:VectorToObjectSpace(push.Unit))
	end
	if floor and brain.kindName ~= "Brute" then
		brain:knockDown(push)
	else
		brain:stagger(stagger / brain.kind.Scale)
	end
end

function Zombies.damage(brain: Brain.Brain, amount: number, attacker: Player?, direction: Vector3?, knockback: number?, floor: boolean?)
	if not brain.alive then
		return
	end
	brain.humanoid.Health = math.max(0, brain.humanoid.Health - amount)
	if brain.humanoid.Health <= 0 then
		die(brain, attacker, direction, knockback)
		return
	end
	local heavy = amount / brain.kind.Health
	if direction and direction.Magnitude > 0.01 then
		brain.model:SetAttribute("HitFrom", brain.root.CFrame:VectorToObjectSpace(direction.Unit))
	end
	if floor and brain.kindName ~= "Brute" then
		brain:knockDown(direction or Vector3.zero)
	elseif heavy > 0.1 then
		brain:stagger(math.clamp(heavy * 1.5, 0.3, 0.85))
	end
	if knockback and direction then
		local push = Vector3.new(direction.X, 0, direction.Z)
		if push.Magnitude > 0.01 then
			brain.root.AssemblyLinearVelocity += push.Unit * knockback / brain.kind.Scale ^ 2
		end
	end
	-- being hit always reveals the attacker
	if attacker then
		for _, target in Senses.targets() do
			if target.player == attacker then
				brain:engage(target)
			end
		end
	end
end

-- A spawn is allowed only where no player could see it happen.
local function hidden(position: Vector3, targets: { Senses.Target }): boolean
	for _, target in targets do
		local offset = position - target.head.Position
		if offset.Magnitude < Z.SpawnMin then
			return false
		end
		local look = target.head.CFrame.LookVector
		local camera = target.player:GetAttribute("Look") :: Vector3?
		if camera then
			look = camera
		end
		local inView = look:Dot(offset.Unit) > 0.35
		if (inView or offset.Magnitude < Z.UnseenDistance) and Senses.lineOfSight(target.head.Position, position + Vector3.new(0, 3, 0)) then
			return false
		end
	end
	return true
end

local function populate()
	local targets = Senses.targets()
	if #targets == 0 or not Zombies.enabled then
		return
	end
	local now = os.clock()
	local limit = math.min(Z.MaxActive, Z.MaxPerPlayer * #targets)
	local night = Senses.isNight()
	local candidates = {}
	for _, point in points do
		if point.group and #point.group.members == 0 then
			point.group = nil
			point.readyAt = now + Z.GroupCooldown * (if night then 0.6 else 1)
		end
		local calm = quiet ~= nil and now < quiet.untilTime and (point.position - quiet.center).Magnitude < quiet.radius
		if not calm and not point.group and now >= point.readyAt then
			for _, target in targets do
				local distance = (target.root.Position - point.position).Magnitude
				if distance > Z.SpawnMin and distance < Z.SpawnMax then
					table.insert(candidates, point)
					break
				end
			end
		end
	end
	if #candidates == 0 then
		return
	end
	-- a few random tries per tick: most failures just mean that the spot is in sight
	local point: SpawnPoint? = nil
	local size = 0
	for _ = 1, 6 do
		local try = candidates[math.random(#candidates)]
		size = math.max(1, try.size + (if night and not try.indoor then 1 else 0) + math.random(-1, 1))
		if count + size <= limit and hidden(try.position, targets) then
			point = try
			break
		end
	end
	if not point then
		return
	end
	local group: Brain.Group = { members = {}, home = point.position, roam = point.roam, goal = nil, goalUntil = 0 }
	local spread = if point.indoor then 1.5 else 6
	for index = 1, size do
		local angle = index / size * math.pi * 2
		local offset = if size == 1 then Vector3.zero else Vector3.new(math.cos(angle), 0, math.sin(angle)) * spread
		Zombies.spawn(point.position + offset, pickKind(point.kinds), group, point.dormant)
	end
	if #group.members > 0 then
		point.group = group
	end
end

local function cull()
	local targets = Senses.targets()
	for _, brain in active do
		local nearest = math.huge
		for _, target in targets do
			nearest = math.min(nearest, (target.root.Position - brain.root.Position).Magnitude)
		end
		if (nearest > Z.DespawnDistance and not brain.siege) or brain.root.Position.Y < -60 then
			local model = brain.model
			remove(brain)
			model:Destroy()
		end
	end
end

-- Siege: everyone runs to `center` from hidden spawn points around it. `only` limits the kinds.
function Zombies.siege(center: Vector3, amount: number, only: string?, farthest: number?): { Brain.Brain }
	local sent = {}
	local targets = Senses.targets()
	local spots = {}
	-- the nearest doorsteps that nobody is looking at: help should arrive in seconds, not in minutes
	for _, reach in if farthest then { farthest, farthest * 1.6, 260 } else { 260 } do
		for _, point in points do
			local distance = (point.position - center).Magnitude
			if not point.indoor and distance > (if farthest then 40 else 70) and distance < reach and hidden(point.position, targets) then
				table.insert(spots, point.position)
			end
		end
		if #spots > 0 then
			break
		end
	end
	if #spots == 0 then
		return sent
	end
	local group: Brain.Group = { members = {}, home = center, roam = 25, goal = center, goalUntil = os.clock() + 60 }
	for _ = 1, amount do
		if count >= Z.MaxActive + 6 then
			return sent
		end
		local spot = spots[math.random(#spots)] + Vector3.new(math.random(-8, 8), 0, math.random(-8, 8))
		local roll = math.random()
		local brain = Zombies.spawn(spot, if only then pickKind(only) elseif roll < 0.5 then "Walker" elseif roll < 0.88 then "Runner" elseif roll < 0.95 then "Listener" else "Brute", group, false)
		if brain then
			brain.siege = true
			brain.lastKnown = center
			brain:setState("Investigate")
			brain.humanoid.WalkSpeed = brain.kind.ChaseSpeed
			table.insert(sent, brain)
		end
	end
	return sent
end

-- The horde goes back to ordinary senses once the siege is over.
function Zombies.endSiege()
	for _, brain in active do
		brain.siege = false
	end
end

function Zombies.clear(center: Vector3?, radius: number?)
	for _, brain in active do
		if not center or (brain.root.Position - center).Magnitude < (radius :: number) then
			local model = brain.model
			remove(brain)
			model:Destroy()
		end
	end
end

-- Think rate depends on distance: cheap far away, responsive up close. A time budget caps the frame cost.
local function schedule()
	local now = os.clock()
	local targets = Senses.targets()
	for _, brain in active do
		if now >= brain.nextThink then
			local nearest = math.huge
			for _, target in targets do
				nearest = math.min(nearest, (target.root.Position - brain.root.Position).Magnitude)
			end
			local interval = if nearest < 45 then 0.12 elseif nearest < 110 then 0.28 else 0.8
			brain.nextThink = now + interval * (0.85 + math.random() * 0.3)
			brain:think(now)
			if os.clock() - now > 0.004 then
				break
			end
		end
	end
end

-- Tells each client how close it is to being noticed (drives the stealth indicator).
local function publishThreat()
	local threat: { [Player]: number } = {}
	for _, brain in active do
		if brain.suspect then
			local level = if brain.state == "Chase" or brain.state == "Attack" then 1 else brain.awareness * 0.95
			threat[brain.suspect] = math.max(threat[brain.suspect] or 0, level)
		end
		if brain.target and (brain.state == "Chase" or brain.state == "Attack") then
			threat[brain.target.player] = 1
		end
	end
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Threat", math.floor((threat[player] or 0) * 20) / 20)
	end
end

function Zombies.start()
	Navigator.setup()
	Senses.setup()
	folder = Instance.new("Folder")
	folder.Name = "Zombies"
	folder.Parent = workspace
	for _, marker in CollectionService:GetTagged("ZombieSpawn") do
		if marker:IsA("BasePart") then
			table.insert(points, {
				position = marker.Position,
				size = (marker:GetAttribute("Size") :: number?) or 2,
				roam = (marker:GetAttribute("Roam") :: number?) or 40,
				kinds = marker:GetAttribute("Kinds") :: string?,
				dormant = marker:GetAttribute("Dormant") == true,
				indoor = marker:GetAttribute("Indoor") == true,
				readyAt = 0,
				group = nil,
			})
		end
	end
	Noise.onNoise(function(position, radius, source)
		for _, brain in active do
			brain:hear(position, radius, source)
		end
	end)
	RunService.Heartbeat:Connect(schedule)
	task.spawn(function()
		while true do
			task.wait(Z.SpawnInterval)
			populate()
			cull()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			publishThreat()
		end
	end)
end

return Zombies
