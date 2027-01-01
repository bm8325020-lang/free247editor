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
local spawning: { [Player]: boolean } = {}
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

local function spawnPlayer(player: Player)
	if spawning[player] then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return
	end
	spawning[player] = true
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
	Objective.broadcast(player)
	if opening then
		Opening.begin(player)
	end
	spawning[player] = nil

	newHumanoid.Died:Once(function()
		task.delay(if newHumanoid.FloorMaterial == Enum.Material.Air then 0.8 else 0, function()
			root.Anchored = true
		end)
		local profile = PlayerData.get(player)
		if not profile or not profile.alive then
			return
		end
		profile.alive = false
		player:SetAttribute("Threat", 0)
		progress.deaths += 1
		local lost = math.floor(progress.scrap * Config.Scrap.LostOnDeath)
		PlayerData.addScrap(player, -lost)
		local result = summary(player)
		result.lost = lost
		player:SetAttribute("BagAt", if #profile.slots > 0 then root.Position else nil)
		Loot.dropAll(player, root.Position)
		saveRecord(player, result.seconds, false)
		Net.get("Death"):FireClient(player, result)
	end)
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
	Net.get("Flashlight").OnServerEvent:Connect(function(player, on)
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
			spot.Angle = 58
			spot.Range = 58
			spot.Brightness = 3.2
			spot.Color = Color3.fromRGB(255, 240, 214)
			spot.Shadows = true
			spot.Parent = head
		end
		(light :: SpotLight).Enabled = on == true
		Net.get("Effect"):FireAllClients("sound", { name = "Flashlight", position = head.Position })
	end)
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
end

return Session
