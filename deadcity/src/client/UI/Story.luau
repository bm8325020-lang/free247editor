--!strict
-- The campaign on screen: where to go (a marker that sticks to the edge when it is behind you), who is talking, chapter titles.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Campaign = require(Shared.Story)
local People = Campaign.People
local Controllers = script.Parent.Parent.Controllers
local SoundPlayer = require(Controllers.SoundPlayer)
local State = require(Controllers.State)
local Theme = require(script.Parent.Theme)

local Story = {}
local player = Players.LocalPlayer
local new = Theme.new

type Pin = { frame: Frame, label: TextLabel, diamond: Frame, arrow: TextLabel }
local function pin(gui: ScreenGui, color: Color3): Pin
	local frame = new("Frame", { Size = UDim2.fromOffset(200, 64), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Visible = false }, gui)
	local diamond = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(16, 16), Rotation = 45, BackgroundColor3 = color }, frame)
	Theme.stroke(diamond, Theme.Ink, 0.2, 2)
	local arrow = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(40, 40), FontFace = Theme.Display, TextSize = 30, Text = "➤", TextColor3 = color, Visible = false }, frame)
	Theme.shadow(arrow)
	local label = new("TextLabel", { Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 22), FontFace = Theme.Display, TextSize = 18, RichText = true, TextColor3 = color, Text = "" }, frame)
	Theme.shadow(label)
	return { frame = frame, label = label, diamond = diamond, arrow = arrow }
end

-- Puts the pin over `target`, or on an ellipse near the border pointing the way.
local function aim(p: Pin, target: Vector3, text: string, size: Vector2, scale: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local root = player.Character and player.Character.PrimaryPart
	local origin = if root then root.Position else camera.CFrame.Position
	local meters = math.floor((target - origin).Magnitude * 0.28)
	local view = camera:WorldToViewportPoint(target + Vector3.new(0, 4, 0))
	local x, y = view.X / size.X * 2 - 1, view.Y / size.Y * 2 - 1
	local inside = view.Z > 0 and math.abs(x) < 0.86 and math.abs(y) < 0.72
	if not inside then
		local flat = camera.CFrame:PointToObjectSpace(target)
		local angle = math.atan2(flat.X, -flat.Z) -- 0 ahead, positive to the right
		local reach = if Theme.isTouch() then 0.42 else 0.84 -- the right thumb owns the border on phones
		x, y = math.sin(angle) * reach, -math.cos(angle) * (if Theme.isTouch() then 0.4 else 0.5)
		if view.Z > 0 and math.abs(angle) < 0.9 then
			y = math.clamp(view.Y / size.Y * 2 - 1, -0.6, 0.6)
		end
		p.arrow.Rotation = math.deg(math.atan2(y, x))
	end
	p.diamond.Visible, p.arrow.Visible = inside, not inside
	p.frame.Position = UDim2.fromOffset((x + 1) / 2 * size.X / scale, (y + 1) / 2 * size.Y / scale)
	p.label.Text = `{text}  <font transparency="0.25">{meters} m</font>`
	p.frame.Visible = true
end

function Story.start()
	local gui = Theme.screen("Story", 4)
	gui.Enabled = false
	local scaler = Theme.scale(gui, 0.52, 0.68)
	State.on("playing", function(on)
		gui.Enabled = on
	end)

	local goal, bag = pin(gui, Theme.Amber), pin(gui, Theme.Text)
	local bagAt, bagSince = nil :: Vector3?, 0
	local function readBag()
		bagAt, bagSince = player:GetAttribute("BagAt") :: Vector3?, os.clock()
	end
	player:GetAttributeChangedSignal("BagAt"):Connect(readBag)

	-- speech: bottom centre on a monitor, under the compass on a phone
	local touch = Theme.isTouch()
	local box = new("Frame", { Name = "Speech", AnchorPoint = Vector2.new(0.5, if touch then 0 else 1), Position = if touch then UDim2.new(0.5, 10, 0, 78) else UDim2.new(0.5, 0, 1, -150), Size = UDim2.fromOffset(if touch then 470 else 620, 80), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 1, Visible = false }, gui)
	Theme.round(box, 5)
	new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 12) }, box)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, box)
	local speaker = new("TextLabel", { Size = UDim2.new(1, 0, 0, 24), FontFace = Theme.Display, TextSize = 19, TextColor3 = Theme.Amber, LayoutOrder = 1, Text = "" }, box)
	local words = new("TextLabel", { Size = UDim2.new(1, 0, 0, 24), TextYAlignment = Enum.TextYAlignment.Top, TextSize = 19, TextWrapped = true, LayoutOrder = 2, Text = "" }, box)
	local queue: { { string } } = {}
	local talking = false
	local function speak()
		if talking then
			return
		end
		talking = true
		while #queue > 0 do
			local line = table.remove(queue, 1) :: { string }
			local who = People[line[1]]
			speaker.Text, words.Text = Campaign.upper(if who then who.name else line[1]), line[2]
			box.Visible, box.BackgroundTransparency = true, 0.25
			SoundPlayer.play("Radio", 0.25)
			words.MaxVisibleGraphemes = 0
			local total = utf8.len(line[2]) or #line[2]
			local rows = math.ceil(total / (if touch then 42 else 58)) * 24 -- counted, so the box never jumps while it types
			words.Size = UDim2.new(1, 0, 0, rows)
			box.Size = UDim2.fromOffset(box.Size.X.Offset, rows + 48)
			for shown = 2, total + 2, 3 do
				words.MaxVisibleGraphemes = shown
				task.wait(0.03)
			end
			words.MaxVisibleGraphemes = -1
			task.wait(1.6 + total * 0.035)
		end
		box.Visible = false
		talking = false
	end
	Net.get("Say").OnClientEvent:Connect(function(lines)
		if type(lines) ~= "table" then
			return
		end
		table.clear(queue) -- what is happening now matters more than what was still to be said
		for _, line in lines do
			table.insert(queue, line)
		end
		while not State.data.playing do
			task.wait(0.2)
		end
		speak()
	end)

	-- chapter titles
	local banner = new("Frame", { Name = "Banner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, if touch then 0.36 else 0.2, 0), Size = UDim2.fromOffset(760, 92), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 1, Visible = false }, gui)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.2), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, banner)
	local heading = new("TextLabel", { Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 48), FontFace = Theme.Display, TextSize = 42, Text = "" }, banner)
	local sub = new("TextLabel", { Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 26), TextSize = 18, TextColor3 = Theme.Amber, Text = "" }, banner)
	Theme.shadow(heading)
	Theme.shadow(sub)
	local shownBanner = 0
	Net.get("Banner").OnClientEvent:Connect(function(title, text)
		shownBanner += 1
		local id = shownBanner
		heading.Text, sub.Text = title, text
		banner.Visible = true
		banner.BackgroundTransparency, heading.TextTransparency, sub.TextTransparency = 1, 1, 1
		heading.TextStrokeTransparency, sub.TextStrokeTransparency = 1, 1
		local fast = TweenInfo.new(0.35)
		TweenService:Create(banner, fast, { BackgroundTransparency = 0.25 }):Play()
		TweenService:Create(heading, fast, { TextTransparency = 0, TextStrokeTransparency = 0.55 }):Play()
		TweenService:Create(sub, fast, { TextTransparency = 0, TextStrokeTransparency = 0.55 }):Play()
		SoundPlayer.play("Thud", 0.8)
		task.wait(4.2)
		if id ~= shownBanner then
			return
		end
		local slow = TweenInfo.new(0.7)
		TweenService:Create(banner, slow, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(heading, slow, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(sub, slow, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(0.7)
		if id == shownBanner then
			banner.Visible = false
		end
	end)

	RunService.RenderStepped:Connect(function()
		if not gui.Enabled then
			return
		end
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local size, scale = camera.ViewportSize, scaler.Scale
		local state = State.data.objective
		local root = player.Character and player.Character.PrimaryPart
		local hidden = State.data.panelOpen or not root
		local scene = player:GetAttribute("Scene")
		if hidden or not state.target or scene ~= nil and scene ~= "" then
			goal.frame.Visible = false
		else
			goal.label.TextColor3 = if state.tone == "danger" then Theme.Alert elseif state.tone == "good" then Theme.Green else Theme.Amber
			aim(goal, state.target, state.label or "", size, scale)
			if (state.target - (root :: BasePart).Position).Magnitude < 9 then
				goal.frame.Visible = false -- you are there: the prompt takes over
			end
		end
		local at = bagAt
		if at and root and ((at - root.Position).Magnitude < 9 or os.clock() - bagSince > 415) then
			bagAt, at = nil, nil
		end
		if at and not hidden then
			aim(bag, at, "SUA MOCHILA", size, scale)
		else
			bag.frame.Visible = false
		end
	end)
end

return Story
