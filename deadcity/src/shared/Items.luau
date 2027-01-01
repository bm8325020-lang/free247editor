--!strict
-- Item catalogue. `kind` decides what the "use" button does.
export type Item = {
	name: string,
	desc: string,
	kind: string,
	stack: number,
	hunger: number?,
	thirst: number?,
	heal: number?,
	stopsBleed: boolean?,
	useTime: number?,
	sound: string?,
}

local Items: { [string]: Item } = {
	Beans = { name = "Feijão enlatado", desc = "Frio, mas mata a fome.", kind = "food", stack = 4, hunger = 38, useTime = 2, sound = "Eat" },
	Soup = { name = "Sopa em lata", desc = "Alimenta e hidrata um pouco.", kind = "food", stack = 4, hunger = 28, thirst = 12, useTime = 2, sound = "Eat" },
	Chips = { name = "Salgadinho", desc = "Crocante. Dá sede.", kind = "food", stack = 5, hunger = 16, thirst = -6, useTime = 1.4, sound = "Eat" },
	Water = { name = "Garrafa d'água", desc = "Água lacrada. Vale ouro.", kind = "drink", stack = 4, thirst = 45, useTime = 1.6, sound = "Drink" },
	Soda = { name = "Refrigerante", desc = "Quente e sem gás.", kind = "drink", stack = 4, thirst = 24, hunger = 5, useTime = 1.4, sound = "Drink" },

	Bandage = { name = "Bandagem", desc = "Estanca o sangramento.", kind = "medical", stack = 5, heal = 18, stopsBleed = true, useTime = 2.2, sound = "Bandage" },
	Medkit = { name = "Kit médico", desc = "Recupera quase toda a vida.", kind = "medical", stack = 2, heal = 75, stopsBleed = true, useTime = 4, sound = "Bandage" },
	Painkillers = { name = "Analgésico", desc = "Alívio rápido.", kind = "medical", stack = 4, heal = 30, useTime = 1, sound = "Pills" },

	PistolAmmo = { name = "Munição 9mm", desc = "Balas de pistola.", kind = "ammo", stack = 48 },
	Shells = { name = "Cartuchos cal. 12", desc = "Munição de escopeta.", kind = "ammo", stack = 24 },

	ChairLeg = { name = "Pé de cadeira", desc = "Melhor que nada. Não vai durar.", kind = "weapon", stack = 1 },
	Pipe = { name = "Cano de ferro", desc = "Rápido e confiável.", kind = "weapon", stack = 1 },
	Bat = { name = "Taco", desc = "Arco largo, derruba o alvo.", kind = "weapon", stack = 1 },
	Machete = { name = "Facão", desc = "Corta fundo.", kind = "weapon", stack = 1 },
	Pistol = { name = "Pistola 9mm", desc = "Precisa. Barulhenta.", kind = "weapon", stack = 1 },
	Shotgun = { name = "Escopeta", desc = "Devastadora de perto. Acorda o quarteirão.", kind = "weapon", stack = 1 },

	Cloth = { name = "Pano", desc = "2 panos viram 1 bandagem.", kind = "material", stack = 8 },
	Backpack = { name = "Mochila", desc = "Mais espaço para carregar.", kind = "gear", stack = 1 },

	Battery = { name = "Bateria automotiva", desc = "Peça do transmissor.", kind = "quest", stack = 1 },
	Antenna = { name = "Módulo de antena", desc = "Peça do transmissor.", kind = "quest", stack = 1 },
	Fuse = { name = "Fusível industrial", desc = "Peça do transmissor.", kind = "quest", stack = 1 },
}

return Items
