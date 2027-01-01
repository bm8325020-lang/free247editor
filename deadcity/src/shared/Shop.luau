--!strict
-- What the camp trades for scrap. Shared so the client can draw the list; only the server decides a purchase.
export type Offer = { key: string, seller: string, item: string?, n: number?, upgrade: string?, name: string, desc: string, prices: { number } }

local function item(seller: string, id: string, n: number, price: number, name: string, desc: string): Offer
	return { key = id, seller = seller, item = id, n = n, name = name, desc = desc, prices = { price } }
end

local Shop: { Offer } = {
	item("Celia", "Water", 1, 10, "Garrafa d'água", "+45 sede"),
	item("Celia", "Beans", 1, 10, "Feijão enlatado", "+38 fome"),
	item("Celia", "Bandage", 1, 12, "Bandagem", "+18 vida, estanca sangramento"),
	item("Celia", "Pipe", 1, 30, "Cano de ferro", "Rápido e não quebra"),
	item("Celia", "Backpack", 1, 55, "Mochila", "8 espaços a mais"),

	item("Neto", "Bat", 1, 65, "Taco", "Arco largo, derruba"),
	item("Neto", "Machete", 1, 130, "Facão", "O golpe mais forte"),
	{ key = "Edge", seller = "Neto", upgrade = "Edge", name = "Reforçar armas brancas", desc = "+20% de dano por nível", prices = { 60, 110, 170 } },

	item("Rocha", "Pistol", 1, 100, "Pistola 9mm", "Precisa e barulhenta"),
	item("Rocha", "PistolAmmo", 12, 18, "Munição 9mm x12", "Um carregador"),
	item("Rocha", "Shotgun", 1, 210, "Escopeta", "Devastadora de perto"),
	item("Rocha", "Shells", 6, 26, "Cartuchos x6", "Uma carga"),

	item("Livia", "Medkit", 1, 42, "Kit médico", "+75 vida"),
	item("Livia", "Painkillers", 1, 16, "Analgésico", "+30 vida, na hora"),
	{ key = "Vigor", seller = "Livia", upgrade = "Vigor", name = "Tratamento", desc = "+20 de vida máxima por nível", prices = { 70, 120 } },
}

return Shop
