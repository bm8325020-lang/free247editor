--!strict
-- Draws every ProximityPrompt in the game's style, with a touch target on phones.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local Theme = require(script.Parent.Theme)

local Prompts = {}
local new = Theme.new

local function draw(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): () -> ()
	local touch = inputType == Enum.ProximityPromptInputType.Touch
	local gui = new("BillboardGui", {
		Name = "Prompt", Adornee = prompt.Parent, Size = UDim2.fromOffset(250, 56), AlwaysOnTop = true, ResetOnSpawn = false, Active = true,
		SizeOffset = Vector2.new(0, 0), LightInfluence = 0, MaxDistance = 60,
	}, Players.LocalPlayer:WaitForChild("PlayerGui"))
	local body = new("TextButton", { Text = "", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 1, AutoButtonColor = false }, gui)
	Theme.round(body, 5)
	local key = new("TextLabel", {
		Text = if touch then "●" elseif inputType == Enum.ProximityPromptInputType.Gamepad then "Y" else "E", Size = UDim2.fromOffset(34, 34),
		Position = UDim2.new(0, 11, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Theme.Text, BackgroundTransparency = 0, TextColor3 = Theme.Ink, FontFace = Theme.Display, TextSize = 22,
	}, body)
	Theme.round(key, 4)
	local action = new("TextLabel", { Text = prompt.ActionText, Position = UDim2.fromOffset(56, 8), Size = UDim2.new(1, -62, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 17 }, body)
	local object = new("TextLabel", { Text = prompt.ObjectText, Position = UDim2.fromOffset(56, 28), Size = UDim2.new(1, -62, 0, 17), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 14, TextColor3 = Theme.Muted, TextTruncate = Enum.TextTruncate.AtEnd }, body)
	local fill = new("Frame", { Size = UDim2.new(0, 0, 0, 3), Position = UDim2.new(0, 0, 1, -3), BackgroundColor3 = Theme.Amber }, body)
	TweenService:Create(body, TweenInfo.new(0.12), { BackgroundTransparency = 0.25 }):Play()

	local connections = {
		prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
			action.Text = prompt.ActionText
		end),
		prompt:GetPropertyChangedSignal("ObjectText"):Connect(function()
			object.Text = prompt.ObjectText
		end),
		prompt.PromptButtonHoldBegan:Connect(function()
			TweenService:Create(fill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.new(1, 0, 0, 3) }):Play()
		end),
		prompt.PromptButtonHoldEnded:Connect(function()
			TweenService:Create(fill, TweenInfo.new(0.12), { Size = UDim2.new(0, 0, 0, 3) }):Play()
		end),
	}
	if touch then
		local pressing = false
		table.insert(connections, body.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch and input.UserInputState ~= Enum.UserInputState.Change then
				pressing = true
				prompt:InputHoldBegin()
			end
		end))
		table.insert(connections, body.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch and pressing then
				pressing = false
				prompt:InputHoldEnd()
			end
		end))
	end
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		gui:Destroy()
	end
end

function Prompts.start()
	ProximityPromptService.MaxPromptsVisible = 2
	State.on("playing", function(on)
		ProximityPromptService.Enabled = on
	end)
	State.on("panelOpen", function(open)
		ProximityPromptService.Enabled = State.data.playing and not open
	end)
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Style == Enum.ProximityPromptStyle.Default then
			return
		end
		local cleanup = draw(prompt, inputType)
		prompt.PromptHidden:Once(cleanup)
	end)
end

return Prompts
