--!strict
-- Plays one-shot 2D / 3D sounds from the shared catalogue. Keeps a cap so hordes do not flood the mixer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local SoundPlayer = {}
local live = 0
local MAX_LIVE = 28
local holder: Folder

local function build(name: string): Sound?
	local def = Sounds[name]
	if not def then
		warn("SoundPlayer: unknown sound", name)
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = def.ids[math.random(#def.ids)]
	sound.Volume = def.volume
	if def.pitch then
		sound.PlaybackSpeed = def.pitch.Min + math.random() * (def.pitch.Max - def.pitch.Min)
	end
	return sound
end

local function finish(sound: Sound, holderPart: Instance?)
	live += 1
	local done = false
	local function clean()
		if not done then
			done = true
			live -= 1
			if holderPart then
				holderPart:Destroy()
			end
			sound:Destroy()
		end
	end
	sound.Ended:Once(clean)
	task.delay(7, clean)
	sound:Play()
end

function SoundPlayer.play(name: string, volume: number?)
	local sound = build(name)
	if sound then
		sound.Volume *= volume or 1
		sound.Parent = holder
		finish(sound)
	end
end

function SoundPlayer.at(name: string, position: Vector3, volume: number?)
	local def = Sounds[name]
	local camera = workspace.CurrentCamera
	local range = def and def.range or 60
	if live >= MAX_LIVE or not camera or (camera.CFrame.Position - position).Magnitude > range then
		return
	end
	local sound = build(name)
	if not sound then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.WorldPosition = position
	attachment.Parent = workspace.Terrain
	sound.Volume *= volume or 1
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = range * 0.08
	sound.RollOffMaxDistance = range
	sound.Parent = attachment
	finish(sound, attachment)
end

-- Persistent loop; the caller drives its volume.
function SoundPlayer.loop(name: string): Sound
	local sound = build(name) :: Sound
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = holder
	sound:Play()
	return sound
end

function SoundPlayer.start()
	holder = Instance.new("Folder")
	holder.Name = "GameSounds"
	holder.Parent = SoundService
end

return SoundPlayer
