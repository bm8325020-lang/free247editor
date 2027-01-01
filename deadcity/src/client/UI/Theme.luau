--!strict
-- One palette, two fonts and the few builders every screen uses.
local UserInputService = game:GetService("UserInputService")
local Theme = {}

Theme.Ink = Color3.fromRGB(14, 15, 16)
Theme.Panel = Color3.fromRGB(22, 24, 25)
Theme.Line = Color3.fromRGB(70, 72, 70)
Theme.Text = Color3.fromRGB(233, 230, 220)
Theme.Muted = Color3.fromRGB(158, 156, 147)
Theme.Amber = Color3.fromRGB(222, 164, 74)
Theme.Red = Color3.fromRGB(196, 58, 46)
Theme.Alert = Color3.fromRGB(255, 142, 122) -- red that stays readable over blood and night
Theme.Green = Color3.fromRGB(126, 158, 104)
Theme.Blue = Color3.fromRGB(104, 146, 166)
Theme.Display = Font.fromEnum(Enum.Font.Oswald)
Theme.Body = Font.fromEnum(Enum.Font.GothamMedium)

function Theme.new(class: string, props: { [string]: any }, parent: Instance?): any
	local object = Instance.new(class) :: any
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
		object.BackgroundColor3 = Theme.Panel
		if object:IsA("TextLabel") or object:IsA("TextButton") then
			object.BackgroundTransparency = 1
			object.FontFace = Theme.Body
			object.TextColor3 = Theme.Text
			object.TextSize = 16
		end
	end
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

function Theme.round(parent: Instance, radius: number)
	Theme.new("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

function Theme.stroke(parent: Instance, color: Color3, transparency: number?, thickness: number?)
	return Theme.new("UIStroke", { Color = color, Transparency = transparency or 0, Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, parent)
end

-- Keeps text readable over any background without a solid box behind it.
function Theme.shadow(label: any)
	label.TextStrokeColor3 = Theme.Ink
	label.TextStrokeTransparency = 0.55
end

-- Phones and tablets, not laptops with a touch screen. A small screen is a phone whatever else it claims to have plugged in.
function Theme.isTouch(): boolean
	if not UserInputService.TouchEnabled then
		return false
	end
	local camera = workspace.CurrentCamera
	local small = camera ~= nil and math.min(camera.ViewportSize.X, camera.ViewportSize.Y) < 600
	return small or not (UserInputService.KeyboardEnabled and UserInputService.MouseEnabled)
end

-- Scales a whole screen with the viewport so phones and monitors share one layout.
-- `phone` is the smallest scale on a touch screen, where the same letters are read from a hand away;
-- `tall` is the height that still has to fit.
function Theme.scale(gui: ScreenGui, min: number?, phone: number?, tall: number?)
	local scale = Theme.new("UIScale", {}, gui)
	local function update()
		local camera = workspace.CurrentCamera
		if camera then
			scale.Scale = math.clamp(camera.ViewportSize.Y / 900, if phone and Theme.isTouch() then math.min(phone, camera.ViewportSize.Y / (tall or 1)) else min or 0.52, 1.6)
		end
	end
	update();
	(workspace.CurrentCamera :: Camera):GetPropertyChangedSignal("ViewportSize"):Connect(update)
	return scale
end

function Theme.screen(name: string, order: number): ScreenGui
	return Theme.new("ScreenGui", {
		Name = name, ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = order,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui"))
end

function Theme.button(text: string, props: { [string]: any }, parent: Instance, primary: boolean?): TextButton
	local button = Theme.new("TextButton", {
		Text = text, AutoButtonColor = false, BackgroundTransparency = if primary then 0 else 0.35,
		BackgroundColor3 = if primary then Theme.Text else Theme.Panel, TextColor3 = if primary then Theme.Ink else Theme.Text,
		FontFace = Theme.Display, TextSize = 24,
	}, parent)
	for key, value in props do
		(button :: any)[key] = value
	end
	Theme.round(button, 4)
	local rest = button.BackgroundColor3
	button.MouseEnter:Connect(function()
		button.BackgroundColor3 = if primary then Theme.Amber else rest:Lerp(Theme.Text, 0.14)
	end)
	button.MouseLeave:Connect(function()
		button.BackgroundColor3 = rest
	end)
	return button
end

function Theme.clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d", seconds // 60, seconds % 60)
end

return Theme
