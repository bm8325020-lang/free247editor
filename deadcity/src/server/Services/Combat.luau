--!strict
-- Server-authoritative melee and firearms. The client proposes, the server checks rate, ammo, range,
-- angle and line of sight before any damage exists.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Weapons = require(Shared.Weapons)
local Noise = require(script.Parent.Noise)
local PlayerData = require(script.Parent.PlayerData)
local Survival = require(script.Parent.Survival)
local Zombies = require(script.Parent.Zombies)

local Combat = {}
local lastAttack: { [Player]: number } = {}
local reloading: { [Player]: number } = {}
local LATENCY_SLACK = 0.06
local HIT_TOLERANCE = 9 -- studs a zombie may have moved between the client's view and ours

local mapParams = RaycastParams.new()
mapParams.FilterType = Enum.RaycastFilterType.Include

local function living(player: Player): (PlayerData.Profile?, Model?, Humanoid?, BasePart?)
	local profile = PlayerData.get(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not profile or not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil, nil, nil
	end
	return profile, character, humanoid, root
end

local function finiteVector(value: any): boolean
	return typeof(value) == "Vector3" and value == value and value.Magnitude < 1e5
end

local function blocked(from: Vector3, to: Vector3): boolean
	local delta = to - from
	if delta.Magnitude < 0.1 then
		return false
	end
	local hit = workspace:Raycast(from, delta * 0.985, mapParams)
	return hit ~= nil and not hit.Instance:GetAttribute("SeeThrough")
end

local function melee(player: Player)
	local profile, character, _, root = living(player)
	if not profile or not character or not root then
		return
	end
	local weapon = Weapons[profile.equipped]
	local now = os.clock()
	if weapon.class ~= "melee" or now < profile.busyUntil or now - (lastAttack[player] or 0) < weapon.cooldown - LATENCY_SLACK then
		return
	end
	if not Survival.spendStamina(player, weapon.stamina or 8) then
		return
	end
	lastAttack[player] = now
	character:SetAttribute("SwingId", ((character:GetAttribute("SwingId") :: number?) or 0) + 1)
	Net.get("Effect"):FireAllClients("sound", { name = "Swing", position = root.Position })
	task.delay(weapon.windup, function()
		if not root.Parent then
			return
		end
		local candidates = {}
		local look = root.CFrame.LookVector
		for _, brain in Zombies.all() do
			local offset = brain.root.Position - root.Position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			local reach = weapon.range + (brain.kind.Scale - 1) * 2
			if flat.Magnitude <= reach and math.abs(offset.Y) < 6 then
				local facing = if flat.Magnitude < 1.5 then 1 else look:Dot(flat.Unit)
				if facing > math.cos(math.rad((weapon.arc :: number) / 2)) and not blocked(root.Position + Vector3.new(0, 1, 0), brain.root.Position) then
					table.insert(candidates, { brain = brain, distance = flat.Magnitude, direction = flat })
				end
			end
		end
		table.sort(candidates, function(a, b)
			return a.distance < b.distance
		end)
		for index = 1, math.min(#candidates, weapon.maxTargets :: number) do
			local hit = candidates[index]
			-- zombies struck while unaware take double damage
			local sneak = if hit.brain.state ~= "Chase" and hit.brain.state ~= "Attack" and hit.brain.state ~= "Door" then 2 else 1
			local damage = weapon.damage * sneak * (0.9 + math.random() * 0.2)
			Net.get("Effect"):FireAllClients("flesh", {
				position = hit.brain.root.Position + Vector3.new(0, 1.2, 0) - hit.direction.Unit * 0.6,
				player = player,
				lethal = hit.brain.humanoid.Health <= damage,
			})
			Zombies.damage(hit.brain, damage, player, hit.direction, weapon.knockback)
		end
		if #candidates > 0 then
			Noise.emit(root.Position, Config.Noise[weapon.noise], player)
		end
	end)
end

type Pellet = { point: Vector3, part: Instance? }

local function fire(player: Player, aimDirection: any, pellets: any)
	local profile, character, _, root = living(player)
	if not profile or not character or not root or not finiteVector(aimDirection) or type(pellets) ~= "table" then
		return
	end
	local weapon = Weapons[profile.equipped]
	local now = os.clock()
	if weapon.class ~= "gun" or now < profile.busyUntil or now - (lastAttack[player] or 0) < weapon.cooldown - LATENCY_SLACK then
		return
	end
	local mag = profile.mags[profile.equipped] or 0
	if mag <= 0 then
		return
	end
	if reloading[player] then
		reloading[player] = nil -- firing interrupts a shell-by-shell reload
	end
	lastAttack[player] = now
	profile.mags[profile.equipped] = mag - 1
	player:SetAttribute("Mag", mag - 1)
	character:SetAttribute("ShotId", ((character:GetAttribute("ShotId") :: number?) or 0) + 1)
	Noise.emit(root.Position, Config.Noise[weapon.noise], player)

	local head = character:FindFirstChild("Head") :: BasePart?
	local eye = if head then head.Position else root.Position + Vector3.new(0, 2, 0)
	local aim = if aimDirection.Magnitude > 0.01 then aimDirection.Unit else root.CFrame.LookVector
	local maxAngle = math.cos(math.rad((weapon.spread :: number) + 14))
	local damageByBrain: { [any]: { amount: number, point: Vector3 } } = {}
	local impacts = {}

	for index = 1, weapon.pellets :: number do
		local pellet = pellets[index] :: any
		if type(pellet) ~= "table" or not finiteVector(pellet.point) then
			continue
		end
		local offset = pellet.point - eye
		if offset.Magnitude > weapon.range + 15 then
			continue
		end
		if offset.Magnitude > 6 and aim:Dot(offset.Unit) < maxAngle then
			continue
		end
		local brain = if typeof(pellet.part) == "Instance" then Zombies.fromPart(pellet.part) else nil
		if brain and (brain.root.Position - pellet.point).Magnitude < HIT_TOLERANCE and not blocked(eye, pellet.point) then
			local amount = weapon.damage * (if pellet.part.Name == "Head" then weapon.headMultiplier :: number else 1)
			local falloff = math.clamp(1.15 - offset.Magnitude / weapon.range * 0.7, 0.45, 1)
			local entry = damageByBrain[brain] or { amount = 0, point = pellet.point }
			entry.amount += amount * falloff
			damageByBrain[brain] = entry
		else
			table.insert(impacts, pellet.point)
		end
	end
	for brain, entry in damageByBrain do
		Net.get("Effect"):FireAllClients("flesh", { position = entry.point, player = player, lethal = brain.humanoid.Health <= entry.amount })
		Zombies.damage(brain, entry.amount, player, aim, if weapon.pellets == 1 then 6 else 24)
	end
	Net.get("Effect"):FireAllClients("shot", { player = player, weapon = profile.equipped, impacts = impacts })
end

local function reload(player: Player)
	local profile = PlayerData.get(player)
	local _, character = living(player)
	if not profile or not character or reloading[player] or os.clock() < profile.busyUntil then
		return
	end
	local id = profile.equipped
	local weapon = Weapons[id]
	if weapon.class ~= "gun" then
		return
	end
	local magazine, ammo = weapon.magazine :: number, weapon.ammo :: string
	if (profile.mags[id] or 0) >= magazine or PlayerData.count(player, ammo) == 0 then
		return
	end
	local token = os.clock()
	reloading[player] = token
	player:SetAttribute("Reloading", true)
	task.spawn(function()
		while reloading[player] == token do
			Net.get("Effect"):FireAllClients("reload", { player = player, duration = weapon.reload, name = if weapon.reloadPerShell then "Shell" else "Reload" })
			task.wait(weapon.reload)
			if reloading[player] ~= token or PlayerData.get(player) ~= profile or profile.equipped ~= id then
				break
			end
			local need = magazine - (profile.mags[id] or 0)
			local taken = math.min(need, PlayerData.count(player, ammo), if weapon.reloadPerShell then 1 else need)
			if taken > 0 then
				profile.mags[id] = (profile.mags[id] or 0) + taken
				PlayerData.remove(player, ammo, taken)
			end
			if not weapon.reloadPerShell or profile.mags[id] >= magazine or PlayerData.count(player, ammo) == 0 then
				break
			end
		end
		if reloading[player] == token or reloading[player] == nil then
			reloading[player] = nil
			player:SetAttribute("Reloading", false)
		end
	end)
end

-- Welds the visible weapon model to the right hand. Everyone sees it because it is a normal server weld.
local function showWeapon(character: Model, id: string)
	local previous = character:FindFirstChild("HeldWeapon")
	if previous then
		previous:Destroy()
	end
	character:SetAttribute("Weapon", id)
	local templates = ReplicatedStorage:FindFirstChild("WeaponModels")
	local template = templates and templates:FindFirstChild(id)
	local hand = character:FindFirstChild("RightHand")
	if not template or not template:IsA("Model") or not hand or not hand:IsA("BasePart") then
		return
	end
	local model = template:Clone()
	model.Name = "HeldWeapon"
	local handle = model.PrimaryPart :: BasePart
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
		end
	end
	model:PivotTo(hand.CFrame)
	local grip = Instance.new("Weld")
	grip.Name = "Grip"
	grip.Part0 = hand
	grip.Part1 = handle
	-- the model's pivot is authored at the grip point, -Z is the business end.
	-- Guns run along the forearm; melee weapons stand perpendicular to it.
	grip.C0 = if Weapons[id].class == "gun"
		then CFrame.new(0, -hand.Size.Y * 0.25, 0) * CFrame.Angles(math.rad(-90), 0, 0)
		else CFrame.new(0, -0.15, 0)
	grip.C1 = handle.CFrame:ToObjectSpace(model:GetPivot())
	grip.Parent = handle
	model.Parent = character
end

function Combat.equip(player: Player, id: any)
	local profile, character = living(player)
	if not profile or not character or type(id) ~= "string" or not Weapons[id] then
		return
	end
	if id ~= "Fists" and PlayerData.count(player, id) < 1 then
		return
	end
	if reloading[player] then
		reloading[player] = nil
		player:SetAttribute("Reloading", false)
	end
	profile.equipped = id
	PlayerData.sync(player)
	showWeapon(character, id)
end

function Combat.start()
	mapParams.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }
	Net.get("Melee").OnServerEvent:Connect(melee)
	Net.get("Fire").OnServerEvent:Connect(fire)
	Net.get("Reload").OnServerEvent:Connect(reload)
	Net.get("Equip").OnServerEvent:Connect(Combat.equip)
	Players.PlayerRemoving:Connect(function(player)
		lastAttack[player] = nil
		reloading[player] = nil
	end)
	-- dropping the equipped weapon must also hide its model
	local function watch(player: Player)
		player:GetAttributeChangedSignal("Equipped"):Connect(function()
			local character = player.Character
			local equipped = player:GetAttribute("Equipped") :: string?
			if character and equipped and character:GetAttribute("Weapon") ~= equipped then
				showWeapon(character, equipped)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return Combat
