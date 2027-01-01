--!strict
-- Visual and audio reactions: muzzle flash, tracers, blood, sparks, door hits, pain, helicopter.
-- Particle emitters are pooled so combat never allocates per hit.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Net = require(ReplicatedStorage.Shared.Net)
local CameraRig = require(script.Parent.CameraRig)
local RigAnimator = require(script.Parent.RigAnimator)
local SoundPlayer = require(script.Parent.SoundPlayer)
local State = require(script.Parent.State)

local Effects = {}
local player = Players.LocalPlayer
local pool: { [string]: { list: { Attachment }, next: number } } = {}
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function range(a: number, b: number): NumberRange
	return NumberRange.new(a, b)
end

local PRESETS: { [string]: (ParticleEmitter) -> () } = {
	Blood = function(e)
		e.Texture = SMOKE
		e.Color = ColorSequence.new(Color3.fromRGB(92, 10, 8), Color3.fromRGB(40, 4, 4))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1.1) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = range(0.25, 0.6)
		e.Speed = range(4, 13)
		e.SpreadAngle = Vector2.new(50, 50)
		e.Acceleration = Vector3.new(0, -32, 0)
		e.LightInfluence = 1
	end,
	Dust = function(e)
		e.Texture = SMOKE
		e.Color = ColorSequence.new(Color3.fromRGB(150, 142, 130))
		e.Size = NumberSequence.new(0.3, 1.8)
		e.Transparency = NumberSequence.new(0.35, 1)
		e.Lifetime = range(0.35, 0.9)
		e.Speed = range(2, 7)
		e.SpreadAngle = Vector2.new(35, 35)
		e.LightInfluence = 1
	end,
	Flash = function(e)
		e.Texture = SMOKE
		e.Color = ColorSequence.new(Color3.fromRGB(255, 214, 130), Color3.fromRGB(255, 120, 40))
		e.Size = NumberSequence.new(0.9, 0.2)
		e.Transparency = NumberSequence.new(0, 1)
		e.Lifetime = range(0.04, 0.08)
		e.Speed = range(8, 18)
		e.SpreadAngle = Vector2.new(14, 14)
		e.LightEmission = 1
		e.LightInfluence = 0
	end,
	Splinters = function(e)
		e.Texture = SMOKE
		e.Color = ColorSequence.new(Color3.fromRGB(110, 82, 56))
		e.Size = NumberSequence.new(0.35, 1.6)
		e.Transparency = NumberSequence.new(0.1, 1)
		e.Lifetime = range(0.4, 1)
		e.Speed = range(5, 13)
		e.SpreadAngle = Vector2.new(70, 70)
		e.Acceleration = Vector3.new(0, -22, 0)
		e.LightInfluence = 1
	end,
}

local function buildPool(name: string, size: number)
	local list = {}
	for index = 1, size do
		local attachment = Instance.new("Attachment")
		attachment.Name = "Fx" .. name
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Rotation = range(0, 360)
		emitter.EmissionDirection = Enum.NormalId.Front
		PRESETS[name](emitter)
		emitter.Parent = attachment
		attachment.Parent = workspace.Terrain
		list[index] = attachment
	end
	pool[name] = { list = list, next = 1 }
end

local function burst(name: string, position: Vector3, direction: Vector3, count: number)
	local entry = pool[name]
	local attachment = entry.list[entry.next]
	entry.next = entry.next % #entry.list + 1
	attachment.WorldCFrame = CFrame.lookAlong(position, if direction.Magnitude > 0.01 then direction.Unit else Vector3.yAxis);
	(attachment:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter):Emit(count)
end

local function muzzleOf(character: Model): Vector3?
	local held = character:FindFirstChild("HeldWeapon")
	local muzzle = held and held:FindFirstChild("Muzzle", true)
	if muzzle and muzzle:IsA("Attachment") then
		return muzzle.WorldPosition
	end
	local hand = character:FindFirstChild("RightHand")
	return if hand and hand:IsA("BasePart") then hand.Position else nil
end

local flashLight: PointLight
local function flash(position: Vector3, direction: Vector3)
	burst("Flash", position, direction, 7)
	local holder = flashLight.Parent :: Attachment
	holder.WorldPosition = position
	flashLight.Brightness = 7
	TweenService:Create(flashLight, TweenInfo.new(0.09), { Brightness = 0 }):Play()
end

local function tracer(from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	if length < 6 then
		return
	end
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 205, 130)
	part.Transparency = 0.45
	part.Size = Vector3.new(0.05, 0.05, length)
	part.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to)
	part.Parent = workspace.Terrain
	TweenService:Create(part, TweenInfo.new(0.08), { Transparency = 1 }):Play()
	Debris:AddItem(part, 0.12)
end

function Effects.localShot(id: string, points: { { point: Vector3, part: Instance?, normal: Vector3 } })
	local character = player.Character
	local from = character and muzzleOf(character)
	if not from then
		return
	end
	SoundPlayer.at(id, from)
	flash(from, points[1].point - from)
	for index, hit in points do
		if index <= 3 then
			tracer(from, hit.point)
		end
		if hit.part and not hit.part:FindFirstAncestor("Zombies") then
			burst("Dust", hit.point + hit.normal * 0.1, hit.normal, 5)
		end
	end
end

local function rotorLoop(model: Model)
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://9113417360"
	sound.Looped = true
	sound.Volume = 1
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance, sound.RollOffMaxDistance = 40, 700
	sound.Parent = model.PrimaryPart
	sound:Play()
	local rotor = model:FindFirstChild("Rotor", true)
	local hub = model.PrimaryPart
	if not rotor or not rotor:IsA("BasePart") or not hub then
		return
	end
	local offset = hub.CFrame:ToObjectSpace(rotor.CFrame)
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		if not model.Parent then
			connection:Disconnect()
			return
		end
		rotor.CFrame = hub.CFrame * offset * CFrame.Angles(0, os.clock() * 22 % (math.pi * 2), 0)
	end)
end

local handlers: { [string]: (any) -> () } = {
	sound = function(data)
		SoundPlayer.at(data.name, data.position)
	end,
	hurt = function(data)
		if data.player == player then
			SoundPlayer.play("Hurt")
			CameraRig.shake(0.95)
			State.set("hurtFrom", data.from or data.position)
		else
			SoundPlayer.at("Hurt", data.position)
		end
		burst("Blood", data.position + Vector3.new(0, 1, 0), Vector3.yAxis, 8)
	end,
	flesh = function(data)
		SoundPlayer.at("FleshHit", data.position)
		local camera = workspace.CurrentCamera
		burst("Blood", data.position, if camera then camera.CFrame.Position - data.position else Vector3.yAxis, if data.lethal then 20 else 11)
		if data.player == player then
			State.data.hitAt = os.clock()
			State.data.hitLethal = data.lethal == true
			CameraRig.shake(if data.lethal then 0.42 else 0.3)
		end
	end,
	shot = function(data)
		if data.player == player then
			return -- already shown on click
		end
		local character = data.player and data.player.Character
		local from = character and muzzleOf(character)
		if from then
			SoundPlayer.at(data.weapon, from)
			flash(from, (data.impacts[1] or from + Vector3.zAxis) - from)
			for index, point in data.impacts do
				if index <= 3 then
					tracer(from, point)
				end
				burst("Dust", point, from - point, 4)
			end
		end
	end,
	reload = function(data)
		RigAnimator.reload(data.player, data.duration)
		local character = data.player.Character
		if character and character.PrimaryPart then
			SoundPlayer.at(data.name, character.PrimaryPart.Position)
		end
	end,
	doorhit = function(data)
		SoundPlayer.at("DoorHit", data.position)
		burst("Splinters", data.position, Vector3.yAxis, 6)
	end,
	doorbreak = function(data)
		SoundPlayer.at("DoorBreak", data.position)
		burst("Splinters", data.position, Vector3.yAxis, 26)
		local camera = workspace.CurrentCamera
		if camera and (camera.CFrame.Position - data.position).Magnitude < 30 then
			CameraRig.shake(0.6)
		end
	end,
	helicopter = function(data)
		if data.model then
			task.spawn(rotorLoop, data.model)
		end
	end,
}

function Effects.start()
	buildPool("Blood", 10)
	buildPool("Dust", 14)
	buildPool("Flash", 4)
	buildPool("Splinters", 4)
	local holder = Instance.new("Attachment")
	flashLight = Instance.new("PointLight")
	flashLight.Brightness = 0
	flashLight.Range = 22
	flashLight.Color = Color3.fromRGB(255, 190, 110)
	flashLight.Parent = holder
	holder.Parent = workspace.Terrain
	Net.get("Effect").OnClientEvent:Connect(function(kind, data)
		local handler = handlers[kind]
		if handler then
			handler(data)
		end
	end)
end

return Effects
