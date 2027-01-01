--!strict
-- Hinged doors. Map doors are Models tagged "Door": a Panel part, a pivot attribute and optional boards.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Noise = require(script.Parent.Noise)
local PlayerData = require(script.Parent.PlayerData)

local Doors = {}
type Door = { model: Model, panel: BasePart, hinge: CFrame, offset: CFrame, open: boolean, health: number, moving: boolean, prompt: ProximityPrompt, full: number }
local doors: { [Instance]: Door } = {}

-- True when the leaf would end up inside a wall or a piece of furniture on that side.
local function blocked(door: Door, side: number): boolean
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = { door.model, workspace:FindFirstChild("Zombies") or door.model }
	params.RespectCanCollide = true
	for _, degrees in { 60, 95 } do
		local cf = door.hinge * CFrame.Angles(0, math.rad(degrees) * side, 0) * door.offset
		-- the middle of the leaf only: its edges always touch the frame and the floor
		for _, part in workspace:GetPartBoundsInBox(cf, door.panel.Size * Vector3.new(0.6, 0.5, 0.8), params) do
			local character = part:FindFirstAncestorOfClass("Model")
			if not (character and character:FindFirstChildOfClass("Humanoid")) then
				return true
			end
		end
	end
	return false
end

local function setOpen(door: Door, open: boolean, awayFrom: Vector3?)
	if door.moving or door.open == open then
		return
	end
	door.moving = true
	door.open = open
	door.model:SetAttribute("Open", open)
	local side = 1
	if open and awayFrom then
		side = if door.hinge:PointToObjectSpace(awayFrom).Z > 0 then 1 else -1
		if blocked(door, side) and not blocked(door, -side) then
			side = -side
		end
	end
	local goal = if open then door.hinge * CFrame.Angles(0, math.rad(95) * side, 0) * door.offset else door.hinge * door.offset
	-- a swinging panel must not shove characters through walls
	door.panel.CanCollide = false
	local tween = TweenService:Create(door.panel, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { CFrame = goal })
	tween:Play()
	door.prompt.ActionText = if open then "Fechar" else "Abrir"
	Net.get("Effect"):FireAllClients("sound", { name = "Door", position = door.panel.Position })
	task.delay(0.5, function()
		-- an open leaf stays walk-through: it would pinch the doorway for agents and trap players behind it
		door.panel.CanCollide = not open
		door.moving = false
	end)
end

function Doors.get(part: Instance): Door?
	local door = doors[part]
	return if door and not door.open and door.health > 0 then door else nil
end

-- Closest closed door an agent at `position` could be stuck on.
function Doors.near(position: Vector3, reach: number): Door?
	local best, bestDistance = nil, reach
	for panel, door in doors do
		if not door.open and door.health > 0 then
			local offset = (panel :: BasePart).Position - position
			if math.abs(offset.Y) < 5 then
				local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
				if distance < bestDistance then
					best, bestDistance = door, distance
				end
			end
		end
	end
	return best
end

-- Doorways stay known after the door is gone, so routes can be centred on them.
export type Opening = { center: Vector3, normal: Vector3, half: number }
Doors.openings = {} :: { Opening }

-- Zombies pound on closed doors until they give in.
function Doors.hit(door: Door, damage: number)
	if door.health <= 0 then
		return
	end
	local hold = (door.model:GetAttribute("Hold") :: number?) or 0 -- a door the scene keeps shut for now
	door.health = math.max(hold, door.health - damage)
	local position = door.panel.Position
	Noise.emit(position, Config.Noise.Door, nil)
	if door.health > 0 then
		-- planks nailed across it come off one by one
		local boards = {}
		for _, item in door.model:GetChildren() do
			if item.Name == "Board" and item:IsA("BasePart") then
				table.insert(boards, item)
			end
		end
		local loose = nil
		local total = (door.model:GetAttribute("Boards") :: number?) or #boards
		door.model:SetAttribute("Boards", total)
		if #boards > 0 and door.health / door.full < #boards / (total + 1) then
			local board = boards[1]
			loose = { cframe = board.CFrame, size = board.Size, color = board.Color }
			board:Destroy()
		end
		Net.get("Effect"):FireAllClients("doorhit", { position = position, panel = door.panel, board = loose })
		return
	end
	Noise.emit(position, Config.Noise.DoorBreak, nil)
	Net.get("Effect"):FireAllClients("doorbreak", { position = position, cframe = door.panel.CFrame, size = door.panel.Size, color = door.panel.Color })
	doors[door.panel] = nil
	door.model:Destroy()
end

local function register(model: Instance)
	local panel = model:FindFirstChild("Panel")
	if not model:IsA("Model") or not panel or not panel:IsA("BasePart") or doors[panel] then
		return
	end
	local hinge = panel.CFrame * CFrame.new(-panel.Size.X / 2, 0, 0)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Abrir"
	prompt.ObjectText = "Porta"
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = panel
	local door: Door = {
		model = model,
		panel = panel,
		hinge = hinge,
		offset = hinge:ToObjectSpace(panel.CFrame),
		open = false,
		health = (model:GetAttribute("Health") :: number?) or 100,
		full = (model:GetAttribute("Health") :: number?) or 100,
		moving = false,
		prompt = prompt,
	}
	doors[panel] = door
	local normal = panel.CFrame.LookVector
	table.insert(Doors.openings, { center = panel.Position, normal = Vector3.new(normal.X, 0, normal.Z).Unit, half = panel.Size.X / 2 })
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character.PrimaryPart
		if model:FindFirstChild("Board") then
			PlayerData.notify(player, "A porta está pregada por dentro.", "warn")
		elseif root then
			setOpen(door, not door.open, root.Position)
			Noise.emit(panel.Position, Config.Noise.Door, player)
		end
	end)
	if model:GetAttribute("StartOpen") then
		setOpen(door, true, (hinge * CFrame.new(0, 0, 3)).Position)
	end
end

-- Puts a door back (the first house is used by every new run).
function Doors.add(model: Model)
	local panel = model:FindFirstChild("Panel") :: BasePart
	local known = #Doors.openings
	register(model)
	-- the opening itself was already on the list
	if #Doors.openings > known then
		for index = 1, known do
			if (Doors.openings[index].center - panel.Position).Magnitude < 1 then
				table.remove(Doors.openings)
				break
			end
		end
	end
end

function Doors.forget(model: Instance)
	local panel = model:FindFirstChild("Panel")
	if panel then
		doors[panel] = nil
	end
	model:Destroy()
end

function Doors.start()
	for _, model in CollectionService:GetTagged("Door") do
		register(model)
	end
end

return Doors
