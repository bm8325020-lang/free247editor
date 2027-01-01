--!strict
-- Weapon stats, shared so the client can predict and the server can validate with the same numbers.
export type Weapon = {
	class: string, -- "melee" | "gun"
	damage: number,
	cooldown: number,
	range: number,
	noise: string,
	-- melee
	windup: number?,
	arc: number?,
	maxTargets: number?,
	knockback: number?,
	stamina: number?,
	uses: number?, -- hits before it breaks
	floors: number?, -- chance that the third blow of a combo knocks the target down
	-- gun
	ammo: string?,
	magazine: number?,
	reload: number?,
	reloadPerShell: boolean?,
	pellets: number?,
	spread: number?, -- degrees, hip
	aimSpread: number?,
	recoil: number?,
	headMultiplier: number?,
}

local Weapons: { [string]: Weapon } = {
	Fists = { class = "melee", damage = 11, cooldown = 0.6, range = 5, noise = "Crouch", windup = 0.13, arc = 70, maxTargets = 1, knockback = 9, stamina = 6, headMultiplier = 1 },
	ChairLeg = { class = "melee", damage = 19, cooldown = 0.62, range = 5.6, noise = "Melee", windup = 0.17, arc = 75, maxTargets = 1, knockback = 12, stamina = 7, headMultiplier = 1, uses = 14, floors = 0.25 },
	Pipe = { class = "melee", damage = 34, cooldown = 0.72, range = 6, noise = "Melee", windup = 0.2, arc = 80, maxTargets = 2, knockback = 15, stamina = 9, headMultiplier = 1, floors = 0.55 },
	Bat = { class = "melee", damage = 44, cooldown = 0.95, range = 6.8, noise = "Melee", windup = 0.27, arc = 110, maxTargets = 3, knockback = 26, stamina = 13, headMultiplier = 1, floors = 0.85 },
	Machete = { class = "melee", damage = 60, cooldown = 0.78, range = 6.2, noise = "Melee", windup = 0.2, arc = 85, maxTargets = 2, knockback = 9, stamina = 10, headMultiplier = 1 },
	Pistol = { class = "gun", damage = 36, cooldown = 0.2, range = 300, noise = "Pistol", ammo = "PistolAmmo", magazine = 12, reload = 1.6, pellets = 1, spread = 2.4, aimSpread = 0.35, recoil = 1.1, headMultiplier = 2.9 },
	Shotgun = { class = "gun", damage = 19, cooldown = 0.95, range = 90, noise = "Shotgun", ammo = "Shells", magazine = 6, reload = 0.55, reloadPerShell = true, pellets = 8, spread = 5.5, aimSpread = 3.6, recoil = 3.2, headMultiplier = 1.6 },
}

return Weapons
