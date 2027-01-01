--!strict
-- Pro Sound Effects library (licensed by Roblox for use in any experience) plus built-in rbxasset sounds.
local function id(n: number): string
	return "rbxassetid://" .. n
end

local Sounds: { [string]: { ids: { string }, volume: number, pitch: NumberRange?, range: number? } } = {
	-- ambience
	WindLeaves = { ids = { id(9116258071) }, volume = 0.35 },
	WindHollow = { ids = { id(9113203785) }, volume = 0.16 },
	Night = { ids = { id(9112764558) }, volume = 0.22 },
	Interior = { ids = { id(9125446564) }, volume = 0.3 },
	Tension = { ids = { id(9112795463) }, volume = 0.5 },
	Crows = { ids = { id(9114009761) }, volume = 0.25 },
	Thunder = { ids = { id(9120018172), id(9120017047), id(9120018216) }, volume = 0.5 },
	DistantMetal = { ids = { id(9116559060), id(9114206224), id(9116636731) }, volume = 0.5, range = 400 },
	Siren = { ids = { id(9112871822) }, volume = 0.1 },

	-- zombies
	ZombieIdle = { ids = { id(9113635074), id(9114663862), id(9120788992), id(9120789029) }, volume = 0.55, pitch = NumberRange.new(0.6, 0.78), range = 70 },
	ZombieAlert = { ids = { id(9120790555), id(9120791326), id(9114624779) }, volume = 1, pitch = NumberRange.new(0.62, 0.8), range = 120 },
	ZombieAttack = { ids = { id(9114624345), id(9114624343), id(9114625030) }, volume = 0.9, pitch = NumberRange.new(0.65, 0.85), range = 80 },
	ZombieDeath = { ids = { id(9114624494), id(9114625192) }, volume = 0.9, pitch = NumberRange.new(0.5, 0.65), range = 80 },
	Listener = { ids = { id(9119300255), id(9125475724) }, volume = 0.7, pitch = NumberRange.new(0.8, 1), range = 90 },
	BodyFall = { ids = { id(9113480915), id(9113469292), id(9113470969) }, volume = 0.7, range = 60 },

	-- combat
	Swing = { ids = { id(9120972321), id(9120972444), id(9120972323) }, volume = 0.6, pitch = NumberRange.new(0.85, 1.1), range = 40 },
	FleshHit = { ids = { id(9114482141), id(9114482300), id(9114482147), id(9114482569) }, volume = 1, pitch = NumberRange.new(0.85, 1.05), range = 70 },
	-- layered under the main hit / shot: weight that a single sample does not have
	Thud = { ids = { id(9113480915), id(9113469292) }, volume = 0.75, pitch = NumberRange.new(1.25, 1.5), range = 60 },
	HeadHit = { ids = { id(9114482141), id(9114482569) }, volume = 1, pitch = NumberRange.new(0.6, 0.7), range = 70 },
	WallHit = { ids = { id(9114148221), id(9120918199) }, volume = 0.6, pitch = NumberRange.new(1.25, 1.5), range = 50 },
	PistolBody = { ids = { id(9117399569) }, volume = 0.55, pitch = NumberRange.new(0.5, 0.56), range = 300 },
	ShotgunBody = { ids = { id(9112912191) }, volume = 0.7, pitch = NumberRange.new(0.5, 0.56), range = 400 },
	Crack = { ids = { id(9120805690) }, volume = 0.6, pitch = NumberRange.new(1.3, 1.5), range = 60 },
	Hurt = { ids = { id(9113487470), id(9113487341) }, volume = 0.9, range = 50 },
	Pistol = { ids = { id(9117399569) }, volume = 1, pitch = NumberRange.new(0.96, 1.05), range = 600 },
	Shotgun = { ids = { id(9112912191) }, volume = 1, pitch = NumberRange.new(0.95, 1.02), range = 700 },
	DryFire = { ids = { id(9118139406) }, volume = 0.7, range = 20 },
	Reload = { ids = { id(9113104176) }, volume = 0.8, range = 30 },
	Shell = { ids = { id(9116357355) }, volume = 0.7, range = 30 },

	-- world
	Door = { ids = { id(9120839010), id(9120839174), id(9120839364) }, volume = 0.6, pitch = NumberRange.new(0.9, 1.1), range = 60 },
	DoorHit = { ids = { id(9114148221), id(9114141047), id(9120918199) }, volume = 1, pitch = NumberRange.new(0.7, 0.9), range = 110 },
	DoorBreak = { ids = { id(9120805690), id(9120805470) }, volume = 1, range = 130 },
	Search = { ids = { id(9113260776), id(9120258581), id(9125756882) }, volume = 0.5, range = 30 },
	Pickup = { ids = { id(9113817566), id(9119079227) }, volume = 0.6, range = 20 },
	Eat = { ids = { id(9114225125) }, volume = 0.7, range = 20 },
	Drink = { ids = { id(9114171957) }, volume = 0.7, range = 20 },
	Bandage = { ids = { id(9113533384) }, volume = 0.7, range = 20 },
	Pills = { ids = { id(9114225109) }, volume = 0.3, range = 20 },
	Flashlight = { ids = { id(9114480271) }, volume = 0.5, range = 15 },
	Radio = { ids = { id(9125774306) }, volume = 0.8, range = 140 },
	Helicopter = { ids = { id(9113417360) }, volume = 0.9, range = 700 },
	Breath = { ids = { id(9125572110) }, volume = 0.35, range = 15 },
	Step = { ids = { "rbxasset://sounds/action_footsteps_plastic.mp3" }, volume = 0.35, range = 40 },
}

return Sounds
