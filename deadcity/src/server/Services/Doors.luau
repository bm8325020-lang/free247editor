--!strict
-- Hinged doors. Map doors are Models tagged "Door": a Panel part, a pivot attribute and optional boards.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Noise = require(script.Parent.Noise)

local Doors = {}
type Door = { model: Model, panel: BasePart, hinge: CFrame, offset: CFrame, open: boolean, health: number, moving: boolean, prompt: ProximityPrompt }
local doors: { [Instance]: Door } = {}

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
	end
	local goal = if open then door.hinge * CFrame.Angles(0, math.rad(95) * side, 0) * door.offset else door.hinge * door.offset
	-- a swinging panel must not shove characters through walls
	door.panel.CanCollide = false
	local tween = TweenService:Create(door.panel, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { CFrame = goal })
	tween:Play()
	door.prompt.ActionText = if open then "Fechar" else "Abrir"
	Net.get("Effect"):FireAllClients("sound", { name = "Door", position = door.panel.Position })
	task.delay(0.5, function()
		door.panel.CanCollide = true
		door.moving = false
	end)
end

function Doors.get(part: Instance): Door?
	local door = doors[part]
	return if door and not door.open and door.health > 0 then door else nil
end

-- Zombies pound on closed doors until they give in.
function Doors.hit(door: Door, damage: number)
	if door.health <= 0 then
		return
	end
	door.health -= damage
	local position = door.panel.Position
	Noise.emit(position, Config.Noise.Door, nil)
	if door.health > 0 then
		Net.get("Effect"):FireAllClients("doorhit", { position = position, panel = door.panel })
		return
	end
	Noise.emit(position, Config.Noise.DoorBreak, nil)
	Net.get("Effect"):FireAllClients("doorbreak", { position = position })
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
		moving = false,
		prompt = prompt,
	}
	doors[panel] = door
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character.PrimaryPart
		if root then
			setOpen(door, not door.open, root.Position)
			Noise.emit(panel.Position, Config.Noise.Door, player)
		end
	end)
	if model:GetAttribute("StartOpen") then
		setOpen(door, true, (hinge * CFrame.new(0, 0, 3)).Position)
	end
end

function Doors.start()
	for _, model in CollectionService:GetTagged("Door") do
		register(model)
	end
end

return Doors
