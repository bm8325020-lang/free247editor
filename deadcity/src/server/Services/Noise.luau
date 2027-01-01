--!strict
-- Noise bus: anything loud emits here; zombies subscribe. Keeps combat/doors unaware of AI.
local Noise = {}
local listeners: { (Vector3, number, Player?) -> () } = {}

function Noise.onNoise(callback: (Vector3, number, Player?) -> ())
	table.insert(listeners, callback)
end

function Noise.emit(position: Vector3, radius: number, source: Player?)
	for _, callback in listeners do
		callback(position, radius, source)
	end
end

return Noise
