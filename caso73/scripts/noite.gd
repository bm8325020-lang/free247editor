extends Node
## A noite sem roteiro (Ato 3, antes das luzes): a energia cai, a Coisa arrancou os
## fusiveis e espalhou pela casa. Lugares sorteados a cada partida: fusiveis, pilhas da
## lanterna, paginas do diario da menina (uma delas tem o codigo do cadeado). A Coisa
## patrulha, ouve passo correndo, imita o Rafa, e a casa muda quando voce nao olha.
## main.gd cria este no e chama os metodos; aqui nao tem nada do roteiro dos atos.

const Casa := preload("res://scripts/casa.gd")
const Y2 := Casa.Y2

## Lugares no chao (ou em cima de um movel) onde um item pode cair. Todos alcancaveis
## e conferidos pelo teste "teste-pontos" (foto + colisao).
const PONTOS := {
	"sala_sofa": Vector3(1.55, 0, 3.55),
	"sala_escada": Vector3(2.9, 0, 0.45),
	"cozinha_fogao": Vector3(6.1, 0, 3.9),
	"cozinha_meio": Vector3(7.4, 0, 1.4),
	"corredor_fim": Vector3(4.3, 0, -5.0),
	"quarto_canto": Vector3(1.1, 0, -1.05),
	"banheiro": Vector3(2.2, 0, -4.2),
	"quintal_muro": Vector3(7.8, 0, -3.3),
	"quintal_tanque": Vector3(6.4, 0, -0.9),
	"salao_tapete": Vector3(-3.0, 0, 1.0),
	"salao_oratorio": Vector3(-6.6, 0, 3.7),
	"biblioteca_mesa": Vector3(-10.0, 0.8, 0.95),
	"biblioteca_fundo": Vector3(-11.8, 0, 3.6),
	"hospedes_cama": Vector3(-2.8, 0, -3.0),
	"hospedes_porta": Vector3(-6.4, 0, -0.9),
	"cima_corredor": Vector3(5.6, Y2, 1.1),
	"cima_pais": Vector3(1.0, Y2, 2.3),
	"oeste_corredor": Vector3(-6.2, Y2, 0.7),
	"oeste_suite": Vector3(-1.9, Y2, 2.6),
	"oeste_criancas": Vector3(-10.2, Y2, 3.85),
}

## Por onde a Coisa anda quando nao sabe de voce (so o terreo: ela nao sobe escada).
const PATRULHA := [Vector3(2.4, 0, 2.6), Vector3(7.0, 0, 2.4), Vector3(4.25, 0, -2.5),
	Vector3(2.4, 0, -1.2), Vector3(2.2, 0, -4.4), Vector3(7.0, 0, -2.5), Vector3(-3.0, 0, 1.2),
	Vector3(-3.5, 0, -2.5), Vector3(-11.0, 0, 2.5)]

## Diario da menina (11 anos, 1973). {c} = codigo escrito ao contrario.
const DIARIO := [
	"10 de abril.\nCaiu pedra dentro de casa de novo. A mamãe diz que é molecagem da rua.\nMas a janela tava fechada.",
	"15 de abril.\nTem um homem alto que fica na cozinha quando todo mundo dorme.\nEle não tem cara. Ele sabe o meu nome.",
	"20 de abril.\nEle quer brincar de esconde-esconde. Disse que se eu achar ele, ele vai embora.\nEu nunca acho. Ele sempre acha eu.",
	"29 de abril.\nA mamãe pôs cadeado no meu quarto pra ele não entrar.\nEu escrevi o número de trás pra frente, pra ele não conseguir ler:\n{c}",
	"11 de maio.\nEle não gosta de luz. Ele mexe nas coisas quando a gente não tá olhando.\nEle disse que sempre volta pra essa casa.",
]

var m: Node   # main
var casa: Node3D
var ativa := false
var codigo := ""
var bateria := 1.0
var lanterna_on := true
var fusiveis_comigo := 0
var fusiveis_postos := 0
var paginas_lidas := 0
var agressao := 1.0           # sobe cada vez que ela te pega (e com o tempo)
var cadeado_aberto := false
var itens := {}               # id -> {tipo, ponto, no}
var _livres: Array = []       # pontos ainda sem item
var _seq := 0
# a Coisa
var estado := "patrulha"      # patrulha | ouvir | cacar | emboscada
var _alvo := Vector3.ZERO
var _espera := 0.0
var _sem_ver := 0.0
var _estado_t := 0.0
# a casa
var _prox_muda := 45.0
var _prox_voz := 70.0
var vozes_feitas := 0
var boneca: Node3D
var _energia_lanterna := 3.0
var pagina_codigo_lida := false
var _dica_t := 0.0
var _dica_feita := false
var _relogio: AudioStreamPlayer3D
var carrinho: Node3D
var _pisca := 0.0
var medo_p := 0.0               # 0..1: o quanto ela esta perto (terror/medo.gd)
var _pisca_medo := 0.0
var _falha_medo := 0.0


func _init(main: Node) -> void:
	m = main
	casa = main.casa


func _ready() -> void:
	# o relogio do salao: tique-taque o jogo todo (no 3D, ouve-se de longe)
	if casa.has_meta("relogio"):
		_relogio = AudioStreamPlayer3D.new()
		_relogio.stream = load("res://sons/relogio.wav")
		_relogio.bus = "Amb"
		_relogio.volume_db = -6.0
		_relogio.max_distance = 16.0
		_relogio.unit_size = 3.0
		casa.add_child(_relogio)
		_relogio.global_position = (casa.get_meta("relogio") as Node3D).global_position + Vector3(0, 1.4, 0)
		_relogio.finished.connect(_relogio.play)
		_relogio.play()
	# o carrinho de bebe, no fundo do quintal
	if ResourceLoader.exists("res://modelos/carrinho_bebe.glb"):
		carrinho = PS1.modelo("res://modelos/carrinho_bebe.glb", 1.0)
		carrinho.position = Vector3(6.1, 0, -4.7)
		carrinho.rotation_degrees.y = 160
		casa.add_child(carrinho)


## O relogio para quando a Coisa esta a menos de 7 m dele (e volta quando ela se afasta).
func _relogio_tick() -> void:
	if _relogio == null:
		return
	var perto: bool = m.caca_ativa and m.coisa_caca != null and m.coisa_caca.visible \
		and m.coisa_caca.global_position.distance_to(_relogio.global_position) < 7.0
	if perto and _relogio.stream_paused == false:
		_relogio.stream_paused = true
		print("RELOGIO parou")
	elif not perto and _relogio.stream_paused:
		_relogio.stream_paused = false


## Teste: o ponto esta livre (nada solido onde o item fica e onde o jogador pisa)?
func ponto_livre(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.3, 0.3, 0.3)
	q.shape = s
	q.collision_mask = 1
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.25, 0))
	var esp: PhysicsDirectSpaceState3D = casa.get_world_3d().direct_space_state
	return esp.intersect_shape(q, 4).is_empty()


# ---------------------------------------------------------------- montagem

## Sorteia tudo da noite. O 3o fusivel fica SEMPRE no quarto trancado (o cadeado).
func preparar() -> void:
	ativa = true
	bateria = 1.0
	lanterna_on = true
	fusiveis_comigo = 0
	fusiveis_postos = 0
	paginas_lidas = 0
	agressao = 1.0
	cadeado_aberto = false
	estado = "patrulha"
	_alvo = PATRULHA.pick_random()
	codigo = "%d%d%d" % [randi_range(1, 9), randi_range(0, 9), randi_range(0, 9)]
	_livres = PONTOS.keys()
	_livres.shuffle()
	# os dois fusiveis soltos: um no terreo e um em cima (obriga a rodar a casa)
	var em_cima: Array = _livres.filter(func(k: String) -> bool: return PONTOS[k].y > 1.0)
	var embaixo: Array = _livres.filter(func(k: String) -> bool: return PONTOS[k].y <= 1.0)
	_por("fusivel", embaixo[0])
	_por("fusivel", em_cima[0])
	_por_em("fusivel", Vector3(8.2, Y2, 3.9))     # dentro do quarto trancado
	for k in 3:
		_por("pilha", _livres[0])
	for k in DIARIO.size():
		_por("pagina%d" % k, _livres[0])
	_montar_quarto_menina()
	m.hud.bateria = bateria
	m.hud.lanterna_ligada = true
	m.jog.pode_correr = true
	_energia_lanterna = m.jog.lanterna.light_energy
	print("NOITE codigo=", codigo, " itens=", itens.size())


func _por(tipo: String, ponto: String) -> void:
	_livres.erase(ponto)
	_por_em(tipo, PONTOS[ponto], ponto)


func _por_em(tipo: String, pos: Vector3, ponto: String = "", id_forcado: String = "") -> String:
	_seq += 1
	var id := "n_%d" % _seq if id_forcado == "" else id_forcado
	var no := Node3D.new()
	no.position = pos
	no.rotation_degrees.y = randf_range(0, 360)
	casa.add_child(no)
	var rot := ""
	if tipo == "fusivel":
		_mesh_fusivel(no)
		no.scale = Vector3.ONE * 2.3     # de verdade e pequeno; na tela PS1 sumia
		rot = "PEGAR FUSÍVEL"
	elif tipo == "pilha":
		_mesh_pilha(no)
		no.scale = Vector3.ONE * 1.5
		rot = "PEGAR PILHAS"
	else:
		_mesh_pagina(no)
		rot = "LER PÁGINA"
	var sb: StaticBody3D = casa.interagivel(id, rot, pos + Vector3(0, 0.12, 0), Vector3(0.45, 0.3, 0.45))
	sb.set_meta("ativo", true)
	sb.set_meta("auto_pos", pos)
	itens[id] = {"tipo": tipo, "ponto": ponto, "no": no, "pos": pos}
	return id


func _mesh_fusivel(no: Node3D) -> void:
	# fusivel de rosca antigo: corpo de porcelana branca, rosca de latao, janelinha de mica
	var porc := PS1.liso(Color(0.92, 0.9, 0.84), 0.25)
	var latao := PS1.liso(Color(0.8, 0.62, 0.25), 0.35)
	casa._cilindro(Vector3(0, 0.035, 0), 0.03, 0.05, porc, no)
	casa._cilindro(Vector3(0, 0.0, 0), 0.022, 0.025, latao, no)
	casa._cilindro(Vector3(0, 0.062, 0), 0.016, 0.006, PS1.liso(Color(0.5, 0.35, 0.25), 0.2), no)


func _mesh_pilha(no: Node3D) -> void:
	for k in 2:
		var x := -0.035 + k * 0.07
		casa._cilindro(Vector3(x, 0.03, 0), 0.03, 0.115, PS1.liso(Color(0.75, 0.12, 0.1), 0.2), no, true)
		casa._cilindro(Vector3(x, 0.03, 0.062), 0.011, 0.01, PS1.liso(Color(0.8, 0.8, 0.8), 0.3), no, true)


func _mesh_pagina(no: Node3D) -> void:
	var papel := PS1.liso(Color(0.86, 0.82, 0.68), 0.22)
	casa.caixa(Vector3(-0.1, 0.0, -0.14), Vector3(0.1, 0.004, 0.14), papel, false, no)
	var tinta := PS1.liso(Color(0.15, 0.18, 0.4))
	for k in 6:
		var z := -0.1 + k * 0.04
		casa.caixa(Vector3(-0.08, 0.004, z), Vector3(randf_range(0.0, 0.08), 0.006, z + 0.006), tinta, false, no)


## O quarto trancado vira o quarto da menina de 1973 (porta com cadeado).
func _montar_quarto_menina() -> void:
	var p: Node3D = casa.porta_trancado
	p.rotation_degrees.y = p.get_meta("base", 0.0)
	var sb: StaticBody3D = casa.interagiveis["porta_trancado"]
	sb.set_meta("rotulo", "CADEADO")
	sb.set_meta("ativo", true)
	# o cadeado: corpo de latao na macaneta
	if not casa.has_meta("cadeado_no"):
		var c := Node3D.new()
		c.position = Vector3(6.88, Y2 + 0.95, 1.92)
		casa.add_child(c)
		casa.caixa(Vector3(-0.035, -0.05, -0.012), Vector3(0.035, 0.0, 0.012), PS1.liso(Color(0.78, 0.6, 0.22), 0.3), false, c)
		casa._cilindro(Vector3(0, 0.02, 0), 0.025, 0.008, PS1.liso(Color(0.6, 0.6, 0.62)), c, true)
		casa.set_meta("cadeado_no", c)
	(casa.get_meta("cadeado_no") as Node3D).visible = true
	if casa.has_meta("quarto_menina"):
		return
	casa.set_meta("quarto_menina", true)
	var q := Node3D.new()
	casa.add_child(q)
	# o que ficou de 1973: tapete, mesinha com o diario aberto, bichinhos, desenhos na parede
	casa.caixa(Vector3(5.6, Y2, 2.5), Vector3(7.4, Y2 + 0.015, 4.1), PS1.mat("tecido", 0.4, Color(0.55, 0.35, 0.4)), false, q)
	var mad := PS1.mat("madeira", 0.6, Color(0.55, 0.4, 0.28))
	casa.caixa(Vector3(5.2, Y2, 2.3), Vector3(5.75, Y2 + 0.55, 2.85), mad, true, q)
	casa.caixa(Vector3(5.3, Y2 + 0.55, 2.4), Vector3(5.5, Y2 + 0.57, 2.65), PS1.liso(Color(0.86, 0.82, 0.68), 0.15), false, q)
	for k in 5:
		# desenhos de crianca presos na parede do lado (x = 5): a casa, a familia e o homem alto
		var z := 2.45 + k * 0.42
		var cor: Color = [Color(0.9, 0.88, 0.8), Color(0.85, 0.85, 0.75)][k % 2]
		var d := Node3D.new()
		d.position = Vector3(5.1, Y2 + 1.3 + (k % 2) * 0.12, z)
		d.rotation_degrees = Vector3(0, 90, randf_range(-6, 6))
		q.add_child(d)
		casa.caixa(Vector3(-0.15, -0.2, 0), Vector3(0.15, 0.2, 0.005), PS1.liso(cor, 0.1), false, d)
		# a familia (bonequinhos coloridos) e o homem alto: um risco preto comprido, maior que todos
		casa.caixa(Vector3(0.04, -0.17, 0.005), Vector3(0.065, 0.17, 0.008), PS1.liso(Color(0.04, 0.04, 0.04)), false, d)
		for j in 3:
			var x := -0.12 + j * 0.05
			var cj: Color = [Color(0.8, 0.2, 0.15), Color(0.2, 0.35, 0.75), Color(0.85, 0.6, 0.15)][j]
			casa.caixa(Vector3(x, -0.17, 0.005), Vector3(x + 0.025, -0.07, 0.008), PS1.liso(cj), false, d)
	# moveis da menina (biblioteca da ia3d, refeitos na CPU para celular)
	if casa.objeto_ia("cavalo_balanco", 0.8, Vector3(5.75, Y2, 3.85), 60, q):
		casa.colisor(Vector3(5.75, Y2 + 0.4, 3.85), Vector3(0.9, 0.8, 0.5))
	if casa.objeto_ia("bau", 0.55, Vector3(6.25, Y2, 4.15), 180, q):
		casa.colisor(Vector3(6.25, Y2 + 0.28, 4.15), Vector3(0.75, 0.55, 0.45))
	casa.objeto_ia("espelho_pe", 1.55, Vector3(8.55, Y2, 2.45), -135, q)
	# a boneca da menina: sentada na cama (e depois ela anda pela casa quando voce nao olha)
	boneca = _criar_boneca()
	boneca.position = Vector3(7.5, Y2 + 0.62, 3.4)
	boneca.rotation_degrees.y = -90


func _criar_boneca() -> Node3D:
	if ResourceLoader.exists("res://modelos/boneca_porcelana.glb"):
		return casa.modelo("boneca", "res://modelos/boneca_porcelana.glb", 0.42, Vector3.ZERO, 0)
	# provisoria (ate o modelo da biblioteca): vestido branco, cabeca de porcelana, olho preto
	var b := Node3D.new()
	casa.add_child(b)
	var vest := PS1.liso(Color(0.85, 0.83, 0.78), 0.1)
	var pele := PS1.liso(Color(0.92, 0.86, 0.8), 0.12)
	casa._cilindro(Vector3(0, 0.1, 0), 0.08, 0.2, vest, b)
	casa._cilindro(Vector3(0, 0.23, 0), 0.05, 0.08, vest, b)
	var cab := MeshInstance3D.new()
	var esf := SphereMesh.new()
	esf.radius = 0.06
	esf.height = 0.12
	esf.radial_segments = 10
	esf.rings = 6
	cab.mesh = esf
	cab.material_override = pele
	cab.position = Vector3(0, 0.33, 0)
	b.add_child(cab)
	casa.caixa(Vector3(-0.065, 0.34, -0.05), Vector3(0.065, 0.41, 0.04), PS1.liso(Color(0.12, 0.08, 0.06)), false, b)
	for x in [-0.022, 0.022]:
		casa.caixa(Vector3(x - 0.01, 0.335, 0.05), Vector3(x + 0.01, 0.35, 0.06), PS1.liso(Color(0.02, 0.02, 0.02)), false, b)
	return b


# ---------------------------------------------------------------- uso dos itens

## main chama em toda acao do jogador enquanto a noite esta ativa. true = tratou.
func trata(acao: String) -> bool:
	if not ativa:
		return false
	if itens.has(acao):
		_pegar_item(acao)
		return true
	if acao == "porta_trancado" and not cadeado_aberto:
		_usar_cadeado()
		return true
	if acao == "quadro_luz" and fusiveis_comigo > 0:
		_por_fusivel()
		return true
	return false


## O parceiro pegou o item: some daqui tambem, sem efeito no meu inventario.
func item_remoto(id: String) -> String:
	if not itens.has(id):
		return ""
	var it: Dictionary = itens[id]
	var tipo_r: String = it["tipo"]
	itens.erase(id)
	(it["no"] as Node3D).queue_free()
	casa.interagiveis[id].set_meta("ativo", false)
	casa.interagiveis.erase(id)
	_atualizar_objetivo()
	return tipo_r


## Item novo vindo do parceiro (o fusivel que ele perdeu ao ser pego).
func item_novo(tipo: String, ponto: String, id: String) -> void:
	if itens.has(id) or not PONTOS.has(ponto):
		return
	_livres.erase(ponto)
	_por_em(tipo, PONTOS[ponto], ponto, id)
	_atualizar_objetivo()


func cadeado_remoto() -> void:
	if cadeado_aberto:
		return
	cadeado_aberto = true
	(casa.get_meta("cadeado_no") as Node3D).visible = false
	casa.interagiveis["porta_trancado"].set_meta("ativo", false)
	await m.abrir(casa.porta_trancado, 95.0, 2.2)


func _pegar_item(id: String) -> void:
	var it: Dictionary = itens[id]
	itens.erase(id)
	m.dupla.avisar_pegou(id)
	(it["no"] as Node3D).queue_free()
	casa.interagiveis[id].set_meta("ativo", false)
	casa.interagiveis.erase(id)
	if it["ponto"] != "":
		_livres.append(it["ponto"])
	var tipo: String = it["tipo"]
	print("NOITE pegou ", tipo)
	if tipo == "fusivel":
		fusiveis_comigo += 1
		m.som("clique", -4)
		m.hud.cartao("FUSÍVEL", "%d de 3" % (fusiveis_comigo + fusiveis_postos), 1.2)
		_atualizar_objetivo()
		if fusiveis_comigo + fusiveis_postos == 2 and not cadeado_aberto:
			await m.espera(1.5)
			await m.fala("VOCÊ", "Falta um. ...Tinha uma luz embaixo da porta do quarto trancado, lá em cima.")
	elif tipo == "pilha":
		bateria = minf(1.0, bateria + 0.55)
		m.hud.bateria = bateria
		m.som("lanterna_click", -4)
		m.hud.cartao("PILHAS", "", 1.0)
	else:
		await _ler_pagina(int(tipo.trim_prefix("pagina")))


func _ler_pagina(k: int) -> void:
	m.lendo = true
	m.jog.controle = false
	m.hud.controles_visiveis = false
	paginas_lidas += 1
	if k == 3:
		pagina_codigo_lida = true
	m.som("clique", -8)
	var txt: String = DIARIO[k].replace("{c}", " · ".join(Array(codigo.reverse().split(""))))
	print("NOITE pagina ", k)
	if m._teste.ends_with("auto"):
		await m.espera(0.3)
	else:
		await m.hud.tela_texto(["DIÁRIO — PÁGINA %d DE %d" % [paginas_lidas, DIARIO.size()], txt], [14, 17], [Color(0.6, 0.55, 0.5), Color(0.9, 0.86, 0.76)])
	m.lendo = false
	m.hud.controles_visiveis = true
	m.jog.controle = true


func _usar_cadeado() -> void:
	if m.lendo or not m.jog.controle:
		return
	m.lendo = true
	m.jog.controle = false
	var auto: String = codigo if m._teste.ends_with("auto") else ""
	var c: String = await m.hud.cadeado(codigo.length(), auto)
	m.lendo = false
	m.jog.controle = true
	if c == "":
		return
	if c != codigo:
		m.som3d("batida_porta", casa.porta_trancado.global_position + Vector3(0.4, 1.0, 0), -6)
		await m.fala("", "Não abriu.")
		return
	cadeado_aberto = true
	m.dupla.avisar_cadeado()
	print("NOITE cadeado aberto")
	(casa.get_meta("cadeado_no") as Node3D).visible = false
	m.som("clique", -2)
	casa.interagiveis["porta_trancado"].set_meta("ativo", false)
	await m.abrir(casa.porta_trancado, 95.0, 2.2)


func _por_fusivel() -> void:
	fusiveis_postos += fusiveis_comigo
	m.dupla.avisar_posto(fusiveis_comigo)
	fusiveis_comigo = 0
	m.som3d("interruptor", casa.quadro_luz.global_position, -2)
	m.hud.cartao("QUADRO DE LUZ", "%d de 3" % fusiveis_postos, 1.2)
	print("NOITE fusiveis postos ", fusiveis_postos)
	_atualizar_objetivo()


func _atualizar_objetivo() -> void:
	var total := fusiveis_comigo + fusiveis_postos
	if fusiveis_postos >= 3:
		m.hud.objetivo("")
	elif total >= 3 or (fusiveis_comigo > 0 and total == fusiveis_postos + fusiveis_comigo and _sem_fusivel_solto()):
		m.hud.objetivo("Leve os fusíveis ao quadro de luz (%d/3)" % fusiveis_postos, casa.quadro_luz.global_position)
	else:
		m.hud.objetivo("Ache os fusíveis que ela arrancou (%d/3)" % total)


func _sem_fusivel_solto() -> bool:
	for id in itens:
		if itens[id]["tipo"] == "fusivel":
			return false
	return true


# ---------------------------------------------------------------- a lanterna

func alternar_lanterna() -> void:
	if not ativa or not m.jog.controle:
		return
	if bateria <= 0.0:
		m.som("lanterna_click", -8)
		return
	lanterna_on = not lanterna_on
	m.som("lanterna_click", -4)
	m.jog.lanterna.visible = lanterna_on
	m.hud.lanterna_ligada = lanterna_on


func _lanterna_tick(dt: float) -> void:
	if not lanterna_on:
		return
	bateria = maxf(0.0, bateria - dt / 260.0)
	m.hud.bateria = bateria
	var e := _energia_lanterna * clampf(0.35 + bateria * 1.3, 0.35, 1.0)
	if bateria < 0.2:
		# fraca: pisca
		_pisca -= dt
		if _pisca <= 0.0:
			_pisca = randf_range(0.05, 0.9) * (bateria * 5.0 + 0.2)
			e *= randf_range(0.0, 0.6)
	# com ela perto, a luz falha sozinha (independe da pilha)
	if medo_p > 0.45:
		_pisca_medo -= dt
		if _pisca_medo <= 0.0:
			_pisca_medo = randf_range(0.25, 1.2) / (medo_p * 1.6)
			_falha_medo = randf_range(0.06, 0.18)
	if _falha_medo > 0.0:
		_falha_medo -= dt
		e *= 0.12
	m.jog.lanterna.light_energy = e
	if bateria <= 0.0:
		lanterna_on = false
		m.jog.lanterna.visible = false
		m.hud.lanterna_ligada = false
		m.som("lanterna_morre", -4)
		m.fala("VOCÊ", "Não. Não, não...")


# ---------------------------------------------------------------- a Coisa (sem luz na casa)

## Ela ve voce? Perto sempre; de longe so se a lanterna estiver acesa ou se voce correr.
func _ve_jogador(coisa: Node3D, dist: float) -> bool:
	var al: Dictionary = m.alvo_info(coisa.global_position)
	var ap: Vector3 = al["pos"]
	if al["esc"]:
		return false
	if ap.y > 1.0:
		return false
	var alcance := 2.2
	if al["lant"]:
		alcance = 9.0
	elif al["corre"]:
		alcance = 5.0
	if dist > alcance:
		return false
	if dist < 1.2:
		return true
	var olho: Vector3 = ap + Vector3(0, 1.5, 0) if al["remoto"] else m.jog.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(coisa.global_position + Vector3(0, 1.7, 0), olho, 1)
	q.exclude = [m.jog.get_rid()]
	return casa.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Passo correndo: ela ouve (ate 12 m) e vai ver.
func ouviu(pos: Vector3) -> void:
	if not ativa or not m.caca_ativa or estado == "cacar" or pos.y > 1.0:
		return
	if m.coisa_caca == null or not m.coisa_caca.visible:
		return
	if m.coisa_caca.global_position.distance_to(pos) > 12.0:
		return
	if estado != "ouvir":
		print("NOITE ouviu")
	estado = "ouvir"
	_alvo = Vector3(pos.x, 0, pos.z)
	_estado_t = 10.0


## Para onde ela vai agora (main._cacar usa isto no lugar de "direto no jogador").
func destino(coisa: Node3D, dist: float, dt: float) -> Vector3:
	_estado_t -= dt
	if _ve_jogador(coisa, dist):
		if estado != "cacar":
			print("NOITE te viu")
			m.som3d("rosnado_coisa", coisa.global_position + Vector3(0, 1.7, 0), 4)
		estado = "cacar"
		_sem_ver = 0.0
		var ap2: Vector3 = m.alvo_info(coisa.global_position)["pos"]
		_alvo = Vector3(ap2.x, 0, ap2.z)
		return _alvo
	var plano := Vector2(coisa.global_position.x - _alvo.x, coisa.global_position.z - _alvo.z).length()
	match estado:
		"cacar":
			_sem_ver += dt
			if plano < 0.5 or _sem_ver > 6.0:
				estado = "ouvir"      # chega onde te viu por ultimo e fareja
				_estado_t = 4.0
		"ouvir":
			if plano < 0.6:
				_espera += dt
				if _espera > 3.0 or _estado_t <= 0.0:
					_espera = 0.0
					estado = "patrulha"
					_alvo = PATRULHA.pick_random()
		"emboscada":
			# parada no escuro esperando quem veio atras da voz
			if dist < 3.0 or _estado_t <= 0.0:
				estado = "patrulha"
				_alvo = PATRULHA.pick_random()
			return coisa.global_position
		_:
			if plano < 0.6:
				_espera += dt
				if _espera > randf_range(1.5, 4.0):
					_espera = 0.0
					_alvo = PATRULHA.pick_random()
	return _alvo


func vel_mult() -> float:
	match estado:
		"cacar":
			return 1.6 * agressao
		"ouvir":
			return 1.0 * agressao
		"emboscada":
			return 0.0
	return 0.65 * agressao


## Ela te pegou: custa caro. Leva um fusivel de volta (espalha de novo), gasta a pilha,
## e ela volta mais rapida.
func punir() -> String:
	agressao = minf(agressao + 0.1, 1.5)
	bateria = maxf(0.0, bateria - 0.25)
	m.hud.bateria = bateria
	estado = "patrulha"
	_alvo = PATRULHA.pick_random()
	if fusiveis_comigo > 0 and not _livres.is_empty():
		fusiveis_comigo -= 1
		var pt: String = _livres.pick_random()
		_livres.erase(pt)
		var nid := _por_em("fusivel", PONTOS[pt], pt, "x%d" % randi())
		m.dupla.avisar_item("fusivel", pt, nid)
		_atualizar_objetivo()
		return "Ela me pegou. Arrancou um fusível da minha mão e sumiu com ele pela casa."
	return "Ela me pegou. Mas me soltou. Ela está brincando comigo."


# ---------------------------------------------------------------- a casa muda / a voz

func tick(dt: float) -> void:
	_relogio_tick()
	if not ativa:
		return
	_lanterna_tick(dt)
	# dica: ja tem 2 fusiveis, o cadeado fechado e nao leu a pagina do codigo
	if not _dica_feita and not cadeado_aberto and not pagina_codigo_lida and fusiveis_comigo + fusiveis_postos >= 2 \
			and not m.lendo and m.jog.controle:
		_dica_t += dt
		if _dica_t > 75.0:
			_dica_feita = true
			m.fala("VOCÊ", "O cadeado... A menina escrevia tudo naquele diário. O número deve estar numa das páginas.")
	if m.lendo or m.escondido or not m.jog.controle:
		return
	if m.dupla.ativa and m.dupla.convidado:
		return      # em dupla, so o dono da sala sorteia a casa muda e a voz falsa
	_prox_muda -= dt
	if _prox_muda <= 0.0:
		_prox_muda = randf_range(35.0, 60.0)
		_casa_muda()
	_prox_voz -= dt
	if _prox_voz <= 0.0 and vozes_feitas < 2 and m.caca_ativa and estado == "patrulha":
		_prox_voz = randf_range(90.0, 130.0)
		_voz_falsa()


## Algo muda onde voce nao esta olhando: uma porta, ou a boneca de lugar.
func _casa_muda() -> void:
	# o diretor de tensao acabou de fazer algo: espera a proxima vez (nada empilhado)
	if m.terror.evento_recente(8.0):
		return
	m.terror.externo("casa_muda", 2)
	var portas: Array = [casa.porta_quarto, casa.porta_banheiro, casa.porta_quarto_pais2, casa.porta_banheiro2,
		casa.porta_corredor, casa.porta_suite, casa.porta_infantil]
	portas.shuffle()
	if boneca != null and randf() < 0.55:
		# a boneca vai para um ponto livre que voce nao esta vendo, virada para voce
		var opcoes: Array = _livres.filter(func(k: String) -> bool:
			var p: Vector3 = PONTOS[k]
			return not m.vendo_alguem(p + Vector3(0, 0.3, 0), 50.0) and p.distance_to(m.jog.global_position) < 9.0 \
				and not m.vendo_alguem(boneca.global_position, 50.0))
		if not opcoes.is_empty():
			var p: Vector3 = PONTOS[opcoes.pick_random()]
			boneca.global_position = p
			var d: Vector3 = m.jog.global_position - p
			boneca.rotation.y = atan2(d.x, d.z)
			print("NOITE boneca -> ", p)
			return
	# a cadeira de rodas anda um pouco na direcao de voce; o carrinho muda de lugar
	var cr: Node3D = casa.get_meta("cadeira_rodas") if casa.has_meta("cadeira_rodas") else null
	if cr != null and randf() < 0.35 and not m.vendo_alguem(cr.global_position + Vector3(0, 0.5, 0), 55.0):
		var para: Vector3 = m.jog.global_position - cr.global_position
		para.y = 0
		if para.length() > 1.5 and para.length() < 10.0 and m.jog.global_position.y < 1.0:
			cr.global_position += para.normalized() * 0.7
			cr.rotation.y = atan2(para.x, para.z) + PI * 0.5
			m.som3d("cadeira", cr.global_position + Vector3(0, 0.5, 0), -6)
			print("NOITE cadeira de rodas andou")
			return
	if carrinho != null and randf() < 0.3 and not m.vendo_alguem(carrinho.global_position + Vector3(0, 0.5, 0), 55.0):
		var ops: Array = _livres.filter(func(k: String) -> bool:
			var p: Vector3 = PONTOS[k]
			return p.y < 0.5 and not m.vendo_alguem(p + Vector3(0, 0.5, 0), 55.0) and ponto_livre(p + Vector3(0, 0.2, 0)))
		if not ops.is_empty():
			carrinho.global_position = PONTOS[ops.pick_random()]
			carrinho.rotation.y = randf() * TAU
			print("NOITE carrinho mudou")
			return
	for porta in portas:
		var pn: Node3D = porta
		if pn == null or m.vendo_alguem(pn.global_position + Vector3(0.4, 1.0, 0), 55.0):
			continue
		var base: float = pn.get_meta("base", 0.0)
		var aberta := absf(pn.rotation_degrees.y - base) > 10.0
		pn.rotation_degrees.y = base if aberta else base - 85.0
		m.som3d("porta_fecha" if aberta else "rangido", pn.global_position + Vector3(0.4, 1.0, 0), -4)
		print("NOITE porta mudou")
		return


## A voz do Rafa chamando de um comodo escuro. Quem vai, acha ela esperando.
func _voz_falsa() -> void:
	var zj: String = m._zona(m.jog.global_position)
	var ops: Array = PATRULHA.filter(func(p: Vector3) -> bool:
		return m._zona(p) != zj and p.distance_to(m.jog.global_position) > 5.0 and p.distance_to(m.jog.global_position) < 14.0)
	if ops.is_empty() or m.coisa_caca == null:
		return
	var p: Vector3 = ops.pick_random()
	vozes_feitas += 1
	print("NOITE voz falsa em ", m._zona(p))
	m.coisa_caca.position = p
	m.coisa_caca.visible = true
	estado = "emboscada"
	_estado_t = 30.0
	m.som3d("sussurro", p + Vector3(0, 1.5, 0), 2)
	var lugar: String = {"sala": "na sala", "cozinha": "na cozinha", "corredor": "no corredor", "quarto": "no quarto",
		"banheiro": "no banheiro", "quintal": "no quintal", "salao": "no salão", "hospedes": "no quarto de hóspedes",
		"biblioteca": "na biblioteca"}.get(m._zona(p), "aqui embaixo")
	var linha: String = ["Mano...? Tô aqui, %s. Vem." % lugar, "Me ajuda... Tô %s. Tá escuro." % lugar][vozes_feitas % 2]
	m.dupla.avisar_voz(p, linha)
	await m.fala("RAFA (longe)", linha)
	if vozes_feitas == 1:
		await m.fala("VOCÊ", "...O Rafa?")


func terminar() -> void:
	ativa = false
	m.hud.bateria = -1.0
	m.jog.pode_correr = false
	m.jog.correndo = false
	m.jog.lanterna.light_energy = _energia_lanterna
	m.jog.lanterna.visible = true
	lanterna_on = true
	for id in itens.keys():
		(itens[id]["no"] as Node3D).queue_free()
		casa.interagiveis[id].set_meta("ativo", false)
	itens.clear()


## Testes: resolve a noite sozinho (teleporta ate cada item, abre o cadeado, poe os fusiveis).
func auto_resolver() -> void:
	for id in itens.keys().duplicate():
		if not itens.has(id):
			continue
		var pos: Vector3 = itens[id]["pos"]
		if pos.y > 1.0 and pos.x > 5.0 and pos.z > 2.0 and not cadeado_aberto:
			_teleportar(Vector3(6.6, Y2, 1.2))
			await m.espera(0.3)
			await _usar_cadeado()
		_teleportar(Vector3(pos.x, Y2 if pos.y > 1.0 else 0.0, pos.z), 0.8)
		await m.espera(0.4)
		await _pegar_item(id)
		await m.espera(0.2)
	_teleportar(Vector3(8.25, 0, -2.3))
	await m.espera(0.4)
	_por_fusivel()


func _teleportar(p: Vector3, raio: float = 0.0) -> void:
	var alvo := p
	if raio > 0.0:
		for k in 8:
			var a := k * PI / 4.0
			var c := p + Vector3(cos(a), 0, sin(a)) * raio
			if ponto_livre(c) and m._zona(c) == m._zona(p):
				alvo = c
				break
	m.jog.position = alvo
	m.jog.velocity = Vector3.ZERO
