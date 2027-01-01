--!strict
-- The campaign. Reach the camp, free three survivors and bring back their three parts, switch the transmitter on,
-- hold the tower, board the helicopter. Progress belongs to the server and survives a death.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local Story = require(Shared.Story)
local Loot = require(script.Parent.Loot)
local Noise = require(script.Parent.Noise)
local PlayerData = require(script.Parent.PlayerData)
local Survivors = require(script.Parent.Survivors)
local Zombies = require(script.Parent.Zombies)

local O = Config.Objective
local PARTS = { "Battery", "Antenna", "Fuse" }
local Objective = {}
Objective.phase = "parts" -- parts | ready | siege | extraction
Objective.finished = false -- somebody has already escaped this round
local installed: { [string]: boolean } = {}
local done: { [number]: boolean } = {} -- missions already rewarded
local homes: { [string]: Vector3 } = {} -- where each part was hidden this round
local toldAll = false
local timeLeft = 0
local heldBy: { [Player]: number } = {}
local rescue: { mission: Story.Mission, group: { any }, untilTime: number }? = nil
local onVictory: ((Player) -> ())? = nil
local radioPrompt: ProximityPrompt? = nil

function Objective.onVictory(callback: (Player) -> ())
	onVictory = callback
end

local function marker(tag: string): BasePart?
	return CollectionService:GetTagged(tag)[1] :: BasePart?
end

local function say(key: string, player: Player?)
	local lines = Story.Lines[key]
	if player then
		Net.get("Say"):FireClient(player, lines)
	else
		Net.get("Say"):FireAllClients(lines)
	end
end

local function banner(title: string, text: string, player: Player?)
	if player then
		Net.get("Banner"):FireClient(player, title, text)
	else
		Net.get("Banner"):FireAllClients(title, text)
	end
end

local function living(): { { player: Player, root: BasePart } }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = humanoid and humanoid.RootPart
		if humanoid and root and humanoid.Health > 0 then
			table.insert(list, { player = player, root = root })
		end
	end
	return list
end

------------------------------------------------------------------ parts
-- nil when nobody carries it and it lies nowhere
local function locate(id: string): (Vector3?, Player?)
	for _, player in Players:GetPlayers() do
		if PlayerData.count(player, id) > 0 then
			local character = player.Character
			return if character and character.PrimaryPart then character.PrimaryPart.Position else homes[id], player
		end
	end
	for _, model in workspace.Dynamic:GetChildren() do
		if model:IsA("Model") and model:GetAttribute("Item") == id then
			return model:GetPivot().Position, nil
		end
	end
	return nil, nil
end

local function snap(id: string, wanted: Vector3): Vector3
	local best, near = wanted, 30
	for _, spot in CollectionService:GetTagged("QuestSpot") do
		if spot:IsA("BasePart") and spot:GetAttribute("Item") == id and (spot.Position - wanted).Magnitude < near then
			best, near = spot.Position, (spot.Position - wanted).Magnitude
		end
	end
	return best
end

local function placeParts()
	for _, mission in Story.Missions do
		local at = snap(mission.part, mission.partAt[math.random(#mission.partAt)])
		homes[mission.part] = at
		if not Loot.drop(mission.part, 1, at) then
			warn("Objective: could not place", mission.part)
		end
	end
end

-- A part can vanish with a player who leaves: put it back where it was found.
local function recoverParts()
	if Objective.phase ~= "parts" then
		return
	end
	for _, id in PARTS do
		local at = locate(id)
		if not installed[id] and (not at or at.Y < -20) then
			Loot.drop(id, 1, homes[id])
		end
	end
end

local function partTaken(id: string): boolean
	if installed[id] then
		return true
	end
	local _, holder = locate(id)
	return holder ~= nil
end

------------------------------------------------------------------ what each player is told
export type Step = { text: string, done: boolean }
type View = { phase: string, installed: { [string]: boolean }, timeLeft: number, chapter: string, title: string, steps: { Step }, target: Vector3?, label: string, tone: string }

local function missionSteps(mission: Story.Mission): { Step }
	local free = Survivors.isHome(mission.who)
	local name = Story.People[mission.who].name
	return {
		{ text = if rescue and rescue.mission == mission then `Proteja {name}` else `Encontre {name}`, done = free },
		{ text = "Pegue: " .. Items[mission.part].name, done = partTaken(mission.part) },
	}
end

local function view(player: Player): View
	local camp = marker("Camp") :: BasePart
	local radio = marker("Radio") :: BasePart
	local out: View = { phase = Objective.phase, installed = installed, timeLeft = math.max(0, math.ceil(timeLeft)), chapter = "", title = "", steps = {}, target = nil, label = "", tone = "normal" }
	if Objective.phase == "extraction" then
		out.chapter, out.title, out.tone = "CAPÍTULO 6", "CORRA PARA O HELICÓPTERO", "good"
		out.steps = { { text = "Chegue ao heliponto militar", done = false }, { text = "Fique na área até decolar", done = false } }
		out.target, out.label = (marker("Extraction") :: BasePart).Position, "RESGATE"
	elseif Objective.phase == "siege" then
		out.chapter, out.title, out.tone = "CAPÍTULO 5", "SEGURE A TORRE", "danger"
		out.steps = { { text = "Não morra até o helicóptero chegar", done = false } }
		out.target, out.label = radio.Position, "TORRE"
	elseif player:GetAttribute("Stage") ~= "main" then
		out.chapter, out.title = "CAPÍTULO 1", "CHEGUE AO ACAMPAMENTO"
		out.steps = { { text = "Siga o marcador. Tem gente viva lá.", done = false }, { text = "Evite a rua aberta", done = false } }
		out.target, out.label = camp.Position, "ACAMPAMENTO"
	elseif Objective.phase == "ready" then
		out.chapter, out.title = "CAPÍTULO 5", "LIGUE O TRANSMISSOR"
		out.steps = { { text = "Peças instaladas", done = true }, { text = "Prepare-se e ligue na torre", done = false } }
		out.target, out.label = radio.Position, "TORRE"
	else
		for index, mission in Story.Missions do
			local steps = missionSteps(mission)
			if not (steps[1].done and steps[2].done) then
				out.chapter, out.title, out.steps = `CAPÍTULO {index + 1}`, mission.title, steps
				if not steps[1].done then
					out.target, out.label = Survivors.position(mission.who), Story.upper(Story.People[mission.who].name)
				else
					out.target, out.label = locate(mission.part) or homes[mission.part], Story.upper(Items[mission.part].name)
				end
				return out
			end
		end
		out.chapter, out.title = "CAPÍTULO 5", "CONSERTE A TORRE"
		for _, id in PARTS do
			table.insert(out.steps, { text = Items[id].name, done = installed[id] == true })
		end
		out.target, out.label = radio.Position, "TORRE"
	end
	return out
end

local sent: { [Player]: string } = {}
local function broadcast(player: Player?, force: boolean?)
	for _, each in if player then { player } else Players:GetPlayers() do
		local state = view(each)
		local target = state.target
		local key = { state.phase, state.title, tostring(state.timeLeft), state.label }
		for _, step in state.steps do
			table.insert(key, step.text .. tostring(step.done))
		end
		if target then
			table.insert(key, `{target.X // 4},{target.Z // 4}`)
		end
		local text = table.concat(key, "|")
		if force or sent[each] ~= text then
			sent[each] = text
			Net.get("Objective"):FireClient(each, state)
		end
	end
end
function Objective.broadcast(player: Player?)
	broadcast(player, true)
end

------------------------------------------------------------------ chapters
function Objective.arrive(player: Player)
	player:SetAttribute("Stage", "main")
	PlayerData.addScrap(player, Config.Scrap.Rescue)
	banner("ACAMPAMENTO", "Aqui dentro eles não entram. Descanse e compre o que precisar.", player)
	say("arrive", player)
	broadcast(player)
end

local function startRescue(mission: Story.Mission)
	if rescue or Objective.phase ~= "parts" or Survivors.isHome(mission.who) then
		return
	end
	local at = Survivors.position(mission.who)
	Net.get("Say"):FireAllClients(mission.plea)
	local group = Zombies.siege(at, Config.Rescue.Zombies + Config.Rescue.PerExtraPlayer * (#Players:GetPlayers() - 1), "Walker,Walker,Runner", 95)
	Noise.emit(at, 90, nil)
	rescue = { mission = mission, group = group, untilTime = os.clock() + Config.Rescue.MaxTime }
	broadcast()
end

local function stepRescue()
	local current = rescue
	if not current then
		return
	end
	local at = Survivors.position(current.mission.who)
	local near = false
	for _, each in living() do
		near = near or (each.root.Position - at).Magnitude < 110
	end
	if not near then -- died or ran away: it has to be done again
		rescue = nil
		for _, brain in current.group do
			brain.siege = false
		end
		Survivors.ready(current.mission.who)
		return
	end
	for _, brain in current.group do
		if brain.alive and os.clock() < current.untilTime then
			return
		end
	end
	rescue = nil
	for _, brain in current.group do
		brain.siege = false
	end
	Survivors.free(current.mission.who)
	Net.get("Say"):FireAllClients(current.mission.thanks)
	for _, player in Players:GetPlayers() do
		PlayerData.addScrap(player, Config.Scrap.Rescue)
		PlayerData.notify(player, `{Story.People[current.mission.who].name} está a salvo: +{Config.Scrap.Rescue} sucata`, "quest")
	end
end

local function stepMissions()
	local all = true
	for index, mission in Story.Missions do
		if Survivors.isHome(mission.who) and partTaken(mission.part) then
			if not done[index] then
				done[index] = true
				banner("CAPÍTULO CONCLUÍDO", `{mission.title}  ·  +{Config.Scrap.Mission} sucata`)
				for _, player in Players:GetPlayers() do
					PlayerData.addScrap(player, Config.Scrap.Mission)
				end
			end
		else
			all = false
		end
	end
	if all and not toldAll then
		toldAll = true
		say("allParts")
	end
end

local attempt = 0
local function launchSiege()
	attempt += 1
	local this = attempt -- waves of a siege that was lost must not join the next one
	local radio = marker("Radio") :: BasePart
	Objective.phase = "siege"
	timeLeft = O.SiegeDuration
	broadcast()
	Net.get("Effect"):FireAllClients("sound", { name = "Radio", position = radio.Position })
	say("siege")
	banner("O CERCO", "Aguente noventa e cinco segundos")
	if radioPrompt then
		radioPrompt.Enabled = false
	end
	local waves = #O.SiegeKinds
	for wave = 1, waves do
		task.delay((wave - 1) * O.SiegeDuration / waves, function()
			if Objective.phase == "siege" and attempt == this then
				if wave > 1 then
					for _, player in Players:GetPlayers() do
						PlayerData.notify(player, `Onda {wave} de {waves}`, "danger")
					end
				end
				Zombies.siege(radio.Position, math.ceil((O.SiegeZombies + O.SiegePerExtraPlayer * (#Players:GetPlayers() - 1)) / waves), O.SiegeKinds[wave])
				Noise.emit(radio.Position, 220, nil)
			end
		end)
	end
end

-- Everybody fell, or nobody stayed near the tower: the signal dies, the parts stay.
local function failSiege()
	Objective.phase = "ready"
	Zombies.endSiege()
	if radioPrompt then
		radioPrompt.Enabled = true
	end
	say("failed")
	broadcast()
end

local helicopter: Model? = nil
local function startExtraction()
	Objective.phase = "extraction"
	Zombies.endSiege()
	broadcast()
	local zone = marker("Extraction") :: BasePart
	say("extraction")
	banner("RESGATE", "O helicóptero desce no heliponto militar")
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
	installed, done, toldAll, heldBy, rescue = {}, {}, false, {}, nil
	Objective.phase, Objective.finished = "parts", false
	Survivors.reset()
	if radioPrompt then
		radioPrompt.Enabled = true
		radioPrompt.ActionText = "Instalar peças"
	end
	for _, model in workspace.Dynamic:GetChildren() do
		if model:GetAttribute("Quest") then
			model:Destroy()
		end
	end
	for _, player in Players:GetPlayers() do
		for _, id in PARTS do
			PlayerData.remove(player, id, 1)
		end
		player:SetAttribute("Stage", "")
		PlayerData.forgetProgress(player)
	end
	placeParts()
	broadcast(nil, true)
end

-- A winner who plays again should not land in the world they have just been rescued from.
function Objective.newRun()
	if Objective.finished and #living() == 0 then
		resetRound()
	end
end

local function useRadio(player: Player)
	if Objective.phase == "ready" then
		launchSiege()
		return
	elseif Objective.phase ~= "parts" then
		return
	end
	local placed = false
	for _, id in PARTS do
		if not installed[id] and PlayerData.remove(player, id, 1) then
			installed[id] = true
			placed = true
			for _, other in Players:GetPlayers() do
				PlayerData.notify(other, Items[id].name .. " no lugar", "quest")
			end
		end
	end
	local missing = {}
	for _, id in PARTS do
		if not installed[id] then
			table.insert(missing, Items[id].name)
		end
	end
	if #missing > 0 then
		if not placed then
			PlayerData.notify(player, "Falta: " .. table.concat(missing, ", "), "warn")
		end
		broadcast()
		return
	end
	Objective.phase = "ready"
	if radioPrompt then
		radioPrompt.ActionText = "Ligar transmissor"
	end
	say("ready")
	broadcast()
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
	radioPrompt = prompt
	Survivors.onPlea(function(who)
		for _, mission in Story.Missions do
			if mission.who == who then
				startRescue(mission)
			end
		end
	end)
	placeParts()
	Players.PlayerRemoving:Connect(function(player)
		sent[player], heldBy[player] = nil, nil
	end)

	task.spawn(function()
		local slow = 0
		local empty = 0
		while true do
			local dt = task.wait(0.25)
			slow += dt
			if Objective.phase == "siege" then
				timeLeft -= dt
				-- the tower only holds while somebody defends it
				local defended = false
				for _, each in living() do
					defended = defended or (each.root.Position - radio.Position).Magnitude < 170
				end
				empty = if defended then 0 else empty + dt
				if timeLeft <= 0 then
					startExtraction()
				elseif empty > 4 then
					empty = 0
					failSiege()
				end
			elseif Objective.phase == "extraction" then
				extractionStep(dt)
			end
			if slow >= 0.5 then
				slow = 0
				if Objective.phase == "parts" then
					stepRescue()
					recoverParts()
					stepMissions()
				end
				broadcast()
			end
		end
	end)
end

-- Called once someone escapes; the round stays open so teammates can also board, then restarts.
function Objective.scheduleRestart()
	if Objective.phase ~= "extraction" or Objective.finished then
		return
	end
	Objective.finished = true
	task.delay(O.RestartDelay, function()
		if Objective.finished then
			resetRound()
		end
	end)
end

return Objective
