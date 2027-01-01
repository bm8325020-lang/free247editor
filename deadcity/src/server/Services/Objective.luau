--!strict
-- The run's goal: find three parts, repair the transmitter, survive the siege, reach the helicopter.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local Loot = require(script.Parent.Loot)
local Noise = require(script.Parent.Noise)
local PlayerData = require(script.Parent.PlayerData)
local Zombies = require(script.Parent.Zombies)

local O = Config.Objective
local PARTS = { "Battery", "Antenna", "Fuse" }
local Objective = {}
Objective.phase = "parts" -- parts | siege | extraction
local installed: { [string]: boolean } = {}
local timeLeft = 0
local heldBy: { [Player]: number } = {}
local onVictory: ((Player) -> ())? = nil

function Objective.onVictory(callback: (Player) -> ())
	onVictory = callback
end

local function broadcast(player: Player?)
	local state = { phase = Objective.phase, installed = installed, timeLeft = math.ceil(timeLeft) }
	if player then
		Net.get("Objective"):FireClient(player, state)
	else
		Net.get("Objective"):FireAllClients(state)
	end
end
Objective.broadcast = broadcast

local function marker(tag: string): BasePart?
	return CollectionService:GetTagged(tag)[1] :: BasePart?
end

-- Each part has several candidate hiding places; one is picked per round.
local function placeParts()
	local spots: { [string]: { BasePart } } = {}
	for _, spot in CollectionService:GetTagged("QuestSpot") do
		if spot:IsA("BasePart") then
			local id = spot:GetAttribute("Item") :: string
			spots[id] = spots[id] or {}
			table.insert(spots[id], spot)
		end
	end
	for _, id in PARTS do
		local list = spots[id]
		if list and #list > 0 then
			Loot.drop(id, 1, list[math.random(#list)].Position)
		else
			warn("Objective: no QuestSpot for", id)
		end
	end
end

local function launchSiege()
	local radio = marker("Radio") :: BasePart
	Objective.phase = "siege"
	timeLeft = O.SiegeDuration
	broadcast()
	Net.get("Effect"):FireAllClients("sound", { name = "Radio", position = radio.Position })
	for _, player in Players:GetPlayers() do
		PlayerData.notify(player, "Transmissão enviada. Eles ouviram. Aguente firme!", "danger")
	end
	local waves = 5
	for wave = 1, waves do
		task.delay((wave - 1) * O.SiegeDuration / waves, function()
			if Objective.phase == "siege" then
				Zombies.siege(radio.Position, math.ceil((O.SiegeZombies + O.SiegePerExtraPlayer * (#Players:GetPlayers() - 1)) / waves))
				Noise.emit(radio.Position, 220, nil)
			end
		end)
	end
end

local helicopter: Model? = nil
local function startExtraction()
	Objective.phase = "extraction"
	Zombies.endSiege()
	broadcast()
	local zone = marker("Extraction") :: BasePart
	for _, player in Players:GetPlayers() do
		PlayerData.notify(player, "O helicóptero chegou! Corra para o heliponto.", "quest")
	end
	local template = ReplicatedStorage:FindFirstChild("RescueHelicopter")
	if template and template:IsA("Model") then
		local model = template:Clone()
		helicopter = model
		local landed = CFrame.new(zone.Position + Vector3.new(0, 9, 0))
		local value = Instance.new("CFrameValue")
		value.Value = landed * CFrame.new(0, 150, 260)
		model:PivotTo(value.Value)
		model.Parent = workspace.Dynamic
		value.Changed:Connect(function(cf)
			if model.Parent then
				model:PivotTo(cf)
			end
		end)
		local tween = TweenService:Create(value, TweenInfo.new(9, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Value = landed })
		tween:Play()
		tween.Completed:Once(function()
			value:Destroy()
		end)
		Net.get("Effect"):FireAllClients("helicopter", { model = model })
	end
end

local function resetRound()
	if helicopter then
		helicopter:Destroy()
		helicopter = nil
	end
	installed = {}
	heldBy = {}
	Objective.phase = "parts"
	for _, model in workspace.Dynamic:GetChildren() do
		if model:GetAttribute("Quest") then
			model:Destroy()
		end
	end
	for _, id in PARTS do
		for _, player in Players:GetPlayers() do
			PlayerData.remove(player, id, 1)
		end
	end
	placeParts()
	broadcast()
end

local function useRadio(player: Player)
	if Objective.phase ~= "parts" then
		return
	end
	local placed = false
	for _, id in PARTS do
		if not installed[id] and PlayerData.remove(player, id, 1) then
			installed[id] = true
			placed = true
			for _, other in Players:GetPlayers() do
				PlayerData.notify(other, Items[id].name .. " instalado(a) no transmissor", "quest")
			end
		end
	end
	if not placed then
		local missing = {}
		for _, id in PARTS do
			if not installed[id] then
				table.insert(missing, Items[id].name)
			end
		end
		PlayerData.notify(player, "Falta: " .. table.concat(missing, ", "), "warn")
		return
	end
	for _, id in PARTS do
		if not installed[id] then
			broadcast()
			return
		end
	end
	launchSiege()
end

local function extractionStep(dt: number)
	local zone = marker("Extraction") :: BasePart
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = humanoid and humanoid.RootPart
		if humanoid and root and humanoid.Health > 0 then
			local offset = root.Position - zone.Position
			if Vector2.new(offset.X, offset.Z).Magnitude < zone.Size.X / 2 then
				heldBy[player] = (heldBy[player] or 0) + dt
				player:SetAttribute("Extracting", math.min(1, heldBy[player] / O.ExtractionHold))
				if heldBy[player] >= O.ExtractionHold then
					heldBy[player] = nil
					player:SetAttribute("Extracting", 0)
					if onVictory then
						onVictory(player)
					end
				end
				continue
			end
		end
		heldBy[player] = nil
		player:SetAttribute("Extracting", 0)
	end
end

function Objective.start()
	local radio = marker("Radio")
	if not radio then
		warn("Objective: map has no Radio marker")
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Instalar peças"
	prompt.ObjectText = "Transmissor"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = radio
	prompt.Triggered:Connect(useRadio)
	placeParts()

	task.spawn(function()
		local sinceBroadcast = 0
		while true do
			local dt = task.wait(0.25)
			sinceBroadcast += dt
			if Objective.phase == "siege" then
				timeLeft -= dt
				if timeLeft <= 0 then
					startExtraction()
				elseif sinceBroadcast >= 1 then
					sinceBroadcast = 0
					broadcast()
				end
			elseif Objective.phase == "extraction" then
				extractionStep(dt)
			end
		end
	end)
end

-- Called once someone escapes; the round stays open so teammates can also board, then restarts.
function Objective.scheduleRestart()
	if Objective.phase ~= "extraction" then
		return
	end
	local phase = Objective.phase
	task.delay(O.RestartDelay, function()
		if Objective.phase == phase then
			resetRound()
		end
	end)
end

return Objective
