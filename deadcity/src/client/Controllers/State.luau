--!strict
-- Small observable store shared by the client controllers.
local State = {
	playing = false, -- a run is in progress (not in menus)
	panelOpen = false, -- inventory open: releases the mouse, blocks attacks
	shop = nil :: string?, -- who the player is trading with; shares panelOpen with the backpack
	aiming = false,
	crouching = false,
	sprinting = false,
	touch = false,
	inventory = { slots = {}, capacity = 12, equipped = "Fists" } :: any,
	objective = { phase = "parts", installed = {}, timeLeft = 0, chapter = "", title = "", steps = {}, label = "", tone = "normal" } :: any,
	faceCameraUntil = 0, -- character turns to the camera until this time
	dead = false,
	cameraYaw = 0,
	hitAt = 0, -- last confirmed hit, for the hit marker
	hitLethal = false,
	meleeTarget = nil :: BasePart?, -- who the current swing is meant for
	bloom = 0, -- extra spread from firing fast, 0..1
}

local listeners: { [string]: { (any) -> () } } = {}

local api = { data = State }

function api.on(key: string, callback: (any) -> ())
	listeners[key] = listeners[key] or {}
	table.insert(listeners[key], callback)
end

function api.set(key: string, value: any)
	(State :: any)[key] = value
	for _, callback in listeners[key] or {} do
		callback(value)
	end
end

return api
