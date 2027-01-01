--!strict
-- Mood: blends outdoor / indoor light and sound, follows the clock, raises tension with the threat level.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundPlayer = require(script.Parent.SoundPlayer)
local State = require(script.Parent.State)

local Ambience = {}
local player = Players.LocalPlayer
Ambience.indoors = false

local function isIndoors(point: Vector3): boolean
	for _, zone in CollectionService:GetTagged("Interior") do
		if zone:IsA("BasePart") then
			local p = zone.CFrame:PointToObjectSpace(point)
			local half = zone.Size / 2
			if math.abs(p.X) < half.X and math.abs(p.Y) < half.Y and math.abs(p.Z) < half.Z then
				return true
			end
		end
	end
	return false
end

-- 0 = noon, 1 = deep night
local function darkness(clock: number): number
	if clock > 7.5 and clock < 16.5 then
		return 0
	elseif clock >= 16.5 then
		return math.clamp((clock - 16.5) / 2.6, 0, 1)
	end
	return math.clamp((7.5 - clock) / 2.2, 0, 1)
end

local function flickerLamps()
	for _, lamp in CollectionService:GetTagged("Flicker") do
		task.spawn(function()
			local base = (lamp :: any).Brightness
			while lamp.Parent do
				(lamp :: any).Brightness = base * (0.3 + 0.7 * darkness(Lighting.ClockTime)) -- lamps barely read in daylight
				task.wait(0.5 + math.random() * 5)
				for _ = 1, math.random(2, 6) do
					(lamp :: any).Brightness = base * math.random() * 0.5
					task.wait(0.03 + math.random() * 0.09)
				end
			end
		end)
	end
end

-- Far-off sounds that keep the city feeling inhabited by something.
local function distantNoises()
	while true do
		task.wait(14 + math.random() * 26)
		if State.data.playing and not Ambience.indoors then
			local pick = math.random()
			SoundPlayer.play(if pick < 0.3 then "Crows" elseif pick < 0.55 then "DistantMetal" elseif pick < 0.8 then "ZombieIdle" else "Thunder", 0.35)
		end
	end
end

function Ambience.start()
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") :: Atmosphere?
	local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") :: ColorCorrectionEffect?
	local wind = SoundPlayer.loop("WindLeaves")
	local hollow = SoundPlayer.loop("WindHollow")
	local night = SoundPlayer.loop("Night")
	local interior = SoundPlayer.loop("Interior")
	local tension = SoundPlayer.loop("Tension")
	local inside, dark, threat, pain = 0, darkness(Lighting.ClockTime), 0, 0
	local sinceCheck = 0

	flickerLamps()
	task.spawn(distantNoises)
	RunService.Heartbeat:Connect(function(dt)
		sinceCheck += dt
		local camera = workspace.CurrentCamera
		if sinceCheck > 0.25 and camera then
			sinceCheck = 0
			local root = player.Character and player.Character.PrimaryPart
			Ambience.indoors = isIndoors(if root and State.data.playing then root.Position else camera.CFrame.Position)
		end
		local ease = math.min(1, dt * 1.6)
		inside += ((if Ambience.indoors then 1 else 0) - inside) * ease
		dark += (darkness(Lighting.ClockTime) - dark) * ease
		threat += (((player:GetAttribute("Threat") :: number?) or 0) - threat) * math.min(1, dt * 1.2)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local health = if humanoid and State.data.playing then humanoid.Health / humanoid.MaxHealth else 1
		pain += (math.clamp((0.45 - health) / 0.45, 0, 1) - pain) * ease

		wind.Volume = 0.35 * (1 - inside * 0.8)
		hollow.Volume = 0.16 * (0.4 + dark * 0.6)
		night.Volume = 0.22 * dark * (1 - inside * 0.85)
		interior.Volume = 0.3 * inside
		tension.Volume = 0.5 * math.clamp(threat, 0, 1)

		Lighting.Ambient = Color3.fromRGB(98, 98, 100):Lerp(Color3.fromRGB(50, 58, 80), dark):Lerp(Color3.fromRGB(84, 82, 80):Lerp(Color3.fromRGB(38, 41, 52), dark), inside * 0.85)
		Lighting.OutdoorAmbient = Color3.fromRGB(150, 146, 140):Lerp(Color3.fromRGB(78, 92, 126), dark)
		Lighting.ExposureCompensation = 0.35 + inside * 0.2 + dark * 0.35
		if atmosphere then
			atmosphere.Density = 0.36 + dark * 0.06 - inside * 0.08
			atmosphere.Color = Color3.fromRGB(190, 186, 174):Lerp(Color3.fromRGB(52, 62, 86), dark)
			atmosphere.Decay = Color3.fromRGB(122, 110, 92):Lerp(Color3.fromRGB(20, 26, 40), dark)
			atmosphere.Haze = 2.1 - dark * 0.8
		end
		if grade then
			grade.Saturation = -0.16 - threat * 0.1 - pain * 0.45
			grade.Contrast = 0.1 + threat * 0.05 + pain * 0.08
			grade.TintColor = Color3.fromRGB(255, 249, 238):Lerp(Color3.fromRGB(214, 226, 255), dark * 0.7):Lerp(Color3.fromRGB(255, 205, 196), pain * 0.6)
		end
	end)
end

return Ambience
