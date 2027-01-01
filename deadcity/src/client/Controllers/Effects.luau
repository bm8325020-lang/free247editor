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
local Debris3D = require(script.Parent.Debris3D)
local RigAnimator = require(script.Parent.RigAnimator)
local Viewmodel = require(script.Parent.Viewmodel)
local SoundPlayer = require(script.Parent.SoundPlayer)
local State = require(script.Parent.State)
local Visuals = require(script.Parent.Visuals)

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
		e.Color = ColorSequence.new(Color3.fromRGB(58, 52, 30), Color3.fromRGB(26, 24, 16))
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
	-- fine directional spray and a hanging mist: reads as impact instead of a puff
	Spray = function(e)
		e.Texture = SMOKE
		e.Color = ColorSequence.new(Color3.fromRGB(70, 66, 34), Color3.fromRGB(32, 32, 18))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.16), NumberSequenceKeypoint.new(1, 0.05) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.1), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = range(0.3, 0.75)
		e.Speed = range(9, 26)
		e.SpreadAngle = Vector2.new(24, 24)
		e.Acceleration = Vector3.new(0, -58, 0)
		e.Drag = 1.2
		e.LightInfluence = 1
	end,
	Sparks = function(e)
		e.Texture = SMOKE
		e.Color = ColorSequence.new(Color3.fromRGB(255, 226, 160), Color3.fromRGB(255, 120, 40))
		e.Size = NumberSequence.new(0.13, 0.03)
		e.Transparency = NumberSequence.new(0, 0.6)
		e.Lifetime = range(0.12, 0.4)
		e.Speed = range(14, 34)
		e.SpreadAngle = Vector2.new(42, 42)
		e.Acceleration = Vector3.new(0, -60, 0)
		e.LightEmission = 1
		e.LightInfluence = 0
	end,
	GunSmoke = function(e)
		e.Texture = SMOKE
		e.Color = ColorSequence.new(Color3.fromRGB(176, 174, 170))
		e.Size = NumberSequence.new(0.35, 2.4)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = range(0.5, 1.3)
		e.Speed = range(1.5, 6)
		e.Drag = 3
		e.SpreadAngle = Vector2.new(12, 12)
		e.Acceleration = Vector3.new(0, 2.4, 0)
		e.LightInfluence = 1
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
	if character == Players.LocalPlayer.Character and Viewmodel.muzzle() then
		return Viewmodel.muzzle()
	end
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

local function surfaceHit(point: Vector3, normal: Vector3, part: Instance?)
	local material = if part and part:IsA("BasePart") then part.Material else Enum.Material.Concrete
	if material == Enum.Material.Metal or material == Enum.Material.CorrodedMetal or material == Enum.Material.DiamondPlate then
		burst("Sparks", point + normal * 0.1, normal, 12)
		burst("Dust", point + normal * 0.1, normal, 2)
	elseif material == Enum.Material.Wood or material == Enum.Material.WoodPlanks then
		burst("Splinters", point + normal * 0.1, normal, 5)
		Debris3D.chips(point + normal * 0.2, normal, Color3.fromRGB(150, 118, 80), 2)
	else
		burst("Dust", point + normal * 0.1, normal, 6)
		Debris3D.chips(point + normal * 0.2, normal, Color3.fromRGB(120, 116, 108), 2)
	end
end

local predicted: { { position: Vector3, at: number } } = {}
-- Blow of our own: shown at the moment of contact, the server's echo of it is then skipped.
function Effects.meleeHit(position: Vector3, direction: Vector3, id: string, heavy: boolean)
	table.insert(predicted, { position = position, at = os.clock() })
	SoundPlayer.at("FleshHit", position, if id == "Fists" then 0.6 else 1)
	SoundPlayer.at("Thud", position, if heavy then 1.3 else 0.8)
	if id ~= "Fists" then
		burst("Spray", position, direction + Vector3.new(0, 0.35, 0), if heavy then 20 else 11)
		burst("Blood", position, -direction, if heavy then 7 else 4)
	else
		burst("Dust", position, -direction, 3)
	end
end

function Effects.wallHit(point: Vector3, normal: Vector3, part: Instance?)
	SoundPlayer.at("WallHit", point)
	surfaceHit(point, normal, part)
end

function Effects.localShot(id: string, points: { { point: Vector3, part: Instance?, normal: Vector3 } })
	local character = player.Character
	local from = character and muzzleOf(character)
	if not from then
		return
	end
	SoundPlayer.at(id, from)
	SoundPlayer.at(id .. "Body", from)
	local aim = (points[1].point - from).Unit
	flash(from, aim)
	burst("GunSmoke", from, aim, if id == "Shotgun" then 7 else 3)
	if character and character.PrimaryPart then
		Debris3D.casing(from - aim * 1.6, character.PrimaryPart.CFrame.RightVector, id == "Shotgun")
	end
	for index, hit in points do
		if index <= 3 then
			tracer(from, hit.point)
		end
		if hit.part and not hit.part:FindFirstAncestor("Zombies") then
			surfaceHit(hit.point, hit.normal, hit.part)
			Debris3D.hole(hit.point, hit.normal)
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
			CameraRig.shake(1.05)
			Visuals.punch(9)
			SoundPlayer.at("Thud", data.position, 1.2)
			-- the view is thrown away from the attacker
			local camera = workspace.CurrentCamera
			local away = if camera and data.from then camera.CFrame:VectorToObjectSpace(data.position - data.from) else Vector3.zAxis
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
			CameraRig.jolt(4.5 * away.Z, -5 * away.X, -6 * away.X, 3)
			State.set("hurtFrom", data.from or data.position)
		else
			SoundPlayer.at("Hurt", data.position)
		end
		burst("Blood", data.position + Vector3.new(0, 1, 0), Vector3.yAxis, 8)
	end,
	flesh = function(data)
		local now = os.clock()
		if data.player == player then
			State.data.hitAt = now
			State.data.hitLethal = data.lethal == true
			if data.lethal then
				CameraRig.jolt(-0.8, 0, 0, -2.5)
				SoundPlayer.at("Crack", data.position, 0.7)
			end
			for index = #predicted, 1, -1 do
				local seen = predicted[index]
				if now - seen.at > 0.6 then
					table.remove(predicted, index)
				elseif data.melee and (seen.position - data.position).Magnitude < 5 then
					table.remove(predicted, index)
					return -- already felt
				end
			end
		end
		SoundPlayer.at(if data.head then "HeadHit" else "FleshHit", data.position)
		SoundPlayer.at("Thud", data.position, 0.6)
		local camera = workspace.CurrentCamera
		local through = data.direction or (if camera then data.position - camera.CFrame.Position else Vector3.yAxis)
		burst("Spray", data.position, through, if data.head or data.lethal then 22 else 12)
		burst("Blood", data.position, -through, if data.lethal then 9 else 5)
		if data.player == player and not data.melee then
			CameraRig.shake(if data.lethal then 0.42 else 0.3)
		end
	end,
	swing = function(data)
		if data.player ~= player then
			SoundPlayer.at("Swing", data.position, if data.heavy then 1.25 else 1)
		end
	end,
	shove = function(data)
		if data.player ~= player and data.hit then
			SoundPlayer.at("Thud", data.position)
		end
		if data.hit then
			burst("Dust", data.position, Vector3.yAxis, 4)
		end
	end,
	weaponbreak = function(data)
		SoundPlayer.at("Crack", data.position, 1.4)
		burst("Splinters", data.position, Vector3.yAxis, 12)
		Debris3D.chips(data.position, Vector3.yAxis, Color3.fromRGB(122, 86, 54), 5)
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
	guard = function(data) -- the lookout at the camp
		SoundPlayer.at("Shotgun", data.from, 0.6)
		flash(data.from, data.to - data.from)
		tracer(data.from, data.to)
	end,
	reload = function(data)
		RigAnimator.reload(data.player, data.duration)
		if data.player == Players.LocalPlayer then
			Viewmodel.reload(data.duration)
		end
		local character = data.player.Character
		if character and character.PrimaryPart then
			SoundPlayer.at(data.name, character.PrimaryPart.Position)
		end
	end,
	doorhit = function(data)
		SoundPlayer.at("DoorHit", data.position)
		burst("Splinters", data.position, Vector3.yAxis, 6)
		local panel = data.panel
		local camera = workspace.CurrentCamera
		local near = if camera then math.clamp(1 - (camera.CFrame.Position - data.position).Magnitude / 34, 0, 1) else 0
		CameraRig.shake(0.62 * near)
		if near > 0 and panel and panel:IsDescendantOf(workspace) then
			local look = panel.CFrame.LookVector
			local inward = if camera and look:Dot(camera.CFrame.Position - panel.Position) > 0 then look else -look
			burst("Dust", data.position, inward, 9)
			Debris3D.chips(data.position, inward, panel.Color, 3)
			if data.board then
				SoundPlayer.at("Crack", data.position)
				Debris3D.throw(data.board.cframe, data.board.size, data.board.color, inward * 13 + Vector3.new(0, 5, 0))
			end
			-- the leaf jumps in its frame (local only: the server keeps it where it is)
			task.spawn(function()
				local rest = panel.CFrame
				for step = 1, 7 do
					if not panel.Parent then
						return
					end
					local k = (1 - step / 8) * (if step % 2 == 1 then 1 else -0.5)
					panel.CFrame = rest + inward * 0.3 * k
					RunService.RenderStepped:Wait()
					RunService.RenderStepped:Wait()
				end
				panel.CFrame = rest
			end)
		end
	end,
	doorbreak = function(data)
		SoundPlayer.at("DoorBreak", data.position)
		burst("Splinters", data.position, Vector3.yAxis, 26)
		local camera = workspace.CurrentCamera
		if camera and (camera.CFrame.Position - data.position).Magnitude < 34 then
			CameraRig.shake(1)
			CameraRig.jolt(2.5, 0, 2, 4)
			Visuals.punch(7)
		end
		if data.cframe and camera then
			local look = data.cframe.LookVector
			local inward = if look:Dot(camera.CFrame.Position - data.position) > 0 then look else -look
			burst("Dust", data.position, inward, 22)
			-- the leaf comes in as planks
			local size = data.size
			for column = 0, 3 do
				for row = 0, 1 do
					local piece = Vector3.new(size.X / 4, size.Y / 2, size.Z)
					local at = data.cframe * CFrame.new((column - 1.5) * piece.X, (row - 0.5) * piece.Y, 0)
					Debris3D.throw(at, piece - Vector3.new(0.05, math.random() * 1.2, 0), data.color, inward * (9 + math.random() * 13) + Vector3.new(math.random() * 6 - 3, 3 + math.random() * 7, math.random() * 6 - 3))
				end
			end
			SoundPlayer.at("Crack", data.position, 1.4)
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
	buildPool("Splinters", 5)
	buildPool("Spray", 10)
	buildPool("Sparks", 6)
	buildPool("GunSmoke", 5)
	Debris3D.start()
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
