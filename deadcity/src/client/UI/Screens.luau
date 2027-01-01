--!strict
-- Full-screen states: main menu, how to play, death and escape.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Net = require(ReplicatedStorage.Shared.Net)
local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local Theme = require(script.Parent.Theme)

local Screens = {}
local player = Players.LocalPlayer
local new = Theme.new

local HELP = {
	{ "Objetivo", "Chegue ao acampamento, resgate três sobreviventes, traga as peças da torre, aguente o cerco e embarque no helicóptero." },
	{ "Silêncio", "Correr, atirar e arrombar atrai zumbis. Agachado, você quase não faz barulho. Golpes pelas costas dão o dobro de dano." },
	{ "Sucata", "Zumbis e buscas dão sucata. No acampamento ela vira arma, munição, curativo e reforço." },
	{ "Corpo", "Comida e água acima da metade recuperam vida. Se cair, você volta ao acampamento com a missão intacta." },
}
local KEYS = {
	{ "WASD", "andar" }, { "Shift", "correr" }, { "C", "agachar" }, { "Mouse", "atacar / mirar" }, { "Q", "empurrar" }, { "R", "recarregar" },
	{ "E", "interagir" }, { "Tab", "mochila" }, { "1–5", "armas" }, { "H", "curar" }, { "F", "lanterna" },
}

function Screens.start()
	local gui = Theme.screen("Screens", 10)
	Theme.scale(gui, 0.44)
	local shade = new("Frame", { Size = UDim2.fromScale(3, 3), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.25 }, gui)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.12, 0.25), NumberSequenceKeypoint.new(0.3, 1), NumberSequenceKeypoint.new(1, 1) }) }, shade)
	local black = new("Frame", { Size = UDim2.fromScale(3, 3), BackgroundColor3 = Color3.new(), BackgroundTransparency = 0, ZIndex = 50 }, gui)
	local function fade(to: number, duration: number)
		TweenService:Create(black, TweenInfo.new(duration), { BackgroundTransparency = to }):Play()
	end

	-- menu
	local menu = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	new("TextLabel", { Text = "ÚLTIMO SINAL", Position = UDim2.new(0, 90, 0.5, -210), Size = UDim2.fromOffset(700, 100), TextXAlignment = Enum.TextXAlignment.Left, FontFace = Theme.Display, TextSize = 96 }, menu)
	new("TextLabel", { Text = "A cidade caiu há 41 dias. Uma frequência ainda responde.", Position = UDim2.new(0, 94, 0.5, -100), Size = UDim2.fromOffset(620, 28), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 20, TextColor3 = Theme.Muted }, menu)
	local play = Theme.button("JOGAR", { Position = UDim2.new(0, 94, 0.5, -30), Size = UDim2.fromOffset(300, 66), TextSize = 32 }, menu, true)
	local help = Theme.button("COMO JOGAR", { Position = UDim2.new(0, 94, 0.5, 48), Size = UDim2.fromOffset(300, 54) }, menu)
	local record = new("TextLabel", { Text = "", Position = UDim2.new(0, 94, 0.5, 122), Size = UDim2.fromOffset(500, 24), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 16, TextColor3 = Theme.Muted }, menu)

	-- help
	local helpPanel = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1000, 600), BackgroundTransparency = 0.05, Visible = false, ZIndex = 5 }, gui)
	Theme.round(helpPanel, 6)
	new("TextLabel", { Text = "COMO SOBREVIVER", Position = UDim2.fromOffset(40, 28), Size = UDim2.fromOffset(500, 44), TextXAlignment = Enum.TextXAlignment.Left, FontFace = Theme.Display, TextSize = 36 }, helpPanel)
	for index, entry in HELP do
		new("TextLabel", { Text = entry[1], Position = UDim2.fromOffset(40, 0 + 96 * index), Size = UDim2.fromOffset(500, 26), TextXAlignment = Enum.TextXAlignment.Left, FontFace = Theme.Display, TextSize = 22, TextColor3 = Theme.Amber }, helpPanel)
		new("TextLabel", { Text = entry[2], Position = UDim2.fromOffset(40, 28 + 96 * index), Size = UDim2.fromOffset(540, 60), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, TextSize = 16 }, helpPanel)
	end
	for index, entry in KEYS do
		local y = 64 + 40 * index
		local key = new("TextLabel", { Text = entry[1], Position = UDim2.fromOffset(650, y), Size = UDim2.fromOffset(92, 30), BackgroundTransparency = 0, BackgroundColor3 = Theme.Ink, TextSize = 15 }, helpPanel)
		Theme.round(key, 4)
		new("TextLabel", { Text = entry[2], Position = UDim2.fromOffset(758, y), Size = UDim2.fromOffset(210, 30), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 16, TextColor3 = Theme.Muted }, helpPanel)
	end
	local back = Theme.button("VOLTAR", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 40, 1, -24), Size = UDim2.fromOffset(200, 48) }, helpPanel)

	-- end of run (death or escape)
	local ending = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, gui)
	new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(3, 3), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.38, ZIndex = 0 }, ending)
	local headline = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, -210), Size = UDim2.fromOffset(900, 110), FontFace = Theme.Display, TextSize = 92, Text = "" }, ending)
	Theme.shadow(headline)
	local line = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, -96), Size = UDim2.fromOffset(900, 30), TextSize = 21, TextColor3 = Theme.Text, Text = "" }, ending)
	Theme.shadow(line)
	local stats = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, -44), Size = UDim2.fromOffset(900, 30), TextSize = 19, TextColor3 = Theme.Muted, Text = "" }, ending)
	Theme.shadow(stats)
	local again = Theme.button("JOGAR DE NOVO", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 20), Size = UDim2.fromOffset(300, 62), TextSize = 28 }, ending, true)
	local toMenu = Theme.button("MENU", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 94), Size = UDim2.fromOffset(300, 50) }, ending)

	local function updateRecord()
		local best = (player:GetAttribute("BestTime") :: number?) or 0
		local escapes = (player:GetAttribute("Escapes") :: number?) or 0
		record.Text = if best > 0 then `Maior sobrevivência {Theme.clock(best)}   ·   Resgates {escapes}` else ""
	end
	player:GetAttributeChangedSignal("BestTime"):Connect(updateRecord)
	updateRecord()

	local function showMenu()
		State.data.dead = false
		State.set("playing", false)
		shade.Visible, menu.Visible, ending.Visible, helpPanel.Visible = true, true, false, false
	end

	local starting = false
	local function begin()
		if starting then
			return
		end
		starting = true
		fade(0, 0.35)
		task.wait(0.4)
		local previous = player.Character
		local body = previous and previous:FindFirstChildOfClass("Humanoid")
		if body and body.Health > 0 then
			previous = nil -- already alive: nothing new will come, use this one
		end
		Net.get("Spawn"):FireServer()
		local deadline, asked = os.clock() + 20, os.clock()
		local function ready(): boolean
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			return character ~= nil and character ~= previous and humanoid ~= nil and humanoid.Health > 0 and humanoid.RootPart ~= nil
		end
		while not ready() and os.clock() < deadline do
			task.wait(0.05)
			if os.clock() - asked > 4 then
				asked = os.clock()
				Net.get("Spawn"):FireServer() -- the request or the answer got lost: ask again
			end
		end
		starting = false
		if not ready() then
			warn("Screens: character did not spawn in time")
			showMenu()
			fade(1, 0.5)
			return
		end
		State.data.dead = false
		shade.Visible, menu.Visible, ending.Visible, helpPanel.Visible = false, false, false, false
		State.set("playing", true)
		task.wait(0.35)
		fade(1, 1.1)
	end
	local function finish(title: string, color: Color3, text: string, result: any)
		State.set("playing", false)
		shade.Visible, menu.Visible = false, false
		headline.Text, headline.TextColor3, line.Text = title, color, text
		stats.Text = `Campanha {Theme.clock(result.seconds)}     Zumbis mortos {result.kills}     Recorde {Theme.clock(result.best)}`
		ending.Visible = true
	end

	-- nobody stays on the ground: the way back opens by itself
	local fallenAt = 0
	local function died(result: any)
		if State.data.dead and ending.Visible then
			return
		end
		State.data.dead = true
		again.Text = if result.camp then "VOLTAR AO ABRIGO" else "TENTAR DE NOVO"
		finish("VOCÊ CAIU", Theme.Red, if result.camp then `A missão continua. Sua mochila ficou onde você caiu{if (result.lost or 0) > 0 then ` e {result.lost} de sucata se perdeu` else ""}.` else "A casa não aguentou. Tente outra vez.", result)
		fallenAt += 1
		local id = fallenAt
		local label = again.Text
		task.spawn(function()
			for left = 8, 1, -1 do
				if id ~= fallenAt or not ending.Visible or not State.data.dead then
					return
				end
				again.Text = `{label} ({left})`
				task.wait(1)
			end
			if id == fallenAt and ending.Visible and State.data.dead then
				begin()
			end
		end)
	end
	task.spawn(function()
		local down = 0
		while true do
			task.wait(0.25)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local alive = humanoid ~= nil and humanoid.Health > 0 and (character :: Model).Parent ~= nil
			down = if State.data.playing and not alive then down + 0.25 else 0
			if down >= 1.5 then
				down = 0
				died({ seconds = 0, kills = player:GetAttribute("Kills") or 0, best = player:GetAttribute("BestTime") or 0, camp = player:GetAttribute("Stage") == "main" })
			end
		end
	end)

	play.Activated:Connect(begin)
	again.Activated:Connect(begin)
	toMenu.Activated:Connect(showMenu)
	help.Activated:Connect(function()
		helpPanel.Visible, menu.Visible = true, false
	end)
	back.Activated:Connect(function()
		helpPanel.Visible, menu.Visible = false, true
	end)
	Net.get("Death").OnClientEvent:Connect(died)
	Net.get("Victory").OnClientEvent:Connect(function(result)
		fade(0, 0.5)
		task.wait(0.6)
		again.Text = "NOVA CAMPANHA"
		finish("RESGATADO", Theme.Green, `O sinal foi ouvido. Você saiu vivo da cidade, com {result.deaths or 0} queda(s).`, result)
		fade(1, 1.4)
	end)
	task.delay(0.6, fade, 1, 1.6)
end

return Screens
