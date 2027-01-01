--!strict
-- Hunger, thirst, stamina, bleeding, stance (walk / sprint / crouch / aim), using consumables, damage.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local Noise = require(script.Parent.Noise)

local P = Config.Player
local STANCES = { walk = true, sprint = true, crouch = true, aim = true }
local Survival = {}

type Vitals = { hunger: number, thirst: number, stamina: number, bleeding: boolean, want: string, stance: string, lastHit: number, stepNoise: number, born: number, scale: number?, floor: number }
local vitals: { [Player]: Vitals } = {}

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function publish(player: Player, v: Vitals)
	player:SetAttribute("Hunger", math.floor(v.hunger + 0.5))
	player:SetAttribute("Thirst", math.floor(v.thirst + 0.5))
	player:SetAttribute("Stamina", math.floor(v.stamina + 0.5))
	player:SetAttribute("Bleeding", v.bleeding)
	player:SetAttribute("Stance", v.stance)
end

function Survival.reset(player: Player)
	local v: Vitals = { hunger = 72, thirst = 64, stamina = P.MaxStamina, bleeding = false, want = "walk", stance = "walk", lastHit = 0, stepNoise = 0, born = os.clock(), scale = nil, floor = 0 }
	vitals[player] = v
	publish(player, v)
end

function Survival.stance(player: Player): string
	local v = vitals[player]
	return v and v.stance or "walk"
end

function Survival.isBleeding(player: Player): boolean
	local v = vitals[player]
	return v ~= nil and v.bleeding
end

-- The opening scene softens blows: a share of the damage, and a health level zombies cannot go below. nil ends it.
function Survival.mercy(player: Player, scale: number?, floor: number?)
	local v = vitals[player]
	if v then
		v.scale, v.floor = scale, floor or 0
	end
end

local function softened(v: Vitals): number
	if v.scale then
		return v.scale
	end
	local past = math.clamp((os.clock() - v.born - P.GraceTime) / P.GraceFade, 0, 1)
	return P.GraceScale + (1 - P.GraceScale) * past
end

-- Returns false when the player is too tired.
function Survival.spendStamina(player: Player, amount: number): boolean
	local v = vitals[player]
	if not v or v.stamina < amount * 0.5 then
		return false
	end
	v.stamina = math.max(0, v.stamina - amount)
	player:SetAttribute("Stamina", math.floor(v.stamina + 0.5))
	return true
end

function Survival.damage(player: Player, amount: number, bleedChance: number?, from: Vector3?)
	local humanoid = humanoidOf(player)
	local v = vitals[player]
	if not humanoid or not v or humanoid.Health <= 0 then
		return
	end
	-- a pack may surround you, but blows landing on top of each other are softened: dying should take mistakes, not one frame
	local dealt = amount * softened(v) * (if os.clock() - v.lastHit < P.PackHitWindow then P.PackHitScale else 1)
	humanoid:TakeDamage(math.min(dealt, math.max(0, humanoid.Health - v.floor)))
	v.lastHit = os.clock()
	if bleedChance and not v.scale and not v.bleeding and math.random() < bleedChance then
		v.bleeding = true
		player:SetAttribute("Bleeding", true)
		PlayerData.notify(player, "Você está sangrando. Use uma bandagem.", "danger")
	end
	local root = humanoid.RootPart
	if root then
		Net.get("Effect"):FireAllClients("hurt", { position = root.Position, from = from, player = player })
	end
end

local function useItem(player: Player, id: any)
	local profile = PlayerData.get(player)
	local v = vitals[player]
	local humanoid = humanoidOf(player)
	if type(id) ~= "string" or not profile or not v or not humanoid or humanoid.Health <= 0 then
		return
	end
	local item = Items[id]
	if not item or not item.useTime or PlayerData.count(player, id) < 1 or os.clock() < profile.busyUntil then
		return
	end
	local useTime = item.useTime :: number
	profile.busyUntil = os.clock() + useTime
	Net.get("Progress"):FireClient(player, item.name, useTime)
	local character = player.Character :: Model
	character:SetAttribute("UseKind", if item.kind == "medical" and id ~= "Painkillers" then "wrap" elseif item.kind == "drink" then "drink" else "eat")
	character:SetAttribute("UseFor", useTime)
	character:SetAttribute("UseId", ((character:GetAttribute("UseId") :: number?) or 0) + 1) -- last: clients start on this
	local root = humanoid.RootPart
	if root and item.sound then
		Net.get("Effect"):FireAllClients("sound", { name = item.sound, position = root.Position })
	end
	task.delay(useTime, function()
		-- the player may have died, left or dropped the item meanwhile
		if player.Character ~= character or humanoid.Health <= 0 or vitals[player] ~= v or not PlayerData.remove(player, id, 1) then
			return
		end
		v.hunger = math.clamp(v.hunger + (item.hunger or 0), 0, 100)
		v.thirst = math.clamp(v.thirst + (item.thirst or 0), 0, 100)
		if item.heal then
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + item.heal)
		end
		if item.stopsBleed then
			v.bleeding = false
		end
		publish(player, v)
	end)
end

local SPEED = { walk = P.WalkSpeed, sprint = P.SprintSpeed, crouch = P.CrouchSpeed, aim = P.AimSpeed }
local NOISE = { walk = Config.Noise.Walk, sprint = Config.Noise.Sprint, crouch = Config.Noise.Crouch, aim = Config.Noise.Crouch * 2 }

local function step(player: Player, v: Vitals, dt: number)
	local humanoid = humanoidOf(player)
	local root = humanoid and humanoid.RootPart
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	local velocity = root.AssemblyLinearVelocity
	local moving = Vector2.new(velocity.X, velocity.Z).Magnitude > 2
	local stance = v.want
	if stance == "sprint" then
		-- once exhausted, sprint stays locked until some stamina is back
		if v.stance == "sprint" and v.stamina <= 0 or v.stance ~= "sprint" and v.stamina < P.StaminaMinToSprint then
			stance = "walk"
		end
	end
	v.stance = stance
	humanoid.WalkSpeed = SPEED[stance]

	if stance == "sprint" and moving then
		v.stamina = math.max(0, v.stamina - P.StaminaDrain * dt)
	else
		v.stamina = math.min(P.MaxStamina, v.stamina + P.StaminaRegen * dt * (if v.thirst < 20 then 0.5 else 1))
	end
	local effort = if stance == "sprint" and moving then P.SprintNeedsMultiplier else 1
	v.hunger = math.max(0, v.hunger - P.HungerDrain * dt * effort)
	v.thirst = math.max(0, v.thirst - P.ThirstDrain * dt * effort)

	local loss = 0
	if v.hunger <= 0 then
		loss += P.StarveDamage
	end
	if v.thirst <= 0 then
		loss += P.StarveDamage
	end
	if v.bleeding then
		loss += P.BleedDamage
	end
	if loss > 0 then
		humanoid:TakeDamage(loss * dt)
	elseif v.hunger > P.RegenNeedsAbove and v.thirst > P.RegenNeedsAbove and os.clock() - v.lastHit > 8 then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + P.RegenPerSecond * dt)
	end

	v.stepNoise += dt
	if moving and v.stepNoise >= 0.5 then
		v.stepNoise = 0
		Noise.emit(root.Position, NOISE[stance], player)
	end
	publish(player, v)
end

-- Everyone sees the hand go out, and the knees bend when the thing is on the floor.
local function reach(prompt: ProximityPrompt, player: Player, duration: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local holder = prompt.Parent
	if not character or not root or not root:IsA("BasePart") or not holder then
		return
	end
	local at = if holder:IsA("Attachment") then holder.WorldPosition elseif holder:IsA("BasePart") then holder.Position else root.Position
	character:SetAttribute("ReachLow", math.clamp((root.Position.Y - at.Y - 0.6) / 1.6, 0, 1))
	character:SetAttribute("ReachFor", duration)
	character:SetAttribute("ReachId", ((character:GetAttribute("ReachId") :: number?) or 0) + 1)
end

function Survival.start()
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt, player)
		reach(prompt, player, prompt.HoldDuration + 0.25)
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		if prompt.HoldDuration <= 0 then
			reach(prompt, player, 0.65)
		end
	end)
	Net.get("Stance").OnServerEvent:Connect(function(player, want, look)
		local v = vitals[player]
		if v and type(want) == "string" and STANCES[want] then
			v.want = want
		end
		-- camera direction: used to avoid spawning in view and to pose the arms for other players
		if typeof(look) == "Vector3" and look == look and look.Magnitude > 0.5 and look.Magnitude < 2 then
			player:SetAttribute("Look", look.Unit)
		end
	end)
	Net.get("UseItem").OnServerEvent:Connect(useItem)
	Players.PlayerRemoving:Connect(function(player)
		vitals[player] = nil
	end)
	task.spawn(function()
		while true do
			local dt = task.wait(0.2)
			for player, v in vitals do
				step(player, v, math.min(dt, 1))
			end
		end
	end)
end

return Survival
