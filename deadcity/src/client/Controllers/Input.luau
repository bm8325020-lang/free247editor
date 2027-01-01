--!strict
-- Keyboard, mouse and gamepad bindings, plus the stance message the server needs.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local Weapons = require(Shared.Weapons)
local State = require(script.Parent.State)
local Weapon = require(script.Parent.Weapon)

local Input = {}
local player = Players.LocalPlayer

function Input.toggleCrouch()
	State.set("crouching", not State.data.crouching)
	State.set("sprinting", false)
end

function Input.setSprint(on: boolean)
	State.set("sprinting", on)
	if on then
		State.set("crouching", false)
	end
end

function Input.setAim(on: boolean)
	local weapon = Weapons[(player:GetAttribute("Equipped") :: string?) or "Fists"]
	State.set("aiming", on and weapon ~= nil and weapon.class == "gun" and State.data.playing)
end

function Input.toggleFlashlight()
	Net.get("Flashlight"):FireServer(not player:GetAttribute("Flashlight"))
end

function Input.togglePanel()
	if State.data.playing then
		Input.setAim(false)
		State.set("panelOpen", not State.data.panelOpen)
	end
end

-- Best medicine for the moment: a bandage when bleeding, otherwise the smallest useful heal.
function Input.quickHeal()
	local has = {}
	for _, slot in State.data.inventory.slots do
		if Items[slot.id].kind == "medical" then
			has[slot.id] = true
		end
	end
	local order = if player:GetAttribute("Bleeding") then { "Bandage", "Medkit" } else { "Painkillers", "Bandage", "Medkit" }
	for _, id in order do
		if has[id] then
			Net.get("UseItem"):FireServer(id)
			return
		end
	end
end

local K = Enum.KeyCode
local onPress: { [Enum.KeyCode]: () -> () } = {
	[K.R] = function() Net.get("Reload"):FireServer() end,
	[K.ButtonX] = function() Net.get("Reload"):FireServer() end,
	[K.Q] = Weapon.shove,
	[K.ButtonR1] = Weapon.shove,
	[K.C] = Input.toggleCrouch,
	[K.LeftControl] = Input.toggleCrouch,
	[K.ButtonB] = Input.toggleCrouch,
	[K.F] = Input.toggleFlashlight,
	[K.DPadUp] = Input.toggleFlashlight,
	[K.H] = Input.quickHeal,
	[K.DPadDown] = Input.quickHeal,
	[K.Tab] = Input.togglePanel,
	[K.I] = Input.togglePanel,
	[K.ButtonSelect] = Input.togglePanel,
	[K.LeftShift] = function() Input.setSprint(true) end,
	[K.ButtonL3] = function() Input.setSprint(not State.data.sprinting) end,
	[K.ButtonR2] = function() Weapon.setHeld(true) end,
	[K.ButtonL2] = function() Input.setAim(true) end,
	[K.DPadRight] = function() Weapon.cycle(1) end,
	[K.DPadLeft] = function() Weapon.cycle(-1) end,
}
for index, key in { K.One, K.Two, K.Three, K.Four, K.Five } do
	onPress[key] = function()
		local id = Weapon.owned()[index]
		if id then
			Net.get("Equip"):FireServer(id)
		end
	end
end

function Input.start()
	UserInputService.InputBegan:Connect(function(input, processed)
		if not State.data.playing then
			return
		end
		-- Tab must also close the panel, which counts as "processed" when a button has focus
		if processed and input.KeyCode ~= K.Tab and input.KeyCode ~= K.I then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			Weapon.setHeld(true)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			Input.setAim(true)
		else
			local action = onPress[input.KeyCode]
			if action then
				action()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == K.ButtonR2 then
			Weapon.setHeld(false)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == K.ButtonL2 then
			Input.setAim(false)
		elseif input.KeyCode == K.LeftShift then
			Input.setSprint(false)
		end
	end)
	UserInputService.InputChanged:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.MouseWheel and not processed and State.data.playing and not State.data.panelOpen then
			Weapon.cycle(if input.Position.Z > 0 then -1 else 1)
		end
	end)
	player:GetAttributeChangedSignal("Equipped"):Connect(function()
		Input.setAim(false)
	end)
	State.on("playing", function()
		State.set("panelOpen", false)
		State.set("aiming", false)
		State.set("sprinting", false)
		State.set("crouching", false)
	end)

	local stance = Net.get("Stance")
	task.spawn(function()
		while true do
			task.wait(0.1)
			local data, camera = State.data, workspace.CurrentCamera
			if data.playing and camera then
				local want = if data.aiming then "aim" elseif data.sprinting then "sprint" elseif data.crouching then "crouch" else "walk"
				stance:FireServer(want, camera.CFrame.LookVector)
			end
		end
	end)
end

return Input
