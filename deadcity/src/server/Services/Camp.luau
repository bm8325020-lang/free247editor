--!strict
-- The safe place: nobody is hunted inside, wounds close, a lookout shoots what comes near, and scrap buys supplies.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Shop = require(Shared.Shop)
local Story = require(Shared.Story)
local Senses = require(script.Parent.Parent.AI.Senses)
local Objective = require(script.Parent.Objective)
local PlayerData = require(script.Parent.PlayerData)
local Survivors = require(script.Parent.Survivors)
local Zombies = require(script.Parent.Zombies)

local C = Config.Camp
local Camp = {}
local center = Vector3.zero
local lastBuy: { [Player]: number } = {}

local function buy(player: Player, key: any)
	local now = os.clock()
	if type(key) ~= "string" or now - (lastBuy[player] or 0) < 0.15 then
		return
	end
	lastBuy[player] = now
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or not player:GetAttribute("Safe") then
		return
	end
	for _, offer in Shop do
		if offer.key == key then
			if not Survivors.isHome(offer.seller) then
				PlayerData.notify(player, `{Story.People[offer.seller].name} ainda não chegou ao acampamento`, "warn")
				return
			end
			local level = if offer.upgrade then (player:GetAttribute(offer.upgrade) :: number?) or 0 else 0
			local price = offer.prices[if offer.upgrade then level + 1 else 1]
			if not price then
				PlayerData.notify(player, "Já está no máximo", "warn")
				return
			end
			if PlayerData.progress(player).scrap < price then
				PlayerData.notify(player, `Faltam {price - PlayerData.progress(player).scrap} de sucata`, "warn")
				return
			end
			if offer.item then
				local n = offer.n or 1
				local left = PlayerData.add(player, offer.item, n)
				if left == n then -- nothing fitted: nothing is charged
					PlayerData.notify(player, if offer.item == "Backpack" then "Você já tem uma mochila" else "Mochila cheia", "warn")
					return
				elseif left > 0 then
					PlayerData.notify(player, "Mochila cheia: levou só uma parte", "warn")
				end
			else
				PlayerData.upgrade(player, offer.upgrade :: string)
				if offer.upgrade == "Vigor" then
					humanoid.MaxHealth = 100 + Config.Upgrade.Vigor * (level + 1)
					humanoid.Health = humanoid.MaxHealth
				end
			end
			PlayerData.addScrap(player, -price)
			PlayerData.notify(player, `{offer.name}: -{price} sucata`, "loot")
			if humanoid.RootPart then
				Net.get("Effect"):FireAllClients("sound", { name = "Pickup", position = humanoid.RootPart.Position })
			end
			return
		end
	end
end

-- One shot at a time from the tower, only at what it can really see.
local function guard(post: Vector3)
	local best, distance = nil, C.GuardRange
	for _, brain in Zombies.all() do
		local away = (brain.root.Position - center).Magnitude
		if away < distance and Senses.lineOfSight(post, brain.head.Position) then
			best, distance = brain, away
		end
	end
	if best then
		Net.get("Effect"):FireAllClients("guard", { from = post, to = best.head.Position })
		Zombies.damage(best, 70, nil, best.root.Position - post, 20)
	end
end

function Camp.start()
	local marker = CollectionService:GetTagged("Camp")[1]
	if not marker or not marker:IsA("BasePart") then
		warn("Camp: map has no camp")
		return
	end
	center = marker.Position
	local post = CollectionService:GetTagged("CampGuard")[1] :: BasePart?
	Net.get("Buy").OnServerEvent:Connect(buy)
	Players.PlayerRemoving:Connect(function(player)
		lastBuy[player] = nil
	end)
	task.spawn(function()
		local sinceShot = 0
		while true do
			local dt = task.wait(0.3)
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local root = humanoid and humanoid.RootPart
				local safe = false
				if humanoid and root and humanoid.Health > 0 then
					local offset = root.Position - center
					safe = Vector2.new(offset.X, offset.Z).Magnitude < C.SafeRadius
					if safe then
						if player:GetAttribute("Stage") ~= "main" then
							Objective.arrive(player)
						end
						humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + C.Regen * dt)
					end
				end
				if player:GetAttribute("Safe") ~= safe then
					player:SetAttribute("Safe", safe)
				end
			end
			sinceShot += dt
			if post and sinceShot >= C.GuardInterval then
				sinceShot = 0
				guard(post.Position)
			end
		end
	end)
end

return Camp
