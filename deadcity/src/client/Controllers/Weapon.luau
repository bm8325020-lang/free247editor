--!strict
-- Turns "attack held" into swings and shots. Hits are only proposed here; the server decides.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Weapons = require(Shared.Weapons)
local CameraRig = require(script.Parent.CameraRig)
local Effects = require(script.Parent.Effects)
local RigAnimator = require(script.Parent.RigAnimator)
local SoundPlayer = require(script.Parent.SoundPlayer)
local State = require(script.Parent.State)
local Viewmodel = require(script.Parent.Viewmodel)
local Visuals = require(script.Parent.Visuals)

local Weapon = {}
local player = Players.LocalPlayer
local held, pressed = false, false
local nextAttack, nextShove = 0, 0
local comboStep, lastSwing = 0, 0
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

-- Ray that passes through glass and foliage, and ignores what stands between camera and character.
function Weapon.trace(origin: Vector3, direction: Vector3, range: number): (Vector3, Instance?, Vector3)
	local character = player.Character
	params.FilterDescendantsInstances = { character :: any, workspace:FindFirstChild("Dynamic") :: any }
	local from, left = origin, range
	for _ = 1, 5 do
		local hit = workspace:Raycast(from, direction * left, params)
		if not hit then
			break
		end
		if not hit.Instance:GetAttribute("SeeThrough") and hit.Instance.Transparency < 0.95 or hit.Instance:FindFirstAncestor("Zombies") then
			return hit.Position, hit.Instance, hit.Normal
		end
		left -= hit.Distance + 0.1
		from = hit.Position + direction * 0.1
		if left <= 0 then
			break
		end
	end
	return origin + direction * range, nil, -direction
end

local function spreadDirection(forward: Vector3, degrees: number): Vector3
	local angle = math.random() * math.pi * 2
	local tilt = math.rad(degrees) * math.sqrt(math.random())
	return (CFrame.lookAlong(Vector3.zero, forward) * CFrame.Angles(0, 0, angle) * CFrame.Angles(tilt, 0, 0)).LookVector
end

type Prey = { root: BasePart, distance: number, direction: Vector3 }
-- Zombies in front of us, nearest first. Same test as the server, a little more generous.
local function inReach(root: BasePart, heading: Vector3, range: number, arc: number): { Prey }
	local list = {}
	local folder = workspace:FindFirstChild("Zombies")
	for _, model in if folder then folder:GetChildren() else {} do
		local body = model:FindFirstChild("HumanoidRootPart")
		if body and body:IsA("BasePart") and model:GetAttribute("State") ~= "Dead" then
			local offset = body.Position - root.Position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			if flat.Magnitude <= range + body.Size.Y * 0.5 - 1 and math.abs(offset.Y) < 6 and (flat.Magnitude < 1.5 or heading:Dot(flat.Unit) > math.cos(math.rad(arc / 2))) then
				table.insert(list, { root = body, distance = flat.Magnitude, direction = if flat.Magnitude > 0.1 then flat.Unit else heading })
			end
		end
	end
	table.sort(list, function(a, b)
		return a.distance < b.distance
	end)
	return list
end

-- The camera looks over the shoulder, so something already at arm's length stands beside the crosshair, not under it.
-- Up to this distance the gun points at the body in front of the player instead.
local POINT_BLANK, POINT_BLANK_ARC = 11, 64
local function pointBlank(character: Model, forward: Vector3, from: Vector3): Vector3?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local flat = Vector3.new(forward.X, 0, forward.Z)
	if not root or flat.Magnitude < 0.05 then
		return nil
	end
	for _, prey in inReach(root, flat.Unit, POINT_BLANK, POINT_BLANK_ARC) do
		local model = prey.root.Parent :: Instance
		local chest = (model:FindFirstChild("UpperTorso") or prey.root) :: BasePart
		local offset = chest.Position - from
		if offset.Magnitude > 0.1 then
			local _, part = Weapon.trace(from, offset.Unit, offset.Magnitude + 2)
			if part and part:IsDescendantOf(model) then
				return offset.Unit -- a wall in between means no assist
			end
		end
	end
	return nil
end

local function shoot(id: string, character: Model)
	local weapon = Weapons[id]
	local camera = workspace.CurrentCamera :: Camera
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local forward = camera.CFrame.LookVector
	-- start past the character so cover behind us never eats the bullet
	local skip = math.max(0, (head.Position - camera.CFrame.Position):Dot(forward))
	local origin = camera.CFrame.Position + forward * skip
	local center, aimedAt = Weapon.trace(origin, forward, weapon.range :: number)
	if not aimedAt or not aimedAt:FindFirstAncestor("Zombies") then
		local close = pointBlank(character, forward, head.Position)
		if close then
			origin, forward = head.Position, close
			center = Weapon.trace(origin, forward, weapon.range :: number)
		end
	end
	local spread = (if State.data.aiming then weapon.aimSpread else weapon.spread) :: number * (1 + State.data.bloom * 0.9)
	local pellets, points = {}, {}
	for index = 1, weapon.pellets :: number do
		local point, part, normal = Weapon.trace(origin, spreadDirection(forward, spread), weapon.range :: number)
		pellets[index] = { point = point, part = part }
		points[index] = { point = point, part = part, normal = normal }
	end
	Net.get("Fire"):FireServer(center - head.Position, pellets)
	Viewmodel.shot()
	Effects.localShot(id, points)
	CameraRig.kick((weapon.recoil :: number) * (if State.data.aiming then 0.75 else 1))
	CameraRig.shake(if id == "Shotgun" then 0.7 else 0.34)
	State.data.bloom = math.min(1, State.data.bloom + (if id == "Shotgun" then 0.8 else 0.34))
	if id == "Shotgun" then
		Visuals.punch(5)
	end
end

-- Contact is felt on this screen at once; damage is still decided by the server.
local function contact(id: string, root: BasePart, heavy: boolean, side: number)
	local weapon = Weapons[id]
	local prey = inReach(root, root.CFrame.LookVector, weapon.range, weapon.arc :: number)
	if prey[1] then
		for index = 1, math.min(#prey, weapon.maxTargets :: number) do
			local target = prey[index]
			Effects.meleeHit(target.root.Position + Vector3.new(0, if heavy then 1.7 else 1.1, 0) - target.direction * 0.7, target.direction, id, heavy)
		end
		Viewmodel.hitStop(if heavy then 0.1 else 0.06)
		RigAnimator.hitStop(if heavy then 0.11 elseif id == "Fists" then 0.035 else 0.065)
		CameraRig.jolt(if heavy then -3.4 else -0.9, if heavy then 0 else side * 2.2, if heavy then 0 else side * 1.6, if heavy then -4 else -2)
		CameraRig.shake(if heavy then 0.62 else 0.38)
		if heavy then
			Visuals.punch(5)
		end
		return
	end
	-- nothing alive in reach: the weapon may still strike the wall
	local origin = root.Position + Vector3.new(0, 1, 0)
	local point, part, normal = Weapon.trace(origin, root.CFrame.LookVector, weapon.range * 0.72)
	if part and id ~= "Fists" then
		Effects.wallHit(point, normal, part)
		RigAnimator.hitStop(0.05)
		CameraRig.shake(0.3)
	end
end

local function attack()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	local id = (player:GetAttribute("Equipped") :: string?) or "Fists"
	local weapon = Weapons[id]
	local now = os.clock()
	if not weapon or now < nextAttack then
		return
	end
	State.data.faceCameraUntil = now + (if weapon.class == "gun" then 0.9 else 0.5)
	if weapon.class == "melee" then
		if ((player:GetAttribute("Stamina") :: number?) or 0) < (weapon.stamina or 0) then
			nextAttack = now + 0.3
			SoundPlayer.play("Breath")
			return
		end
		nextAttack = now + weapon.cooldown
		comboStep = if now - lastSwing < 1.5 then comboStep % 3 + 1 else 1
		lastSwing = now
		local heavy = comboStep == 3
		local side = if comboStep == 1 then 1 else -1
		local root = humanoid.RootPart :: BasePart
		-- turn to whoever is closest to where the camera looks, and lean into the blow
		local yaw = CameraRig.yaw()
		local heading = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		local prey = inReach(root, heading, weapon.range + 2.5, if State.data.touch then 200 else 90)[1] -- thumbs are slow to turn the camera: on phones the body finds the target
		State.data.meleeTarget = if prey then prey.root else nil
		if prey and prey.distance > 3.2 then
			root.AssemblyLinearVelocity += prey.direction * math.min(16, (prey.distance - 2.4) * 6)
		end
		RigAnimator.swing(comboStep)
		Viewmodel.swing(comboStep, math.min(0.62, weapon.cooldown * 0.95))
		CameraRig.jolt(if heavy then 1.6 else 0.3, if heavy then 0 else -side * 1.1, 0)
		SoundPlayer.at("Swing", root.Position, if heavy then 1.25 else 1)
		Net.get("Melee"):FireServer()
		task.delay(weapon.windup, function()
			if player.Character == character and humanoid.Health > 0 then
				contact(id, root, heavy, side)
			end
		end)
		return
	end
	if ((player:GetAttribute("Mag") :: number?) or 0) <= 0 then
		nextAttack = now + 0.35
		SoundPlayer.play("DryFire")
		if ((player:GetAttribute("Reserve") :: number?) or 0) > 0 then
			Net.get("Reload"):FireServer()
		end
		return
	end
	nextAttack = now + weapon.cooldown
	shoot(id, character)
end

function Weapon.shove()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	local now = os.clock()
	if not humanoid or not root or humanoid.Health <= 0 or now < nextShove or State.data.panelOpen or ((player:GetAttribute("Stamina") :: number?) or 0) < Config.Shove.Stamina * 0.5 then
		return
	end
	nextShove = now + Config.Shove.Cooldown
	nextAttack = math.max(nextAttack, now + 0.35)
	local yaw = CameraRig.yaw()
	local heading = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local prey = inReach(root, heading, Config.Shove.Range + 1, if State.data.touch then 200 else 100)[1]
	State.data.meleeTarget = if prey then prey.root else nil
	State.data.faceCameraUntil = now + 0.45
	RigAnimator.shove()
	Viewmodel.shove()
	SoundPlayer.at("Swing", root.Position, 0.7)
	Net.get("Shove"):FireServer()
	task.delay(0.14, function()
		if prey then
			CameraRig.jolt(-1.4, 0, 0, -3)
			CameraRig.shake(0.4)
			SoundPlayer.at("Thud", root.Position)
		end
	end)
end

function Weapon.setHeld(on: boolean)
	held = on
	if on then
		pressed = true
	end
end

-- Next/previous owned weapon, fists included.
function Weapon.cycle(direction: number)
	local owned = Weapon.owned()
	local current = table.find(owned, (player:GetAttribute("Equipped") :: string?) or "Fists") or 1
	Net.get("Equip"):FireServer(owned[(current - 1 + direction) % #owned + 1])
end

function Weapon.owned(): { string }
	local owned = { "Fists" }
	for _, slot in State.data.inventory.slots do
		if Weapons[slot.id] and not table.find(owned, slot.id) then
			table.insert(owned, slot.id)
		end
	end
	return owned
end

function Weapon.start()
	RunService.Heartbeat:Connect(function(dt)
		local data = State.data
		data.bloom = math.max(0, data.bloom - dt * 2.4)
		if not data.playing or data.panelOpen then
			held, pressed = false, false
			return
		end
		local weapon = Weapons[(player:GetAttribute("Equipped") :: string?) or "Fists"]
		-- melee repeats while held; guns fire once per click, except on touch where holding keeps firing
		if pressed or held and weapon and (weapon.class == "melee" or data.touch) then
			attack()
			pressed = false
		end
	end)
end

return Weapon
