--!strict
-- The campaign: who is out there, what each place holds and what gets said. Text only; the rules live in Objective.
export type Line = { string }
export type Mission = {
	part: string, -- quest item found there
	who: string, -- survivor held there
	title: string,
	place: string,
	brief: string,
	area: Vector3, -- centre of the place
	partAt: { Vector3 }, -- hiding places, snapped to the nearest QuestSpot of the map
	whoAt: Vector3,
	plea: { Line },
	thanks: { Line },
}

local Story = {}

-- string.upper leaves accented letters alone
local ACCENTS = { ["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["é"] = "É", ["ê"] = "Ê", ["í"] = "Í", ["ó"] = "Ó", ["ô"] = "Ô", ["õ"] = "Õ", ["ú"] = "Ú", ["ç"] = "Ç" }
function Story.upper(text: string): string
	return (text:upper():gsub("[\195][\128-\191]", ACCENTS))
end

Story.People = {
	Celia = { name = "Célia", role = "Suprimentos" },
	Neto = { name = "Neto", role = "Oficina" },
	Rocha = { name = "Sargento Rocha", role = "Arsenal" },
	Livia = { name = "Doutora Lívia", role = "Enfermaria" },
	Pilot = { name = "Piloto", role = "" },
	Radio = { name = "Rádio", role = "" },
} :: { [string]: { name: string, role: string } }

Story.Missions = {
	{
		part = "Battery", who = "Neto", title = "A OFICINA", place = "POSTO", brief = "Neto foi buscar a bateria na oficina do posto e não voltou.",
		area = Vector3.new(-110, 2, 160), partAt = { Vector3.new(-142, 2, 157), Vector3.new(-51, 2, 177) }, whoAt = Vector3.new(-91, 2, 187),
		plea = { { "Neto", "Fala baixo! Eles estão do lado de fora. Se eu sair daqui, eles vêm." } },
		thanks = { { "Neto", "Achei que ia morrer aqui dentro. A bateria ainda está na oficina, pega ela." }, { "Neto", "Vou pro acampamento com as ferramentas. Lá eu reforço a sua arma." } },
	},
	{
		part = "Antenna", who = "Rocha", title = "A DELEGACIA", place = "DELEGACIA", brief = "O sargento Rocha parou de responder. O módulo de antena está com ele.",
		area = Vector3.new(119, 2, -130), partAt = { Vector3.new(95, 2, -167) }, whoAt = Vector3.new(155, 2, -121),
		plea = { { "Rocha", "Não sou um deles. Me cobre que eu abro caminho. Estão vindo!" } },
		thanks = { { "Rocha", "Doze anos neste prédio. Hoje saio pela última vez." }, { "Rocha", "O módulo de antena ficou nos fundos. Te espero no acampamento com o que sobrou do arsenal." } },
	},
	{
		part = "Fuse", who = "Livia", title = "O HOSPITAL", place = "HOSPITAL", brief = "Alguém pisca uma lanterna no hospital. O gerador de lá tem o fusível.",
		area = Vector3.new(361, 2, -150), partAt = { Vector3.new(415, 2, -153) }, whoAt = Vector3.new(305, 2, -171),
		plea = { { "Livia", "Você está ferido? Não? Então fica na porta. O barulho acordou a ala inteira." } },
		thanks = { { "Livia", "Fiquei até o último paciente. Não tem mais ninguém para tratar aqui." }, { "Livia", "O fusível é do gerador, na outra ala. No acampamento eu cuido de vocês." } },
	},
} :: { Mission }

Story.Lines = {
	arrive = {
		{ "Celia", "Você veio da rua de cima? Achei que não tinha sobrado ninguém lá." },
		{ "Celia", "A torre 89.7 ainda tem gerador. Com três peças ela volta a falar, e alguém vem nos buscar." },
		{ "Celia", "O Neto foi atrás da primeira e não voltou. Comece por ele. Pega um cano antes de sair." },
	},
	back = { { "Celia", "Te acharam caído e trouxeram de volta. Sua mochila ficou lá." } },
	allParts = { { "Celia", "Temos as três peças. Se abasteça aqui antes de subir: quando a torre falar, eles vão ouvir." } },
	ready = { { "Radio", "Gerador ligado. Transmissor pronto. Só ligue quando estiver preparado." } },
	siege = { { "Pilot", "89.7, recebido. Estou a noventa segundos. Segurem a torre." }, { "Celia", "Eles estão subindo o morro. Não deixa entrar!" } },
	failed = { { "Celia", "A torre caiu, mas o transmissor está inteiro. Dá para tentar de novo." } },
	extraction = { { "Pilot", "Vejo vocês. Vou pousar no heliponto militar. Corram, não posso esperar muito." } },
} :: { [string]: { Line } }

return Story
