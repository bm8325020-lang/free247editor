--!strict
-- Photographed walls and streets. The map marks its surfaces with empty Texture objects tagged "Picture"; this fills them in.
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Unpack = require(ReplicatedStorage.Shared.Unpack)

local Pictures = {}
local kept = {}

local function load(folder: Instance): any
	local width, height = folder:GetAttribute("Width") :: number, folder:GetAttribute("Height") :: number
	local palette = Unpack.palette(Unpack.bytes((folder:FindFirstChild("Palette") :: StringValue).Value))
	local picture = AssetService:CreateEditableImage({ Size = Vector2.new(width, height) })
	local row, index = 0, 1
	while true do
		local strip = folder:FindFirstChild("Strip" .. index) :: StringValue?
		if not strip then
			break
		end
		local data = Unpack.bytes(strip.Value)
		local rows = buffer.len(data) // width
		picture:WritePixelsBuffer(Vector2.new(0, row), Vector2.new(width, rows), Unpack.pixels(data, 0, rows * width, palette))
		row += rows
		index += 1
	end
	table.insert(kept, picture)
	return Content.fromObject(picture)
end

function Pictures.start()
	local store = ReplicatedStorage:WaitForChild("Pictures", 20)
	if not store then
		return
	end
	-- collected now: later the distance switch may have taken some of them out of the world
	local surfaces: { [string]: { Texture } } = {}
	for _, item in workspace:WaitForChild("Map"):GetDescendants() do
		if item:IsA("Texture") and item:GetAttribute("Pic") then
			local name = item:GetAttribute("Pic") :: string
			surfaces[name] = surfaces[name] or {}
			table.insert(surfaces[name], item)
		end
	end
	task.spawn(function()
		for _, name in { "asphalt", "brickblock", "pavement", "pillars", "plaster", "office", "brick", "tower" } do
			local folder = store:FindFirstChild(name)
			if folder and surfaces[name] then
				local ok, content = pcall(load, folder)
				if ok then
					for _, item in surfaces[name] do
						(item :: any).TextureContent = content
					end
				else
					warn("Pictures:", name, content)
				end
			end
		end
	end)
end

return Pictures
