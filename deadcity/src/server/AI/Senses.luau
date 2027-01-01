--!strict
-- What a zombie can perceive. Sight needs a cone plus an unobstructed ray; stance, light and night change it.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local Senses = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include

function Senses.setup()
	params.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }
end

function Senses.isNight(): boolean
	local clock = Lighting.ClockTime
	return clock < 5.8 or clock > 18.6
end

-- Glass and foliage are marked with the attribute SeeThrough and do not block sight.
function Senses.lineOfSight(from: Vector3, to: Vector3): boolean
	local origin = from
	for _ = 1, 4 do
		local hit = workspace:Raycast(origin, to - origin, params)
		if not hit then
			return true
		end
		if not hit.Instance:GetAttribute("SeeThrough") and hit.Instance.Transparency < 0.6 then
			return false
		end
		origin = hit.Position + (to - origin).Unit * 0.3
	end
	return false
end

export type Target = { player: Player, humanoid: Humanoid, root: BasePart, head: BasePart }

function Senses.targets(): { Target }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local head = character and character:FindFirstChild("Head")
		local root = humanoid and humanoid.RootPart
		if humanoid and root and head and head:IsA("BasePart") and humanoid.Health > 0 then
			table.insert(list, { player = player, humanoid = humanoid, root = root, head = head })
		end
	end
	return list
end

local STANCE_RANGE = { crouch = 0.45, walk = 0.85, sprint = 1.15, aim = 0.7 }

-- Detection speed (0 = cannot see). 1 means fully noticed after one second.
function Senses.sightRate(head: BasePart, facing: Vector3, kind: any, target: Target, alreadyChasing: boolean): number
	if target.player:GetAttribute("Safe") then
		return 0 -- inside the camp
	end
	local offset = target.head.Position - head.Position
	local distance = offset.Magnitude
	-- even the blind notice someone breathing on them
	if kind.Vision <= 0 then
		return if distance < 5 then 2 else 0
	end
	local range = kind.Vision * (STANCE_RANGE[(target.player:GetAttribute("Stance") :: string?) or "walk"] or 1)
	if Senses.isNight() then
		range *= if target.player:GetAttribute("Flashlight") then 1.1 else 0.6
	end
	if alreadyChasing then
		range = math.max(range, kind.Vision) * 1.35
	end
	if distance > range then
		return 0
	end
	local flatDir = Vector3.new(offset.X, 0, offset.Z)
	local close = distance < 6
	if not alreadyChasing and not close and flatDir.Magnitude > 0.1 and facing:Dot(flatDir.Unit) < math.cos(math.rad(kind.Fov / 2)) then
		return 0
	end
	if not Senses.lineOfSight(head.Position, target.head.Position) and not Senses.lineOfSight(head.Position, target.root.Position) then
		return 0
	end
	local rate = 0.25 + 2.2 * (1 - distance / range) ^ 1.5
	return if not alreadyChasing and target.player:GetAttribute("Stance") == "crouch" then rate * 0.6 else rate
end

return Senses
