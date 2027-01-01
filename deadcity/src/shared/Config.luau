--!strict
-- Central tuning. Every gameplay number that a designer may want to change lives here.
local Config = {}

Config.Player = {
	WalkSpeed = 11,
	SprintSpeed = 19,
	CrouchSpeed = 6,
	AimSpeed = 7,
	MaxStamina = 100,
	StaminaDrain = 13, -- per second while sprinting
	StaminaRegen = 16,
	StaminaMinToSprint = 15,
	HungerDrain = 100 / (22 * 60), -- full to empty in 22 minutes
	ThirstDrain = 100 / (16 * 60),
	SprintNeedsMultiplier = 1.8,
	StarveDamage = 1.2, -- per second at zero
	RegenPerSecond = 0.7,
	RegenNeedsAbove = 55,
	BleedDamage = 1.1,
	GraceTime = 180, -- seconds of a life during which zombies hit softer, back to full strength over the next GraceFade
	GraceFade = 120,
	GraceScale = 0.6,
	PackHitWindow = 0.7, -- a hit this soon after another one only does PackHitScale of its damage
	PackHitScale = 0.35,
	BaseSlots = 12,
	BackpackSlots = 20,
}

-- Radius (studs) at which a noise can be heard by a zombie with normal hearing.
Config.Noise = {
	Walk = 13,
	Sprint = 34,
	Crouch = 3,
	Melee = 20,
	Door = 20,
	DoorBreak = 45,
	Search = 11,
	Pistol = 130,
	Shotgun = 175,
}

Config.Zombies = {
	MaxActive = 34,
	MaxPerPlayer = 22,
	SpawnMin = 75,
	SpawnMax = 210,
	UnseenDistance = 120, -- beyond this a spawn may happen inside the view cone
	DespawnDistance = 300,
	GroupCooldown = 260, -- seconds before a cleared group may come back
	SpawnInterval = 1.2,
	CorpseTime = 14,
	AgentRadius = 1.5,
	AgentHeight = 5,
}

Config.ZombieTypes = {
	Walker = {
		Health = 100, WalkSpeed = 4.5, ChaseSpeed = 10, Damage = 13, AttackRange = 4.6, AttackCooldown = 1.5,
		Windup = 0.5, Vision = 62, Hearing = 1, Fov = 115, Scale = 1, BleedChance = 0.22, Weight = 62,
	},
	Runner = {
		Health = 65, WalkSpeed = 6, ChaseSpeed = 17.2, Damage = 9, AttackRange = 4.4, AttackCooldown = 1.1,
		Windup = 0.35, Vision = 75, Hearing = 1.1, Fov = 125, Scale = 0.96, BleedChance = 0.28, Weight = 20,
	},
	Brute = {
		Health = 340, WalkSpeed = 4, ChaseSpeed = 9, Damage = 30, AttackRange = 6, AttackCooldown = 2.3,
		Windup = 0.75, Vision = 55, Hearing = 0.9, Fov = 110, Scale = 1.32, BleedChance = 0.45, Weight = 6,
	},
	-- Blind. Ignores sight completely but hears almost everything: crouch or be found.
	Listener = {
		Health = 130, WalkSpeed = 4, ChaseSpeed = 15.5, Damage = 20, AttackRange = 4.6, AttackCooldown = 1.4,
		Windup = 0.45, Vision = 0, Hearing = 2.1, Fov = 0, Scale = 1.05, BleedChance = 0.5, Weight = 12,
	},
}

Config.Loot = {
	ContainerRespawn = 9 * 60,
	PickupRespawn = 7 * 60,
}

Config.Objective = {
	SiegeDuration = 95,
	SiegeZombies = 15,
	SiegePerExtraPlayer = 6,
	-- one entry per wave: it starts as something a pipe can handle and ends with the one you should have saved shells for
	SiegeKinds = { "Walker,Walker,Runner", "Walker,Walker,Runner", "Walker,Runner", "Walker,Runner,Listener", "Walker,Runner,Brute" },
	ExtractionHold = 6,
	RestartDelay = 75,
}

Config.Camp = {
	SafeRadius = 38, -- zombies lose interest in whoever stands inside
	GuardRange = 88, -- the lookout shoots what gets this close
	GuardInterval = 1.5,
	Regen = 2.5, -- health per second while resting here
}

-- Scrap is the camp's money.
Config.Scrap = { Kill = { Walker = 5, Runner = 8, Listener = 10, Brute = 30 }, Search = NumberRange.new(2, 5), Rescue = 30, Mission = 45, LostOnDeath = 0.15 }
Config.Upgrade = { Edge = 0.2, Vigor = 20 }
Config.Rescue = { Zombies = 4, PerExtraPlayer = 2, MaxTime = 50 }

Config.DayLength = 32 * 60 -- real seconds per in-game day
Config.StartClock = 16.3 -- a run opens in low golden light
Config.GoldenRate = 0.35 -- clock speed between 16h and 18.2h, so that light lasts as long as the old afternoon did

Config.Shove = { Cooldown = 1.05, Stamina = 11, Range = 6.2, Arc = 110, MaxTargets = 3, Knockback = 34, Stagger = 0.9, Floor = 0.35 }

-- The first minutes: a boarded house, one weak weapon and something at the door.
Config.Opening = {
	Enabled = true,
	FirstHit = 2.4, -- seconds after the spawn until the zombie outside starts on the door
	DoorHealth = 70,
	DoorHold = 30, -- the door cannot drop below this until someone in the house has swung a weapon
	FirstHealth = 60, -- the first zombie falls in three blows
	Mercy = 0.4, -- share of the damage that gets through while the first zombie lives
	MercyAfter = 0.6, -- and until the house is left behind
	LowestHealth = 25, -- the first zombie hurts, it does not kill
	Reinforcements = 2,
	SecondWaveAfter = 10, -- seconds after the first zombie falls
	SecondWaveLatest = 45, -- seconds after the door gives in, if the first one is still up
	SafeDistance = 48, -- the scene ends when the player gets this far from the house
	MaxTime = 90,
}

return Config
