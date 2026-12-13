extends Node
## Analise da experiencia: mede a partida de verdade (no celular de quem joga) para achar
## o que esta chato: tempo sem nada acontecer, objetivo que demora, eventos repetidos,
## comodos onde ninguem vai, descobertas achadas. O resumo aparece no menu de pausa
## ("RELATORIO DA PARTIDA") para quem testa tirar print e mandar.
## Mede so o tempo com o jogador no controle. Timer de 1 s (nada por quadro).

const VAZIO_MIN := 45.0      # segundos sem nada acontecer que contam como "vazio"

var m: Node
var t := 0.0                 # tempo com o jogador no controle
var _ult := 0.0              # ultimo acontecimento
var vazios: Array = []       # [inicio, duracao, zona]
var _vazio_ini := -1.0
var objetivos: Array = []    # [texto, duracao]
var _obj := ""
var _obj_t := 0.0
var eventos: Array[String] = []
var zonas := {}
var descobertas := 0
var novidades := 0          # voltou numa descoberta e ela tinha mudado
var pegos := 0
var escondidas := 0
var sustos := 0
var falas := 0


func _init(main: Node) -> void:
	m = main


func _ready() -> void:
	var tm := Timer.new()
	tm.wait_time = 1.0
	tm.timeout.connect(_tick)
	add_child(tm)
	tm.start()


func _tick() -> void:
	if m.jog == null or not m.jog.controle:
		return
	t += 1.0
	var z: String = m._zona(m.jog.global_position)
	zonas[z] = float(zonas.get(z, 0.0)) + 1.0
	var parado := t - _ult
	if parado >= VAZIO_MIN and _vazio_ini < 0.0:
		_vazio_ini = _ult


## Algo aconteceu (evento, susto, fala, interacao, descoberta, objetivo).
func marcar(tipo: String, nome: String = "") -> void:
	if _vazio_ini >= 0.0:
		vazios.append([_vazio_ini, t - _vazio_ini, m._zona(m.jog.global_position)])
		_vazio_ini = -1.0
	_ult = t
	match tipo:
		"evento":
			eventos.append(nome)
		"descoberta":
			descobertas += 1
		"novidade":
			novidades += 1
		"pego":
			pegos += 1
		"esconder":
			escondidas += 1
		"susto":
			sustos += 1
		"fala":
			falas += 1


func objetivo(texto: String) -> void:
	_obj = texto
	_obj_t = t
	marcar("objetivo")


func objetivo_fim() -> void:
	if _obj != "":
		objetivos.append([_obj, t - _obj_t])
	_obj = ""


func relatorio() -> String:
	var l: Array[String] = []
	l.append("Tempo jogando: %d min %02d s   (ato %d)" % [int(t) / 60, int(t) % 60, m.ato_atual])
	l.append("Tensão agora: %d/100 (%s)" % [m.terror.tensao_100(), m.terror.estado_nome()])
	l.append("O que a casa aprendeu: " + m.memoria.resumo())
	var maior := 0.0
	var onde := ""
	var total_vazio := 0.0
	var lista := vazios.duplicate()
	if _vazio_ini >= 0.0:
		lista.append([_vazio_ini, t - _vazio_ini, m._zona(m.jog.global_position)])
	for v: Array in lista:
		total_vazio += float(v[1])
		if float(v[1]) > maior:
			maior = v[1]
			onde = v[2]
	l.append("Maior tempo sem nada acontecer: %d s %s" % [int(maior), ("(" + onde + ")") if onde != "" else ""])
	l.append("Trechos vazios (+%d s): %d, somando %d s" % [int(VAZIO_MIN), lista.size(), int(total_vazio)])
	var lento := ""
	var lento_t := 0.0
	for o: Array in objetivos:
		if float(o[1]) > lento_t:
			lento_t = o[1]
			lento = o[0]
	if lento != "":
		l.append("Objetivo mais demorado: %d s — %s" % [int(lento_t), lento])
	var rep := 0
	for i in range(1, eventos.size()):
		if eventos[i] == eventos[i - 1]:
			rep += 1
	l.append("Eventos da casa: %d (repetidos seguidos: %d)   Sustos fortes: %d" % [eventos.size(), rep, sustos])
	l.append("Descobertas: %d de %d (+%d que mudaram)   Pego: %d   Escondeu: %d" % [descobertas, m.descobertas.LISTA.size(), novidades, pegos, escondidas])
	var zs := zonas.keys()
	zs.sort_custom(func(a: String, b: String) -> bool: return float(zonas[a]) > float(zonas[b]))
	var partes: Array[String] = []
	for z: String in zs.slice(0, 4):
		partes.append("%s %d%%" % [z, int(100.0 * float(zonas[z]) / maxf(t, 1.0))])
	l.append("Onde mais ficou: " + ", ".join(partes))
	var nunca: Array[String] = []
	for z: String in ["sala", "cozinha", "corredor", "quarto", "banheiro", "cima", "salao", "biblioteca", "hospedes"]:
		if not zonas.has(z):
			nunca.append(z)
	if not nunca.is_empty():
		l.append("Nunca entrou: " + ", ".join(nunca))
	return "\n".join(l)
