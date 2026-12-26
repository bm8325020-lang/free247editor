--!nocheck
-- Base de auto-farm (Luau, client-side) para executor Delta.
-- Todos os valores específicos do jogo em CONFIG estão nil/vazios até serem medidos
-- (RemoteSpy + Dex). Sem eles, as partes dependentes ficam bloqueadas e o status diz o motivo.

local ENV = (getgenv and getgenv()) or _G
if ENV.FarmBase and ENV.FarmBase.Stop then
	ENV.FarmBase.Stop()
end

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer

local CONFIG = {
	-- Comportamento (valores não calibrados)
	AllowedPlaceIds = {},              -- preencha com print(game.PlaceId) em cada Sea; vazio = só avisa
	MaxTweenSpeed = 250,               -- studs/s
	HoverOffset = Vector3.new(0, 7, 0),
	AttackDelay = { 0.18, 0.35 },      -- intervalo aleatório entre ataques (s)
	LoopDelay = { 0.25, 0.5 },
	RemoteMinInterval = 1.5,           -- mínimo entre chamadas de remote (s)
	PauseIfPlayerWithin = 150,         -- pausa se outro jogador chegar perto; 0 desliga
	MaxTargetDistance = 3000,
	MaxEnemiesScanned = 500,
	WeaponName = nil,                  -- nil = primeiro Tool disponível
	TargetName = nil,                  -- modo sem quest: nome do inimigo; nil = mais próximo

	-- Dados do jogo: DESCONHECIDOS até medir
	EnemyFolderPath = nil,             -- { "Workspace", "<pasta dos NPCs>" }
	QuestRemotePath = nil,             -- { "ReplicatedStorage", "<pasta>", "<remote>" }
	LevelPath = nil,                   -- { "LocalPlayer", "<pasta>", "<ValueObject do nível>" }
	Quests = {},                       -- { { MinLevel = n, EnemyName = "...", Args = { ... }, GiverPosition = Vector3 }, ... }
	IsQuestActive = nil,               -- function(): boolean  (ex.: checar um Frame no PlayerGui)
}

-- Config externa para uso via loadstring: getgenv().FarmBaseConfig = { ... } antes de carregar.
local CONFIG_KEYS = {
	AllowedPlaceIds = true, MaxTweenSpeed = true, HoverOffset = true, AttackDelay = true,
	LoopDelay = true, RemoteMinInterval = true, PauseIfPlayerWithin = true, MaxTargetDistance = true,
	MaxEnemiesScanned = true, WeaponName = true, TargetName = true, EnemyFolderPath = true,
	QuestRemotePath = true, LevelPath = true, Quests = true, IsQuestActive = true,
}
if type(ENV.FarmBaseConfig) == "table" then
	for key, value in pairs(ENV.FarmBaseConfig) do
		if CONFIG_KEYS[key] then
			CONFIG[key] = value
		else
			warn("[FarmBase] chave de config desconhecida ignorada: " .. tostring(key))
		end
	end
end

local State = {
	Running = false,
	Alive = true,
	Status = "parado",
	Connections = {},
	ActiveTween = nil,
	LastRemote = 0,
	CurrentQuest = nil,
	Gui = nil,
}

local function setStatus(text)
	if State.Status ~= text then
		State.Status = text
		if State.Gui and State.Gui.Label then
			State.Gui.Label.Text = text
		end
	end
end

local function randBetween(range)
	return range[1] + math.random() * (range[2] - range[1])
end

local function connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(State.Connections, c)
	return c
end

-- Resolve { "Workspace", "A", "B" } / { "LocalPlayer", ... } / { "ReplicatedStorage", ... }
local function resolvePath(parts)
	if type(parts) ~= "table" or #parts == 0 then
		return nil
	end
	local node
	if parts[1] == "LocalPlayer" then
		node = LocalPlayer
	else
		local ok, svc = pcall(game.GetService, game, parts[1])
		node = ok and svc or nil
	end
	for i = 2, #parts do
		if not node then
			return nil
		end
		node = node:FindFirstChild(parts[i])
	end
	return node
end

local function getCharacterParts()
	local char = LocalPlayer.Character
	if not char then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return nil
	end
	return char, root, hum
end

local function isFiniteVector(v)
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z
		and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end

local function cancelTween()
	if State.ActiveTween then
		State.ActiveTween:Cancel()
		State.ActiveTween = nil
	end
end

-- Movimento com velocidade limitada (sem teleporte instantâneo). Retorna true se chegou.
local function moveTo(targetCFrame)
	local char, root = getCharacterParts()
	if not char or not isFiniteVector(targetCFrame.Position) then
		return false
	end
	local distance = (root.Position - targetCFrame.Position).Magnitude
	if distance < 3 then
		root.CFrame = targetCFrame
		return true
	end
	cancelTween()
	local tween = TweenService:Create(root, TweenInfo.new(distance / CONFIG.MaxTweenSpeed, Enum.EasingStyle.Linear), { CFrame = targetCFrame })
	State.ActiveTween = tween
	tween:Play()
	while tween.PlaybackState == Enum.PlaybackState.Playing do
		if not State.Running or LocalPlayer.Character ~= char or not getCharacterParts() then
			tween:Cancel()
			State.ActiveTween = nil
			return false
		end
		task.wait(0.05)
	end
	State.ActiveTween = nil
	return tween.PlaybackState == Enum.PlaybackState.Completed
end

local function otherPlayerNearby()
	if CONFIG.PauseIfPlayerWithin <= 0 then
		return false
	end
	local _, root = getCharacterParts()
	if not root then
		return false
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local r = plr.Character:FindFirstChild("HumanoidRootPart")
			if r and (r.Position - root.Position).Magnitude < CONFIG.PauseIfPlayerWithin then
				return true
			end
		end
	end
	return false
end

-- Procura no Workspace a pasta com mais Models que têm Humanoid + HumanoidRootPart
-- e não são personagens de jogadores. Mostra os candidatos no console (F9) para conferência.
local lastAutoDetect = 0
local function autoDetectEnemyFolder()
	if os.clock() - lastAutoDetect < 5 then
		return nil
	end
	lastAutoDetect = os.clock()
	local playerChars = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			playerChars[p.Character] = true
		end
	end
	local candidates = {}
	for _, child in ipairs(game:GetService("Workspace"):GetChildren()) do
		if child:IsA("Folder") or child:IsA("Model") then
			local count, names = 0, {}
			for i, m in ipairs(child:GetChildren()) do
				if i > 400 then
					break
				end
				if m:IsA("Model") and not playerChars[m] and m:FindFirstChildOfClass("Humanoid") and m:FindFirstChild("HumanoidRootPart") then
					count += 1
					names[m.Name] = true
				end
			end
			if count >= 3 then
				table.insert(candidates, { Folder = child, Count = count, Names = names })
			end
		end
	end
	table.sort(candidates, function(a, b) return a.Count > b.Count end)
	for i = 1, math.min(3, #candidates) do
		local c = candidates[i]
		local list = {}
		for n in pairs(c.Names) do
			table.insert(list, n)
		end
		print(("[FarmBase] candidato %d: Workspace.%s (%d mobs): %s"):format(i, c.Folder.Name, c.Count, table.concat(list, ", ")))
	end
	if candidates[1] then
		return { "Workspace", candidates[1].Folder.Name }
	end
	return nil
end

local function findTarget(enemyName)
	local folder = resolvePath(CONFIG.EnemyFolderPath)
	local _, root = getCharacterParts()
	if not folder or not root then
		return nil
	end
	local best, bestDist = nil, CONFIG.MaxTargetDistance
	for i, model in ipairs(folder:GetChildren()) do
		if i > CONFIG.MaxEnemiesScanned then
			break
		end
		if model:IsA("Model") and (not enemyName or model.Name == enemyName) then
			local hum = model:FindFirstChildOfClass("Humanoid")
			local hrp = model:FindFirstChild("HumanoidRootPart")
			if hum and hrp and hum.Health > 0 and isFiniteVector(hrp.Position) then
				local d = (hrp.Position - root.Position).Magnitude
				if d < bestDist then
					best, bestDist = model, d
				end
			end
		end
	end
	return best
end

local function equipWeapon()
	local char, _, hum = getCharacterParts()
	if not char then
		return nil
	end
	local held = char:FindFirstChildOfClass("Tool")
	if held and (not CONFIG.WeaponName or held.Name == CONFIG.WeaponName) then
		return held
	end
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	if not backpack then
		return nil
	end
	local tool = CONFIG.WeaponName and backpack:FindFirstChild(CONFIG.WeaponName) or backpack:FindFirstChildOfClass("Tool")
	if tool and tool:IsA("Tool") then
		hum:EquipTool(tool)
		return tool
	end
	return nil
end

-- Tool:Activate() é API genérica do Roblox; se o combate do jogo usa outro caminho
-- (remote próprio), substitua aqui depois de ver no RemoteSpy o que um clique envia.
local function attack()
	local tool = equipWeapon()
	if tool then
		tool:Activate()
		return true
	end
	return false
end

local function callRemoteRateLimited(remote, args)
	local wait = CONFIG.RemoteMinInterval - (os.clock() - State.LastRemote)
	if wait > 0 then
		task.wait(wait)
	end
	State.LastRemote = os.clock()
	if remote:IsA("RemoteFunction") then
		return pcall(remote.InvokeServer, remote, table.unpack(args))
	elseif remote:IsA("RemoteEvent") then
		return pcall(remote.FireServer, remote, table.unpack(args))
	end
	return false, "não é RemoteEvent/RemoteFunction"
end

local function getLevel()
	local v = resolvePath(CONFIG.LevelPath)
	if v and v:IsA("ValueBase") and type(v.Value) == "number" and v.Value >= 1 and v.Value < 100000 then
		return v.Value
	end
	return nil
end

local function pickQuest(level)
	local best
	for _, q in ipairs(CONFIG.Quests) do
		if q.MinLevel <= level and (not best or q.MinLevel > best.MinLevel) then
			best = q
		end
	end
	return best
end

local function questModeReady()
	return CONFIG.QuestRemotePath and CONFIG.LevelPath and #CONFIG.Quests > 0
end

-- Retorna o nome do inimigo alvo do ciclo atual, ou nil se a quest não pôde ser preparada.
local function ensureQuest()
	local level = getLevel()
	if not level then
		setStatus("nível ilegível: confira LevelPath")
		return nil
	end
	local quest = pickQuest(level)
	if not quest then
		setStatus("nenhuma quest para nível " .. level)
		return nil
	end
	local active = CONFIG.IsQuestActive and CONFIG.IsQuestActive()
	if quest ~= State.CurrentQuest or (CONFIG.IsQuestActive and not active) then
		local remote = resolvePath(CONFIG.QuestRemotePath)
		if not remote then
			setStatus("remote de quest não encontrado")
			return nil
		end
		if quest.GiverPosition then
			setStatus("indo ao NPC da quest")
			if not moveTo(CFrame.new(quest.GiverPosition)) then
				return nil
			end
		end
		local ok, err = callRemoteRateLimited(remote, quest.Args or {})
		if not ok then
			setStatus("falha ao pegar quest: " .. tostring(err))
			return nil
		end
		State.CurrentQuest = quest
	end
	return quest.EnemyName
end

local function farmStep()
	if not getCharacterParts() then
		setStatus("aguardando personagem")
		return
	end
	if not CONFIG.EnemyFolderPath then
		local detected = autoDetectEnemyFolder()
		if not detected then
			setStatus("procurando pasta de mobs (auto)")
			return
		end
		CONFIG.EnemyFolderPath = detected
		warn("[FarmBase] pasta de mobs detectada: Workspace." .. detected[2] .. " (confira no F9)")
	end
	if otherPlayerNearby() then
		cancelTween()
		setStatus("pausado: jogador por perto")
		return
	end

	local enemyName = CONFIG.TargetName
	if questModeReady() then
		enemyName = ensureQuest()
		if not enemyName then
			return
		end
	end

	local target = findTarget(enemyName)
	if not target then
		setStatus("procurando " .. (enemyName or "inimigo"))
		return
	end

	setStatus("farmando " .. target.Name)
	local hrp = target:FindFirstChild("HumanoidRootPart")
	local hum = target:FindFirstChildOfClass("Humanoid")
	if not hrp or not moveTo(CFrame.new(hrp.Position + CONFIG.HoverOffset, hrp.Position)) then
		return
	end

	local deadline = os.clock() + 30
	while State.Running and hum.Parent and hum.Health > 0 and os.clock() < deadline do
		local _, root = getCharacterParts()
		if not root or otherPlayerNearby() then
			return
		end
		if (root.Position - (hrp.Position + CONFIG.HoverOffset)).Magnitude > 15 then
			root.CFrame = CFrame.new(hrp.Position + CONFIG.HoverOffset, hrp.Position)
		end
		if not attack() then
			setStatus("sem arma equipável")
			return
		end
		task.wait(randBetween(CONFIG.AttackDelay))
	end
end

-- Zera a velocidade enquanto farmando, para o personagem não cair durante tween/hover.
connect(RunService.Heartbeat, function()
	if not State.Running then
		return
	end
	local _, root = getCharacterParts()
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
end)

connect(LocalPlayer.Idled, function()
	VirtualUser:CaptureController()
	VirtualUser:ClickButton2(Vector2.new())
end)

connect(LocalPlayer.CharacterAdded, function()
	cancelTween()
	State.CurrentQuest = nil
end)

local function buildGui()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FB_" .. tostring(math.random(100000, 999999))
	gui.ResetOnSpawn = false
	local parent = (gethui and gethui()) or nil
	if not parent then
		local ok, core = pcall(function() return game:GetService("CoreGui") end)
		parent = ok and core or LocalPlayer:WaitForChild("PlayerGui")
	end
	gui.Parent = parent

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(220, 70)
	frame.Position = UDim2.new(0, 12, 0.35, 0)
	frame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = gui

	local button = Instance.new("TextButton")
	button.Size = UDim2.new(1, -10, 0, 32)
	button.Position = UDim2.fromOffset(5, 5)
	button.BackgroundColor3 = Color3.fromRGB(170, 50, 50)
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 16
	button.Text = "Auto Farm: OFF"
	button.Parent = frame

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -10, 0, 24)
	label.Position = UDim2.fromOffset(5, 40)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(200, 200, 200)
	label.Font = Enum.Font.Gotham
	label.TextSize = 12
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = State.Status
	label.Parent = frame

	connect(button.MouseButton1Click, function()
		State.Running = not State.Running
		button.Text = State.Running and "Auto Farm: ON" or "Auto Farm: OFF"
		button.BackgroundColor3 = State.Running and Color3.fromRGB(50, 150, 70) or Color3.fromRGB(170, 50, 50)
		if not State.Running then
			cancelTween()
			setStatus("parado")
		end
	end)

	State.Gui = { Root = gui, Label = label }
end

local function stop()
	State.Running = false
	State.Alive = false
	cancelTween()
	for _, c in ipairs(State.Connections) do
		c:Disconnect()
	end
	table.clear(State.Connections)
	if State.Gui and State.Gui.Root then
		State.Gui.Root:Destroy()
	end
	State.Gui = nil
	ENV.FarmBase = nil
end

-- Verificação de place
if #CONFIG.AllowedPlaceIds > 0 and not table.find(CONFIG.AllowedPlaceIds, game.PlaceId) then
	warn("[FarmBase] PlaceId " .. game.PlaceId .. " não está em AllowedPlaceIds; abortando.")
	return
elseif #CONFIG.AllowedPlaceIds == 0 then
	warn("[FarmBase] AllowedPlaceIds vazio. PlaceId atual: " .. game.PlaceId)
end

buildGui()
ENV.FarmBase = { Stop = stop, Config = CONFIG, State = State }

task.spawn(function()
	while State.Alive do
		if State.Running then
			local ok, err = pcall(farmStep)
			if not ok then
				setStatus("erro: " .. tostring(err))
			end
		end
		task.wait(randBetween(CONFIG.LoopDelay))
	end
end)

print("[FarmBase] carregado. Pare com getgenv().FarmBase.Stop()")
