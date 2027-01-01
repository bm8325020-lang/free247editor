--!strict
-- Procedural animation layered over keyframe walks, for players and zombies.
-- It edits joint Transforms after the Animator has run, so nothing has to be uploaded and a whole
-- horde costs a few dozen CFrame writes per frame. Distant rigs are skipped.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local Bodies = require(script.Parent.Bodies)
local Motion = require(script.Parent.Motion)
local SoundPlayer = require(script.Parent.SoundPlayer)

local RigAnimator = {}
local rad, sin, clamp = math.rad, math.sin, math.clamp
local A = CFrame.Angles

local JOINTS = {
	"Root", "Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist",
	"RightHip", "RightKnee", "LeftHip", "LeftKnee",
}

type Rig = {
	model: Model, joints: { [string]: any }, zombie: boolean, root: BasePart, humanoid: Humanoid,
	tracks: { [string]: AnimationTrack }, current: string?, seed: number,
	attackAt: number, attackId: number, hitAt: number, hitId: number, deadAt: number?, scale: number,
	shotAt: number, shotId: number, reloadAt: number, reloadFor: number, blend: number, nextVoice: number, nextStep: number,
	freezeUntil: number, shoveAt: number, shoveId: number, downAt: number, downId: number, downFor: number, side: number,
	wallAt: number, squeeze: number, press: number, body: Bodies.Body?,
	pen: Motion.Pen, style: Motion.Style?, state: string, alertAt: number, searchK: number, restK: number, fast: number,
	step: number, animator: Animator?, hurt: number, health: number, tired: number, still: number, turn: number, airAt: number, landAt: number, landK: number,
	useAt: number, useId: number, useFor: number, useKind: string, reachAt: number, reachId: number, reachFor: number, reachLow: number, move: Vector3,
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
		tracks = {}, current = nil, seed = (model:GetAttribute("Seed") :: number?) or math.random() * 100,
		attackAt = -10, attackId = (model:GetAttribute("AttackId") :: number?) or 0,
		hitAt = -10, hitId = (model:GetAttribute("HitId") :: number?) or 0,
		deadAt = nil, scale = (model:GetAttribute("BodyScale") :: number?) or 1,
		shotAt = -10, shotId = (model:GetAttribute("ShotId") :: number?) or 0,
		reloadAt = -10, reloadFor = 1, blend = 0, nextVoice = os.clock() + 1 + math.random() * 6, nextStep = 0,
		freezeUntil = 0, shoveAt = -10, shoveId = (model:GetAttribute("ShoveId") :: number?) or 0,
		downAt = -10, downId = (model:GetAttribute("DownId") :: number?) or 0, downFor = 1, side = 1,
		wallAt = 0, squeeze = 0, press = 0, body = nil,
		pen = nil :: any, style = nil, state = "", alertAt = -10, searchK = 0, restK = 0, fast = 0,
		step = 1, animator = nil, hurt = 0, health = humanoid.Health, tired = 0, still = 0, turn = 0, airAt = 0, landAt = -10, landK = 0,
		useAt = -10, useId = (model:GetAttribute("UseId") :: number?) or 0, useFor = 1, useKind = "",
		reachAt = -10, reachId = (model:GetAttribute("ReachId") :: number?) or 0, reachFor = 1, reachLow = 0, move = Vector3.zero,
	}
	rig.pen = {
		mix = function(name, goal, weight)
			local joint = rig.joints[name]
			if joint and weight > 0.001 then
				joint.Transform = joint.Transform:Lerp(goal, math.min(weight, 1))
			end
		end,
		add = function(name, delta)
			local joint = rig.joints[name]
			if joint then
				joint.Transform *= delta
			end
		end,
	}
	rig.animator = humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator", 3) :: Animator?
	if zombie then
		local style = Motion.style((model:GetAttribute("Kind") :: string?) or "Walker", rig.seed)
		rig.style = style
		local animator = rig.animator
		if animator then
			for name, id in { idle = style.idle, walk = style.walk, run = style.run } do
				local animation = Instance.new("Animation")
				animation.AnimationId = "rbxassetid://" .. id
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
			task.spawn(function()
				if not model:GetAttribute("Body") then
					model:GetAttributeChangedSignal("Body"):Wait()
				end
				local name = model:GetAttribute("Body")
				if name then
					rig.body = Bodies.wear(model, name :: string)
				end
			end)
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

-- How cramped a zombie is by the wall or closed door ahead. Limbs and heads have no collision of their own,
-- so the pose has to keep them on the right side of it.
local WALL_REACH = 4
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Include
wallParams.RespectCanCollide = true
local function feelWall(rig: Rig, now: number, dt: number)
	if now >= rig.wallAt then
		rig.wallAt = now + 0.12
		local map = workspace:FindFirstChild("Map")
		rig.press = 0
		if map then
			wallParams.FilterDescendantsInstances = { map }
			local frame = rig.root.CFrame
			for _, turn in { 0, 0.5, -0.5 } do
				local direction = (frame * CFrame.Angles(0, turn, 0)).LookVector
				local hit = workspace:Raycast(frame.Position + Vector3.new(0, 0.9, 0), direction * WALL_REACH, wallParams)
				if hit then
					rig.press = math.max(rig.press, WALL_REACH - math.abs((hit.Position - frame.Position):Dot(hit.Normal)))
				end
			end
		end
	end
	rig.squeeze += (rig.press - rig.squeeze) * math.min(1, dt * 14)
end

local curve = Motion.curve

-- 0..1 through the step, 0 = right foot landing. Read from the animation, so limps fall on the right leg.
local function stepPhase(track: AnimationTrack): number
	if track.Length <= 0 then
		return 0
	end
	local id = tonumber(string.match((track.Animation :: Animation).AnimationId, "%d+")) or 0
	return (track.TimePosition / track.Length - (Motion.Strike[id] or 0)) % 1
end

local function deathPose(rig: Rig, t: number, style: number, push: Vector3)
	local s = rig.scale
	local drop = rig.humanoid.HipHeight + rig.root.Size.Y / 2 - 0.55 * s
	local fall = clamp((t - 0.12) / 0.62, 0, 1)
	fall = fall * fall
	local bounce = if t > 0.74 and t < 1 then sin((t - 0.74) / 0.26 * math.pi) * 0.12 else 0
	local buckle = curve(t, { { 0, 0 }, { 0.3, 1 }, { 0.8, 0.35 } })
	local slide = push * (1 - (1 - clamp(t / 0.85, 0, 1)) ^ 2) -- carried along by the blow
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
	local base = rig.joints.Root
	if base then
		base.Transform = CFrame.new(slide) * base.Transform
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
		-- killed on the ground: it just stops moving
		local already = now - rig.downAt < rig.downFor + 20 and (rig.deadAt :: number) - rig.downAt < rig.downFor - 0.5
		local style = (model:GetAttribute(if already then "DownStyle" else "DeathStyle") :: number?) or 1
		deathPose(rig, if already then 1.1 else math.min(now - (rig.deadAt :: number), 1.1), style, if already then Vector3.zero else (model:GetAttribute("DeathPush") :: Vector3?) or Vector3.zero)
		return
	end
	local downId = (model:GetAttribute("DownId") :: number?) or 0
	if downId ~= rig.downId then
		rig.downId, rig.downAt, rig.downFor = downId, now, (model:GetAttribute("DownFor") :: number?) or 2
		task.delay(0.55, SoundPlayer.at, "BodyFall", rig.root.Position, 0.8)
	end
	local lying = now - rig.downAt
	if lying < rig.downFor then
		playBase(rig, "idle", 0.8)
		-- the way up is the way down, slower
		local left = rig.downFor - lying
		deathPose(rig, if left < 0.9 then left / 0.9 * 1.05 else math.min(lying * 1.25, 1.1), (model:GetAttribute("DownStyle") :: number?) or 1, Vector3.zero)
		if left > 0.9 then -- clawing at the air
			offset(rig, "RightShoulder", A(rad(22) * sin(now * 7 + rig.seed), 0, 0))
			offset(rig, "LeftShoulder", A(rad(22) * sin(now * 6 + rig.seed * 2), 0, 0))
		end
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
	local style = rig.style :: Motion.Style
	if state ~= rig.state then
		if state == "Chase" and rig.state ~= "Attack" and rig.state ~= "Door" and rig.state ~= "" then
			rig.alertAt = now
		end
		rig.state = state
	end
	rig.fast += ((if speed > 11.5 then 1 else 0) - rig.fast) * math.min(1, dt * 5)
	rig.searchK += ((if state == "Search" then 1 else 0) - rig.searchK) * math.min(1, dt * 4)
	rig.restK += ((if state == "Dormant" and speed < 0.8 then 1 else 0) - rig.restK) * math.min(1, dt * (if speed > 0.8 then 7 else 2.5))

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
	local base = rig.current and rig.tracks[rig.current]
	if base and rig.current ~= "idle" then
		Motion.gait(rig.pen, style, stepPhase(base), clamp(speed / 3, 0, 1), rig.fast, rig.scale)
	end
	Motion.rest(rig.pen, style, t, rig.restK, rig.scale)
	if rig.searchK > 0.01 then
		Motion.search(rig.pen, t, rig.searchK)
	end

	feelWall(rig, now, dt)
	local cramped = clamp(rig.squeeze / 1.4, 0, 1) -- 1 = the wall is within arm's length
	-- runners only reach out at the last moment; until then the arms belong to the run
	local reach = rig.blend * (if kind == "Brute" then 0.55 else 0.85) * (1 - rig.fast * (if kind == "Runner" then 0.85 else 0.45))
	if reach > 0.02 then
		local bob = sin(t * 5) * 0.12
		mix(rig, "RightShoulder", A(rad(82) + bob + twitch * 0.3, 0, -rad(6)), reach)
		mix(rig, "LeftShoulder", A(rad(68) - bob + twitch * 0.25, 0, rad(8)), reach)
		mix(rig, "RightElbow", A(rad(18) + bob, 0, 0), reach)
		mix(rig, "LeftElbow", A(rad(30) - bob, 0, 0), reach)
	end
	if cramped > 0.02 then
		-- hands up against the surface, body held back from it
		mix(rig, "RightElbow", A(rad(105), 0, 0), cramped * reach)
		mix(rig, "LeftElbow", A(rad(112), 0, 0), cramped * reach)
		offset(rig, "Waist", A(rad(14) * cramped * rig.blend, 0, 0))
		offset(rig, "Root", CFrame.new(0, 0, math.min(1.7, rig.squeeze * 0.75)))
	end

	local attackId = (model:GetAttribute("AttackId") :: number?) or 0
	if attackId ~= rig.attackId then
		rig.attackId = attackId
		rig.attackAt = now
	end
	local length = if kind == "Brute" then 1.15 elseif kind == "Runner" then 0.62 else 0.85
	local a = (now - rig.attackAt) / length
	if a < 1 then
		Motion.strike(rig.pen, Motion.attack(rig.seed, rig.attackId, cramped), a, cramped)
	end
	local seen = (now - rig.alertAt) / 0.9
	if seen < 1 and a >= 1 then
		Motion.alert(rig.pen, style, seen)
	end

	local hitId = (model:GetAttribute("HitId") :: number?) or 0
	if hitId ~= rig.hitId then
		rig.hitId = hitId
		rig.hitAt = now
	end
	local h = (now - rig.hitAt) / 0.6
	if h < 1 then
		-- snaps away from the blow in two frames, then sags back; the head lags behind the chest
		local from = (model:GetAttribute("HitFrom") :: Vector3?) or Vector3.zAxis
		local jerk = curve(h, { { 0, 0 }, { 0.1, 1 }, { 0.3, 0.75 }, { 1, 0 } })
		local whip = curve(h, { { 0, 0 }, { 0.06, -0.5 }, { 0.24, 1.1 }, { 0.55, 0.3 }, { 1, 0 } })
		local side = if hitId % 2 == 0 then 1 else -1
		offset(rig, "Root", CFrame.new(from.X * 0.35 * jerk, -0.22 * jerk, from.Z * 0.35 * jerk) * A(rad(10) * from.Z * jerk, 0, -rad(10) * from.X * jerk))
		offset(rig, "Waist", A(rad(38) * from.Z * jerk, rad(34) * jerk * side, -rad(30) * from.X * jerk))
		offset(rig, "Neck", A(rad(40) * from.Z * whip, -rad(38) * whip * side, -rad(28) * from.X * whip))
		mix(rig, "RightShoulder", A(rad(35), 0, rad(58)), jerk * 0.8)
		mix(rig, "LeftShoulder", A(rad(20), 0, -rad(64)), jerk * 0.8)
		offset(rig, "RightKnee", A(-rad(26) * jerk, 0, 0))
		offset(rig, "LeftHip", A(rad(20) * jerk, 0, 0))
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

	-- how the whole body carries itself
	local heading = if speed > 0.5 then rig.root.CFrame:VectorToObjectSpace(velocity) / math.max(speed, 1) else Vector3.zero
	rig.move = rig.move:Lerp(heading, math.min(1, dt * 9))
	rig.turn += (clamp(rig.root.AssemblyAngularVelocity.Y, -6, 6) / 6 * 1.5 - rig.turn) * math.min(1, dt * 6)
	rig.still = if speed < 0.8 then rig.still + dt else 0
	local stamina = (player and player:GetAttribute("Stamina") :: number?) or 100
	rig.tired += (clamp((45 - stamina) / 45, 0, 1) - rig.tired) * math.min(1, dt * 2)
	local health = rig.humanoid.Health
	rig.hurt += (clamp((38 - health) / 26, 0, 1) - rig.hurt) * math.min(1, dt * 3)
	if health < rig.health - 3 then
		rig.hitAt, rig.side = now, if math.random() < 0.5 then 1 else -1
	end
	rig.health = health
	local phase = 0
	if speed > 0.8 and rig.animator then
		local best = 0
		for _, track in rig.animator:GetPlayingAnimationTracks() do
			if track.Looped and track.Length < 1 and track.WeightCurrent > best then
				best, phase = track.WeightCurrent, stepPhase(track)
			end
		end
	end
	local gunUp = weapon and weapon.class == "gun" and stance == "aim"
	Motion.carry(rig.pen, {
		speed = speed, side = rig.move.X, ahead = -rig.move.Z, turn = rig.turn, stance = if gunUp then "aim" else (stance :: string?) or "walk",
		tired = rig.tired, hurt = rig.hurt, phase = phase, still = rig.still,
		armed = id ~= "Fists",
	}, now)
	if rig.humanoid.FloorMaterial == Enum.Material.Air then
		if rig.airAt == 0 then
			rig.airAt = now
		end
	elseif rig.airAt > 0 then
		if now - rig.airAt > 0.25 then
			rig.landAt, rig.landK = now, clamp((now - rig.airAt) / 0.8, 0.35, 1)
		end
		rig.airAt = 0
	end
	local landed = (now - rig.landAt) / 0.38
	if landed < 1 then
		Motion.land(rig.pen, rig.landK * curve(landed, { { 0, 0 }, { 0.22, 1 }, { 1, 0 } }))
	end

	if weapon and weapon.class == "gun" then
		local aiming = stance == "aim" or now - rig.shotAt < 0.8
		rig.blend += ((if aiming then 1 else 0) - rig.blend) * math.min(1, dt * 12)
		local shotId = (model:GetAttribute("ShotId") :: number?) or 0
		if shotId ~= rig.shotId then
			rig.shotId = shotId
			rig.shotAt = now
		end
		local since = now - rig.shotAt
		-- sharp rise, slower settle
		local recoil = if since < 0.03 then since / 0.03 else math.max(0, 1 - (since - 0.03) / (if id == "Shotgun" then 0.42 else 0.2)) ^ 2
		local kick = recoil * (if id == "Shotgun" then 26 else 17)
		offset(rig, "Waist", A(rad(if id == "Shotgun" then 13 else 5) * recoil, rad(if id == "Shotgun" then 9 else 3) * recoil, 0))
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
			rig.step = (model:GetAttribute("SwingStep") :: number?) or 1
		end
		if now < rig.freezeUntil then
			rig.attackAt += dt -- hit stop: the weapon bites for a few hundredths before following through
		end
		local a = (now - rig.attackAt) / math.min(0.6, weapon.cooldown * 0.85)
		if a < 1 then
			local side = if rig.attackId % 2 == 0 then 1 else -1
			if id == "Fists" then
				-- straight punches from a guard, alternating hands
				local push = curve(a, { { 0, 0 }, { 0.14, -0.15 }, { 0.3, 1 }, { 0.5, 0.9 }, { 1, 0 } })
				local lead, rear = if side == 1 then "Right" else "Left", if side == 1 then "Left" else "Right"
				local guard = curve(a, { { 0, 0 }, { 0.12, 1 }, { 0.8, 1 }, { 1, 0 } })
				mix(rig, lead .. "Shoulder", A(rad(45 + 45 * push), 0, rad(8) * -side), guard)
				mix(rig, lead .. "Elbow", A(rad(95 * (1 - math.max(0, push))), 0, 0), guard)
				mix(rig, rear .. "Shoulder", A(rad(48), 0, rad(6) * side), guard)
				mix(rig, rear .. "Elbow", A(rad(105), 0, 0), guard)
				offset(rig, "Waist", A(-rad(10) * push, rad(28) * push * side, 0))
			else
				Motion.swing(rig.pen, id, rig.step, a)
			end
		end
	end

	-- shove: both palms out, weight behind them
	local shoveId = (model:GetAttribute("ShoveId") :: number?) or 0
	if player ~= Players.LocalPlayer and shoveId ~= rig.shoveId then
		rig.shoveId, rig.shoveAt = shoveId, now
	end
	local s = (now - rig.shoveAt) / 0.5
	if s < 1 then
		local push = curve(s, { { 0, 0 }, { 0.16, 0.25 }, { 0.34, 1 }, { 0.55, 0.9 }, { 1, 0 } })
		mix(rig, "RightShoulder", A(rad(88), 0, -rad(6)), push)
		mix(rig, "LeftShoulder", A(rad(88), 0, rad(6)), push)
		mix(rig, "RightElbow", A(rad(70 * (1 - push)), 0, 0), math.min(1, push * 2))
		mix(rig, "LeftElbow", A(rad(70 * (1 - push)), 0, 0), math.min(1, push * 2))
		offset(rig, "Waist", A(-rad(22) * push, 0, 0))
		offset(rig, "LeftHip", A(rad(26) * push, 0, 0))
	end

	local useId = (model:GetAttribute("UseId") :: number?) or 0
	if useId ~= rig.useId then
		rig.useId, rig.useAt = useId, now
		rig.useFor, rig.useKind = (model:GetAttribute("UseFor") :: number?) or 1, (model:GetAttribute("UseKind") :: string?) or "eat"
	end
	local using = (now - rig.useAt) / rig.useFor
	if using < 1 then
		Motion.use(rig.pen, rig.useKind, using)
	end
	local reachId = (model:GetAttribute("ReachId") :: number?) or 0
	if reachId ~= rig.reachId then
		rig.reachId, rig.reachAt = reachId, now
		rig.reachFor, rig.reachLow = (model:GetAttribute("ReachFor") :: number?) or 0.7, (model:GetAttribute("ReachLow") :: number?) or 0
	end
	local reaching = (now - rig.reachAt) / rig.reachFor
	if reaching < 1 and speed < 3 then
		Motion.reach(rig.pen, reaching, if stance == "crouch" then 0 else rig.reachLow)
	end
	local flinch = (now - rig.hitAt) / 0.5
	if flinch < 1 then
		Motion.flinch(rig.pen, flinch, rig.side)
	end

	if player == Players.LocalPlayer and speed > 2 and now > rig.nextStep and rig.humanoid.FloorMaterial ~= Enum.Material.Air then
		rig.nextStep = now + clamp(5.2 / speed, 0.26, 0.9)
		if stance ~= "crouch" then
			SoundPlayer.at("Step", rig.root.Position - Vector3.new(0, 2.5, 0), if stance == "sprint" then 1.5 else 0.8)
		end
	end
end

-- Immediate local feedback: the swing starts on the click, not when the server answers.
function RigAnimator.swing(step: number)
	local character = Players.LocalPlayer.Character
	local rig = character and rigs[character]
	if rig then
		rig.attackId += 1
		rig.attackAt = os.clock()
		rig.step = step
	end
end

function RigAnimator.shove()
	local character = Players.LocalPlayer.Character
	local rig = character and rigs[character]
	if rig then
		rig.shoveAt = os.clock()
	end
end

-- Holds our own swing for a moment at the instant of contact.
function RigAnimator.hitStop(duration: number)
	local character = Players.LocalPlayer.Character
	local rig = character and rigs[character]
	if rig then
		rig.freezeUntil = os.clock() + duration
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
	task.spawn(Bodies.preload)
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
			else
				if not rig.deadAt then
					rig.deadAt = now
					task.delay(0.72, SoundPlayer.at, "BodyFall", rig.root.Position)
				end
				deathPose(rig, math.min(now - (rig.deadAt :: number), 1.1), 2, Vector3.zero)
			end
			if rig.body then
				Bodies.pose(model, rig.body, rig.joints)
			end
		end
	end)
end

return RigAnimator
