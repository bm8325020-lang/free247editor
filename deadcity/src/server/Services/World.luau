--!strict
-- Day / night clock. The server owns time; clients only dress it up.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local World = {}

-- A fresh solo run always opens with the same light.
function World.restartDay()
	Lighting.ClockTime = Config.StartClock
end

function World.start()
	Lighting.ClockTime = Config.StartClock
	task.spawn(function()
		while true do
			local dt = task.wait(1)
			-- one long night: it creeps towards dawn and waits there until the helicopter comes
			local hours = (Lighting.ClockTime - Config.StartClock) % 24
			if hours < Config.NightHours then
				Lighting.ClockTime = (Lighting.ClockTime + dt * Config.NightHours / Config.NightLength) % 24
			end
		end
	end)
end

return World
