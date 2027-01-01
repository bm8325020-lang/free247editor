--!strict
-- On-screen buttons for phones and tablets, laid out around the default jump button.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Weapons = require(Shared.Weapons)
local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local Weapon = require(Controllers.Weapon)
local Input = require(Controllers.Input)
local Theme = require(script.Parent.Theme)

local Touch = {}
local player = Players.LocalPlayer

local function isTouchDevice(): boolean
	return UserInputService.TouchEnabled and not (UserInputService.KeyboardEnabled and UserInputService.MouseEnabled)
end

function Touch.start()
	local gui = Theme.screen("TouchControls", 3)
	gui.Enabled = false
	Theme.scale(gui, 0.5)
	local function button(text: string, x: number, y: number, size: number): TextButton
		local b = Theme.new("TextButton", {
			Text = text, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -x, 1, -y), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 0.45, AutoButtonColor = false,
			FontFace = Theme.Display, TextSize = math.floor(size * 0.2),
		}, gui)
		Theme.round(b, size // 2)
		Theme.stroke(b, Theme.Text, 0.55, 2)
		return b
	end
	local function hold(b: TextButton, callback: (boolean) -> ())
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch and input.UserInputState == Enum.UserInputState.Begin then
				b.BackgroundTransparency = 0.15
				callback(true)
			end
		end)
		b.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				b.BackgroundTransparency = 0.45
				callback(false)
			end
		end)
	end
	local attack = button("ATACAR", 330, 190, 138)
	hold(attack, Weapon.setHeld)
	local aim = button("MIRAR", 190, 350, 100)
	aim.Activated:Connect(function()
		Input.setAim(not State.data.aiming)
	end)
	local reload = button("RECARGA", 335, 345, 92)
	reload.Activated:Connect(function()
		Net.get("Reload"):FireServer()
	end)
	local sprint = button("CORRER", 480, 130, 96)
	sprint.Activated:Connect(function()
		Input.setSprint(not State.data.sprinting)
	end)
	local crouch = button("AGACHAR", 480, 245, 92)
	crouch.Activated:Connect(Input.toggleCrouch)
	button("TROCAR", 70, 360, 84).Activated:Connect(function()
		Weapon.cycle(1)
	end)
	button("LUZ", 70, 460, 78).Activated:Connect(Input.toggleFlashlight)
	button("CURAR", 170, 470, 78).Activated:Connect(Input.quickHeal)
	button("MOCHILA", 270, 470, 84).Activated:Connect(Input.togglePanel)

	local function paint(b: TextButton, on: boolean)
		b.TextColor3 = if on then Theme.Amber else Theme.Text
	end
	State.on("sprinting", function(on) paint(sprint, on) end)
	State.on("crouching", function(on) paint(crouch, on) end)
	State.on("aiming", function(on) paint(aim, on) end)

	local function refresh()
		State.data.touch = isTouchDevice()
		gui.Enabled = State.data.touch and State.data.playing and not State.data.panelOpen
		local weapon = Weapons[(player:GetAttribute("Equipped") :: string?) or "Fists"]
		local gun = weapon ~= nil and weapon.class == "gun"
		aim.Visible, reload.Visible = gun, gun
	end
	State.on("playing", refresh)
	State.on("panelOpen", refresh)
	player:GetAttributeChangedSignal("Equipped"):Connect(refresh)
	UserInputService.LastInputTypeChanged:Connect(refresh)
	refresh()
end

return Touch
