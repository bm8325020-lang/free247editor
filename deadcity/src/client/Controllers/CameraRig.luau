--!strict
-- First-person camera with head bob, recoil and shake; the arms hang from it (see Viewmodel).
-- Also drives the menu and death shots and keeps the body turned to where the player looks.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local State = require(script.Parent.State)
local Viewmodel = require(script.Parent.Viewmodel)

local CameraRig = {}
local player = Players.LocalPlayer
local yaw, pitch = 0, -0.1
local recoil, recoilTarget = 0, 0
local shakePower = 0
local jolt, joltTarget = Vector3.zero, Vector3.zero -- pitch, yaw, roll pushed by blows
local fovPunch = 0
local height, fov = 1.75, 72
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

local hidden = -1
local hiddenBody: Model? = nil
local hiddenCheck = 0
local function showBody(character: Model, transparency: number)
	hiddenCheck += 1
	if hidden == transparency and hiddenBody == character and hiddenCheck % 20 ~= 0 then
		return
	end
	hidden, hiddenBody = transparency, character
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and part.LocalTransparencyModifier ~= transparency then
			part.LocalTransparencyModifier = transparency
		end
	end
	local head = character:FindFirstChild("Head")
	local lamp = head and head:FindFirstChild("Flashlight")
	if lamp and lamp:IsA("SpotLight") then
		lamp.Range = if transparency > 0 then 0 else 60 -- on this screen the torch in the hand does the lighting
	end
end

local stride, walking = 0, 0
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
		Viewmodel.hide()
		menuCamera(camera, now)
		return
	end
	if data.dead then
		-- slow overhead orbit of the body
		Viewmodel.hide()
		showBody(character, 0)
		local center = root.Position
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
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector2.new(velocity.X, velocity.Z).Magnitude
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	local sprinting = player:GetAttribute("Stance") == "sprint" and humanoid.MoveDirection.Magnitude > 0.1
	height += ((if data.crouching then 0.35 else 1.75) - height) * ease
	fov += ((if data.aiming then 50 elseif sprinting then 80 else 72) - fov) * ease

	-- thumbs turn slowly: a swing carries the view to whoever it is meant for
	local prey = data.meleeTarget
	if prey and now < data.faceCameraUntil and not data.aiming and prey.Parent then
		local offset = prey.Position - root.Position
		local wanted = math.atan2(-offset.X, -offset.Z)
		local gap = (wanted - yaw + math.pi) % (2 * math.pi) - math.pi
		if offset.Magnitude > 1 then
			yaw += gap * math.min(1, dt * (if data.touch then 11 else 3.5))
		end
	end

	-- follow vertically with a little lag so stairs do not jolt the view
	local base = root.Position + Vector3.new(0, height, 0)
	local previous = focus
	local follow = if previous and (previous - base).Magnitude < 6 then Vector3.new(base.X, previous.Y + (base.Y - previous.Y) * math.min(1, dt * 16), base.Z) else base
	focus = follow
	stride = stride + dt * (if sprinting then 11.5 else 8) * math.clamp(speed / 9, 0, 1.4)
	walking += ((if grounded then math.clamp(speed / 12, 0, 1.4) else 0) - walking) * math.min(1, dt * 8)
	local bob = Vector3.new(math.cos(stride) * 0.05, -math.abs(math.sin(stride)) * 0.11, 0) * walking * (if data.aiming then 0.3 else 1)

	local heading = CFrame.Angles(0, yaw, 0)
	local rotation = heading * CFrame.Angles(pitch + recoil, 0, 0)
	local eye = CFrame.new(follow + heading:VectorToWorldSpace(bob + Vector3.new(0, 0, -0.25))) * rotation * CFrame.Angles(jolt.X, jolt.Y, jolt.Z + math.cos(stride) * 0.006 * walking)
	camera.FieldOfView = fov + fovPunch
	camera.CFrame = eye * shakeOffset(now)
	camera.Focus = CFrame.new(follow)
	data.cameraYaw = yaw

	local map = workspace:FindFirstChild("Map")
	params.FilterDescendantsInstances = { map :: any }
	local ahead = workspace:Raycast(eye.Position, eye.LookVector * 2.6, params)
	local wall = if ahead and ahead.Instance.CanCollide then 1 - ahead.Distance / 2.6 else 0
	showBody(character, 1)
	Viewmodel.update(character, eye, speed, grounded, wall, dt)

	-- the body always faces where the eyes do
	humanoid.AutoRotate = false
	if humanoid.Health > 0 and not root.Anchored then
		root.CFrame = CFrame.new(root.Position) * heading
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
