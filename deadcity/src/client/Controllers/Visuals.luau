--!strict
-- Camera and air effects Roblox has no switch for: motion blur, focus, volumetric shafts, floating particles,
-- emergency beacons, and the fallback for texture images that fail to load.
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Ambience = require(script.Parent.Ambience)
local State = require(script.Parent.State)

local Visuals = {}
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local punch = 0 -- extra blur from blows and blasts

function Visuals.punch(amount: number)
	punch = math.min(14, math.max(punch, amount))
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = SMOKE
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

local function fade(peak: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, peak), NumberSequenceKeypoint.new(0.75, peak), NumberSequenceKeypoint.new(1, 1) })
end

-- A box of air that travels with the camera: dust that catches the light, ash, blown leaves, ground mist.
local function buildAir(light: boolean)
	local box = Instance.new("Part")
	box.Name = "Air"
	box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch, box.CastShadow = true, false, false, false, false
	box.Transparency = 1
	box.Size = Vector3.new(44, 16, 44)
	local quality = if light then 0.4 else 1
	local parts = {
		motes = emitter(box, {
			Size = NumberSequence.new(0.035), Transparency = fade(0.25), Lifetime = NumberRange.new(5, 9), Rate = 46 * quality, Speed = NumberRange.new(0.1, 0.6), SpreadAngle = Vector2.new(180, 180),
			Color = ColorSequence.new(Color3.fromRGB(255, 232, 196)), LightEmission = 0.35, LightInfluence = 0.7, Drag = 0.3,
		}),
		ash = emitter(box, {
			Size = NumberSequence.new(0.055), Transparency = fade(0.3), Lifetime = NumberRange.new(6, 10), Rate = 14 * quality, Speed = NumberRange.new(0.6, 1.6), SpreadAngle = Vector2.new(60, 60), EmissionDirection = Enum.NormalId.Bottom,
			Color = ColorSequence.new(Color3.fromRGB(96, 92, 88)), LightInfluence = 1, Acceleration = Vector3.new(0.5, -0.15, 0.3), RotSpeed = NumberRange.new(-90, 90),
		}),
		mist = emitter(box, {
			Size = NumberSequence.new(9, 15), Transparency = fade(0.965), Lifetime = NumberRange.new(7, 11), Rate = 5 * quality, Speed = NumberRange.new(0.4, 1.2), SpreadAngle = Vector2.new(180, 8),
			Color = ColorSequence.new(Color3.fromRGB(196, 196, 200)), LightInfluence = 1, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-6, 6),
		}),
	}
	box.Parent = workspace.Terrain
	return box, parts
end

local function beacons()
	local list = CollectionService:GetTagged("Beacon")
	table.sort(list, function(a, b)
		return (a :: BasePart).Color.R > (b :: BasePart).Color.R
	end)
	task.spawn(function()
		while true do
			for index, part in list do
				local light = part:FindFirstChildOfClass("PointLight")
				if light then
					-- under three flashes a second in total: fast strobes are a seizure risk
					light.Brightness = 0.35 + Ambience.dark * 1.9;
					(part :: BasePart).Transparency = 0
					task.wait(0.22)
					light.Brightness = 0;
					(part :: BasePart).Transparency = 0.5
				end
				task.wait(0.2 + index * 0.02)
			end
			if #list == 0 then
				return
			end
		end
	end)
end

local function candles()
	local lights = {}
	for _, light in CollectionService:GetTagged("Candle") do
		table.insert(lights, { light = light :: PointLight, base = (light :: PointLight).Brightness, seed = math.random() * 50 })
	end
	task.spawn(function()
		while #lights > 0 do
			task.wait(0.06)
			for _, c in lights do
				c.light.Brightness = c.base * (1 + math.noise(os.clock() * 4, c.seed) * 0.5)
			end
		end
	end)
end

-- If the texture images are unavailable (still in review, or removed), fall back to the stock materials and sky
-- instead of showing blank surfaces.
local function verifyImages()
	local probes, byId = {}, {}
	for _, variant in MaterialService:GetChildren() do
		local probe = variant:GetAttribute("Probe")
		if type(probe) == "string" then
			byId[probe] = byId[probe] or {}
			byId[probe][variant.Name] = true
			table.insert(probes, probe)
		end
	end
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		table.insert(probes, sky.SkyboxFt)
	end
	local failed, missing = 0, {}
	pcall(function()
		ContentProvider:PreloadAsync(probes :: any, function(id, status)
			if status ~= Enum.AssetFetchStatus.Failure and status ~= Enum.AssetFetchStatus.TimedOut then
				return
			end
			failed += 1
			if byId[id] then
				for name in byId[id] do
					missing[name] = true
				end
			elseif sky and id == sky.SkyboxFt then
				Ambience.skiesReady = false
				sky:Destroy()
				local stock = Instance.new("Sky")
				stock.SunAngularSize, stock.MoonAngularSize, stock.StarCount = 9, 9, 1800
				stock.Parent = Lighting
			end
		end)
	end)
	if next(missing) then
		for _, part in workspace:GetDescendants() do
			if part:IsA("BasePart") and missing[part.MaterialVariant] then
				part.MaterialVariant = ""
			end
		end
	end
	if failed > 0 then
		warn(`Visuals: {failed} texture image(s) unavailable, using stock materials for them`)
	end
end

function Visuals.start()
	local blur = Lighting:FindFirstChild("MotionBlur") :: BlurEffect?
	local depth = Lighting:FindFirstChildOfClass("DepthOfFieldEffect") :: DepthOfFieldEffect?
	local light = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if light and depth then
		depth.Enabled = false -- phones: the cost is not worth it on a small screen
	end
	local air, particles = buildAir(light)
	local cones, shafts = CollectionService:GetTagged("LampCone"), CollectionService:GetTagged("SunShaft")
	for _, item in CollectionService:GetTagged("Atmospheric") do
		if light and item:IsA("ParticleEmitter") then
			item.Rate *= 0.5
		end
	end
	beacons()
	candles()
	task.spawn(verifyImages)

	local lastLook: Vector3? = nil
	local smear, coneLevel, shaftLevel, coneCheck = 0, -1, -1, 0
	local function setBeams(list: { Instance }, level: number)
		for _, item in list do
			local beam = item :: Beam
			-- a flat beam gives itself away from inside: fade it as the camera walks under it
			local anchor = beam.Parent :: BasePart
			local camera = workspace.CurrentCamera
			local offset = if camera then anchor.Position - camera.CFrame.Position else Vector3.zero
			local near = if item:HasTag("LampCone") then math.clamp((Vector2.new(offset.X, offset.Z).Magnitude - 14) / 16, 0, 1) else 1
			local alpha = 1 - (1 - (beam:GetAttribute("Alpha") :: number)) * level * near
			beam.Enabled = level * near > 0.02
			beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, alpha), NumberSequenceKeypoint.new(0.55, alpha + (1 - alpha) * 0.55), NumberSequenceKeypoint.new(1, 1) })
		end
	end
	RunService:BindToRenderStep("SurvivalVisuals", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local cf = camera.CFrame
		air.CFrame = CFrame.new(cf.Position + cf.LookVector * 14)
		particles.motes.Enabled = Ambience.dark < 0.7 or Ambience.indoors
		particles.ash.Enabled = not Ambience.indoors
		particles.mist.Enabled = not Ambience.indoors

		-- motion blur follows how fast the view turns; a slow pan stays sharp, a whip smears
		local speed = 0
		if lastLook and dt > 0 then
			speed = math.acos(math.clamp(cf.LookVector:Dot(lastLook), -1, 1)) / dt
		end
		lastLook = cf.LookVector
		local target = if State.data.playing then math.clamp((speed - 1.6) * 1.5, 0, if light then 5 else 9) else 0
		smear += (target - smear) * math.min(1, dt * (if target > smear then 22 else 9))
		punch = math.max(0, punch - dt * 46)
		if blur then
			local size = smear + punch
			if State.data.panelOpen then
				size = 14
			end
			blur.Size = size
			blur.Enabled = size > 0.3
		end
		if depth and depth.Enabled then
			local aiming = State.data.aiming
			depth.FarIntensity = if aiming then 0 else 0.12
			depth.NearIntensity = if aiming then 0.35 else 0
			depth.FocusDistance = if aiming then 40 else 30
			depth.InFocusRadius = if aiming then 36 else 60
		end

		-- lamp cones come on at dusk; window shafts exist only while the sun is low enough to enter
		local clock = Lighting.ClockTime
		local cone = math.floor(math.clamp(Ambience.dark * 1.4 + math.clamp((clock - 16.9) / 1.2, 0, 1) * 0.5, 0, 1) * 20) / 20
		local shaft = math.floor(math.clamp(1 - math.abs(clock - 16.7) / 1.5, 0, 1) ^ 0.5 * 20) / 20
		coneCheck += dt
		if cone ~= coneLevel or cone > 0 and coneCheck > 0.15 then
			coneCheck = 0
			coneLevel = cone
			setBeams(cones, cone)
		end
		if shaft ~= shaftLevel then
			shaftLevel = shaft
			setBeams(shafts, shaft)
		end
	end)
end

return Visuals
