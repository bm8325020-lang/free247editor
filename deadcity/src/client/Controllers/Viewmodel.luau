--!strict
-- What the player sees of themself: two arms, the weapon and the torch. Lives only on this screen and is posed from
-- scratch every frame, so nothing here can get stuck. Hits and ammo are none of its business.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local Bodies = require(script.Parent.Bodies)
local Motion = require(script.Parent.Motion)
local State = require(script.Parent.State)

local Viewmodel = {}
local player = Players.LocalPlayer
local rad, sin, cos, clamp, curve = math.rad, math.sin, math.cos, math.clamp, Motion.curve
local A, V = CFrame.Angles, Vector3.new

type Limb = { part: BasePart, offset: Vector3, length: number }
type Arm = { hand: Limb, lower: Limb, upper: Limb }
local folder: Model? = nil
local right: Arm, left: Arm
local pieces: { { part: BasePart, offset: CFrame } } = {}
local shownId, shownBody = "", nil :: Model?
local muzzle = CFrame.identity
local muzzleWorld: Vector3? = nil
local torch: { part: BasePart, glass: BasePart, light: SpotLight }? = nil

local swingAt, swingFor, step = -9, 0.5, 1
local shotAt, reloadAt, reloadFor, shoveAt, freezeUntil, drawAt = -9, -9, 1, -9, 0, -9
local aim, run, crouchDip, moveK, bobT = 0, 0, 0, 0, 0
local sway = Vector2.zero
local lastLook = CFrame.identity
local push = 0 -- pulled back by a wall in front

function Viewmodel.swing(which: number, duration: number)
	swingAt, swingFor, step = os.clock(), duration, which
end
function Viewmodel.shot()
	shotAt = os.clock()
end
function Viewmodel.reload(duration: number)
	reloadAt, reloadFor = os.clock(), math.max(0.3, duration)
end
function Viewmodel.shove()
	shoveAt = os.clock()
end
function Viewmodel.hitStop(duration: number)
	freezeUntil = os.clock() + duration
end
function Viewmodel.muzzle(): Vector3?
	return muzzleWorld
end

local function ghost(part: BasePart, parent: Instance): BasePart
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow, part.Massless = true, false, false, false, false, true
	part.LocalTransparencyModifier = 0
	part.Parent = parent
	return part
end

local function limb(source: Model, name: string, fallback: Vector3, parent: Instance): BasePart
	local original = source:FindFirstChild(name)
	local copy: BasePart
	if original and original:IsA("BasePart") then
		copy = original:Clone()
		for _, child in copy:GetChildren() do
			if not child:IsA("SurfaceAppearance") then
				child:Destroy()
			end
		end
	else
		copy = Instance.new("Part")
		copy.Size = fallback
	end
	copy.Name = name
	return ghost(copy, parent)
end

-- the realistic arm when it is ready, the plain one of the character until then
local function arm(character: Model, side: string, model: Model): (Arm, boolean)
	local real = Bodies.arm(side)
	if real then
		for _, item in real do
			ghost(item.part, model)
		end
		return real :: any, true
	end
	local function plain(name: string): Limb
		local part = limb(character, side .. name, V(0.5, 1.1, 0.5), model)
		part.Size = V(0.46, if name == "Hand" then 0.4 else 1.1, 0.46)
		return { part = part, offset = V(0, -part.Size.Y / 2, 0), length = part.Size.Y }
	end
	return { hand = plain("Hand"), lower = plain("LowerArm"), upper = plain("UpperArm") }, false
end

local realArms = false
local function build(character: Model, id: string)
	if folder then
		folder:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "Viewmodel"
	right, realArms = arm(character, "Right", model)
	left = arm(character, "Left", model)
	table.clear(pieces)
	muzzle = CFrame.new(0, 0.2, -1)
	local templates = ReplicatedStorage:FindFirstChild("WeaponModels")
	local template = templates and templates:FindFirstChild(id)
	if template and template:IsA("Model") then
		local pivot = template:GetPivot()
		for _, d in template:GetDescendants() do
			if d:IsA("BasePart") then
				local copy = d:Clone()
				for _, child in copy:GetChildren() do
					if child:IsA("Attachment") and child.Name == "Muzzle" then
						muzzle = pivot:ToObjectSpace(d.CFrame * child.CFrame)
					end
					if not child:IsA("DataModelMesh") and not child:IsA("SurfaceAppearance") then
						child:Destroy()
					end
				end
				table.insert(pieces, { part = ghost(copy, model), offset = pivot:ToObjectSpace(d.CFrame) })
			end
		end
	end
	-- torch in the other hand
	local tube = Instance.new("Part")
	tube.Shape, tube.Size, tube.Color, tube.Material = Enum.PartType.Cylinder, V(0.9, 0.24, 0.24), Color3.fromRGB(38, 40, 44), Enum.Material.Metal
	local glass = Instance.new("Part")
	glass.Shape, glass.Size, glass.Color, glass.Material = Enum.PartType.Cylinder, V(0.16, 0.36, 0.36), Color3.fromRGB(255, 244, 214), Enum.Material.SmoothPlastic
	local light = Instance.new("SpotLight")
	light.Face, light.Angle, light.Range, light.Brightness, light.Color, light.Shadows = Enum.NormalId.Left, 74, 60, 3.4, Color3.fromRGB(255, 240, 214), false
	light.Parent = ghost(glass, model)
	local spill = Instance.new("PointLight") -- faces at arm's length stand behind the beam
	spill.Name, spill.Range, spill.Brightness, spill.Color, spill.Shadows = "Spill", 15, 1.1, Color3.fromRGB(255, 236, 208), false
	spill.Parent = right.upper.part
	torch = { part = ghost(tube, model), glass = glass, light = light }
	model.Parent = workspace.CurrentCamera
	folder = model
	shownId, shownBody = id, character
	drawAt = os.clock()
end

-- An arm reaching from the elbow to the hand, both given in camera space.
local function place(arm: Arm, view: CFrame, hand: Vector3, elbow: Vector3, roll: number, list: { BasePart }, frames: { CFrame })
	local direction = (hand - elbow).Unit
	local across = direction:Cross(V(0, 1, 0))
	across = if across.Magnitude > 0.05 then across.Unit else V(1, 0, 0)
	local base = view * CFrame.fromMatrix(hand - direction * 0.28, across, -direction) * A(0, roll, 0) -- at the wrist
	local up = 0
	for _, item in { arm.hand, arm.lower, arm.upper } do
		up += item.length
		if item == arm.hand then
			up = 0
		end
		table.insert(list, item.part)
		table.insert(frames, base * CFrame.new(0, up, 0) * CFrame.new(item.offset))
	end
end

function Viewmodel.hide()
	if folder then
		folder:Destroy()
		folder = nil
	end
	shownId, shownBody, muzzleWorld = "", nil, nil
end

local function blend(a: number, t: number, speed: number, dt: number): number
	return a + (t - a) * math.min(1, dt * speed)
end

-- cf: the camera without shake; speed: how fast the body moves over the ground.
function Viewmodel.update(character: Model, cf: CFrame, speed: number, grounded: boolean, wall: number, dt: number)
	local id = (player:GetAttribute("Equipped") :: string?) or "Fists"
	if not folder or folder.Parent ~= workspace.CurrentCamera or shownId ~= id or shownBody ~= character or not realArms and Bodies.arm("Right") ~= nil then
		build(character, id)
	end
	local now = os.clock()
	local weapon = Weapons[id]
	local gun = weapon ~= nil and weapon.class == "gun"
	local long = id == "Shotgun"
	local data = State.data
	if now < freezeUntil then
		swingAt += dt
	end
	local sprinting = player:GetAttribute("Stance") == "sprint" and speed > 12
	aim = blend(aim, if data.aiming and gun then 1 else 0, 14, dt)
	run = blend(run, if sprinting then 1 else 0, 9, dt)
	crouchDip = blend(crouchDip, if data.crouching then 1 else 0, 9, dt)
	moveK = blend(moveK, if grounded then clamp(speed / 11, 0, 1.5) else 0, 9, dt)
	push = blend(push, wall, 12, dt)
	bobT += dt * (if sprinting then 11.5 else 8) * clamp(speed / 9, 0, 1.4)
	local turned = lastLook:ToObjectSpace(cf)
	lastLook = cf
	local look = turned.LookVector
	sway = sway:Lerp(Vector2.new(clamp(-look.X * 3, -0.22, 0.22), clamp(-look.Y * 3, -0.18, 0.18)), math.min(1, dt * 12))
	local calm = 1 - aim * 0.85

	-- the whole pair of arms rides on this frame
	local breath = sin(now * 1.7) * 0.012
	local view = cf
		* CFrame.new(sway.X * calm + cos(bobT) * 0.045 * moveK * calm, sway.Y * calm + breath - math.abs(sin(bobT)) * 0.06 * moveK * calm - 0.1 * crouchDip * calm, push * 0.9)
		* A(-rad(6) * push + sway.Y * 0.25 * calm, -sway.X * 0.35 * calm, cos(bobT) * 0.014 * moveK * calm - sway.X * 0.3 * calm)

	local draw = curve(now - drawAt, { { 0, 1 }, { 0.32, 0 } })
	local since = now - shotAt
	local kick = if since < 0.035 then since / 0.035 else math.max(0, 1 - (since - 0.035) / (if long then 0.38 else 0.17)) ^ 2
	local reloading = clamp((now - reloadAt) / reloadFor, 0, 1)
	local shove = (now - shoveAt) / 0.45

	local hand, turn -- right hand in camera space and how the weapon sits in it
	local elbow = V(1.25, -1.75, 0.55)
	local offHand, offElbow = V(-0.95, -1.05, -1.55), V(-1.5, -2, 0.4)
	local offRoll = 0
	if gun then
		local hip, sight = V(0.62, -0.72, -1.35), V(0, if long then -0.38 else -0.36, if long then -1.2 else -1.5)
		hand = hip:Lerp(sight, aim) + V(0, 0.03, if long then 0.42 else 0.24) * kick
		turn = A(rad(if long then 9 else 15) * kick * (1 - aim * 0.4), rad(2) * (1 - aim), 0)
		turn = A(-rad(26) * run, rad(34) * run, 0) * turn
		hand += V(-0.12, -0.18, 0.1) * run
		elbow = V(0.95, -1.5, 0.5):Lerp(V(0.6, -1.5, 0.3), aim)
		if long then
			offHand = hand + turn * V(-0.06, -0.06, -1.25)
		else
			offHand = hand + turn * V(-0.16, -0.1, -0.04)
		end
		offElbow = V(-1.15, -1.7, 0.2)
		if reloading < 1 and now - reloadAt < reloadFor then
			local dip = sin(reloading * math.pi)
			hand += V(-0.1, -0.22, 0.12) * dip
			turn *= A(rad(24) * dip, rad(16) * dip, rad(28) * dip)
			local feed = if long then math.abs(sin(reloading * math.pi * 4)) else curve(reloading, { { 0, 0 }, { 0.35, 1 }, { 0.6, 1 }, { 0.8, 0 } })
			offHand = offHand:Lerp(V(-0.35, -1.45, -0.7), feed)
		elseif long and since > 0.16 and since < 0.5 then
			offHand += turn * V(0, 0, 0.45 * sin((since - 0.16) / 0.34 * math.pi)) -- racks the pump
		end
	elseif id ~= "Fists" then
		hand = V(0.82, -0.78, -1.45)
		turn = A(rad(48), rad(10), rad(-12))
		hand += V(0.05, -0.16, 0.22) * run
		turn *= A(rad(16) * run, 0, 0)
		local a = (now - swingAt) / swingFor
		if a < 1 then
			-- {time, x, y, z, pitch, yaw, roll}: wind up, cut through the middle of the view, recover
			local w = curve(a, { { 0, 0 }, { 0.2, 1 }, { 0.3, 1 }, { 0.46, 0 }, { 1, 0 } })
			local c = curve(a, { { 0.24, 0 }, { 0.46, 1 }, { 0.62, 1 }, { 1, 0 } })
			if step == 3 then
				hand += V(-0.35, 0.85, 0.35) * w + V(-0.7, -0.25, -0.75) * c
				turn = turn * A(rad(58) * w - rad(112) * c, 0, 0)
			else
				local s = if step == 1 then 1 else -1
				hand += V(if s == 1 then 0.45 else -1.3, 0.4, 0.15) * w + V(if s == 1 then -1.45 else 0.1, 0.12, -0.65) * c
				turn = A(0, 0, rad(-38) * s * w + rad(74) * s * c) * A(0, rad(-30) * s * w + rad(62) * s * c, 0) * turn * A(-rad(38) * c, 0, 0)
			end
			elbow += V(-0.5, 0.25, -0.35) * c
		end
	else
		hand, turn = V(0.72, -0.82, -1.35), CFrame.identity
		offHand = V(-0.72, -0.82, -1.35)
		local a = (now - swingAt) / swingFor
		if a < 1 then
			local jab = curve(a, { { 0, 0 }, { 0.14, -0.2 }, { 0.32, 1 }, { 0.5, 0.8 }, { 1, 0 } })
			if step % 2 == 1 then
				hand += V(-0.5, 0.42, -1.05) * jab
			else
				offHand += V(0.5, 0.42, -1.05) * jab
			end
		end
	end
	if shove < 1 then
		local k = curve(shove, { { 0, 0 }, { 0.2, -0.25 }, { 0.42, 1 }, { 0.6, 0.9 }, { 1, 0 } })
		hand += V(-0.25, 0.35, -0.8) * k
		offHand += V(0.45, 0.45, -0.85) * k
	end
	local useFor = (character:GetAttribute("UseFor") :: number?) or 0
	if character:GetAttribute("UseId") ~= folder:GetAttribute("Use") then
		folder:SetAttribute("Use", character:GetAttribute("UseId"))
		folder:SetAttribute("UseAt", now)
	end
	local using = (now - ((folder:GetAttribute("UseAt") :: number?) or -99)) / math.max(useFor, 0.1)
	if using < 1 and now - drawAt > 0.5 then
		local k = sin(using * math.pi) ^ 0.5
		hand += V(0.25, -0.5, 0.25) * k
		offHand = offHand:Lerp(V(-0.25, -0.55 + 0.1 * sin(now * 9), -1.1), k)
	end
	hand += V(0, -1.1, 0.3) * draw
	offHand += V(0, -1.1, 0.3) * draw

	local list, frames = {} :: { BasePart }, {} :: { CFrame }
	place(right, view, hand, elbow, 0, list, frames)
	place(left, view, offHand, offElbow, offRoll, list, frames)
	local grip = view * CFrame.new(hand) * turn
	for _, piece in pieces do
		table.insert(list, piece.part)
		table.insert(frames, grip * piece.offset)
	end
	muzzleWorld = (grip * muzzle).Position
	if torch then
		-- held by the left hand when it is free, clipped under the barrel when it is not
		local on = player:GetAttribute("Flashlight") == true
		local at = if gun then grip * CFrame.new(0, -0.12, if long then -1.5 else -0.75) else view * CFrame.new(offHand + V(0.06, 0.1, -0.1)) * A(rad(3), rad(-6), 0)
		local lying = at * A(0, -math.pi / 2, 0) -- cylinders run along X; the Left face then looks forward
		table.insert(list, torch.part)
		table.insert(frames, lying * CFrame.new(if gun then 0.2 else 0, 0, 0))
		table.insert(list, torch.glass)
		table.insert(frames, lying * CFrame.new(-0.5, 0, 0) * CFrame.identity)
		torch.light.Enabled = on
		local spill = right.upper.part:FindFirstChild("Spill") :: PointLight?
		if spill then
			spill.Enabled = on
		end
		torch.glass.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	workspace:BulkMoveTo(list, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return Viewmodel
