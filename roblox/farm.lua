--!nocheck
-- FarmBase: auto-farm (Luau, client-side) para executor Delta.
-- Valores específicos do jogo não são inventados: a pasta de mobs é detectada em runtime,
-- a quest é gravada pelo botão "Gravar quest" (ou passada em QuestCall pelo loader).

local ENV = (getgenv and getgenv()) or _G
if ENV.FarmBase and ENV.FarmBase.Stop then
	ENV.FarmBase.Stop()
end

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local okVim, VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end)
if not okVim then
	VirtualInputManager = nil
end

local LocalPlayer = Players.LocalPlayer

local CONFIG = {
	-- Comportamento (valores não calibrados)
	AllowedPlaceIds = {},              -- vazio = só avisa o PlaceId no console
	TweenSpeeds = { 150, 200, 250, 300 }, -- studs/s, o botão "Velocidade" alterna entre eles
	HoverHeights = { 3, 5, 7, 10, 15 },   -- studs acima do mob, o botão "Altura" alterna
	AttackDelay = { 0.18, 0.35 },
	LoopDelay = { 0.25, 0.5 },
	RemoteMinInterval = 1.5,
	PauseIfPlayerWithin = 150,
	MaxTargetDistance = 3000,
	MaxEnemiesScanned = 500,
	MaxTargetSeconds = 30,
	WeaponName = nil,
	TargetName = nil,
	EnemyFolderPath = nil,             -- nil = detecção automática
	-- Habilidades: teclas enviadas com VirtualInputManager. Teclas padrão = Z/X/C/V; confirme no seu jogo.
	SkillKeys = { "Z", "X", "C", "V" },
	SkillInterval = { 2.5, 4.0 },
	-- Fuga com vida baixa
	LowHealthPercent = 30,
	RecoverHealthPercent = 80,
	RetreatHeight = 200,
	-- Quest
	QuestCall = nil,                   -- { RemotePath = {...}, Args = {...}, Position = Vector3 } (o "Gravar quest" imprime isso)
	QuestRefreshKills = 5,             -- pega a quest de novo a cada N kills (não calibrado: ajuste ao tamanho da quest)
	RecordSeconds = 15,
}

local CONFIG_KEYS = {}
for k in pairs(CONFIG) do
	CONFIG_KEYS[k] = true
end
for _, k in ipairs({ "WeaponName", "TargetName", "EnemyFolderPath", "QuestCall" }) do
	CONFIG_KEYS[k] = true -- chaves com valor nil não aparecem no pairs acima
end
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
	Kills = 0,
	KillsSinceQuest = 0,
	QuestAccepted = false,
	RecordedQuest = nil,
	TargetName = CONFIG.TargetName,
	WeaponName = CONFIG.WeaponName,
	TweenSpeed = CONFIG.TweenSpeeds[3] or CONFIG.TweenSpeeds[1],
	HoverHeight = CONFIG.HoverHeights[3] or CONFIG.HoverHeights[1],
	LastSkill = 0,
	SkillIndex = 0,
	Options = {
		UseSkills = false,
		Retreat = true,
		PauseNearPlayers = true,
		AutoQuest = false,
	},
	Gui = nil,
}

-- Estado do gravador sobrevive a reexecuções: o hook de __namecall é instalado uma vez só.
ENV.FarmBaseRecorder = ENV.FarmBaseRecorder or { Recording = false, Log = {}, Installed = false }
local Recorder = ENV.FarmBaseRecorder

local function setStatus(text)
	State.Status = text
	if State.Gui then
		State.Gui.Status.Text = text
	end
end

local function refreshKills()
	if State.Gui then
		State.Gui.Title.Text = ("FarmBase  |  kills: %d"):format(State.Kills)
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

-- Caminho { "<ClassName do serviço>", "filho", ... } compatível com resolvePath.
local function pathOf(instance)
	local parts = {}
	local node = instance
	while node and node.Parent ~= game do
		table.insert(parts, 1, node.Name)
		node = node.Parent
	end
	if not node then
		return nil
	end
	table.insert(parts, 1, node.ClassName)
	return parts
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

local function healthPercent(hum)
	if hum.MaxHealth <= 0 then
		return 100
	end
	return hum.Health / hum.MaxHealth * 100
end

local function cancelTween()
	if State.ActiveTween then
		State.ActiveTween:Cancel()
		State.ActiveTween = nil
	end
end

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
	local tween = TweenService:Create(root, TweenInfo.new(distance / State.TweenSpeed, Enum.EasingStyle.Linear), { CFrame = targetCFrame })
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
	if not State.Options.PauseNearPlayers or CONFIG.PauseIfPlayerWithin <= 0 then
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

-- ===== Mobs =====

local function isMob(model, playerChars)
	return model:IsA("Model") and not playerChars[model]
		and model:FindFirstChildOfClass("Humanoid") ~= nil
		and model:FindFirstChild("HumanoidRootPart") ~= nil
end

local function playerCharacterSet()
	local set = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			set[p.Character] = true
		end
	end
	return set
end

local lastAutoDetect = 0
local function autoDetectEnemyFolder()
	if os.clock() - lastAutoDetect < 5 then
		return nil
	end
	lastAutoDetect = os.clock()
	local playerChars = playerCharacterSet()
	local candidates = {}
	for _, child in ipairs(game:GetService("Workspace"):GetChildren()) do
		if child:IsA("Folder") or child:IsA("Model") then
			local count, names = 0, {}
			for i, m in ipairs(child:GetChildren()) do
				if i > 400 then
					break
				end
				if isMob(m, playerChars) then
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

local function getEnemyFolder()
	if not CONFIG.EnemyFolderPath then
		local detected = autoDetectEnemyFolder()
		if not detected then
			return nil
		end
		CONFIG.EnemyFolderPath = detected
		warn("[FarmBase] pasta de mobs detectada: Workspace." .. detected[2] .. " (confira no F9)")
	end
	return resolvePath(CONFIG.EnemyFolderPath)
end

local function mobNames()
	local folder = getEnemyFolder()
	local names, seen = {}, {}
	if not folder then
		return names
	end
	local playerChars = playerCharacterSet()
	for i, m in ipairs(folder:GetChildren()) do
		if i > CONFIG.MaxEnemiesScanned then
			break
		end
		if isMob(m, playerChars) and not seen[m.Name] then
			seen[m.Name] = true
			table.insert(names, m.Name)
		end
	end
	table.sort(names)
	return names
end

local function findTarget(enemyName)
	local folder = getEnemyFolder()
	local _, root = getCharacterParts()
	if not folder or not root then
		return nil
	end
	local playerChars = playerCharacterSet()
	local best, bestDist = nil, CONFIG.MaxTargetDistance
	for i, model in ipairs(folder:GetChildren()) do
		if i > CONFIG.MaxEnemiesScanned then
			break
		end
		if (not enemyName or model.Name == enemyName) and isMob(model, playerChars) then
			local hum = model:FindFirstChildOfClass("Humanoid")
			local hrp = model:FindFirstChild("HumanoidRootPart")
			if hum.Health > 0 and isFiniteVector(hrp.Position) then
				local d = (hrp.Position - root.Position).Magnitude
				if d < bestDist then
					best, bestDist = model, d
				end
			end
		end
	end
	return best
end

-- ===== Combate =====

local function allTools()
	local tools = {}
	local char = LocalPlayer.Character
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	for _, container in ipairs({ char, backpack }) do
		if container then
			for _, t in ipairs(container:GetChildren()) do
				if t:IsA("Tool") then
					table.insert(tools, t)
				end
			end
		end
	end
	return tools
end

local function equipWeapon()
	local char, _, hum = getCharacterParts()
	if not char then
		return nil
	end
	local held = char:FindFirstChildOfClass("Tool")
	if held and (not State.WeaponName or held.Name == State.WeaponName) then
		return held
	end
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	if not backpack then
		return nil
	end
	local tool = State.WeaponName and backpack:FindFirstChild(State.WeaponName) or backpack:FindFirstChildOfClass("Tool")
	if tool and tool:IsA("Tool") then
		hum:EquipTool(tool)
		return tool
	end
	return nil
end

-- Tool:Activate() é a API genérica do Roblox; se o jogo registra golpes por outro remote,
-- troque aqui pelo que o RemoteSpy mostrar num ataque manual.
local function attack()
	local tool = equipWeapon()
	if tool then
		tool:Activate()
		return true
	end
	return false
end

local function useSkill()
	if not State.Options.UseSkills or not VirtualInputManager or #CONFIG.SkillKeys == 0 then
		return
	end
	if os.clock() - State.LastSkill < randBetween(CONFIG.SkillInterval) then
		return
	end
	State.LastSkill = os.clock()
	State.SkillIndex = State.SkillIndex % #CONFIG.SkillKeys + 1
	local key = Enum.KeyCode[CONFIG.SkillKeys[State.SkillIndex]]
	pcall(function()
		VirtualInputManager:SendKeyEvent(true, key, false, game)
		task.wait(0.05)
		VirtualInputManager:SendKeyEvent(false, key, false, game)
	end)
end

-- Sobe e espera a vida regenerar. Retorna false se o farm foi desligado ou o personagem morreu.
local function retreatIfLow()
	if not State.Options.Retreat then
		return true
	end
	local _, root, hum = getCharacterParts()
	if not root or healthPercent(hum) >= CONFIG.LowHealthPercent then
		return true
	end
	setStatus("vida baixa: recuando")
	if not moveTo(CFrame.new(root.Position + Vector3.new(0, CONFIG.RetreatHeight, 0))) then
		return false
	end
	while State.Running do
		local _, _, h = getCharacterParts()
		if not h then
			return false
		end
		if healthPercent(h) >= CONFIG.RecoverHealthPercent then
			return true
		end
		setStatus(("recuperando vida: %d%%"):format(healthPercent(h)))
		task.wait(1)
	end
	return false
end

-- ===== Remotes e quest =====

local function callRemoteRateLimited(remote, args)
	local wait = CONFIG.RemoteMinInterval - (os.clock() - State.LastRemote)
	if wait > 0 then
		task.wait(wait)
	end
	State.LastRemote = os.clock()
	local n = args.n or #args
	if remote:IsA("RemoteFunction") then
		return pcall(remote.InvokeServer, remote, table.unpack(args, 1, n))
	elseif remote:IsA("RemoteEvent") then
		return pcall(remote.FireServer, remote, table.unpack(args, 1, n))
	end
	return false, "não é RemoteEvent/RemoteFunction"
end

local function loadQuestFromConfig()
	local qc = CONFIG.QuestCall
	if type(qc) ~= "table" then
		return
	end
	local remote = resolvePath(qc.RemotePath)
	if not remote then
		warn("[FarmBase] QuestCall.RemotePath não encontrado")
		return
	end
	State.RecordedQuest = { Remote = remote, Args = qc.Args or {}, Position = qc.Position }
end

local function ensureQuest()
	local q = State.RecordedQuest
	if State.QuestAccepted and State.KillsSinceQuest < CONFIG.QuestRefreshKills then
		return true
	end
	if not q.Remote.Parent then
		setStatus("remote da quest sumiu: grave de novo")
		return false
	end
	if typeof(q.Position) == "Vector3" then
		setStatus("indo pegar quest")
		if not moveTo(CFrame.new(q.Position)) then
			return false
		end
		task.wait(randBetween({ 0.4, 0.8 }))
	end
	local ok, err = callRemoteRateLimited(q.Remote, q.Args)
	if not ok then
		setStatus("falha ao pegar quest: " .. tostring(err))
		return false
	end
	State.QuestAccepted = true
	State.KillsSinceQuest = 0
	return true
end

local function serialize(v)
	local t = typeof(v)
	if t == "string" then
		return ("%q"):format(v)
	elseif t == "number" or t == "boolean" or t == "nil" then
		return tostring(v)
	elseif t == "Vector3" then
		return ("Vector3.new(%g, %g, %g)"):format(v.X, v.Y, v.Z)
	elseif t == "table" then
		local parts = {}
		for i = 1, #v do
			local s = serialize(v[i])
			if not s then
				return nil
			end
			table.insert(parts, s)
		end
		return "{ " .. table.concat(parts, ", ") .. " }"
	end
	return nil
end

local function installRecorderHook()
	if Recorder.Installed then
		return true
	end
	if not (hookmetamethod and getnamecallmethod) then
		return false
	end
	local wrap = newcclosure or function(f) return f end
	local old
	old = hookmetamethod(game, "__namecall", wrap(function(self, ...)
		if Recorder.Recording and not (checkcaller and checkcaller()) then
			local method = getnamecallmethod()
			if (method == "InvokeServer" or method == "FireServer") and typeof(self) == "Instance" and #Recorder.Log < 500 then
				table.insert(Recorder.Log, { Remote = self, Args = table.pack(...) })
			end
		end
		return old(self, ...)
	end))
	Recorder.Installed = true
	return true
end

-- Grava as chamadas de remote durante RecordSeconds. Escolhe a última chamada de um remote
-- que disparou uma única vez na janela (remotes periódicos são ruído).
local function recordQuest()
	if Recorder.Recording then
		return
	end
	if not installRecorderHook() then
		setStatus("executor sem hookmetamethod: use RemoteSpy")
		return
	end
	State.Running = false
	if State.Gui then
		State.Gui.SetFarm(false)
	end
	table.clear(Recorder.Log)
	Recorder.Recording = true
	for s = CONFIG.RecordSeconds, 1, -1 do
		if not State.Alive then
			Recorder.Recording = false
			return
		end
		setStatus(("GRAVANDO %ds: fale com o NPC e aceite a quest"):format(s))
		task.wait(1)
	end
	Recorder.Recording = false

	local counts = {}
	for _, e in ipairs(Recorder.Log) do
		counts[e.Remote] = (counts[e.Remote] or 0) + 1
	end
	print(("[FarmBase] %d chamadas gravadas:"):format(#Recorder.Log))
	for remote, n in pairs(counts) do
		print(("  %s  x%d"):format(remote:GetFullName(), n))
	end
	local pick
	for i = #Recorder.Log, 1, -1 do
		if counts[Recorder.Log[i].Remote] == 1 then
			pick = Recorder.Log[i]
			break
		end
	end
	if not pick then
		setStatus("nenhuma chamada única gravada: tente de novo")
		return
	end

	local _, root = getCharacterParts()
	State.RecordedQuest = { Remote = pick.Remote, Args = pick.Args, Position = root and root.Position or nil }
	State.QuestAccepted = true
	State.KillsSinceQuest = 0

	local argParts = {}
	local serializable = true
	for i = 1, pick.Args.n do
		local s = serialize(pick.Args[i])
		if not s then
			serializable = false
			break
		end
		table.insert(argParts, s)
	end
	local path = pathOf(pick.Remote)
	if serializable and path then
		local pathParts = {}
		for _, p in ipairs(path) do
			table.insert(pathParts, ("%q"):format(p))
		end
		local snippet = ("QuestCall = { RemotePath = { %s }, Args = { %s }, Position = %s },"):format(
			table.concat(pathParts, ", "), table.concat(argParts, ", "),
			State.RecordedQuest.Position and serialize(State.RecordedQuest.Position) or "nil")
		print("[FarmBase] cole no FarmBaseConfig do loader para não gravar de novo:\n" .. snippet)
		if setclipboard then
			pcall(setclipboard, snippet)
		end
	end
	setStatus("quest gravada: " .. pick.Remote.Name .. " (confira no F9)")
end

-- ===== Server hop =====

local function serverHop()
	setStatus("procurando outro servidor")
	local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId)
	local ok, body = pcall(game.HttpGet, game, url)
	if not ok or type(body) ~= "string" then
		setStatus("server hop: HttpGet falhou")
		return
	end
	local okJson, data = pcall(HttpService.JSONDecode, HttpService, body)
	if not okJson or type(data) ~= "table" or type(data.data) ~= "table" then
		setStatus("server hop: resposta inválida")
		return
	end
	local candidates = {}
	for _, s in ipairs(data.data) do
		if type(s) == "table" and type(s.id) == "string" and s.id ~= game.JobId
			and type(s.playing) == "number" and type(s.maxPlayers) == "number" and s.playing < s.maxPlayers - 1 then
			table.insert(candidates, s)
		end
	end
	if #candidates == 0 then
		setStatus("server hop: nenhum servidor livre")
		return
	end
	local target = candidates[math.random(1, #candidates)]
	setStatus(("indo para servidor com %d jogadores"):format(target.playing))
	local okTp, err = pcall(TeleportService.TeleportToPlaceInstance, TeleportService, game.PlaceId, target.id, LocalPlayer)
	if not okTp then
		setStatus("server hop falhou: " .. tostring(err))
	end
end

-- ===== Loop de farm =====

local function farmStep()
	if not getCharacterParts() then
		setStatus("aguardando personagem")
		return
	end
	if not getEnemyFolder() then
		setStatus("procurando pasta de mobs (auto)")
		return
	end
	if otherPlayerNearby() then
		cancelTween()
		setStatus("pausado: jogador por perto")
		return
	end
	if not retreatIfLow() then
		return
	end
	if State.Options.AutoQuest then
		if not State.RecordedQuest then
			setStatus("Auto Quest ligado sem quest gravada")
			return
		end
		if not ensureQuest() then
			return
		end
	end

	local target = findTarget(State.TargetName)
	if not target then
		setStatus("procurando " .. (State.TargetName or "inimigo"))
		return
	end

	setStatus("farmando " .. target.Name)
	local hrp = target:FindFirstChild("HumanoidRootPart")
	local hum = target:FindFirstChildOfClass("Humanoid")
	local function hoverCFrame()
		return CFrame.new(hrp.Position + Vector3.new(0, State.HoverHeight, 0), hrp.Position)
	end
	if not hrp or not moveTo(hoverCFrame()) then
		return
	end

	local deadline = os.clock() + CONFIG.MaxTargetSeconds
	while State.Running and hum.Parent and hum.Health > 0 and os.clock() < deadline do
		local _, root, myHum = getCharacterParts()
		if not root or otherPlayerNearby() then
			return
		end
		if State.Options.Retreat and healthPercent(myHum) < CONFIG.LowHealthPercent then
			return -- o próximo farmStep recua
		end
		if (root.Position - hoverCFrame().Position).Magnitude > 15 then
			root.CFrame = hoverCFrame()
		end
		if not attack() then
			setStatus("sem arma equipável")
			return
		end
		useSkill()
		task.wait(randBetween(CONFIG.AttackDelay))
	end
	if hum.Health <= 0 then
		State.Kills += 1
		State.KillsSinceQuest += 1
		refreshKills()
	end
end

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
end)

-- ===== Interface =====

local function cycle(list, current)
	for i, v in ipairs(list) do
		if v == current then
			return list[i % #list + 1]
		end
	end
	return list[1]
end

local stop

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
	frame.Size = UDim2.fromOffset(240, 100)
	frame.Position = UDim2.new(0, 12, 0.2, 0)
	frame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = gui

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 5)
	padding.PaddingBottom = UDim.new(0, 5)
	padding.PaddingLeft = UDim.new(0, 5)
	padding.PaddingRight = UDim.new(0, 5)
	padding.Parent = frame

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	local order = 0
	local function label(text, size, color)
		order += 1
		local l = Instance.new("TextLabel")
		l.LayoutOrder = order
		l.Size = UDim2.new(1, 0, 0, size)
		l.BackgroundTransparency = 1
		l.TextColor3 = color
		l.Font = Enum.Font.Gotham
		l.TextSize = 12
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextTruncate = Enum.TextTruncate.AtEnd
		l.Text = text
		l.Parent = frame
		return l
	end

	local function button(text, onClick)
		order += 1
		local b = Instance.new("TextButton")
		b.LayoutOrder = order
		b.Size = UDim2.new(1, 0, 0, 28)
		b.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
		b.BorderSizePixel = 0
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 13
		b.Text = text
		b.Parent = frame
		connect(b.MouseButton1Click, function()
			onClick(b)
		end)
		return b
	end

	local function toggleText(name, on)
		return name .. ": " .. (on and "ON" or "OFF")
	end

	local function paintToggle(b, on)
		b.BackgroundColor3 = on and Color3.fromRGB(50, 150, 70) or Color3.fromRGB(45, 45, 55)
	end

	local title = label("FarmBase  |  kills: 0", 18, Color3.new(1, 1, 1))
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	local status = label(State.Status, 16, Color3.fromRGB(200, 200, 200))

	local farmButton
	local function setFarm(on)
		State.Running = on
		farmButton.Text = toggleText("Auto Farm", on)
		paintToggle(farmButton, on)
		if not on then
			cancelTween()
			setStatus("parado")
		end
	end
	farmButton = button(toggleText("Auto Farm", false), function()
		setFarm(not State.Running)
	end)

	button("Alvo: " .. (State.TargetName or "mais próximo"), function(b)
		local names = mobNames()
		table.insert(names, 1, false) -- false = mais próximo
		local nextName = cycle(names, State.TargetName or false)
		State.TargetName = nextName or nil
		b.Text = "Alvo: " .. (State.TargetName or "mais próximo")
	end)

	button("Arma: " .. (State.WeaponName or "automática"), function(b)
		local names, seen = { false }, {}
		for _, t in ipairs(allTools()) do
			if not seen[t.Name] then
				seen[t.Name] = true
				table.insert(names, t.Name)
			end
		end
		local nextName = cycle(names, State.WeaponName or false)
		State.WeaponName = nextName or nil
		b.Text = "Arma: " .. (State.WeaponName or "automática")
	end)

	button("Altura: " .. State.HoverHeight, function(b)
		State.HoverHeight = cycle(CONFIG.HoverHeights, State.HoverHeight)
		b.Text = "Altura: " .. State.HoverHeight
	end)

	button("Velocidade: " .. State.TweenSpeed, function(b)
		State.TweenSpeed = cycle(CONFIG.TweenSpeeds, State.TweenSpeed)
		b.Text = "Velocidade: " .. State.TweenSpeed
	end)

	local function optionToggle(name, key)
		local b = button(toggleText(name, State.Options[key]), function(self)
			State.Options[key] = not State.Options[key]
			self.Text = toggleText(name, State.Options[key])
			paintToggle(self, State.Options[key])
		end)
		paintToggle(b, State.Options[key])
	end
	optionToggle("Habilidades", "UseSkills")
	optionToggle("Fugir com vida baixa", "Retreat")
	optionToggle("Pausar perto de jogador", "PauseNearPlayers")
	optionToggle("Auto Quest", "AutoQuest")

	button("Gravar quest", function()
		task.spawn(recordQuest)
	end)
	button("Trocar de servidor", function()
		task.spawn(serverHop)
	end)
	local closeButton = button("Fechar", function()
		stop()
	end)
	closeButton.BackgroundColor3 = Color3.fromRGB(150, 45, 45)

	local function resize()
		frame.Size = UDim2.fromOffset(240, layout.AbsoluteContentSize.Y + 10)
	end
	connect(layout:GetPropertyChangedSignal("AbsoluteContentSize"), resize)
	resize()

	State.Gui = { Root = gui, Title = title, Status = status, SetFarm = setFarm }
end

stop = function()
	State.Running = false
	State.Alive = false
	Recorder.Recording = false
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

if #CONFIG.AllowedPlaceIds > 0 and not table.find(CONFIG.AllowedPlaceIds, game.PlaceId) then
	warn("[FarmBase] PlaceId " .. game.PlaceId .. " não está em AllowedPlaceIds; abortando.")
	return
elseif #CONFIG.AllowedPlaceIds == 0 then
	warn("[FarmBase] AllowedPlaceIds vazio. PlaceId atual: " .. game.PlaceId)
end

loadQuestFromConfig()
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

print("[FarmBase] carregado. Pare com o botão Fechar ou getgenv().FarmBase.Stop()")
