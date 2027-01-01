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
Ambience.dark, Ambience.inside, Ambience.threat = 0, 0, 0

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

-- Light grades by time of day; every value is blended, so dusk needs no keyframes of its own.
type Grade = { ambient: Color3, outdoor: Color3, sun: Color3, brightness: number, exposure: number, skylight: number, density: number, haze: number, air: Color3, decay: Color3, tint: Color3, glare: number }
local DAY: Grade = {
	ambient = Color3.fromRGB(138, 130, 120), outdoor = Color3.fromRGB(186, 174, 158), sun = Color3.fromRGB(255, 208, 156), brightness = 2.9, exposure = 0.38, skylight = 1,
	density = 0.4, haze = 4.6, air = Color3.fromRGB(156, 132, 102), decay = Color3.fromRGB(96, 72, 52), tint = Color3.fromRGB(255, 248, 238), glare = 0.28,
}
local DUSK: Grade = {
	ambient = Color3.fromRGB(136, 118, 112), outdoor = Color3.fromRGB(180, 156, 142), sun = Color3.fromRGB(255, 170, 104), brightness = 2.9, exposure = 0.42, skylight = 0.9,
	density = 0.4, haze = 4.6, air = Color3.fromRGB(150, 108, 78), decay = Color3.fromRGB(84, 50, 38), tint = Color3.fromRGB(255, 238, 224), glare = 0.35,
}
local NIGHT: Grade = {
	ambient = Color3.fromRGB(104, 108, 122), outdoor = Color3.fromRGB(128, 136, 158), sun = Color3.fromRGB(170, 188, 226), brightness = 2, exposure = 0.7, skylight = 0.4,
	density = 0.46, haze = 3, air = Color3.fromRGB(64, 74, 92), decay = Color3.fromRGB(30, 36, 50), tint = Color3.fromRGB(226, 234, 255), glare = 0,
}
local function blend(a: Grade, b: Grade, k: number): Grade
	local out = {}
	for key, value in a :: any do
		local other = (b :: any)[key]
		out[key] = if type(value) == "number" then value + (other - value) * k else value:Lerp(other, k)
	end
	return out :: any
end
-- 0 by day, 1 at sunset / sunrise
local function goldenHour(clock: number): number
	return math.max(math.clamp(1 - math.abs(clock - 17.9) / 1.2, 0, 1), math.clamp(1 - math.abs(clock - 6.2) / 1.1, 0, 1))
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

		local clock = Lighting.ClockTime
		local look = blend(blend(DAY, DUSK, goldenHour(clock)), NIGHT, dark)
		-- eyes adapt: rooms are darker than the street but the exposure opens up inside them
		Lighting.Ambient = look.ambient:Lerp(Color3.fromRGB(150, 136, 120):Lerp(Color3.fromRGB(100, 106, 126), dark), inside * 0.85)
		Lighting.OutdoorAmbient = look.outdoor:Lerp(look.outdoor:Lerp(Color3.new(), 0.3), inside)
		Lighting.ColorShift_Top = look.sun
		Lighting.Brightness = look.brightness
		Lighting.EnvironmentDiffuseScale = look.skylight -- a dark sky must not black out the street
		Lighting.ExposureCompensation = look.exposure + inside * 0.25
		if atmosphere then
			atmosphere.Density = look.density - inside * 0.1
			atmosphere.Color, atmosphere.Decay = look.air, look.decay
			atmosphere.Haze, atmosphere.Glare = look.haze, look.glare
		end
		if grade then
			grade.Saturation = -0.08 - dark * 0.1 - inside * 0.12 - threat * 0.08 - pain * 0.45
			grade.Contrast = 0.12 - dark * 0.13 + threat * 0.05 + pain * 0.08
			grade.TintColor = look.tint:Lerp(Color3.fromRGB(255, 205, 196), pain * 0.6)
		end
		Ambience.dark, Ambience.inside, Ambience.threat = dark, inside, threat
	end)
end

return Ambience
