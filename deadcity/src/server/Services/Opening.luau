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
local World = require(script.Parent.World)
local Zombies = require(script.Parent.Zombies)

local O = Config.Opening
local Opening = {}
local doorTemplate: Model? = nil
local doorParent: Instance? = nil
local house = Vector3.zero
local run = 0 -- id of the scene in progress
local joinUntil, joined = 0, 0
local phase = "" -- "door" | "inside" | ""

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
	if not O.Enabled or not doorTemplate then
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
	phase = "door"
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
	Zombies.clear(house, 75)
	local door = restoreDoor()
	player:SetAttribute("Scene", "door")
	local porch = pick("OpeningZombie").Position
	local group: Brain.Group = { members = {}, home = house, roam = 20, goal = house, goalUntil = started + 60 }
	local first = Zombies.spawn(porch, "Walker", group, false)
	if first then
		first.pauseUntil = started + O.FirstHit
		first:face(house)
	end

	task.spawn(function()
		local function current(): boolean
			return run == id
		end
		task.wait(1.2)
		PlayerData.notify(player, "Eles acharam a casa.", "danger")
		task.wait(math.max(0, O.FirstHit - 1.2))
		if first and first.alive and current() then
			first.siege = true -- keeps coming, but still has to go through the door
		end
		-- the door: wait until it is broken
		while current() and door.Parent and os.clock() - started < O.MaxTime do
			task.wait(0.2)
			if os.clock() - started > 3 and #everyoneNear(O.SafeDistance) == 0 then
				break -- slipped out the back before it gave in
			end
		end
		if not current() then
			return
		end
		local broken = not door.Parent
		phase = "inside"
		for _, near in everyoneNear(90) do
			near:SetAttribute("Scene", "inside")
		end
		if broken then
			tell("A porta cedeu!", "danger")
		end
		local broke = os.clock()
		local sent = false
		local radio = CollectionService:GetTagged("OpeningRadio")[1] :: BasePart?
		while current() and os.clock() - broke < O.MaxTime do
			task.wait(0.4)
			if not sent and os.clock() - broke > O.SecondWaveAfter then
				sent = true
				for _, brain in Zombies.siege(house, O.Reinforcements, "Walker") do
					table.insert(group.members, brain)
				end
				tell("Tem mais vindo. Saia pelos fundos!", "danger")
				if radio then
					Net.get("Effect"):FireAllClients("sound", { name = "Radio", position = radio.Position })
				end
				tell("Rádio: \"...torre 89.7. Conserte o transmissor e mandamos um helicóptero.\"", "quest")
			end
			if sent and #everyoneNear(O.SafeDistance) == 0 then
				break
			end
		end
		if current() then
			phase = ""
			for _, brain in group.members do
				brain.siege = false
			end
			for _, each in Players:GetPlayers() do
				each:SetAttribute("Scene", "")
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
