extends Node
## Sistema de descobertas: coisas da casa que recompensam quem olha com calma.
## Nenhuma e obrigatoria. Cada uma acrescenta informacao, duvida ou significado,
## e varias MUDAM de um ato para o outro (quem volta para olhar de novo ve outra coisa).
##   foto_familia  a foto da sala: no ato 2 tem alguem na porta; no ato 3 ele esta atras da menina
##   marcas        alturas da menina no batente (1973) e um risco la no alto, sem nome (que sobe)
##   gaveta        bilhete da menina: "ELE NAO GOSTA DE LUZ" (a dica da mecanica das luzes)
##   calendario    maio de 1973: o 12 riscado, o 15 "MUDANCA" (bate com o recorte 5)
##   radio         chiado; a partir do ato 2, uma voz de menina contando no meio
##   espelho       no ato 2 em diante, marcas de dedo por dentro do vidro
## Consequencia: cada descoberta nova chama a atencao dela (o diretor fica menos paciente).

const LISTA := ["foto_familia", "marcas", "gaveta", "calendario", "radio", "espelho"]
const ROTULOS := {"foto_familia": "OLHAR FOTO", "marcas": "OLHAR BATENTE", "gaveta": "ABRIR GAVETA",
	"calendario": "OLHAR CALENDÁRIO", "radio": "LIGAR RÁDIO", "espelho": "OLHAR ESPELHO"}
const _ARQ := "user://progresso.cfg"

var m: Node
var casa: Node3D
var vistas := {}            # id -> versao que o jogador ja viu (1..3)
var _foto_quad: MeshInstance3D
var _foto_versao := 0
var _risco_alto: MeshInstance3D
var _gaveta: Node3D
var _gaveta_aberta := false
var _radio_som: AudioStreamPlayer3D
var _ocupado := false
const POS := {
	"foto_familia": Vector3(2.35, 1.65, 0.2),
	"marcas": Vector3(3.6, 1.3, -1.15),
	"gaveta": Vector3(2.57, 0.6, -0.62),
	"calendario": Vector3(8.85, 1.5, 3.1),
	"radio": Vector3(8.55, 1.8, 0.55),
	"espelho": Vector3(0.15, 1.55, -4.6),
}


func _init(main: Node) -> void:
	m = main


func _ready() -> void:
	casa = m.casa
	_montar()
	var tm := Timer.new()
	tm.wait_time = 2.0
	tm.timeout.connect(_atualizar_mundo)
	add_child(tm)
	tm.start()


func _montar() -> void:
	# foto: por cima do quadro da sala (parede de tras, em cima da escada)
	_foto_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.42)
	_foto_quad.mesh = q
	_foto_quad.position = Vector3(2.35, 1.65, 0.115)
	_foto_quad.rotation_degrees.z = 4
	casa.add_child(_foto_quad)
	_atualizar_mundo()
	# marcas de lapis no batente, lado do corredor
	var lapis := PS1.liso(Color(0.12, 0.1, 0.08))
	for h in [1.05, 1.22, 1.36]:
		casa.caixa(Vector3(3.578, h, -1.3), Vector3(3.582, h + 0.006, -1.16), lapis, false)
	_risco_alto = casa.caixa(Vector3(3.578, 2.38, -1.32), Vector3(3.582, 2.388, -1.12), lapis, false)
	# gaveta da escrivaninha do quarto (embaixo do tampo, do lado direito; o gravador fica em cima)
	var mad := PS1.mat("madeira", 0.5, Color(0.33, 0.23, 0.16))
	_gaveta = Node3D.new()
	_gaveta.position = Vector3(2.57, 0.6, -0.53)
	casa.add_child(_gaveta)
	casa.caixa(Vector3(-0.22, 0.0, -0.02), Vector3(0.22, 0.11, 0.38), mad, false, _gaveta)
	casa.caixa(Vector3(-0.04, 0.045, -0.035), Vector3(0.04, 0.065, -0.02), PS1.liso(Color(0.7, 0.6, 0.3)), false, _gaveta)   # puxador
	casa.caixa(Vector3(-0.1, 0.11, 0.1), Vector3(0.08, 0.115, 0.2), PS1.liso(Color(0.86, 0.84, 0.76)), false, _gaveta)  # o bilhete
	# calendario na parede da direita da cozinha
	var cal := MeshInstance3D.new()
	var cq := QuadMesh.new()
	cq.size = Vector2(0.3, 0.38)
	cal.mesh = cq
	cal.material_override = PS1.img("calendario1973")
	cal.position = Vector3(8.92, 1.5, 3.1)
	cal.rotation_degrees.y = -90
	casa.add_child(cal)
	# radio em cima da geladeira
	var rad := Node3D.new()
	rad.position = Vector3(8.55, 1.7, 0.55)
	rad.rotation_degrees.y = -90
	casa.add_child(rad)
	casa.caixa(Vector3(-0.16, 0, -0.07), Vector3(0.16, 0.17, 0.07), PS1.mat("madeira", 0.3, Color(0.45, 0.3, 0.2)), false, rad)
	casa.caixa(Vector3(-0.14, 0.03, 0.07), Vector3(0.02, 0.14, 0.075), PS1.liso(Color(0.75, 0.7, 0.55)), false, rad)
	casa.caixa(Vector3(0.05, 0.06, 0.07), Vector3(0.12, 0.12, 0.08), PS1.liso(Color(0.15, 0.12, 0.1)), false, rad)
	_radio_som = m._player3d("estatica", rad.global_position + Vector3(0, 0.1, 0), -10, 9)
	# os pontos de interacao (sempre ativos)
	for id: String in LISTA:
		var tam := Vector3(0.5, 0.45, 0.4)
		if id == "foto_familia":
			tam = Vector3(0.8, 0.6, 0.3)
		elif id == "marcas":
			tam = Vector3(0.25, 1.6, 0.4)
		elif id == "gaveta":
			tam = Vector3(0.5, 0.16, 0.2)
		var sb: StaticBody3D = casa.interagivel("desc_" + id, ROTULOS[id], POS[id], tam)
		sb.set_meta("ativo", true)


func _versao() -> int:
	var a: int = m.ato_atual
	if a >= 3:
		return 3
	return 2 if a == 2 else 1


## A foto e o risco do batente mudam sozinhos com o tempo (mesmo sem ninguem olhar).
func _atualizar_mundo() -> void:
	var v := _versao()
	if v != _foto_versao:
		_foto_versao = v
		_foto_quad.material_override = PS1.img("foto_familia_%d" % v)
	if _risco_alto != null:
		_risco_alto.position.y = 0.12 if v >= 3 else 0.0


func trata(acao: String) -> bool:
	if not acao.begins_with("desc_"):
		return false
	if not _ocupado:
		_examinar(acao.trim_prefix("desc_"))
	return true


func total() -> int:
	return vistas.size()


func _examinar(id: String) -> void:
	_ocupado = true
	var v := _versao()
	var vv := _versao_de(id, v)   # o que de fato muda nesta descoberta
	var nova := not vistas.has(id) or int(vistas[id]) < vv
	var primeira := not vistas.has(id)
	vistas[id] = vv
	m.memoria.examinou_obj(id)
	m.jog.controle = false
	m.lendo = true
	match id:
		"foto_familia":
			var txt: String = ["Uma foto que veio com a casa. Uma família na sala, em 1973: o pai, a mãe, o menino e a menina. O Rafa disse que ninguém sabe quem eram.",
				"A mesma foto. Tem alguém parado no escuro da porta da cozinha. Eu juro que não tinha ninguém ali.",
				"Na foto, a porta da cozinha está vazia de novo. Ele está atrás da menina agora. Curvado. Olhando para a câmera."][v - 1]
			await m.hud.mostrar_imagem(load("res://texturas/foto_familia_%d.png" % v), txt)
		"marcas":
			await m.fala("", "Riscos de lápis no batente. \"ANA 7\", \"ANA 9\", \"ANA 11 — 1973\". A altura da menina, ano a ano.")
			if v >= 3:
				await m.fala("", "E lá em cima, quase no teto, o risco sem nome. Está mais alto do que antes. Tenho certeza.")
			else:
				await m.fala("", "Lá em cima, quase no teto, mais um risco. Sem nome nenhum.")
		"gaveta":
			_gaveta_aberta = true
			m.som3d("cadeira", _gaveta.global_position, -14)
			var tw := m.create_tween()
			tw.tween_property(_gaveta, "position:z", -0.81, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			await tw.finished
			if primeira or v < 2:
				await m.fala("", "Embaixo do forro de papel da gaveta, um bilhete dobrado. Letra de criança:")
				await m.fala("", "\"ELE NÃO GOSTA DE LUZ. QUANDO ELE CHEGA, ELE APAGA.\"")
			else:
				await m.fala("", "O bilhete continua aí. Alguém passou o lápis de novo em \"APAGA\". Com tanta força que rasgou o papel.")
			var tw2 := m.create_tween()
			tw2.tween_property(_gaveta, "position:z", -0.53, 0.4)
		"calendario":
			await m.hud.mostrar_imagem(load("res://texturas/calendario1973.png"),
				"Maio de 1973. O dia 12 riscado com força. O 15 circulado: \"MUDANÇA\". Foi quando a família foi embora.")
		"radio":
			m.som3d("clique", _radio_som.global_position, -8)
			_radio_som.play()
			await m.espera(2.2)
			if v >= 2:
				var s: AudioStreamPlayer3D = m._player3d("sussurro", _radio_som.global_position, -8, 6)
				s.pitch_scale = 1.25
				s.finished.connect(s.queue_free)
				s.play()
				await m.espera(1.8)
				_radio_som.stop()
				m.som3d("clique", _radio_som.global_position, -8)
				await m.fala("", "No meio do chiado, uma voz de menina contando, bem baixinho: \"...onze... doze...\" E o rádio desligou sozinho." if v == 2
					else "A voz de novo: \"...doze... vem.\" O rádio desligou. O botão ainda está na posição de ligado.")
			else:
				await m.espera(1.0)
				_radio_som.stop()
				m.som3d("clique", _radio_som.global_position, -8)
				await m.fala("", "Rádio velho. Só chiado, em todas as estações.")
		"espelho":
			if v >= 2:
				await m.memoria.reflexo()
				await m.fala("", "No canto de baixo do espelho, marcas de dedos. Compridos demais. E estão do lado de dentro do vidro.")
			else:
				await m.fala("", "Espelho velho, com as bordas pretas de umidade. Atrás de mim, a cortina do box.")
	m.lendo = false
	m.jog.controle = true
	if nova:
		m.analise.marcar("descoberta" if primeira else "novidade", id)
		m.terror.atencao = minf(m.terror.atencao + 0.05, 0.3)
		_salvar(id)
	print("DESCOBERTA ", id, " v", v, " nova=", nova, " total=", total(), "/", LISTA.size())
	_ocupado = false


## Em que "versao" cada descoberta esta: so conta como novidade se mudou mesmo.
func _versao_de(id: String, v: int) -> int:
	match id:
		"foto_familia", "radio":
			return v
		"espelho", "gaveta":
			return mini(v, 2)
		"marcas":
			return 3 if v >= 3 else 1
	return 1


func _salvar(id: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(_ARQ)
	cfg.set_value("descobertas", id, true)
	cfg.save(_ARQ)


## Quantas foram achadas em qualquer partida (para os creditos).
func achadas_sempre() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(_ARQ) != OK or not cfg.has_section("descobertas"):
		return 0
	return cfg.get_section_keys("descobertas").size()
