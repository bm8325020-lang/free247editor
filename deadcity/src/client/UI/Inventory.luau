--!strict
-- Backpack panel: a grid of real 3D previews and one detail card with the actions that make sense.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local Theme = require(script.Parent.Theme)

local Inventory = {}
local new = Theme.new
local KIND = { food = "Comida", drink = "Bebida", medical = "Medicina", ammo = "Munição", weapon = "Arma", material = "Material", gear = "Equipamento", quest = "Peça do transmissor" }
local cache: { [string]: Model } = {}

-- Fits an item model inside a ViewportFrame, seen from a three-quarter angle.
local function preview(parent: Instance, id: string, size: UDim2)
	local view = new("ViewportFrame", { Size = size, BackgroundTransparency = 1, Ambient = Color3.fromRGB(170, 170, 165), LightColor = Color3.fromRGB(255, 244, 226), LightDirection = Vector3.new(-1, -1.5, -0.6) }, parent)
	local template = cache[id]
	if not template then
		local folder = ReplicatedStorage:FindFirstChild("ItemModels")
		template = folder and folder:FindFirstChild(id) :: any
		cache[id] = template
	end
	if not template then
		return view
	end
	local model = template:Clone()
	model.Parent = view
	local cf, box = model:GetBoundingBox()
	local camera = new("Camera", { FieldOfView = 30 }, view)
	local radius = box.Magnitude / 2
	local from = cf.Position + Vector3.new(0.75, 0.55, 0.9).Unit * (radius / math.tan(math.rad(15)) * 0.92)
	camera.CFrame = CFrame.lookAt(from, cf.Position)
	view.CurrentCamera = camera
	return view
end

local function effectLine(item: Items.Item): string
	local parts = {}
	if item.hunger and item.hunger > 0 then
		table.insert(parts, `+{item.hunger} fome`)
	end
	if item.thirst then
		table.insert(parts, `{if item.thirst > 0 then "+" else ""}{item.thirst} sede`)
	end
	if item.heal then
		table.insert(parts, `+{item.heal} vida`)
	end
	if item.stopsBleed then
		table.insert(parts, "estanca sangramento")
	end
	return table.concat(parts, "  ·  ")
end

Inventory.preview = preview

function Inventory.start()
	local gui = Theme.screen("Inventory", 5)
	gui.Enabled = false
	Theme.scale(gui, 0.46, 0.7, 624)
	new("TextButton", { Size = UDim2.fromScale(3, 3), Position = UDim2.fromScale(-1, -1), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.45, Text = "", AutoButtonColor = false, Modal = true }, gui)
	local panel = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(940, 600), BackgroundTransparency = 0.06 }, gui)
	Theme.round(panel, 6)
	local title = new("TextLabel", { Text = "MOCHILA", Position = UDim2.fromOffset(28, 20), Size = UDim2.fromOffset(300, 36), TextXAlignment = Enum.TextXAlignment.Left, FontFace = Theme.Display, TextSize = 32 }, panel)
	local capacity = new("TextLabel", { Position = UDim2.fromOffset(330, 26), Size = UDim2.fromOffset(250, 28), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Theme.Muted, Text = "" }, panel)
	local close = Theme.button("FECHAR", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 20), Size = UDim2.fromOffset(110, 38), TextSize = 18, BackgroundTransparency = 0.6 }, panel)
	close.Activated:Connect(function()
		State.set("panelOpen", false)
	end)

	local grid = new("ScrollingFrame", { Position = UDim2.fromOffset(24, 72), Size = UDim2.fromOffset(576, 504), BackgroundTransparency = 1, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 5, ScrollBarImageColor3 = Theme.Line }, panel)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(134, 120), CellPadding = UDim2.fromOffset(7, 7), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 2) }, grid)

	local card = new("Frame", { Position = UDim2.fromOffset(620, 72), Size = UDim2.fromOffset(296, 504), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.45 }, panel)
	Theme.round(card, 5)
	local picture = new("Frame", { Size = UDim2.new(1, 0, 0, 190), BackgroundTransparency = 1 }, card)
	local name = new("TextLabel", { Position = UDim2.fromOffset(20, 196), Size = UDim2.new(1, -40, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, FontFace = Theme.Display, TextSize = 26, Text = "" }, card)
	local kind = new("TextLabel", { Position = UDim2.fromOffset(20, 230), Size = UDim2.new(1, -40, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 14, TextColor3 = Theme.Amber, Text = "" }, card)
	local desc = new("TextLabel", { Position = UDim2.fromOffset(20, 256), Size = UDim2.new(1, -40, 0, 44), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, TextSize = 15, TextColor3 = Theme.Muted, Text = "" }, card)
	local effect = new("TextLabel", { Position = UDim2.fromOffset(20, 302), Size = UDim2.new(1, -40, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 14, TextColor3 = Theme.Green, Text = "" }, card)
	local primary = Theme.button("USAR", { Position = UDim2.fromOffset(20, 350), Size = UDim2.new(1, -40, 0, 48) }, card, true)
	local craft = Theme.button("FAZER BANDAGEM (2 PANOS)", { Position = UDim2.fromOffset(20, 350), Size = UDim2.new(1, -40, 0, 48), TextSize = 19 }, card, true)
	local drop = Theme.button("LARGAR", { Position = UDim2.fromOffset(20, 406), Size = UDim2.new(1, -40, 0, 42), TextSize = 19 }, card)
	local selected = 1

	local function refresh()
		if not gui.Enabled then
			return
		end
		local inventory = State.data.inventory
		for _, child in grid:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		capacity.Text = `{#inventory.slots} de {inventory.capacity} espaços`
		selected = math.clamp(selected, 1, math.max(1, #inventory.slots))
		for index = 1, inventory.capacity do
			local slot = inventory.slots[index]
			local cell = new("TextButton", { Text = "", AutoButtonColor = false, LayoutOrder = index, BackgroundColor3 = Theme.Ink, BackgroundTransparency = if slot then 0.3 else 0.72 }, grid)
			Theme.round(cell, 4)
			if slot then
				preview(cell, slot.id, UDim2.new(1, 0, 1, -24))
				new("TextLabel", { Text = Items[slot.id].name, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 6, 1, -4), Size = UDim2.new(1, -12, 0, 18), TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = Theme.Muted }, cell)
				if slot.n > 1 then
					new("TextLabel", { Text = tostring(slot.n), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 5), Size = UDim2.fromOffset(40, 20), TextXAlignment = Enum.TextXAlignment.Right, FontFace = Theme.Display, TextSize = 19 }, cell)
				end
				if slot.id == inventory.equipped then
					new("TextLabel", { Text = "EM MÃOS", Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(70, 14), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 11, TextColor3 = Theme.Amber }, cell)
				end
				if index == selected then
					Theme.stroke(cell, Theme.Amber, 0, 2)
				end
				cell.Activated:Connect(function()
					selected = index
					refresh()
				end)
			end
		end
		picture:ClearAllChildren()
		local slot = inventory.slots[selected]
		primary.Visible, craft.Visible, drop.Visible = false, false, slot ~= nil
		if not slot then
			name.Text, kind.Text, desc.Text, effect.Text = "Vazia", "", "Vasculhe casas, carros e lojas.", ""
			return
		end
		local item = Items[slot.id]
		preview(picture, slot.id, UDim2.fromScale(1, 1))
		name.Text, kind.Text, desc.Text, effect.Text = item.name, KIND[item.kind] or "", item.desc, effectLine(item)
		if item.useTime then
			primary.Visible, primary.Text = true, "USAR"
		elseif item.kind == "weapon" then
			primary.Visible, primary.Text = true, if inventory.equipped == slot.id then "GUARDAR" else "EQUIPAR"
		elseif slot.id == "Cloth" then
			craft.Visible = true
		end
	end

	primary.Activated:Connect(function()
		local inventory = State.data.inventory
		local slot = inventory.slots[selected]
		if not slot then
			return
		end
		if Items[slot.id].kind == "weapon" then
			Net.get("Equip"):FireServer(if inventory.equipped == slot.id then "Fists" else slot.id)
		else
			Net.get("UseItem"):FireServer(slot.id)
			State.set("panelOpen", false)
		end
	end)
	craft.Activated:Connect(function()
		Net.get("Craft"):FireServer("Bandage")
	end)
	drop.Activated:Connect(function()
		Net.get("DropItem"):FireServer(selected)
	end)
	State.on("panelOpen", function(open)
		gui.Enabled = open and State.data.shop == nil
		refresh()
	end)
	State.on("inventory", refresh)
	Net.get("Inventory").OnClientEvent:Connect(function(inventory)
		State.set("inventory", inventory)
	end)
	title.ZIndex = 2
end

return Inventory
