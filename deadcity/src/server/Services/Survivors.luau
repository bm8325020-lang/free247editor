--!strict
-- The people of the campaign. Each one waits somewhere in the city until freed, then works at the camp.
-- Talking to them out there calls for help (Objective decides what happens); at the camp it opens the trade list.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Story = require(Shared.Story)

local Survivors = {}
type Person = { model: Model?, prompt: ProximityPrompt?, home: boolean, at: Vector3 }
local people: { [string]: Person } = {}
local plea: ((string) -> ())? = nil

function Survivors.onPlea(callback: (string) -> ())
	plea = callback
end

function Survivors.isHome(who: string): boolean
	return people[who] ~= nil and people[who].home
end

function Survivors.position(who: string): Vector3
	return people[who].at
end

local function campSpot(who: string): CFrame?
	for _, spot in CollectionService:GetTagged("CampSpot") do
		if spot.Name == who and spot:IsA("BasePart") then
			return spot.CFrame
		end
	end
	return nil
end

-- Stands `who` on whatever floor is under the point, facing where the CFrame looks.
local function put(who: string, where: CFrame, home: boolean)
	local person = people[who]
	if person.model then
		person.model:Destroy()
	end
	local templates = ReplicatedStorage:FindFirstChild("Survivors")
	local template = templates and templates:FindFirstChild(who)
	person.home = home
	if not template or not template:IsA("Model") then
		warn("Survivors: no model for", who)
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }
	local ground = workspace:Raycast(where.Position + Vector3.new(0, 1.5, 0), Vector3.new(0, -12, 0), params)
	local floor = if ground then ground.Position.Y else where.Position.Y
	local model = template:Clone()
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	model:PivotTo(CFrame.new(where.Position.X, floor + root.Size.Y / 2 + 2, where.Position.Z) * where.Rotation)
	root.Anchored = true
	model:SetAttribute("Home", home)
	model:AddTag("Survivor")
	model.Parent = workspace.Dynamic
	person.model = model
	person.at = root.Position

	local info = Story.People[who]
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = if home then "Negociar" else "Ajudar"
	prompt.ObjectText = if home and info.role ~= "" then `{info.name} · {info.role}` else info.name
	prompt.HoldDuration = if home then 0 else 0.8
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = root
	prompt.Triggered:Connect(function(player)
		if person.home then
			Net.get("Shop"):FireClient(player, who)
		elseif plea then
			prompt.Enabled = false
			plea(who)
		end
	end)
	person.prompt = prompt
end

-- The call for help failed: it can be asked for again.
function Survivors.ready(who: string)
	local prompt = people[who].prompt
	if prompt then
		prompt.Enabled = true
	end
end

function Survivors.free(who: string)
	local person = people[who]
	person.home = true
	local model = person.model
	person.model = nil
	if model then -- says goodbye, then leaves while nobody is looking closely
		task.delay(7, function()
			model:Destroy()
		end)
	end
	local spot = campSpot(who)
	if spot then
		put(who, spot, true)
	end
end

function Survivors.reset()
	for _, mission in Story.Missions do
		put(mission.who, CFrame.new(mission.whoAt) * CFrame.Angles(0, math.rad(200), 0), false)
	end
end

function Survivors.start()
	for who in Story.People do
		people[who] = { model = nil, prompt = nil, home = false, at = Vector3.zero }
	end
	for _, mission in Story.Missions do -- floors are where the map hides things
		local best, near = mission.whoAt, 30
		for _, spot in CollectionService:GetTagged("QuestSpot") do
			if spot:IsA("BasePart") and (spot.Position - mission.whoAt).Magnitude < near then
				best, near = spot.Position, (spot.Position - mission.whoAt).Magnitude
			end
		end
		mission.whoAt = best
	end
	local desk = campSpot("Celia")
	if desk then
		put("Celia", desk, true)
	end
	Survivors.reset()
end

return Survivors
