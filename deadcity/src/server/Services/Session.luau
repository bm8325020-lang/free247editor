--!strict
-- Player lifecycle: menu -> spawn -> death (bag dropped) -> menu, plus victory and the best-run record.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Story = require(ReplicatedStorage.Shared.Story)
local Combat = require(script.Parent.Combat)
local Loot = require(script.Parent.Loot)
local Objective = require(script.Parent.Objective)
local Opening = require(script.Parent.Opening)
local Outfit = require(script.Parent.Outfit)
local PlayerData = require(script.Parent.PlayerData)
local Survival = require(script.Parent.Survival)

local Session = {}
local spawning: { [Player]: number } = {}
local store: DataStore? = nil

local function summary(player: Player)
	local profile = PlayerData.get(player)
	local progress = PlayerData.progress(player)
	local seconds = if profile then math.floor(os.clock() - progress.startedAt) else 0
	return { seconds = seconds, kills = progress.kills, deaths = progress.deaths, camp = player:GetAttribute("Stage") == "main", best = math.max((player:GetAttribute("BestTime") :: number?) or 0, seconds), escapes = player:GetAttribute("Escapes") or 0 }
end

local function saveRecord(player: Player, seconds: number, escaped: boolean)
	local best = math.max((player:GetAttribute("BestTime") :: number?) or 0, seconds)
	local escapes = ((player:GetAttribute("Escapes") :: number?) or 0) + (if escaped then 1 else 0)
	player:SetAttribute("BestTime", best)
	player:SetAttribute("Escapes", escapes)
	local target = store
	if target then
		task.spawn(pcall, function()
			target:SetAsync("p" .. player.UserId, { best = best, escapes = escapes })
		end)
	end
end

-- Tells the screen first, tidies up after: nothing that goes wrong in the bookkeeping may leave somebody on the ground.
local function fallen(player: Player, character: Model)
	if character:GetAttribute("Fallen") then
		return
	end
	character:SetAttribute("Fallen", true)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local where = if root then root.Position else character:GetPivot().Position
	local progress = PlayerData.progress(player)
	progress.deaths += 1
	local lost = math.floor(progress.scrap * Config.Scrap.LostOnDeath)
	local result = summary(player)
	result.lost = lost
	Net.get("Death"):FireClient(player, result)
	task.delay(0.8, function()
		if root and root.Parent then
			root.Anchored = true
		end
	end)
	local profile = PlayerData.get(player)
	if profile then
		profile.alive = false
	end
	player:SetAttribute("Threat", 0)
	for _, step in {
		function()
			PlayerData.addScrap(player, -lost)
		end,
		function()
			player:SetAttribute("BagAt", if profile and #profile.slots > 0 then where else nil)
			Loot.dropAll(player, where)
		end,
		function()
			saveRecord(player, result.seconds, false)
		end,
	} do
		local ok, problem = pcall(step)
		if not ok then
			warn("Session: after death", problem)
		end
	end
end

local function torch(player: Player, on: any)
	player:SetAttribute("Flashlight", on == true)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local light = head:FindFirstChild("Flashlight") :: SpotLight?
	if not light then
		light = Instance.new("SpotLight")
		local spot = light :: SpotLight
		spot.Name = "Flashlight"
		spot.Face = Enum.NormalId.Front
		spot.Angle = 70
		spot.Range = 60
		spot.Brightness = 4
		spot.Color = Color3.fromRGB(255, 240, 214)
		spot.Shadows = false
		spot.Parent = head
	end
	(light :: SpotLight).Enabled = on == true
	Net.get("Effect"):FireAllClients("sound", { name = "Flashlight", position = head.Position })
end

local function buildLife(player: Player)
	Objective.newRun()
	local returning = player:GetAttribute("Stage") == "main"
	local progress = PlayerData.progress(player)
	PlayerData.reset(player)
	Survival.reset(player)
	for name, value in { Kills = 0, Threat = 0, Extracting = 0, Backpack = false, Reloading = false, Flashlight = false, Scene = "" } :: { [string]: any } do
		player:SetAttribute(name, value)
	end
	Combat.reset(player)
	local point, opening = Opening.choose(player)
	player:LoadCharacter()
	local new = player.Character or player.CharacterAdded:Wait()
	local newHumanoid = new:WaitForChild("Humanoid") :: Humanoid
	local root = new:WaitForChild("HumanoidRootPart") :: BasePart
	newHumanoid.Died:Once(function()
		fallen(player, new)
	end)
	task.wait()
	new:PivotTo(point.CFrame + Vector3.new(0, 3.2, 0))
	Outfit.dress(new)
	newHumanoid.BreakJointsOnDeath = false -- the fall is animated, not a heap of parts
	PlayerData.add(player, "Bandage", 1)
	PlayerData.add(player, "Water", 1)
	newHumanoid.MaxHealth = 100 + Config.Upgrade.Vigor * progress.Vigor
	newHumanoid.Health = newHumanoid.MaxHealth
	-- the camp never sends anyone back out with nothing in hand
	local weapon = if returning then "Pipe" else "ChairLeg"
	PlayerData.add(player, weapon, 1)
	Combat.equip(player, weapon)
	if returning then
		Net.get("Say"):FireClient(player, Story.Lines.back)
	end
	task.delay(0.6, torch, player, true)
	Objective.broadcast(player)
	if opening then
		Opening.begin(player)
	end
end

-- The one way in and out of a run. Whatever fails on the way, the player gets a body or the chance to ask again.
local function spawnPlayer(player: Player)
	if spawning[player] and os.clock() - spawning[player] < 10 then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and character.Parent and humanoid and humanoid.Health > 0 then
		return
	end
	spawning[player] = os.clock()
	local ok, problem = xpcall(buildLife, debug.traceback, player)
	spawning[player] = nil
	if not ok then
		warn("Session: spawn failed", problem)
		-- a plain body at the camp beats a frozen screen
		local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if player.Parent and not (body and body.Health > 0) then
			player:LoadCharacter()
		end
	end
end

local function victory(player: Player)
	local profile = PlayerData.get(player)
	if not profile or not profile.alive then
		return
	end
	profile.alive = false
	local result = summary(player)
	saveRecord(player, result.seconds, true)
	result.escapes = player:GetAttribute("Escapes") or 1
	Net.get("Victory"):FireClient(player, result)
	local character = player.Character
	if character then
		character:Destroy()
		player.Character = nil
	end
	Objective.scheduleRestart()
end

local function join(player: Player)
	local target = store
	if target then
		task.spawn(function()
			local ok, data = pcall(target.GetAsync, target, "p" .. player.UserId)
			if ok and type(data) == "table" then
				player:SetAttribute("BestTime", data.best or 0)
				player:SetAttribute("Escapes", data.escapes or 0)
			end
		end)
	end
end

function Session.start()
	pcall(function()
		if game.GameId ~= 0 then
			store = DataStoreService:GetDataStore("Records_v1")
		end
	end)
	Objective.onVictory(victory)
	Net.get("Spawn").OnServerEvent:Connect(spawnPlayer)
	-- bodies can also vanish (fall, reset): catch whatever Died did not report
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local profile = PlayerData.get(player)
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if profile and profile.alive and not spawning[player] and character and (not humanoid or humanoid.Health <= 0 or not humanoid.RootPart) then
					fallen(player, character)
				end
			end
		end
	end)
	Net.get("Flashlight").OnServerEvent:Connect(torch)
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
end

return Session
