--!strict
-- Searchable containers and loose pickups. Tables decide what each place can hold, so where you go matters.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local Noise = require(script.Parent.Noise)

local Loot = {}
type Entry = { id: string, w: number, min: number, max: number }
local function e(id: string, w: number, min: number?, max: number?): Entry
	return { id = id, w = w, min = min or 1, max = max or min or 1 }
end

-- `rolls` is how many draws; "" means nothing was found.
local TABLES: { [string]: { rolls: NumberRange, entries: { Entry } } } = {
	Kitchen = { rolls = NumberRange.new(1, 2), entries = { e("Beans", 20), e("Soup", 14), e("Chips", 16), e("Water", 16), e("Soda", 14), e("", 20) } },
	House = { rolls = NumberRange.new(1, 2), entries = { e("Cloth", 24, 1, 2), e("Painkillers", 9), e("Chips", 10), e("PistolAmmo", 7, 3, 7), e("Bandage", 7), e("Backpack", 3), e("Soda", 8), e("", 26) } },
	Market = { rolls = NumberRange.new(1, 3), entries = { e("Beans", 20, 1, 2), e("Soup", 16), e("Chips", 18, 1, 2), e("Water", 20, 1, 2), e("Soda", 18, 1, 2), e("", 12) } },
	Medical = { rolls = NumberRange.new(1, 3), entries = { e("Bandage", 28, 1, 2), e("Painkillers", 24, 1, 2), e("Medkit", 9), e("Cloth", 16, 1, 3), e("Water", 8), e("", 14) } },
	Police = { rolls = NumberRange.new(1, 2), entries = { e("PistolAmmo", 32, 6, 14), e("Shells", 20, 3, 6), e("Bandage", 10), e("Medkit", 3), e("", 14) } },
	Trunk = { rolls = NumberRange.new(1, 2), entries = { e("Cloth", 18, 1, 2), e("Water", 12), e("Chips", 10), e("PistolAmmo", 9, 2, 6), e("Shells", 5, 1, 3), e("Backpack", 2), e("Bandage", 6), e("", 38) } },
	Trash = { rolls = NumberRange.new(1, 1), entries = { e("Cloth", 22), e("Chips", 10), e("Soda", 8), e("", 60) } },
	Military = { rolls = NumberRange.new(2, 3), entries = { e("PistolAmmo", 30, 8, 16), e("Shells", 26, 4, 8), e("Medkit", 12), e("Beans", 12, 1, 2), e("Backpack", 8), e("", 8) } },
	Office = { rolls = NumberRange.new(1, 2), entries = { e("Chips", 16), e("Soda", 16), e("Painkillers", 10), e("Cloth", 12), e("PistolAmmo", 6, 2, 6), e("", 40) } },
}

local function roll(tableName: string): { { id: string, n: number } }
	local loot = TABLES[tableName] or TABLES.House
	local found = {}
	for _ = 1, math.random(loot.rolls.Min, loot.rolls.Max) do
		local total = 0
		for _, entry in loot.entries do
			total += entry.w
		end
		local pick = math.random() * total
		for _, entry in loot.entries do
			pick -= entry.w
			if pick <= 0 then
				if entry.id ~= "" then
					table.insert(found, { id = entry.id, n = math.random(entry.min, entry.max) })
				end
				break
			end
		end
	end
	return found
end

local function makePrompt(parent: Instance, action: string, object: string, hold: number, distance: number): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = distance
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = parent
	return prompt
end

local function label(id: string, n: number): string
	return if n > 1 then `{Items[id].name} x{n}` else Items[id].name
end

-- Gives items to a player; what does not fit falls on the floor.
local function give(player: Player, id: string, n: number, position: Vector3)
	local left = PlayerData.add(player, id, n)
	if left < n then
		PlayerData.notify(player, "+ " .. label(id, n - left), "loot")
	end
	if left > 0 then
		PlayerData.notify(player, "Mochila cheia", "warn")
		Loot.drop(id, left, position + Vector3.new(math.random(-15, 15) / 10, 0, math.random(-15, 15) / 10))
	end
end

-- Spawns a physical pickup resting on whatever is under `position`.
function Loot.drop(id: string, n: number, position: Vector3, onTaken: (() -> ())?): Model?
	local templates = ReplicatedStorage:FindFirstChild("ItemModels")
	local template = templates and templates:FindFirstChild(id)
	if not template or not template:IsA("Model") then
		return nil
	end
	local model = template:Clone()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }
	local ground = workspace:Raycast(position + Vector3.new(0, 1.5, 0), Vector3.new(0, -14, 0), params)
	local floor = if ground then ground.Position else position
	local _, size = model:GetBoundingBox()
	model:PivotTo(CFrame.new(floor + Vector3.new(0, size.Y / 2 + 0.02, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	model:AddTag("Pickup")
	model:SetAttribute("Quest", Items[id].kind == "quest")
	model:SetAttribute("Item", id)
	model.Parent = workspace.Dynamic
	local prompt = makePrompt(model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart") :: BasePart, "Pegar", label(id, n), 0, 8)
	prompt.Triggered:Connect(function(player)
		if not model.Parent then
			return
		end
		local left = PlayerData.add(player, id, n)
		if left == n then
			PlayerData.notify(player, if id == "Backpack" then "Você já tem uma mochila" else "Mochila cheia", "warn")
			return
		end
		PlayerData.notify(player, "+ " .. label(id, n - left), if Items[id].kind == "quest" then "quest" else "loot")
		Net.get("Effect"):FireAllClients("sound", { name = "Pickup", position = model:GetPivot().Position })
		if left > 0 then
			n = left
			prompt.ObjectText = label(id, n)
			return
		end
		model:Destroy()
		if onTaken then
			onTaken()
		end
	end)
	return model
end

local function setupContainer(container: Instance)
	local part = if container:IsA("Model") then container.PrimaryPart or container:FindFirstChildWhichIsA("BasePart", true) else container
	if not part or not part:IsA("BasePart") then
		return
	end
	local anchor = Instance.new("Attachment")
	anchor.Name = "SearchPoint"
	anchor.Parent = part -- WorldPosition only works once parented
	anchor.WorldPosition = (container:GetAttribute("PromptAt") :: Vector3?) or part.Position
	local tableName = (container:GetAttribute("Loot") :: string?) or "House"
	local prompt = makePrompt(anchor, "Vasculhar", (container:GetAttribute("Label") :: string?) or "Recipiente", 1.3, 8)
	prompt.PromptButtonHoldBegan:Connect(function(player)
		Net.get("Effect"):FireAllClients("sound", { name = "Search", position = part.Position })
		Noise.emit(part.Position, Config.Noise.Search, player)
	end)
	prompt.Triggered:Connect(function(player)
		if not prompt.Enabled then
			return
		end
		prompt.Enabled = false
		local found = roll(tableName)
		local scrap = math.random(Config.Scrap.Search.Min, Config.Scrap.Search.Max)
		PlayerData.addScrap(player, scrap)
		PlayerData.notify(player, if #found == 0 then `Só sucata: +{scrap}` else `+ Sucata {scrap}`, "info")
		for _, stack in found do
			give(player, stack.id, stack.n, anchor.WorldPosition)
		end
		task.delay(Config.Loot.ContainerRespawn, function()
			prompt.Enabled = true
		end)
	end)
end

-- Loose pickups: each spot names either an exact item ("Item") or a table ("Loot").
local function setupSpot(spot: BasePart)
	local function spawnOne()
		local id = spot:GetAttribute("Item") :: string?
		local n = (spot:GetAttribute("Amount") :: number?) or 1
		if not id then
			local found = roll((spot:GetAttribute("Loot") :: string?) or "House")
			if #found == 0 then
				task.delay(Config.Loot.PickupRespawn, spawnOne)
				return
			end
			id, n = found[1].id, found[1].n
		end
		Loot.drop(id :: string, n, spot.Position, function()
			task.delay(Config.Loot.PickupRespawn, spawnOne)
		end)
	end
	spawnOne()
end

-- Everything a dead player carried stays in the world for a while.
function Loot.dropAll(player: Player, position: Vector3)
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	for index, slot in profile.slots do
		local angle = index / #profile.slots * math.pi * 2
		local model = Loot.drop(slot.id, slot.n, position + Vector3.new(math.cos(angle) * 2.6, 0, math.sin(angle) * 2.6))
		if model and Items[slot.id].kind ~= "quest" then
			Debris:AddItem(model, 420)
		end
	end
	profile.slots = {}
end

function Loot.start()
	for _, container in CollectionService:GetTagged("Container") do
		setupContainer(container)
	end
	for _, spot in CollectionService:GetTagged("LootSpot") do
		if spot:IsA("BasePart") then
			setupSpot(spot)
		end
	end
	Net.get("DropItem").OnServerEvent:Connect(function(player, index)
		local profile = PlayerData.get(player)
		local character = player.Character
		local root = character and character.PrimaryPart
		if not profile or not root or type(index) ~= "number" then
			return
		end
		local slot = profile.slots[index]
		if slot then
			table.remove(profile.slots, index)
			if profile.equipped == slot.id and PlayerData.count(player, slot.id) == 0 then
				profile.equipped = "Fists"
			end
			PlayerData.sync(player)
			Loot.drop(slot.id, slot.n, (root.CFrame * CFrame.new(0, 0, -3)).Position)
		end
	end)
	Net.get("Craft").OnServerEvent:Connect(function(player, recipe)
		if recipe == "Bandage" and PlayerData.remove(player, "Cloth", 2) then
			if PlayerData.add(player, "Bandage", 1) > 0 then
				PlayerData.add(player, "Cloth", 2)
				PlayerData.notify(player, "Mochila cheia", "warn")
			else
				PlayerData.notify(player, "+ Bandagem", "loot")
			end
		end
	end)
end

return Loot
