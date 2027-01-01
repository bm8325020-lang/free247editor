--!strict
-- Procedural animation layered over keyframe walks, for players and zombies.
-- It edits joint Transforms after the Animator has run, so nothing has to be uploaded and a whole
-- horde costs a few dozen CFrame writes per frame. Distant rigs are skipped.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local SoundPlayer = require(script.Parent.SoundPlayer)

local RigAnimator = {}
local rad, sin, clamp = math.rad, math.sin, math.clamp
local A = CFrame.Angles

local ZOMBIE_ANIMS = {
	idle = "rbxassetid://616158929",
	walk = "rbxassetid://616168032",
	run = "rbxassetid://616163682",
}
local JOINTS = {
	"Root", "Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist",
	"RightHip", "RightKnee", "LeftHip", "LeftKnee",
}

type Rig = {
	model: Model, joints: { [string]: any }, zombie: boolean, root: BasePart, humanoid: Humanoid,
	tracks: { [string]: AnimationTrack }, current: string?, seed: number,
	attackAt: number, attackId: number, hitAt: number, hitId: number, deadAt: number?, scale: number,
	shotAt: number, shotId: number, reloadAt: number, reloadFor: number, blend: number, nextVoice: number, nextStep: number,
}
local rigs: { [Model]: Rig } = {}

local function collect(model: Model): { [string]: any }
	local joints = {}
	for _, item in model:GetDescendants() do
		if (item:IsA("Motor6D") or item:IsA("AnimationConstraint")) and table.find(JOINTS, item.Name) then
			joints[item.Name] = item
		end
	end
	return joints
end

local function newRig(model: Model, zombie: boolean): Rig?
	local humanoid = model:FindFirstChildOfClass("Humanoid") or model:WaitForChild("Humanoid", 5)
	local root = model:WaitForChild("HumanoidRootPart", 5)
	if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return nil
	end
	if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	end
	local rig: Rig = {
		model = model, joints = collect(model), zombie = zombie, root = root, humanoid = humanoid,
		tracks = {}, current = nil, seed = math.random() * 100,
		attackAt = -10, attackId = (model:GetAttribute("AttackId") :: number?) or 0,
		hitAt = -10, hitId = (model:GetAttribute("HitId") :: number?) or 0,
		deadAt = nil, scale = (model:GetAttribute("BodyScale") :: number?) or 1,
		shotAt = -10, shotId = (model:GetAttribute("ShotId") :: number?) or 0,
		reloadAt = -10, reloadFor = 1, blend = 0, nextVoice = os.clock() + 1 + math.random() * 6, nextStep = 0,
	}
	if zombie then
		local animator = humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator", 3)
		if animator and animator:IsA("Animator") then
			for name, id in ZOMBIE_ANIMS do
				local animation = Instance.new("Animation")
				animation.AnimationId = id
				local track = animator:LoadAnimation(animation)
				track.Looped = true
				track.Priority = Enum.AnimationPriority.Movement
				rig.tracks[name] = track
			end
		end
	end
	return rig
end

local function add(model: Instance, zombie: boolean)
	if model:IsA("Model") and not rigs[model] then
		local rig = newRig(model, zombie)
		if rig and model.Parent then
			rigs[model] = rig
		end
	end
end

local function playBase(rig: Rig, name: string, speed: number)
	local track = rig.tracks[name]
	if not track then
		return
	end
	if rig.current ~= name then
		local old = rig.current and rig.tracks[rig.current]
		if old then
			old:Stop(0.25)
		end
		track:Play(0.25)
		track.TimePosition = (rig.seed % 1) * 0.5
		rig.current = name
	end
	track:AdjustSpeed(speed)
end

local function mix(rig: Rig, name: string, goal: CFrame, weight: number)
	local joint = rig.joints[name]
	if joint then
		joint.Transform = joint.Transform:Lerp(goal, weight)
	end
end

local function offset(rig: Rig, name: string, delta: CFrame)
	local joint = rig.joints[name]
	if joint then
		joint.Transform *= delta
	end
end

-- Piecewise-linear curve over {time, value} keys.
local function curve(t: number, keys: { { number } }): number
	if t <= keys[1][1] then
		return keys[1][2]
	end
	for i = 2, #keys do
		if t <= keys[i][1] then
			local a, b = keys[i - 1], keys[i]
			local k = (t - a[1]) / (b[1] - a[1])
			k = k * k * (3 - 2 * k)
			return a[2] + (b[2] - a[2]) * k
		end
	end
	return keys[#keys][2]
end

local function deathPose(rig: Rig, t: number)
	local style = (rig.model:GetAttribute("DeathStyle") :: number?) or 1
	local s = rig.scale
	local drop = rig.humanoid.HipHeight + rig.root.Size.Y / 2 - 0.55 * s
	local fall = clamp((t - 0.12) / 0.62, 0, 1)
	fall = fall * fall
	local bounce = if t > 0.74 and t < 1 then sin((t - 0.74) / 0.26 * math.pi) * 0.12 else 0
	local buckle = curve(t, { { 0, 0 }, { 0.3, 1 }, { 0.8, 0.35 } })
	if style == 1 then -- thrown onto its back
		mix(rig, "Root", CFrame.new(0, -drop * fall + bounce, 1.2 * s * fall) * A(rad(88) * fall, 0, rad(6) * fall), 1)
		mix(rig, "RightShoulder", A(rad(40) * (1 - fall), 0, rad(75) * fall), 1)
		mix(rig, "LeftShoulder", A(rad(60) * (1 - fall), 0, -rad(55) * fall), 1)
	elseif style == 2 then -- collapses face down
		mix(rig, "Root", CFrame.new(0, -drop * fall + bounce, -1 * s * fall) * A(-rad(86) * fall, rad(10) * fall, 0), 1)
		mix(rig, "RightShoulder", A(rad(150) * fall, 0, rad(25) * fall), 1)
		mix(rig, "LeftShoulder", A(rad(25) * fall, 0, -rad(40) * fall), 1)
	else -- spins and drops on its side
		mix(rig, "Root", CFrame.new(0.5 * s * fall, -drop * fall + bounce, 0) * A(rad(20) * fall, rad(70) * fall, rad(84) * fall), 1)
		mix(rig, "RightShoulder", A(rad(70) * fall, 0, rad(20) * fall), 1)
		mix(rig, "LeftShoulder", A(rad(95) * fall, 0, 0), 1)
	end
	mix(rig, "Waist", A(-rad(18) * buckle, rad(12) * fall, 0), 1)
	mix(rig, "Neck", A(rad(25) * buckle - rad(12) * fall, rad(38) * fall, 0), 1)
	mix(rig, "RightHip", A(rad(55) * buckle, 0, rad(8) * fall), 1)
	mix(rig, "LeftHip", A(rad(35) * buckle, 0, -rad(10) * fall), 1)
	mix(rig, "RightKnee", A(-rad(95) * buckle, 0, 0), 1)
	mix(rig, "LeftKnee", A(-rad(60) * buckle, 0, 0), 1)
	mix(rig, "RightElbow", A(rad(30) * buckle, 0, 0), 1)
	mix(rig, "LeftElbow", A(rad(45) * buckle, 0, 0), 1)
end

local function zombiePose(rig: Rig, now: number, dt: number)
	local model = rig.model
	local state = (model:GetAttribute("State") :: string?) or "Wander"
	local kind = (model:GetAttribute("Kind") :: string?) or "Walker"
	if state == "Dead" then
		if not rig.deadAt then
			rig.deadAt = now
			for _, track in rig.tracks do
				track:Stop(0.1)
			end
			task.delay(0.72, SoundPlayer.at, "BodyFall", rig.root.Position)
		end
		-- the pose is static after the fall; keep writing because the animator resets transforms
		deathPose(rig, math.min(now - (rig.deadAt :: number), 1.1))
		return
	end

	local velocity = rig.root.AssemblyLinearVelocity
	local speed = Vector2.new(velocity.X, velocity.Z).Magnitude
	local hunting = state == "Chase" or state == "Attack" or state == "Door"
	if speed < 0.8 then
		playBase(rig, "idle", 0.8)
	elseif speed < 11.5 then
		playBase(rig, "walk", clamp(speed / 6.5 / rig.scale, 0.55, 1.9))
	else
		playBase(rig, "run", clamp(speed / 14 / rig.scale, 0.8, 1.5))
	end
	rig.blend += ((if hunting then 1 else 0) - rig.blend) * math.min(1, dt * 6)

	local t = now + rig.seed
	local sway = sin(t * 2.1)
	local twitch = math.noise(t * 1.7, rig.seed) -- irregular spasms
	if kind == "Listener" then
		-- folded forward, head snapping from sound to sound
		local snap = math.floor(t * 0.9)
		local side = math.noise(snap * 3.7, rig.seed) * 2
		offset(rig, "Waist", A(-rad(24) + twitch * 0.15, 0, 0))
		mix(rig, "Neck", A(rad(18) * sin(t * 9) * math.max(0, twitch), rad(70) * clamp(side, -1, 1), rad(25) * twitch), 0.8)
	elseif state == "Dormant" then
		offset(rig, "Waist", A(-rad(14) + sway * 0.03, 0, 0))
		mix(rig, "Neck", A(-rad(38) + twitch * 0.2, rad(10) * sway, rad(14)), 0.9)
	else
		offset(rig, "Waist", A(-rad(8) - rad(8) * rig.blend, sway * 0.05, sway * 0.04))
		offset(rig, "Neck", A(twitch * 0.35, twitch * 0.3, rad(12) * math.sign(rig.seed - 50)))
	end

	local reach = rig.blend * (if kind == "Brute" then 0.55 else 0.85)
	if reach > 0.02 then
		local bob = sin(t * 5) * 0.12
		mix(rig, "RightShoulder", A(rad(82) + bob + twitch * 0.3, 0, -rad(6)), reach)
		mix(rig, "LeftShoulder", A(rad(68) - bob + twitch * 0.25, 0, rad(8)), reach)
		mix(rig, "RightElbow", A(rad(18) + bob, 0, 0), reach)
		mix(rig, "LeftElbow", A(rad(30) - bob, 0, 0), reach)
	end

	local attackId = (model:GetAttribute("AttackId") :: number?) or 0
	if attackId ~= rig.attackId then
		rig.attackId = attackId
		rig.attackAt = now
	end
	local length = if kind == "Brute" then 1.15 elseif kind == "Runner" then 0.62 else 0.85
	local a = (now - rig.attackAt) / length
	if a < 1 then
		-- arms go up, torso coils back, then everything slams forward
		local lift = curve(a, { { 0, 80 }, { 0.38, 165 }, { 0.62, 35 }, { 1, 80 } })
		local lean = curve(a, { { 0, 0 }, { 0.38, 16 }, { 0.62, -38 }, { 1, 0 } })
		local other = if rig.attackId % 2 == 0 then lift else math.min(lift, 110)
		mix(rig, "RightShoulder", A(rad(lift), 0, -rad(8)), 0.95)
		mix(rig, "LeftShoulder", A(rad(other), 0, rad(8)), 0.95)
		mix(rig, "RightElbow", A(rad(25), 0, 0), 0.9)
		mix(rig, "LeftElbow", A(rad(25), 0, 0), 0.9)
		offset(rig, "Waist", A(rad(lean), rad(lean) * 0.5 * (if rig.attackId % 2 == 0 then 1 else -1), 0))
	end

	local hitId = (model:GetAttribute("HitId") :: number?) or 0
	if hitId ~= rig.hitId then
		rig.hitId = hitId
		rig.hitAt = now
	end
	local h = (now - rig.hitAt) / 0.45
	if h < 1 then
		local jerk = sin(h * math.pi) * (1 - h * 0.4)
		local side = if hitId % 2 == 0 then 1 else -1
		offset(rig, "Waist", A(rad(34) * jerk, rad(30) * jerk * side, 0))
		offset(rig, "Neck", A(rad(25) * jerk, -rad(25) * jerk * side, 0))
	end

	if now > rig.nextVoice then
		rig.nextVoice = now + (if hunting then 2.2 else 5) + math.random() * 6
		local head = model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			SoundPlayer.at(if kind == "Listener" then "Listener" else "ZombieIdle", head.Position)
		end
	end
end

local function playerPose(rig: Rig, now: number, dt: number)
	local model = rig.model
	local player = Players:GetPlayerFromCharacter(model)
	local id = (model:GetAttribute("Weapon") :: string?) or "Fists"
	local weapon = Weapons[id]
	local stance = player and player:GetAttribute("Stance")
	local look = player and player:GetAttribute("Look") :: Vector3?
	if player == Players.LocalPlayer and workspace.CurrentCamera then
		look = workspace.CurrentCamera.CFrame.LookVector
	end
	local pitch = if look then math.asin(clamp(look.Y, -0.95, 0.95)) else 0
	local velocity = rig.root.AssemblyLinearVelocity
	local speed = Vector2.new(velocity.X, velocity.Z).Magnitude

	if stance == "crouch" then
		local joint = rig.joints.Root
		if joint then
			joint.Transform = CFrame.new(0, -0.95, 0) * joint.Transform
		end
		offset(rig, "Waist", A(-rad(26), 0, 0))
		offset(rig, "Neck", A(rad(20), 0, 0))
		offset(rig, "RightHip", A(rad(58), 0, 0))
		offset(rig, "LeftHip", A(rad(42), 0, 0))
		offset(rig, "RightKnee", A(-rad(88), 0, 0))
		offset(rig, "LeftKnee", A(-rad(78), 0, 0))
	end

	if weapon and weapon.class == "gun" then
		local aiming = stance == "aim" or now - rig.shotAt < 0.8
		rig.blend += ((if aiming then 1 else 0) - rig.blend) * math.min(1, dt * 12)
		local shotId = (model:GetAttribute("ShotId") :: number?) or 0
		if shotId ~= rig.shotId then
			rig.shotId = shotId
			rig.shotAt = now
		end
		local kick = math.max(0, 1 - (now - rig.shotAt) / 0.16) * (if id == "Shotgun" then 20 else 11)
		local up = pitch * rig.blend
		-- low ready <-> aimed
		local lift = rad(42 + 48 * rig.blend + kick) + up
		if id == "Shotgun" then
			mix(rig, "RightShoulder", A(lift, 0, -rad(6)), 0.95)
			mix(rig, "RightElbow", A(rad(22 * (1 - rig.blend) + 6), 0, 0), 0.95)
			mix(rig, "LeftShoulder", A(lift + rad(4), 0, 0) * A(0, -rad(38), 0), 0.95)
			mix(rig, "LeftElbow", A(rad(28), 0, 0), 0.95)
		else
			mix(rig, "RightShoulder", A(lift, 0, -rad(4)), 0.95)
			mix(rig, "RightElbow", A(rad(10 * (1 - rig.blend)), 0, 0), 0.95)
			mix(rig, "LeftShoulder", A(lift, 0, 0) * A(0, -rad(32), 0), 0.9)
			mix(rig, "LeftElbow", A(rad(14), 0, 0), 0.9)
		end
		mix(rig, "RightWrist", CFrame.identity, 0.9)
		offset(rig, "Neck", A(up * 0.6, 0, 0))
		local r = (now - rig.reloadAt) / rig.reloadFor
		if r < 1 then
			local dip = sin(r * math.pi)
			offset(rig, "RightShoulder", A(-rad(28) * dip, 0, 0))
			offset(rig, "RightElbow", A(rad(38) * dip, 0, 0))
			mix(rig, "LeftShoulder", A(rad(40 + 30 * sin(r * 9)), 0, 0) * A(0, -rad(25), 0), dip)
			mix(rig, "LeftElbow", A(rad(70), 0, 0), dip)
		end
	elseif weapon then
		if id ~= "Fists" then
			mix(rig, "RightShoulder", A(rad(20) + sin(now * 2) * 0.03, 0, rad(4)), 0.75)
			mix(rig, "RightElbow", A(rad(58), 0, 0), 0.85)
			mix(rig, "RightWrist", CFrame.identity, 0.8)
		end
		local swingId = (model:GetAttribute("SwingId") :: number?) or 0
		if player ~= Players.LocalPlayer and swingId ~= rig.attackId then
			rig.attackId = swingId
			rig.attackAt = now
		end
		local a = (now - rig.attackAt) / math.min(0.6, weapon.cooldown * 0.85)
		if a < 1 then
			local side = if rig.attackId % 2 == 0 then 1 else -1
			if id == "Fists" then
				-- two-handed shove
				local push = curve(a, { { 0, 0 }, { 0.25, 0.3 }, { 0.42, 1 }, { 1, 0 } })
				mix(rig, "RightShoulder", A(rad(88), 0, 0), push)
				mix(rig, "LeftShoulder", A(rad(88), 0, 0), push)
				mix(rig, "RightElbow", A(rad(70 * (1 - push)), 0, 0), math.min(1, push * 2))
				mix(rig, "LeftElbow", A(rad(70 * (1 - push)), 0, 0), math.min(1, push * 2))
				offset(rig, "Waist", A(-rad(16) * push, 0, 0))
			else
				local lift = curve(a, { { 0, 25 }, { 0.32, 158 }, { 0.52, 48 }, { 0.72, 22 }, { 1, 20 } })
				local across = curve(a, { { 0, 0 }, { 0.32, 28 }, { 0.55, -42 }, { 1, 0 } })
				local twist = curve(a, { { 0, 0 }, { 0.32, 34 }, { 0.55, -40 }, { 1, 0 } })
				local elbow = curve(a, { { 0, 55 }, { 0.32, 75 }, { 0.52, 8 }, { 1, 55 } })
				mix(rig, "RightShoulder", A(rad(lift), 0, rad(across * side * 0.6)), 1)
				mix(rig, "RightElbow", A(rad(elbow), 0, 0), 1)
				mix(rig, "LeftShoulder", A(rad(lift * 0.35), 0, 0), 0.5)
				offset(rig, "Waist", A(-rad(10) * sin(a * math.pi), -rad(twist) * side, 0))
				offset(rig, "Neck", A(0, rad(twist) * side * 0.7, 0))
			end
		end
	end

	if player == Players.LocalPlayer and speed > 2 and now > rig.nextStep and rig.humanoid.FloorMaterial ~= Enum.Material.Air then
		rig.nextStep = now + clamp(5.2 / speed, 0.26, 0.9)
		if stance ~= "crouch" then
			SoundPlayer.at("Step", rig.root.Position - Vector3.new(0, 2.5, 0), if stance == "sprint" then 1.5 else 0.8)
		end
	end
end

-- Immediate local feedback: the swing starts on the click, not when the server answers.
function RigAnimator.swing()
	local character = Players.LocalPlayer.Character
	local rig = character and rigs[character]
	if rig then
		rig.attackId += 1
		rig.attackAt = os.clock()
	end
end

function RigAnimator.reload(player: Player, duration: number)
	local character = player.Character
	local rig = character and rigs[character]
	if rig then
		rig.reloadAt = os.clock()
		rig.reloadFor = duration
	end
end

function RigAnimator.start()
	for _, model in CollectionService:GetTagged("Zombie") do
		task.spawn(add, model, true)
	end
	CollectionService:GetInstanceAddedSignal("Zombie"):Connect(function(model)
		add(model, true)
	end)
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			add(character, false)
		end)
		if player.Character then
			task.spawn(add, player.Character, false)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end

	RunService.PreSimulation:Connect(function(dt)
		local now = os.clock()
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		for model, rig in rigs do
			if not model.Parent then
				rigs[model] = nil
				continue
			end
			if (rig.root.Position - eye).Magnitude > 190 then
				continue
			end
			if rig.zombie then
				zombiePose(rig, now, dt)
			elseif rig.humanoid.Health > 0 then
				playerPose(rig, now, dt)
			end
		end
	end)
end

return RigAnimator
