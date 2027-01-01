--!strict
-- In-game HUD: vitals, ammo, compass, objective, crosshair, threat, notifications and timed actions.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage.Shared
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local Theme = require(script.Parent.Theme)

local Hud = {}
local player = Players.LocalPlayer
local new = Theme.new
local gui: ScreenGui

local TONES = { info = Theme.Text, loot = Theme.Green, warn = Theme.Amber, danger = Theme.Red, quest = Theme.Amber }

local function attribute(name: string, fallback: number): number
	return (player:GetAttribute(name) :: number?) or fallback
end

---------------------------------------------------------------- vitals
type Bar = { fill: Frame, row: Frame, value: TextLabel }
local function bar(parent: Instance, name: string, color: Color3, order: number, big: boolean): Bar
	local row = new("Frame", { Size = UDim2.fromOffset(290, if big then 34 else 20), BackgroundTransparency = 1, LayoutOrder = order }, parent)
	local label = new("TextLabel", {
		Text = name, Size = UDim2.new(0, 62, 1, 0), TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = if big then 20 else 15, FontFace = Theme.Display, TextColor3 = if big then Theme.Text else Theme.Muted,
	}, row)
	Theme.shadow(label)
	local track = new("Frame", {
		Position = UDim2.new(0, 66, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.new(1, -66, 0, if big then 14 else 7),
		BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.35,
	}, row)
	Theme.round(track, 2)
	local fill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color }, track)
	Theme.round(fill, 2)
	local value = new("TextLabel", { Text = "", Size = UDim2.fromScale(1, 1), TextSize = 12, TextColor3 = Theme.Ink, Visible = big }, track)
	return { fill = fill, row = row, value = value }
end

local function setBar(target: Bar, ratio: number, color: Color3, now: number)
	ratio = math.clamp(ratio, 0, 1)
	target.fill.Size = target.fill.Size:Lerp(UDim2.fromScale(ratio, 1), 0.25)
	-- critical values pulse towards red
	target.fill.BackgroundColor3 = if ratio < 0.25 then Theme.Red:Lerp(color, (math.sin(now * 6) + 1) * 0.25) else color
end

---------------------------------------------------------------- notifications
local feed: Frame
function Hud.notify(text: string, tone: string?)
	local color = TONES[tone or "info"] or Theme.Text
	local item = new("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 1, LayoutOrder = math.floor(os.clock() * 100) }, feed)
	Theme.round(item, 3)
	local mark = new("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = color, BackgroundTransparency = 1 }, item)
	local label = new("TextLabel", {
		Text = text, Size = UDim2.new(1, -22, 1, 0), Position = UDim2.fromOffset(14, 0), TextXAlignment = Enum.TextXAlignment.Left,
		TextTransparency = 1, TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd,
	}, item)
	local fast = TweenInfo.new(0.2)
	TweenService:Create(item, fast, { BackgroundTransparency = 0.35 }):Play()
	TweenService:Create(mark, fast, { BackgroundTransparency = 0 }):Play()
	TweenService:Create(label, fast, { TextTransparency = 0 }):Play()
	task.delay(if tone == "danger" or tone == "quest" then 6 else 3.4, function()
		local slow = TweenInfo.new(0.5)
		TweenService:Create(item, slow, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(mark, slow, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(label, slow, { TextTransparency = 1 }):Play()
		task.wait(0.5)
		item:Destroy()
	end)
	local shown = {}
	for _, child in feed:GetChildren() do
		if child:IsA("Frame") then
			table.insert(shown, child)
		end
	end
	if #shown > 6 then
		table.sort(shown, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		shown[1]:Destroy()
	end
end

---------------------------------------------------------------- compass
local COMPASS_SPAN = 110 -- degrees visible
type Mark = { label: TextLabel, angle: number?, position: (() -> Vector3?)?, text: string, rank: number, diff: number, distance: number, shown: number }
local marks: { Mark } = {}
local strip: Frame

local function addMark(text: string, color: Color3, size: number, angle: number?, position: (() -> Vector3?)?)
	local label = new("TextLabel", { Text = text, TextSize = size, TextColor3 = color, FontFace = Theme.Display, Size = UDim2.fromOffset(120, 20), AnchorPoint = Vector2.new(0.5, 0), RichText = true }, strip)
	Theme.shadow(label)
	table.insert(marks, { label = label, angle = angle, position = position, text = text, rank = if color == Theme.Muted and position then 1 else 0, diff = 0, distance = 0, shown = -1 })
end

local function buildCompass(parent: Instance)
	local back = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(560, 56), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.35 }, parent)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.25), NumberSequenceKeypoint.new(0.75, 0.25), NumberSequenceKeypoint.new(1, 1) }) }, back)
	strip = new("Frame", { Name = "Compass", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 20), Size = UDim2.fromOffset(520, 46), BackgroundTransparency = 1, ClipsDescendants = true }, parent)
	new("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.fromOffset(0, 24), BackgroundColor3 = Theme.Text, BackgroundTransparency = 0.6 }, strip)
	new("Frame", { Size = UDim2.fromOffset(2, 9), Position = UDim2.new(0.5, -1, 0, 20), BackgroundColor3 = Theme.Amber }, strip)
	for index, text in { "N", "NE", "L", "SE", "S", "SO", "O", "NO" } do
		addMark(text, if #text == 1 then Theme.Text else Theme.Muted, if #text == 1 then 18 else 13, (index - 1) * 45, nil)
	end
	for _, place in CollectionService:GetTagged("Landmark") do
		if place:IsA("BasePart") then
			addMark(place.Name, Theme.Muted, 14, nil, function()
				return place.Position
			end)
		end
	end
	addMark("OBJETIVO", Theme.Amber, 15, nil, function()
		return State.data.objective.target
	end)
end

-- Places compete for the same line: the objective wins, then whatever is closest. Losers hide instead of overlapping.
local LABEL_GAP = 21 -- degrees taken by one place label
local places: { Mark } = {}
local function updateCompass(camera: Camera)
	local look = camera.CFrame.LookVector
	local heading = math.deg(math.atan2(look.X, -look.Z))
	local origin = camera.CFrame.Position
	table.clear(places)
	for _, mark in marks do
		local angle = mark.angle
		if mark.position then
			local target = mark.position()
			if not target then
				mark.label.Visible = false
				continue
			end
			local delta = target - origin
			mark.distance = Vector2.new(delta.X, delta.Z).Magnitude
			angle = math.deg(math.atan2(delta.X, -delta.Z))
		end
		mark.diff = ((angle :: number) - heading + 180) % 360 - 180
		local visible = math.abs(mark.diff) < COMPASS_SPAN / 2 and (not mark.position or mark.distance > 30)
		if visible and mark.position then
			table.insert(places, mark)
		else
			mark.label.Visible = visible
		end
	end
	table.sort(places, function(a, b)
		return if a.rank ~= b.rank then a.rank < b.rank else a.distance < b.distance
	end)
	for index, mark in places do
		local free = true
		for other = 1, index - 1 do
			if places[other].label.Visible and math.abs(places[other].diff - mark.diff) < LABEL_GAP then
				free = false
				break
			end
		end
		mark.label.Visible = free
		local meters = math.floor(mark.distance * 0.28)
		if free and meters ~= mark.shown then
			mark.shown = meters
			mark.label.Text = `{mark.text} <font transparency="0.35">{meters} m</font>`
		end
	end
	for _, mark in marks do
		if mark.label.Visible then
			mark.label.Position = UDim2.new(0.5 + mark.diff / COMPASS_SPAN, 0, 0, if mark.position then 27 else 1)
			mark.label.TextTransparency = math.clamp((math.abs(mark.diff) / (COMPASS_SPAN / 2) - 0.7) / 0.3, 0, 1)
		end
	end
end

---------------------------------------------------------------- start
function Hud.start()
	gui = Theme.screen("Hud", 2)
	gui.Enabled = false
	Theme.scale(gui, 0.52, 0.68)

	-- damage vignette: four gradient edges
	local pain = Theme.screen("Pain", 1) -- covers the notch and the rounded corners too
	pain.ScreenInsets = Enum.ScreenInsets.None
	local edges = {}
	for index, rotation in { 90, -90, 0, 180 } do
		local vertical = index <= 2
		local edge = new("Frame", {
			Size = if vertical then UDim2.fromScale(2, 0.26) else UDim2.fromScale(0.18, 2), BackgroundColor3 = Color3.fromRGB(120, 18, 14), BackgroundTransparency = 1, ZIndex = 0,
			AnchorPoint = ({ Vector2.new(0, 0), Vector2.new(0, 1), Vector2.new(0, 0), Vector2.new(1, 0) })[index],
			Position = ({ UDim2.new(), UDim2.fromScale(0, 1), UDim2.new(), UDim2.fromScale(1, 0) })[index],
		}, pain)
		new("UIGradient", { Rotation = rotation, Transparency = NumberSequence.new(0, 1) }, edge)
		edges[index] = edge
	end

	local vitals = new("Frame", { Name = "Vitals", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 32, 1, -30), Size = UDim2.fromOffset(290, 158), BackgroundTransparency = 1 }, gui)
	new("UIListLayout", { Padding = UDim.new(0, 2), VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder }, vitals)
	local status = new("TextLabel", { Text = "", Size = UDim2.fromOffset(290, 22), LayoutOrder = 0, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.Alert, FontFace = Theme.Display, TextSize = 18 }, vitals)
	Theme.shadow(status)
	local health = bar(vitals, "VIDA", Theme.Text, 1, true)
	local hunger = bar(vitals, "FOME", Theme.Amber, 2, false)
	local thirst = bar(vitals, "SEDE", Theme.Blue, 3, false)
	local stamina = bar(vitals, "FÔLEGO", Theme.Muted, 4, false)

	-- soft dark panels: the numbers must read on a sunlit pavement too
	local function panel(parent: Frame, left: boolean)
		local back = new("Frame", { Name = "Back", BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 0, AnchorPoint = parent.AnchorPoint, Position = parent.Position + UDim2.fromOffset(if left then -12 else 12, 8), Size = parent.Size + UDim2.fromOffset(24, 12) }, gui)
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, if left then 0 else 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, if left then 1 else 0) }) }, back)
		return back
	end
	local vitalsBack = panel(vitals, true)
	local weaponBox = new("Frame", { Name = "Weapon", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -32, 1, -30), Size = UDim2.fromOffset(260, 80), BackgroundTransparency = 1 }, gui)
	local ammo = new("TextLabel", { Size = UDim2.new(1, 0, 0, 50), TextXAlignment = Enum.TextXAlignment.Right, FontFace = Theme.Display, TextSize = 46, RichText = true, Text = "" }, weaponBox)
	local weaponName = new("TextLabel", { Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 54), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 16, TextColor3 = Theme.Muted, Text = "" }, weaponBox)
	local weaponBack = panel(weaponBox, false)
	Theme.shadow(ammo)
	Theme.shadow(weaponName)

	buildCompass(gui)

	local objective = new("Frame", { Name = "Objective", Position = UDim2.fromOffset(20, 78), Size = UDim2.fromOffset(354, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.3, BorderSizePixel = 0 }, gui)
	new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8) }, objective)
	-- readable against a bright sky, gone by the right edge
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.55, 0.25), NumberSequenceKeypoint.new(1, 1) }) }, objective)
	new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, objective)
	local chapter = new("TextLabel", { Size = UDim2.new(1, 0, 0, 17), TextXAlignment = Enum.TextXAlignment.Left, FontFace = Theme.Display, TextSize = 14, TextColor3 = Theme.Amber, LayoutOrder = 0, Text = "" }, objective)
	local title = new("TextLabel", { Size = UDim2.new(1, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, FontFace = Theme.Display, TextSize = 24, LayoutOrder = 1, Text = "" }, objective)
	Theme.shadow(title)
	local lines = {}
	for index = 1, 3 do
		lines[index] = new("TextLabel", { Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 16, LayoutOrder = 1 + index, Text = "", TextColor3 = Theme.Muted }, objective)
		Theme.shadow(lines[index])
	end

	-- what the camp pays with
	local purse = new("TextLabel", { Name = "Scrap", Size = UDim2.fromOffset(290, 26), LayoutOrder = 5, TextXAlignment = Enum.TextXAlignment.Left, FontFace = Theme.Display, TextSize = 20, TextColor3 = Theme.Amber, RichText = true, Text = "" }, vitals)
	Theme.shadow(purse)
	local hadScrap, gained, gainedAt = attribute("Scrap", 0), 0, 0
	local function showScrap()
		local now = attribute("Scrap", 0)
		gained = if os.clock() - gainedAt < 2 then gained + now - hadScrap else now - hadScrap
		hadScrap, gainedAt = now, os.clock()
		purse.Text = `{now} sucata` .. (if gained ~= 0 then `  <font color="#E9E6DC">{if gained > 0 then "+" else ""}{gained}</font>` else "")
		task.delay(2.1, function()
			if os.clock() - gainedAt > 2 then
				purse.Text = `{hadScrap} sucata`
			end
		end)
	end
	player:GetAttributeChangedSignal("Scrap"):Connect(showScrap)
	showScrap()

	feed = new("Frame", { Name = "Feed", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -32, 0, 84), Size = UDim2.fromOffset(330, 260), BackgroundTransparency = 1 }, gui)
	new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, feed)

	if Theme.isTouch() then
		-- thumbs own both bottom corners: vitals go under the objective, ammo to the bottom centre
		vitals.AnchorPoint, vitals.Position = Vector2.zero, UDim2.fromOffset(32, 200)
		vitals.UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Top
		status.LayoutOrder = 9
		weaponBox.AnchorPoint, weaponBox.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -18)
		ammo.TextXAlignment, weaponName.TextXAlignment = Enum.TextXAlignment.Center, Enum.TextXAlignment.Center
		feed.Position = UDim2.new(1, -32, 0, 24)
		weaponBack.Visible = false
		-- a compact block that always starts where the objective text ends
		vitalsBack.AnchorPoint, vitalsBack.Size = Vector2.zero, UDim2.fromOffset(250, 104)
		local function follow()
			local scale = gui:FindFirstChildOfClass("UIScale") :: UIScale?
			local bottom = 64 + objective.AbsoluteSize.Y / (if scale then scale.Scale else 1)
			vitals.Position, vitalsBack.Position = UDim2.fromOffset(32, bottom + 10), UDim2.fromOffset(20, bottom + 4)
		end
		objective.Position = UDim2.fromOffset(20, 64)
		objective:GetPropertyChangedSignal("AbsoluteSize"):Connect(follow)
		follow()
	end

	-- crosshair: four ticks that open with spread, plus an X for hits
	local cross = new("Frame", { Name = "Crosshair", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 }, gui)
	local ticks, hits = {}, {}
	for index = 1, 4 do
		ticks[index] = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = if index <= 2 then UDim2.fromOffset(2, 8) else UDim2.fromOffset(8, 2), BackgroundColor3 = Theme.Text }, cross)
		hits[index] = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(2, 11), Rotation = if index % 2 == 0 then 45 else -45, BackgroundTransparency = 1 }, cross)
	end
	local dot = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = Theme.Text, BackgroundTransparency = 0.3 }, cross)
	Theme.round(dot, 2)

	local threat = new("TextLabel", { Name = "Threat", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 74), Size = UDim2.fromOffset(300, 24), FontFace = Theme.Display, TextSize = 18, Text = "" }, gui)
	Theme.shadow(threat)

	local action = new("Frame", { Name = "Action", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -110), Size = UDim2.fromOffset(280, 36), BackgroundTransparency = 1, Visible = false }, gui)
	local actionText = new("TextLabel", { Size = UDim2.new(1, 0, 0, 24), TextSize = 16, Text = "" }, action)
	Theme.shadow(actionText)
	local actionTrack = new("Frame", { Position = UDim2.new(0, 0, 1, -6), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.3 }, action)
	local actionFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Text }, actionTrack)
	local actionStart, actionFor, actionName = 0, 0, ""

	local hurtAt = 0
	State.on("hurtFrom", function()
		hurtAt = os.clock()
	end)
	State.on("playing", function(on)
		gui.Enabled = on
	end)
	Net.get("Notify").OnClientEvent:Connect(Hud.notify)
	Net.get("Progress").OnClientEvent:Connect(function(name, duration)
		actionStart, actionFor, actionName = os.clock(), duration, "Usando " .. name
	end)
	Net.get("Objective").OnClientEvent:Connect(function(state)
		State.set("objective", state)
	end)

	local function refreshObjective(state: any)
		local scene = player:GetAttribute("Scene")
		chapter.Text = "CAPÍTULO 1"
		if state.phase == "parts" and scene == "wake" then
			title.Text = if Theme.isTouch() then "TOQUE EM ATACAR" else "CLIQUE PARA BATER"
			title.TextColor3 = Theme.Amber
			lines[1].Text = "Dê um golpe no ar para pegar o jeito."
			lines[2].Text = "A porta aguenta até você estar pronto."
			lines[3].Text = if Theme.isTouch() then "Polegar esquerdo anda, o direito olha." else "WASD anda, Shift corre."
			for index = 1, 3 do
				lines[index].TextColor3 = Theme.Muted
			end
			return
		end
		if state.phase == "parts" and (scene == "door" or scene == "inside") then
			title.Text = if scene == "door" then "ELE VAI ENTRAR" else "DERRUBE O ZUMBI E SAIA"
			title.TextColor3 = Theme.Alert
			lines[1].Text = if scene == "door" then "Três golpes derrubam esse." else "Os fundos dão para o quintal."
			lines[2].Text = if Theme.isTouch() then "ATACAR bate, EMPURRAR abre espaço." else "Clique bate, Q empurra."
			lines[3].Text = "O terceiro golpe seguido é mais forte."
			for index = 1, 3 do
				lines[index].TextColor3 = Theme.Muted
			end
			return
		end
		chapter.Text = state.chapter
		title.Text = state.title .. (if state.phase == "siege" then "  " .. Theme.clock(state.timeLeft) else "")
		title.TextColor3 = if state.tone == "danger" then Theme.Alert elseif state.tone == "good" then Theme.Green else Theme.Text
		for index = 1, 3 do
			local step = state.steps[index]
			lines[index].Text = if step then (if step.done then "✓  " else "•  ") .. step.text else ""
			lines[index].TextColor3 = if step and step.done then Theme.Green else Theme.Text
		end
	end
	State.on("objective", refreshObjective)
	player:GetAttributeChangedSignal("Scene"):Connect(function()
		refreshObjective(State.data.objective)
	end)
	refreshObjective(State.data.objective)

	RunService.RenderStepped:Connect(function()
		if not gui.Enabled then
			return
		end
		local camera = workspace.CurrentCamera
		local now = os.clock()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local ratio = if humanoid then humanoid.Health / math.max(1, humanoid.MaxHealth) else 0
		setBar(health, ratio, Theme.Text, now)
		health.value.Text = tostring(if humanoid then math.ceil(humanoid.Health) else 0)
		setBar(hunger, attribute("Hunger", 100) / 100, Theme.Amber, now)
		setBar(thirst, attribute("Thirst", 100) / 100, Theme.Blue, now)
		local breath = attribute("Stamina", 100) / 100
		setBar(stamina, breath, Theme.Muted, now)
		stamina.row.Visible = breath < 0.995

		local bleeding = player:GetAttribute("Bleeding") == true
		status.Text = if bleeding then "SANGRANDO: USE UMA BANDAGEM" elseif attribute("Hunger", 100) <= 0 then "MORRENDO DE FOME" elseif attribute("Thirst", 100) <= 0 then "DESIDRATADO" else ""
		status.TextTransparency = if bleeding then (math.sin(now * 5) + 1) * 0.25 else 0

		local low = math.clamp((0.4 - ratio) / 0.4, 0, 1) * (0.75 + math.sin(now * 4) * 0.12)
		local flash = math.max(0, 1 - (now - hurtAt) / 0.7)
		for _, edge in edges do
			edge.BackgroundTransparency = 1 - math.clamp(low * 0.5 + flash * 0.35, 0, 0.7)
		end

		local equipped = (player:GetAttribute("Equipped") :: string?) or "Fists"
		local mag = attribute("Mag", -1)
		local isGun = mag >= 0
		weaponName.Text = (if equipped == "Fists" then "Punhos" else Items[equipped].name) .. (if player:GetAttribute("Reloading") then "  ·  recarregando" else "")
		ammo.Text = if isGun then `{mag}<font size="24" color="#9E9C93">  /  {attribute("Reserve", 0)}</font>` else ""
		ammo.TextColor3 = if mag == 0 then Theme.Alert else Theme.Text

		local aiming = State.data.aiming
		local speed = if humanoid and humanoid.RootPart then humanoid.RootPart.AssemblyLinearVelocity.Magnitude else 0
		local gap = if aiming then 7 else 13 + math.min(10, speed * 0.5)
		gap += State.data.bloom * 12
		for index, tick in ticks do
			tick.Visible = isGun and not State.data.panelOpen
			tick.Position = ({ UDim2.fromOffset(0, -gap), UDim2.fromOffset(0, gap), UDim2.fromOffset(-gap, 0), UDim2.fromOffset(gap, 0) })[index]
		end
		dot.Visible = not State.data.panelOpen and (not isGun or aiming)
		local sinceHit = now - State.data.hitAt
		for index, hit in hits do
			local reach = 11 + sinceHit * 18
			hit.Position = ({ UDim2.fromOffset(-reach, -reach), UDim2.fromOffset(reach, -reach), UDim2.fromOffset(reach, reach), UDim2.fromOffset(-reach, reach) })[index]
			hit.BackgroundColor3 = if State.data.hitLethal then Theme.Red else Theme.Text
			hit.BackgroundTransparency = math.clamp(sinceHit / 0.28, 0, 1)
		end

		local level = attribute("Threat", 0)
		threat.Text = if level >= 0.6 then "PERSEGUIDO" elseif level >= 0.15 then "ALGO TE PERCEBEU" elseif State.data.crouching then "FURTIVO" else ""
		threat.TextColor3 = if level >= 0.6 then Theme.Alert elseif level >= 0.15 then Theme.Amber else Theme.Muted

		local extracting = attribute("Extracting", 0)
		local progress = if extracting > 0 then extracting elseif actionFor > 0 then (now - actionStart) / actionFor else 2
		action.Visible = progress <= 1
		if progress <= 1 then
			actionText.Text = if extracting > 0 then "Embarcando no helicóptero" else actionName
			actionFill.Size = UDim2.fromScale(progress, 1)
		end
		if camera then
			updateCompass(camera)
		end
	end)
end

return Hud
