--!strict
-- First minutes of a run: the player wakes up in a boarded house with a chair leg in hand and something at the door.
-- Solo runs (or the first players of a server) start here; anyone who joins while others are out in the city starts at the camp.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AI = script.Parent.Parent.AI
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Brain = require(AI.Brain)
local Doors = require(script.Parent.Doors)
local PlayerData = require(script.Parent.PlayerData)
local Survival = require(script.Parent.Survival)
local World = require(script.Parent.World)
local Zombies = require(script.Parent.Zombies)

local O = Config.Opening
local Opening = {}
local doorTemplate: Model? = nil
local doorParent: Instance? = nil
local house = Vector3.zero
local run = 0 -- id of the scene in progress
local joinUntil, joined = 0, 0
local phase = "" -- "wake" | "door" | "inside" | ""

local function living(except: Player): { Vector3 }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if player ~= except and humanoid and humanoid.Health > 0 and humanoid.RootPart then
			table.insert(list, humanoid.RootPart.Position)
		end
	end
	return list
end

local function pick(tag: string): BasePart
	local list = CollectionService:GetTagged(tag)
	return list[math.random(#list)] :: BasePart
end

-- Where this player starts, and whether the scene has to be played.
function Opening.choose(player: Player): (BasePart, boolean)
	if not O.Enabled or not doorTemplate or player:GetAttribute("Stage") == "main" then
		return pick("PlayerSpawn"), false
	end
	if os.clock() < joinUntil then
		-- arrived with the first one: same house, same fight, a different corner of the room
		joined += 1
		player:SetAttribute("Scene", phase)
		local spots = CollectionService:GetTagged("OpeningSpawn")
		table.sort(spots, function(a, b)
			return a.Name < b.Name
		end)
		return spots[joined % #spots + 1] :: BasePart, false
	end
	if #living(player) > 0 then
		return pick("PlayerSpawn"), false
	end
	phase = "wake"
	joinUntil, joined = os.clock() + 20, 0 -- set here: others may ask while this character is still loading
	-- the scene is framed from one spot: the door ahead, the way out behind
	for _, spot in CollectionService:GetTagged("OpeningSpawn") do
		if spot.Name == "Opening1" then
			return spot :: BasePart, true
		end
	end
	return pick("OpeningSpawn"), true
end

local function restoreDoor(): Model
	for _, old in CollectionService:GetTagged("OpeningDoor") do
		if old:IsDescendantOf(workspace) then
			Doors.forget(old)
		end
	end
	local model = (doorTemplate :: Model):Clone()
	model:SetAttribute("Health", O.DoorHealth)
	model:SetAttribute("Hold", O.DoorHold)
	model.Parent = doorParent
	Doors.add(model)
	return model
end

local function everyoneNear(radius: number): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and humanoid.RootPart and (humanoid.RootPart.Position - house).Magnitude < radius then
			table.insert(list, player)
		end
	end
	return list
end

local function tell(text: string, tone: string)
	for _, player in everyoneNear(90) do
		PlayerData.notify(player, text, tone)
	end
end

function Opening.begin(player: Player)
	run += 1
	local id = run
	local started = os.clock()
	World.restartDay()
	Zombies.clear(house, 150)
	Zombies.quiet(house, 150, O.MaxTime * 2)
	local door = restoreDoor()
	player:SetAttribute("Scene", "wake")
	Survival.mercy(player, O.Mercy, O.LowestHealth)
	local porch = pick("OpeningZombie").Position
	local group: Brain.Group = { members = {}, home = house, roam = 20, goal = house, goalUntil = math.huge }
	local first = Zombies.spawn(porch, "Walker", group, false)
	if first then
		first.humanoid.MaxHealth, first.humanoid.Health = O.FirstHealth, O.FirstHealth
		first.pauseUntil = started + O.FirstHit
		first:face(house)
	end

	task.spawn(function()
		local function current(): boolean
			return run == id
		end
		local function scene(name: string)
			phase = name
			for _, near in everyoneNear(90) do
				near:SetAttribute("Scene", name)
			end
		end
		local function mercy(scale: number?, floor: number?)
			for _, near in everyoneNear(90) do
				Survival.mercy(near, scale, floor)
			end
		end
		task.wait(1.2)
		PlayerData.notify(player, "Eles acharam a casa.", "danger")
		task.wait(math.max(0, O.FirstHit - 1.2))
		if first and first.alive and current() then
			first.siege = true -- keeps coming, but still has to go through the door
		end
		-- pounding, but it holds: nothing gets in before somebody has found the attack button
		local swings: { [Instance]: number } = {}
		local ready, left = false, false
		while current() and door.Parent and not ready and not left do
			task.wait(0.15)
			local near = everyoneNear(O.SafeDistance)
			left = #near == 0 and os.clock() - started > 3
			for _, each in near do
				local character = each.Character :: Model
				local count = (character:GetAttribute("SwingId") :: number?) or 0
				ready = ready or count > (swings[character] or 0)
			end
		end
		if not current() then
			return
		end
		door:SetAttribute("Hold", 0)
		if not left then
			mercy(O.Mercy, O.LowestHealth)
			scene("door")
			tell("Isso. Agora espere ele entrar.", "quest")
		end
		-- the door: wait until it is broken
		local waited = os.clock()
		while current() and door.Parent and not left and os.clock() - waited < O.MaxTime do
			task.wait(0.2)
			left = #everyoneNear(O.SafeDistance) == 0 -- slipped out the back before it gave in
		end
		if not current() then
			return
		end
		scene("inside")
		if not door.Parent then
			tell("A porta cedeu! Bata nele!", "danger")
		end
		local broke, cleared = os.clock(), 0
		local sent = false
		local radio = CollectionService:GetTagged("OpeningRadio")[1] :: BasePart?
		while current() and os.clock() - broke < O.MaxTime do
			task.wait(0.4)
			if cleared == 0 and not (first and first.alive) then
				cleared = os.clock()
				Zombies.quiet(nil)
				mercy(O.MercyAfter, 0)
				tell("Um a menos. O barulho vai chamar outros.", "quest")
			end
			if not sent and (cleared > 0 and os.clock() - cleared > O.SecondWaveAfter or os.clock() - broke > O.SecondWaveLatest) then
				sent = true
				mercy(O.MercyAfter, 0)
				for _, brain in Zombies.siege(house, O.Reinforcements, "Walker") do
					table.insert(group.members, brain)
				end
				tell("Tem mais vindo. Saia pelos fundos!", "danger")
				if radio then
					Net.get("Effect"):FireAllClients("sound", { name = "Radio", position = radio.Position })
				end
				tell("Rádio: \"...torre 89.7. Conserte o transmissor e mandamos um helicóptero.\"", "quest")
			end
			if #everyoneNear(O.SafeDistance) == 0 then
				break
			end
		end
		if current() then
			phase = ""
			Zombies.quiet(nil)
			for _, brain in group.members do
				brain.siege = false
			end
			if first then
				first.siege = false
			end
			for _, each in Players:GetPlayers() do
				each:SetAttribute("Scene", "")
				Survival.mercy(each, nil)
			end
		end
	end)
end

function Opening.start()
	local door = CollectionService:GetTagged("OpeningDoor")[1]
	if door and door:IsA("Model") and #CollectionService:GetTagged("OpeningSpawn") > 0 then
		local copy = door:Clone()
		for _, item in copy:GetDescendants() do
			if item:IsA("ProximityPrompt") then
				item:Destroy() -- Doors adds its own
			end
		end
		doorTemplate, doorParent = copy, door.Parent
		house = (CollectionService:GetTagged("OpeningSpawn")[1] :: BasePart).Position
	else
		warn("Opening: map has no first house")
	end
end

return Opening
