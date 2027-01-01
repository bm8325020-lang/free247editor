--!strict
-- Over-the-shoulder camera with collision, recoil and shake. Also drives the menu and death shots,
-- and turns the character towards the camera while fighting.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Ambience = require(script.Parent.Ambience)
local State = require(script.Parent.State)

local CameraRig = {}
local player = Players.LocalPlayer
local yaw, pitch = 0, -0.1
local recoil, recoilTarget = 0, 0
local shakePower = 0
local jolt, joltTarget = Vector3.zero, Vector3.zero -- pitch, yaw, roll pushed by blows
local fovPunch = 0
local distance, shoulder, height, fov = 7.8, 2.5, 2.2, 70
local focus: Vector3? = nil
local lookTouch: InputObject? = nil
local lastTouch = Vector2.zero
local stick = Vector2.zero

local MENU_SHOT_TIME = 11
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include

function CameraRig.kick(amount: number)
	recoilTarget += math.rad(amount)
	-- part of the climb stays until the player pulls it back down
	pitch += math.rad(amount * 0.22)
	yaw += math.rad((math.random() - 0.42) * amount * 0.55)
	fovPunch = math.min(7, fovPunch + amount * 1.5)
end

-- Directional knock in degrees: a swing that lands drags the view with it, a blow taken throws it.
function CameraRig.jolt(up: number, side: number, roll: number, zoom: number?)
	joltTarget += Vector3.new(math.rad(up), math.rad(side), math.rad(roll))
	fovPunch = math.clamp(fovPunch + (zoom or 0), -6, 7)
end

function CameraRig.yaw(): number
	return yaw
end

function CameraRig.shake(power: number)
	shakePower = math.min(1.6, math.max(shakePower, power))
end

local function shakeOffset(now: number): CFrame
	local p = shakePower * shakePower
	if p < 0.0005 then
		return CFrame.identity
	end
	return CFrame.Angles(
		math.noise(now * 17, 1) * 0.09 * p,
		math.noise(now * 17, 2) * 0.09 * p,
		math.noise(now * 17, 3) * 0.12 * p
	)
end

-- Slow dolly through the hand-placed "MenuShot" markers.
local function menuCamera(camera: Camera, now: number)
	local shots = CollectionService:GetTagged("MenuShot")
	if #shots == 0 then
		return
	end
	table.sort(shots, function(a, b)
		return a.Name < b.Name
	end)
	local index = math.floor(now / MENU_SHOT_TIME) % #shots + 1
	local t = now % MENU_SHOT_TIME / MENU_SHOT_TIME
	local shot = shots[index] :: BasePart
	camera.FieldOfView = 58
	camera.CFrame = shot.CFrame * CFrame.new((t - 0.5) * 5, 0, -t * 7) * CFrame.Angles(0, (0.5 - t) * 0.1, 0)
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local data = State.data
	local now = os.clock()
	shakePower = math.max(0, shakePower - dt * 2.1)

	local free = data.playing and not data.panelOpen and not GuiService.MenuIsOpen
	if data.touch then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	else
		UserInputService.MouseBehavior = if free then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = not free
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not data.playing and not data.dead or not character or not humanoid or not root then
		focus = nil
		menuCamera(camera, now)
		return
	end
	if data.dead then
		-- slow overhead orbit of the body
		local center = focus or root.Position
		local angle = now * 0.08
		camera.CFrame = CFrame.lookAt(center + Vector3.new(math.cos(angle) * 9, 7, math.sin(angle) * 9), center)
		return
	end

	if free then
		if not data.touch then
			local delta = UserInputService:GetMouseDelta()
			local sensitivity = 0.0034 * (if data.aiming then 0.6 else 1)
			yaw -= delta.X * sensitivity
			pitch -= delta.Y * sensitivity
		end
		if stick.Magnitude > 0.12 then
			yaw -= stick.X * dt * (if data.aiming then 1.6 else 3)
			pitch += stick.Y * dt * (if data.aiming then 1 else 1.9)
		end
	end
	pitch = math.clamp(pitch, math.rad(-72), math.rad(68))
	recoil += (recoilTarget - recoil) * math.min(1, dt * 26)
	recoilTarget *= math.max(0, 1 - dt * 7)
	jolt += (joltTarget - jolt) * math.min(1, dt * 34)
	joltTarget *= math.max(0, 1 - dt * 9)
	fovPunch *= math.max(0, 1 - dt * 9)

	local ease = math.min(1, dt * 11)
	local sprinting = player:GetAttribute("Stance") == "sprint" and humanoid.MoveDirection.Magnitude > 0.1
	-- rooms are small: stay close so that walls do not fill the screen
	local indoors = Ambience.indoors
	distance += ((if data.aiming then 4.1 elseif indoors then 5.4 else 7.6) - distance) * ease
	shoulder += ((if data.aiming then 1.9 elseif indoors then 2.7 else 3) - shoulder) * ease
	height += ((if data.crouching then 1.2 elseif data.aiming then 2.1 else 2.8) - height) * ease
	fov += ((if data.aiming then 50 elseif sprinting then 76 else 70) - fov) * ease

	local base = root.Position + Vector3.new(0, height, 0)
	local previous = focus
	-- follow vertically with a little lag so stairs do not jolt the view
	local follow = if previous and (previous - base).Magnitude < 12
		then Vector3.new(base.X, previous.Y + (base.Y - previous.Y) * math.min(1, dt * 14), base.Z)
		else base
	focus = follow

	local rotation = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch + recoil, 0, 0)
	local map = workspace:FindFirstChild("Map")
	params.FilterDescendantsInstances = if map then { map, workspace.Terrain } else { workspace.Terrain }
	-- focus -> shoulder -> back, each step shortened by whatever is in the way
	local right = rotation.RightVector * shoulder
	local side = workspace:Spherecast(follow, 0.45, right, params)
	local shoulderPoint = follow + (if side then right.Unit * math.max(0, side.Distance - 0.1) else right)
	local back = -rotation.LookVector * distance
	local wall = workspace:Spherecast(shoulderPoint, 0.45, back, params)
	local position = shoulderPoint + (if wall then back.Unit * math.max(0.4, wall.Distance - 0.15) else back)

	camera.FieldOfView = fov + fovPunch
	camera.CFrame = CFrame.new(position) * rotation * CFrame.Angles(jolt.X, jolt.Y, jolt.Z) * shakeOffset(now)
	camera.Focus = CFrame.new(follow)
	data.cameraYaw = yaw

	-- hide our own body when the camera is pushed into it
	local near = math.clamp((3 - (position - follow).Magnitude) / 1.4, 0, 1)
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and part.LocalTransparencyModifier ~= near then
			part.LocalTransparencyModifier = near
		end
	end

	local facing = data.aiming or now < data.faceCameraUntil
	humanoid.AutoRotate = not facing
	if facing and humanoid.Health > 0 then
		-- melee turns towards the picked target, guns always follow the crosshair
		local heading = yaw
		local prey = data.meleeTarget
		if prey and prey.Parent and not data.aiming then
			local offset = prey.Position - root.Position
			heading = math.atan2(-offset.X, -offset.Z)
		end
		local target = CFrame.new(root.Position) * CFrame.Angles(0, heading, 0)
		root.CFrame = root.CFrame:Lerp(target, math.min(1, dt * 18))
	end
end

function CameraRig.start()
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			stick = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	-- touch look: any finger that starts on the right half and is not on a button
	UserInputService.TouchStarted:Connect(function(input, processed)
		local camera = workspace.CurrentCamera
		if not processed and not lookTouch and camera and input.Position.X > camera.ViewportSize.X * 0.42 then
			lookTouch = input
			lastTouch = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.TouchMoved:Connect(function(input)
		if input == lookTouch and State.data.playing and not State.data.panelOpen then
			local point = Vector2.new(input.Position.X, input.Position.Y)
			local delta = point - lastTouch
			lastTouch = point
			local sensitivity = 0.0075 * (if State.data.aiming then 0.55 else 1)
			yaw -= delta.X * sensitivity
			pitch -= delta.Y * sensitivity
		end
	end)
	UserInputService.TouchEnded:Connect(function(input)
		if input == lookTouch then
			lookTouch = nil
		end
	end)
	player.CharacterAdded:Connect(function(character)
		local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		if root then
			task.wait(0.1)
			local _, y = root.CFrame:ToOrientation()
			yaw, pitch = y, -0.12
		end
	end)
	RunService:BindToRenderStep("SurvivalCamera", Enum.RenderPriority.Camera.Value + 1, step)
end

return CameraRig
