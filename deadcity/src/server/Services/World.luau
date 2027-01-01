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
			local dt = task.wait(0.5)
			-- nights pass 1.6x faster so nobody waits in the dark for too long
			local clock = Lighting.ClockTime
			local rate = if clock < 5.5 or clock > 19 then 1.6 elseif clock > 16 and clock < 18.2 then Config.GoldenRate else 1
			Lighting.ClockTime = (clock + dt * 24 / Config.DayLength * rate) % 24
		end
	end)
end

return World
