--!strict
-- Trading at the camp: one list, one tab per survivor. Whoever is not home yet shows where to find them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Offers = require(Shared.Shop)
local Campaign = require(Shared.Story)
local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local Inventory = require(script.Parent.Inventory)
local Theme = require(script.Parent.Theme)

local Shop = {}
local player = Players.LocalPlayer
local new = Theme.new
local SELLERS = { "Celia", "Neto", "Rocha", "Livia" }

local function isHome(who: string): boolean
	local dynamic = workspace:FindFirstChild("Dynamic")
	for _, model in if dynamic then dynamic:GetChildren() else {} do
		if model.Name == who and model:GetAttribute("Home") then
			return true
		end
	end
	return false
end

function Shop.start()
	local gui = Theme.screen("Shop", 6)
	gui.Enabled = false
	Theme.scale(gui, 0.46, 0.7, 624)
	new("TextButton", { Size = UDim2.fromScale(3, 3), Position = UDim2.fromScale(-1, -1), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.45, Text = "", AutoButtonColor = false, Modal = true }, gui)
	local panel = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(860, 600), BackgroundTransparency = 0.04 }, gui)
	Theme.round(panel, 6)
	new("TextLabel", { Text = "ABRIGO 89", Position = UDim2.fromOffset(28, 16), Size = UDim2.fromOffset(300, 42), TextXAlignment = Enum.TextXAlignment.Left, FontFace = Theme.Display, TextSize = 34 }, panel)
	local purse = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -170, 0, 18), Size = UDim2.fromOffset(260, 38), TextXAlignment = Enum.TextXAlignment.Right, FontFace = Theme.Display, TextSize = 26, TextColor3 = Theme.Amber, Text = "" }, panel)
	local close = Theme.button("FECHAR", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 16), Size = UDim2.fromOffset(126, 46), TextSize = 20 }, panel)
	local tabs = new("Frame", { Position = UDim2.fromOffset(24, 74), Size = UDim2.fromOffset(812, 54), BackgroundTransparency = 1 }, panel)
	local list = new("ScrollingFrame", { Position = UDim2.fromOffset(24, 138), Size = UDim2.fromOffset(812, 444), BackgroundTransparency = 1, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = Theme.Line }, panel)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	local seller = "Celia"
	local buttons: { [string]: TextButton } = {}
	local refresh: () -> ()
	for index, who in SELLERS do
		local tab = Theme.button(Campaign.upper(Campaign.People[who].role), { Position = UDim2.fromOffset((index - 1) * 205, 0), Size = UDim2.fromOffset(197, 50), TextSize = 20 }, tabs)
		tab.Activated:Connect(function()
			seller = who
			refresh()
		end)
		buttons[who] = tab
	end

	function refresh()
		if not gui.Enabled then
			return
		end
		local scrap = (player:GetAttribute("Scrap") :: number?) or 0
		purse.Text = `{scrap} sucata`
		for who, tab in buttons do
			tab.TextColor3 = if who == seller then Theme.Amber elseif isHome(who) then Theme.Text else Theme.Muted
		end
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		if not isHome(seller) then
			local where = ""
			for _, mission in Campaign.Missions do
				if mission.who == seller then
					where = mission.place
				end
			end
			new("TextLabel", { Size = UDim2.new(1, -12, 0, 120), TextSize = 20, TextWrapped = true, TextColor3 = Theme.Muted, Text = `{Campaign.People[seller].name} ainda está lá fora. Último lugar conhecido: {where}.` }, list)
			return
		end
		for index, offer in Offers do
			if offer.seller == seller then
				local level = if offer.upgrade then (player:GetAttribute(offer.upgrade) :: number?) or 0 else 0
				local price: number? = offer.prices[if offer.upgrade then level + 1 else 1]
				local row = new("Frame", { Size = UDim2.new(1, -14, 0, 78), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.35, LayoutOrder = index }, list)
				Theme.round(row, 5)
				if offer.item then
					Inventory.preview(row, offer.item, UDim2.fromOffset(96, 78))
				else
					new("TextLabel", { Size = UDim2.fromOffset(96, 78), FontFace = Theme.Display, TextSize = 30, TextColor3 = Theme.Amber, Text = `{level}/{#offer.prices}` }, row)
				end
				new("TextLabel", { Text = offer.name, Position = UDim2.fromOffset(108, 12), Size = UDim2.new(1, -290, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, FontFace = Theme.Display, TextSize = 24 }, row)
				new("TextLabel", { Text = offer.desc, Position = UDim2.fromOffset(108, 42), Size = UDim2.new(1, -290, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 16, TextColor3 = Theme.Muted }, row)
				local can = price ~= nil and scrap >= price
				local buy = Theme.button(if price then `{price} SUCATA` else "MÁXIMO", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(164, 54), TextSize = 21 }, row, can)
				if not can then
					buy.TextTransparency = 0.45
				end
				buy.Activated:Connect(function()
					Net.get("Buy"):FireServer(offer.key)
				end)
			end
		end
	end

	Net.get("Shop").OnClientEvent:Connect(function(who)
		seller = who
		State.data.shop = who
		State.set("panelOpen", true)
	end)
	close.Activated:Connect(function()
		State.set("panelOpen", false)
	end)
	State.on("panelOpen", function(open)
		gui.Enabled = open and State.data.shop ~= nil
		if not open then
			State.data.shop = nil
		end
		refresh()
	end)
	for _, name in { "Scrap", "Edge", "Vigor" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			refresh()
		end)
	end
end

return Shop
