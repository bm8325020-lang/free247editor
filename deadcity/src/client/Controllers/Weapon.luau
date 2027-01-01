--!strict
-- Turns "attack held" into swings and shots. Hits are only proposed here; the server decides.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Weapons = require(Shared.Weapons)
local CameraRig = require(script.Parent.CameraRig)
local Effects = require(script.Parent.Effects)
local RigAnimator = require(script.Parent.RigAnimator)
local SoundPlayer = require(script.Parent.SoundPlayer)
local State = require(script.Parent.State)

local Weapon = {}
local player = Players.LocalPlayer
local held, pressed = false, false
local nextAttack = 0
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

-- Ray that passes through glass and foliage, and ignores what stands between camera and character.
function Weapon.trace(origin: Vector3, direction: Vector3, range: number): (Vector3, Instance?, Vector3)
	local character = player.Character
	params.FilterDescendantsInstances = { character :: any, workspace:FindFirstChild("Dynamic") :: any }
	local from, left = origin, range
	for _ = 1, 5 do
		local hit = workspace:Raycast(from, direction * left, params)
		if not hit then
			break
		end
		if not hit.Instance:GetAttribute("SeeThrough") and hit.Instance.Transparency < 0.95 or hit.Instance:FindFirstAncestor("Zombies") then
			return hit.Position, hit.Instance, hit.Normal
		end
		left -= hit.Distance + 0.1
		from = hit.Position + direction * 0.1
		if left <= 0 then
			break
		end
	end
	return origin + direction * range, nil, -direction
end

local function spreadDirection(forward: Vector3, degrees: number): Vector3
	local angle = math.random() * math.pi * 2
	local tilt = math.rad(degrees) * math.sqrt(math.random())
	return (CFrame.lookAlong(Vector3.zero, forward) * CFrame.Angles(0, 0, angle) * CFrame.Angles(tilt, 0, 0)).LookVector
end

local function shoot(id: string, character: Model)
	local weapon = Weapons[id]
	local camera = workspace.CurrentCamera :: Camera
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local forward = camera.CFrame.LookVector
	-- start past the character so cover behind us never eats the bullet
	local skip = math.max(0, (head.Position - camera.CFrame.Position):Dot(forward))
	local origin = camera.CFrame.Position + forward * skip
	local center = Weapon.trace(origin, forward, weapon.range :: number)
	local spread = (if State.data.aiming then weapon.aimSpread else weapon.spread) :: number
	local pellets, points = {}, {}
	for index = 1, weapon.pellets :: number do
		local point, part, normal = Weapon.trace(origin, spreadDirection(forward, spread), weapon.range :: number)
		pellets[index] = { point = point, part = part }
		points[index] = { point = point, part = part, normal = normal }
	end
	Net.get("Fire"):FireServer(center - head.Position, pellets)
	Effects.localShot(id, points)
	CameraRig.kick((weapon.recoil :: number) * (if State.data.aiming then 0.75 else 1))
	CameraRig.shake(if id == "Shotgun" then 0.55 else 0.3)
end

local function attack()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	local id = (player:GetAttribute("Equipped") :: string?) or "Fists"
	local weapon = Weapons[id]
	local now = os.clock()
	if not weapon or now < nextAttack then
		return
	end
	State.data.faceCameraUntil = now + (if weapon.class == "gun" then 0.9 else 0.5)
	if weapon.class == "melee" then
		if ((player:GetAttribute("Stamina") :: number?) or 0) < (weapon.stamina or 0) then
			nextAttack = now + 0.3
			SoundPlayer.play("Breath")
			return
		end
		nextAttack = now + weapon.cooldown
		RigAnimator.swing()
		Net.get("Melee"):FireServer()
		task.delay(weapon.windup, CameraRig.shake, 0.18)
		return
	end
	if ((player:GetAttribute("Mag") :: number?) or 0) <= 0 then
		nextAttack = now + 0.35
		SoundPlayer.play("DryFire")
		if ((player:GetAttribute("Reserve") :: number?) or 0) > 0 then
			Net.get("Reload"):FireServer()
		end
		return
	end
	nextAttack = now + weapon.cooldown
	shoot(id, character)
end

function Weapon.setHeld(on: boolean)
	held = on
	if on then
		pressed = true
	end
end

-- Next/previous owned weapon, fists included.
function Weapon.cycle(direction: number)
	local owned = Weapon.owned()
	local current = table.find(owned, (player:GetAttribute("Equipped") :: string?) or "Fists") or 1
	Net.get("Equip"):FireServer(owned[(current - 1 + direction) % #owned + 1])
end

function Weapon.owned(): { string }
	local owned = { "Fists" }
	for _, slot in State.data.inventory.slots do
		if Weapons[slot.id] and not table.find(owned, slot.id) then
			table.insert(owned, slot.id)
		end
	end
	return owned
end

function Weapon.start()
	RunService.Heartbeat:Connect(function()
		local data = State.data
		if not data.playing or data.panelOpen then
			held, pressed = false, false
			return
		end
		local weapon = Weapons[(player:GetAttribute("Equipped") :: string?) or "Fists"]
		-- melee repeats while held; guns fire once per click, except on touch where holding keeps firing
		if pressed or held and weapon and (weapon.class == "melee" or data.touch) then
			attack()
			pressed = false
		end
	end)
end

return Weapon
