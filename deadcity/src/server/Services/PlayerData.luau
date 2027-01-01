--!strict
-- Per-player run state: inventory, equipped weapon, magazines. The server owns all of it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Weapons = require(Shared.Weapons)
local Net = require(Shared.Net)

export type Slot = { id: string, n: number }
export type Profile = {
	slots: { Slot },
	capacity: number,
	equipped: string,
	mags: { [string]: number },
	alive: boolean,
	busyUntil: number,
	kills: number,
	startedAt: number,
}

local Outfit = require(script.Parent.Outfit)

local PlayerData = {}
local profiles: { [Player]: Profile } = {}

-- What a player keeps when a life ends: lasts until the campaign is won or the player leaves.
export type Progress = { scrap: number, Edge: number, Vigor: number, kills: number, startedAt: number, deaths: number }
local progress: { [Player]: Progress } = {}

local function publishProgress(player: Player, p: Progress)
	player:SetAttribute("Scrap", p.scrap)
	player:SetAttribute("Edge", p.Edge)
	player:SetAttribute("Vigor", p.Vigor)
end

function PlayerData.progress(player: Player): Progress
	local found = progress[player]
	if found then
		return found
	end
	local fresh: Progress = { scrap = 0, Edge = 0, Vigor = 0, kills = 0, startedAt = os.clock(), deaths = 0 }
	progress[player] = fresh
	publishProgress(player, fresh)
	return fresh
end

function PlayerData.forgetProgress(player: Player)
	progress[player] = nil
	PlayerData.progress(player)
end

function PlayerData.upgrade(player: Player, name: string)
	local p = PlayerData.progress(player);
	(p :: any)[name] += 1
	publishProgress(player, p)
end

-- Gives scrap, or takes it when negative. Returns false when there is not enough.
function PlayerData.addScrap(player: Player, amount: number): boolean
	local p = PlayerData.progress(player)
	if p.scrap + amount < 0 then
		return false
	end
	p.scrap += amount
	publishProgress(player, p)
	return true
end

function PlayerData.get(player: Player): Profile?
	return profiles[player]
end

function PlayerData.reset(player: Player): Profile
	local profile: Profile = {
		slots = {},
		capacity = Config.Player.BaseSlots,
		equipped = "Fists",
		mags = {},
		alive = true,
		busyUntil = 0,
		kills = 0,
		startedAt = os.clock(),
	}
	profiles[player] = profile
	return profile
end

function PlayerData.count(player: Player, id: string): number
	local profile = profiles[player]
	local total = 0
	if profile then
		for _, slot in profile.slots do
			if slot.id == id then
				total += slot.n
			end
		end
	end
	return total
end

-- Sends the inventory and refreshes the replicated attributes the HUD reads.
function PlayerData.sync(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local weapon = Weapons[profile.equipped]
	player:SetAttribute("Equipped", profile.equipped)
	player:SetAttribute("Mag", if weapon.ammo then profile.mags[profile.equipped] or 0 else -1)
	player:SetAttribute("Reserve", if weapon.ammo then PlayerData.count(player, weapon.ammo) else 0)
	Net.get("Inventory"):FireClient(player, { slots = profile.slots, capacity = profile.capacity, equipped = profile.equipped })
end

-- Adds items, filling existing stacks first. Returns what did not fit.
function PlayerData.add(player: Player, id: string, amount: number): number
	local profile = profiles[player]
	local item = Items[id]
	if not profile or not item then
		return amount
	end
	if id == "Backpack" then
		if profile.capacity >= Config.Player.BackpackSlots then
			return amount
		end
		profile.capacity = Config.Player.BackpackSlots
		if player.Character then
			Outfit.backpack(player.Character)
		end
		player:SetAttribute("Backpack", true)
		PlayerData.sync(player)
		return 0
	end
	for _, slot in profile.slots do
		if amount > 0 and slot.id == id and slot.n < item.stack then
			local moved = math.min(amount, item.stack - slot.n)
			slot.n += moved
			amount -= moved
		end
	end
	while amount > 0 and #profile.slots < profile.capacity do
		local moved = math.min(amount, item.stack)
		table.insert(profile.slots, { id = id, n = moved })
		amount -= moved
	end
	PlayerData.sync(player)
	return amount
end

function PlayerData.remove(player: Player, id: string, amount: number): boolean
	local profile = profiles[player]
	if not profile or PlayerData.count(player, id) < amount then
		return false
	end
	for index = #profile.slots, 1, -1 do
		local slot = profile.slots[index]
		if amount > 0 and slot.id == id then
			local taken = math.min(amount, slot.n)
			slot.n -= taken
			amount -= taken
			if slot.n == 0 then
				table.remove(profile.slots, index)
			end
		end
	end
	if profile.equipped == id and PlayerData.count(player, id) == 0 then
		profile.equipped = "Fists"
	end
	PlayerData.sync(player)
	return true
end

function PlayerData.notify(player: Player, text: string, tone: string?)
	Net.get("Notify"):FireClient(player, text, tone or "info")
end

function PlayerData.start()
	Players.PlayerRemoving:Connect(function(player)
		profiles[player] = nil
		progress[player] = nil
	end)
end

return PlayerData
