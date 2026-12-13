extends RefCounted
## Paranormal Event Manager + Event Variation.
## Catalogo dos acontecimentos (os de main._evento e os fisicos de perturbacao.gd)
## e a escolha ponderada que evita repeticao.
##
## Campos de cada evento:
##   int     intensidade: 1 sutil (som longe), 2 medio (algo perto / objeto mexe), 3 forte (ela se mostra)
##   tipo    "som", "fisico", "visual" ou "presenca" (dois do mesmo tipo seguidos pesam menos)
##   zonas   onde o jogador precisa estar ([] = qualquer comodo da casa)
##   recarga segundos minimos antes de poder repetir
##   peso    chance relativa
##   unico   so acontece uma vez por partida
##   caca    pode acontecer com a Coisa cacando (so som e fisico: ela nao pode estar em dois lugares)

const CATALOGO := {
	# --- sutis: a casa "respira"
	"rangido":        {"int": 1, "tipo": "som", "zonas": [], "recarga": 90.0, "peso": 1.0, "caca": true},
	"pedra":          {"int": 1, "tipo": "som", "zonas": [], "recarga": 150.0, "peso": 0.7, "caca": true},
	"uivo":           {"int": 1, "tipo": "som", "zonas": [], "recarga": 240.0, "peso": 0.5, "caca": false},
	"tv_chiado":      {"int": 1, "tipo": "som", "zonas": ["sala", "cozinha", "corredor"], "recarga": 180.0, "peso": 0.7, "caca": true},
	"passos_forro":   {"int": 1, "tipo": "som", "zonas": ["sala", "cozinha", "corredor", "quarto", "banheiro"], "recarga": 120.0, "peso": 1.0, "caca": false},
	"pisca":          {"int": 1, "tipo": "fisico", "zonas": [], "recarga": 100.0, "peso": 1.0, "caca": true},
	"vizinho_ronda":  {"int": 1, "tipo": "presenca", "zonas": [], "recarga": 70.0, "peso": 1.4, "caca": false},
	# --- medios: algo esta aqui
	"batida_parede":  {"int": 2, "tipo": "som", "zonas": [], "recarga": 150.0, "peso": 0.8, "caca": false},
	"porta_bate":     {"int": 2, "tipo": "som", "zonas": ["sala", "corredor", "quarto", "banheiro", "cozinha"], "recarga": 200.0, "peso": 0.8, "caca": true},
	"sussurro_lado":  {"int": 2, "tipo": "som", "zonas": [], "recarga": 300.0, "peso": 0.6, "caca": false},
	"telefone":       {"int": 2, "tipo": "som", "zonas": ["sala", "cozinha", "corredor"], "recarga": 400.0, "peso": 0.5, "caca": false},
	"prato_cai":      {"int": 2, "tipo": "som", "zonas": ["sala", "corredor"], "recarga": 300.0, "peso": 0.5, "caca": true},
	"torneira":       {"int": 2, "tipo": "fisico", "zonas": ["cozinha", "sala"], "recarga": 400.0, "peso": 0.6, "caca": true},
	"chuveiro_liga":  {"int": 2, "tipo": "som", "zonas": ["corredor", "quarto", "banheiro"], "recarga": 400.0, "peso": 0.6, "caca": false},
	"passos_cima":    {"int": 2, "tipo": "som", "zonas": ["sala", "cozinha", "corredor", "quarto", "salao"], "recarga": 240.0, "peso": 0.8, "caca": false},
	"trancado_bate":  {"int": 2, "tipo": "som", "zonas": ["cima"], "recarga": 240.0, "peso": 1.0, "caca": false},
	"quadro_torto":   {"int": 2, "tipo": "fisico", "zonas": ["corredor"], "recarga": 0.0, "peso": 1.0, "unico": true, "caca": true},
	"cadeira_arrasta": {"int": 2, "tipo": "fisico", "zonas": [], "recarga": 260.0, "peso": 1.3, "caca": true},
	"copo_cai":       {"int": 2, "tipo": "fisico", "zonas": ["cozinha", "sala"], "recarga": 0.0, "peso": 1.2, "unico": true, "caca": true},
	"lampada_balanca": {"int": 2, "tipo": "fisico", "zonas": ["corredor", "sala", "quarto", "banheiro"], "recarga": 220.0, "peso": 1.2, "caca": true},
	"porta_abre":     {"int": 2, "tipo": "fisico", "zonas": [], "recarga": 160.0, "peso": 1.3, "caca": true},
	"quadro_cai":     {"int": 2, "tipo": "fisico", "zonas": ["corredor", "sala", "quarto"], "recarga": 0.0, "peso": 0.9, "unico": true, "caca": true},
	"trovao":         {"int": 1, "tipo": "som", "zonas": [], "recarga": 240.0, "peso": 0.5, "caca": true},
	"geladeira_para": {"int": 2, "tipo": "som", "zonas": ["cozinha", "sala", "corredor"], "recarga": 300.0, "peso": 0.9, "caca": true},
	# --- fortes: ela se mostra (ou quase)
	"seguindo":       {"int": 3, "tipo": "presenca", "zonas": [], "recarga": 240.0, "peso": 1.6, "caca": false},
	"respiracao_nuca": {"int": 3, "tipo": "presenca", "zonas": [], "recarga": 420.0, "peso": 0.8, "caca": false},
	"relance_corredor": {"int": 3, "tipo": "visual", "zonas": ["sala", "corredor"], "recarga": 0.0, "peso": 1.0, "unico": true, "caca": false},
	"espia":          {"int": 3, "tipo": "visual", "zonas": ["sala", "corredor", "cozinha", "quarto"], "recarga": 360.0, "peso": 1.0, "caca": false},
	"relance_escada": {"int": 3, "tipo": "visual", "zonas": ["sala"], "recarga": 420.0, "peso": 0.8, "caca": false},
	"vulto_salao":    {"int": 3, "tipo": "visual", "zonas": ["sala"], "recarga": 420.0, "peso": 0.8, "caca": false},
	# --- a casa aprende (memoria.gd): so existem se ela registrou o habito
	"na_frente":        {"int": 2, "tipo": "presenca", "zonas": [], "recarga": 300.0, "peso": 1.4, "caca": false},
	"apaga_luz_habito": {"int": 2, "tipo": "fisico", "zonas": [], "recarga": 300.0, "peso": 1.4, "caca": true},
	"foto_sozinha":     {"int": 2, "tipo": "visual", "zonas": [], "recarga": 0.0, "peso": 1.5, "unico": true, "caca": true},
	# --- cadeias (cadeias.gd): um acontecimento puxa o outro, conforme o jogador reage
	"cadeia_cozinha":   {"int": 2, "tipo": "cadeia", "zonas": [], "recarga": 420.0, "peso": 1.1, "caca": false},
	"cadeia_tv":        {"int": 2, "tipo": "cadeia", "zonas": [], "recarga": 0.0, "peso": 1.3, "unico": true, "caca": false},
	"cadeia_cima":      {"int": 2, "tipo": "cadeia", "zonas": [], "recarga": 480.0, "peso": 1.0, "caca": false},
	"falso":          {"int": 3, "tipo": "som", "zonas": [], "recarga": 0.0, "peso": 0.7, "unico": true, "caca": false},
}

var _ultimo_uso := {}          # id -> tempo (s)
var historico: Array[String] = []
var usados_unicos: Array[String] = []


## Escolhe um evento entre intensidade min..max para o jogador na zona `zona`.
## `pode` (Callable(id) -> bool) aplica as condicoes de cena que so o main sabe.
## `favorita`: o comodo onde o jogador mais passa (memoria.gd). La, a casa age mais.
func escolher(i_min: int, i_max: int, zona: String, agora: float, cacando: bool, pode: Callable, favorita: String = "") -> String:
	var tipo_ultimo := ""
	if not historico.is_empty():
		tipo_ultimo = CATALOGO.get(historico[-1], {}).get("tipo", "")
	var recentes := historico.slice(maxi(0, historico.size() - 4))
	var ids: Array[String] = []
	var pesos: Array[float] = []
	var total := 0.0
	for id: String in CATALOGO:
		var e: Dictionary = CATALOGO[id]
		var it: int = e["int"]
		if it < i_min or it > i_max:
			continue
		if cacando and not e["caca"]:
			continue
		if e.get("unico", false) and id in usados_unicos:
			continue
		if id in recentes:
			continue
		var z: Array = e["zonas"]
		if not z.is_empty() and not zona in z:
			continue
		var desde: float = agora - float(_ultimo_uso.get(id, -99999.0))
		var rec: float = e["recarga"]
		if desde < rec:
			continue
		if not pode.call(id):
			continue
		var p: float = e["peso"]
		if e["tipo"] == tipo_ultimo:
			p *= 0.35
		if favorita != "" and zona == favorita:
			p *= 1.5
		# o que nunca saiu (ou faz tempo) tem mais chance
		p *= clampf(desde / maxf(rec * 3.0, 1.0), 0.3, 1.0) if _ultimo_uso.has(id) else 1.2
		ids.append(id)
		pesos.append(p)
		total += p
	if ids.is_empty():
		return ""
	var r := randf() * total
	for k in ids.size():
		r -= pesos[k]
		if r <= 0.0:
			return ids[k]
	return ids[-1]


func registrar(id: String, agora: float) -> void:
	_ultimo_uso[id] = agora
	historico.append(id)
	if historico.size() > 40:
		historico.pop_front()
	if CATALOGO.has(id) and CATALOGO[id].get("unico", false):
		usados_unicos.append(id)


func intensidade(id: String) -> int:
	return CATALOGO[id]["int"] if CATALOGO.has(id) else 1
