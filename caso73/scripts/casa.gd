extends Node3D
## Monta a casa do Rafa: sala, cozinha, quintal da frente, rua e quintal dos fundos.
## Medidas em metros. Sala x 0..5, cozinha x 5..9, ambas z 0..4.5.
## A frente da casa fica em z = 4.5 (quintal da frente ate z = 10, rua depois).

const H := 2.7        # pe-direito
const E := 0.15       # espessura das paredes

var luz_sala: OmniLight3D
var luz_cozinha: OmniLight3D
var luz_tv: OmniLight3D
var luz_varanda: OmniLight3D
var luz_poste: OmniLight3D
var porta_frente: Node3D      # dobradica da porta da frente
var portao: Node3D            # dobradica do portao
var dinheiro: Node3D
var vulto_quintal: Node3D     # a Coisa vista pela janela da cozinha
var lencol: Node3D
var tela_tv: MeshInstance3D
var interagiveis: Dictionary = {}   # nome -> StaticBody3D
var modelos: Dictionary = {}        # nome -> Node3D

var _t := 0.0
var tv_ligada := true


func construir() -> void:
	_chao_e_teto()
	_paredes()
	_quintal_frente()
	_rua()
	_quintal_fundos()
	_moveis()
	_luzes()
	_garoa()


# ---------------------------------------------------------------- utilidades

func caixa(a: Vector3, b: Vector3, m: Material, colisao := true, pai: Node3D = self) -> MeshInstance3D:
	var minimo := Vector3(min(a.x, b.x), min(a.y, b.y), min(a.z, b.z))
	var maximo := Vector3(max(a.x, b.x), max(a.y, b.y), max(a.z, b.z))
	var tam := maximo - minimo
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	bm.subdivide_width = int(clamp(tam.x / 1.0, 0, 8))
	bm.subdivide_height = int(clamp(tam.y / 1.0, 0, 8))
	bm.subdivide_depth = int(clamp(tam.z / 1.0, 0, 8))
	mi.mesh = bm
	mi.material_override = m
	mi.position = (minimo + maximo) / 2.0
	pai.add_child(mi)
	if colisao:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = tam
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


## Parede com lado de dentro e lado de fora com texturas diferentes.
## "eixo" = "x" (parede corre ao longo de x, em z fixo) ou "z".
## O lado de dentro fica para o lado "dentro" (+1 ou -1 no eixo perpendicular).
func parede(eixo: String, fixo: float, de: float, ate: float, y0: float, y1: float,
		m_dentro: Material, m_fora: Material, dentro: int) -> void:
	var meio := E * 0.5
	if eixo == "x":
		caixa(Vector3(de, y0, fixo), Vector3(ate, y1, fixo + dentro * meio), m_dentro)
		caixa(Vector3(de, y0, fixo), Vector3(ate, y1, fixo - dentro * meio), m_fora, false)
	else:
		caixa(Vector3(fixo, y0, de), Vector3(fixo + dentro * meio, y1, ate), m_dentro)
		caixa(Vector3(fixo, y0, de), Vector3(fixo - dentro * meio, y1, ate), m_fora, false)


## Parede com um vao (porta ou janela) entre v0..v1 na horizontal e y0..y1 na vertical.
func parede_vao(eixo: String, fixo: float, de: float, ate: float, v0: float, v1: float,
		y0: float, y1: float, m_dentro: Material, m_fora: Material, dentro: int) -> void:
	parede(eixo, fixo, de, v0, 0.0, H, m_dentro, m_fora, dentro)
	parede(eixo, fixo, v1, ate, 0.0, H, m_dentro, m_fora, dentro)
	if y0 > 0.0:
		parede(eixo, fixo, v0, v1, 0.0, y0, m_dentro, m_fora, dentro)
	if y1 < H:
		parede(eixo, fixo, v0, v1, y1, H, m_dentro, m_fora, dentro)


func interagivel(nome: String, rotulo: String, centro: Vector3, tam: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = "int_" + nome
	sb.collision_layer = 2
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = tam
	cs.shape = bs
	sb.add_child(cs)
	sb.position = centro
	sb.set_meta("acao", nome)
	sb.set_meta("rotulo", rotulo)
	sb.set_meta("ativo", false)
	add_child(sb)
	interagiveis[nome] = sb
	return sb


func modelo(nome: String, caminho: String, altura: float, pos: Vector3, rot_y_graus: float = 0.0) -> Node3D:
	if not ResourceLoader.exists(caminho):
		push_warning("modelo ausente: " + caminho)
		var vazio := Node3D.new()
		vazio.position = pos
		add_child(vazio)
		modelos[nome] = vazio
		return vazio
	var m := PS1.modelo(caminho, altura)
	m.position = pos
	m.rotation_degrees.y = rot_y_graus
	add_child(m)
	modelos[nome] = m
	return m


func colisor(centro: Vector3, tam: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = tam
	cs.shape = bs
	sb.add_child(cs)
	sb.position = centro
	add_child(sb)


# ---------------------------------------------------------------- estrutura

func _chao_e_teto() -> void:
	caixa(Vector3(0, -0.1, 0), Vector3(5, 0, 4.5), PS1.mat("taco", 1.0))
	caixa(Vector3(5, -0.1, 0), Vector3(9, 0, 4.5), PS1.mat("lajota", 0.8))
	caixa(Vector3(-0.2, H, -0.2), Vector3(9.2, H + 0.1, 4.7), PS1.mat("teto", 2.0), false)
	# telhado visto de fora (escuro)
	caixa(Vector3(-0.4, H + 0.1, -0.4), Vector3(9.4, H + 0.25, 4.9), PS1.liso(Color(0.12, 0.08, 0.07)), false)
	# rodape
	var rod := PS1.mat("madeira", 0.5, Color(0.6, 0.5, 0.45))
	caixa(Vector3(0.075, 0, 0.075), Vector3(4.92, 0.08, 0.1), rod, false)
	caixa(Vector3(0.075, 0, 0.075), Vector3(0.1, 0.08, 4.42), rod, false)


func _paredes() -> void:
	var papel := PS1.mat("parede_sala", 1.2)
	var azul := PS1.mat("azulejo", 0.9, Color(0.85, 0.85, 0.8))
	var reboco := PS1.mat("reboco", 1.5)
	# frente (z = 4.5): porta da frente x 1.0..1.9, janela da sala x 3.0..4.4
	parede("x", 4.5, 0.0, 1.0, 0.0, H, papel, reboco, -1)
	parede("x", 4.5, 1.0, 1.9, 2.1, H, papel, reboco, -1)
	parede_vao("x", 4.5, 1.9, 5.0, 3.0, 4.4, 1.0, 2.0, papel, reboco, -1)
	parede("x", 4.5, 5.0, 9.0, 0.0, H, azul, reboco, -1)
	# fundos (z = 0): porta do corredor x 3.6..4.4; janela da cozinha x 6.3..7.7
	parede_vao("x", 0.0, 0.0, 5.0, 3.6, 4.4, 0.0, 2.1, papel, reboco, 1)
	parede_vao("x", 0.0, 5.0, 9.0, 6.3, 7.7, 1.1, 2.0, azul, reboco, 1)
	# laterais
	parede("z", 0.0, 0.0, 4.5, 0.0, H, papel, reboco, 1)
	parede("z", 9.0, 0.0, 4.5, 0.0, H, azul, reboco, -1)
	# divisoria sala/cozinha (x = 5) com passagem z 3.2..4.2
	parede_vao("z", 5.0, 0.0, 4.5, 3.2, 4.2, 0.0, 2.1, papel, azul, -1)

	# porta da frente (abre para dentro, dobradica em x = 1.0)
	porta_frente = Node3D.new()
	porta_frente.position = Vector3(1.0, 0, 4.47)
	add_child(porta_frente)
	caixa(Vector3(0.02, 0, -0.04), Vector3(0.9, 2.08, 0.04), PS1.mat("porta", 2.1), true, porta_frente)
	var mac := caixa(Vector3(0.78, 1.0, -0.07), Vector3(0.84, 1.06, 0.07), PS1.liso(Color(0.75, 0.65, 0.3)), false, porta_frente)
	mac.name = "macaneta"
	# batente
	var bat := PS1.mat("madeira", 0.5, Color(0.5, 0.4, 0.35))
	caixa(Vector3(0.95, 2.1, 4.4), Vector3(1.95, 2.18, 4.6), bat, false)

	# porta do corredor (fechada)
	caixa(Vector3(3.6, 0, 0.02), Vector3(4.4, 2.08, 0.08), PS1.mat("porta", 2.1, Color(0.85, 0.85, 0.85)))
	caixa(Vector3(4.25, 1.0, 0.08), Vector3(4.3, 1.06, 0.13), PS1.liso(Color(0.75, 0.65, 0.3)), false)
	# janela da sala: grade de ferro + vidro baixo (so a metade de baixo, para ver fora)
	var ferro := PS1.liso(Color(0.12, 0.12, 0.13))
	for i in 6:
		var x := 3.0 + 0.25 * i + 0.1
		caixa(Vector3(x, 1.0, 4.55), Vector3(x + 0.03, 2.0, 4.58), ferro, false)
	caixa(Vector3(3.0, 1.48, 4.55), Vector3(4.4, 1.51, 4.58), ferro, false)
	colisor(Vector3(3.7, 1.5, 4.5), Vector3(1.4, 1.0, 0.15))
	# janela da cozinha: so grade
	for i in 5:
		var x := 6.3 + 0.28 * i + 0.12
		caixa(Vector3(x, 1.1, -0.08), Vector3(x + 0.03, 2.0, -0.05), ferro, false)
	colisor(Vector3(7.0, 1.55, 0.0), Vector3(1.4, 0.9, 0.15))


func _quintal_frente() -> void:
	caixa(Vector3(-0.2, -0.1, 4.5), Vector3(9.2, 0, 10), PS1.mat("cimento", 1.5))
	var muro := PS1.mat("muro", 1.0)
	caixa(Vector3(-0.2, 0, 4.5), Vector3(0, 2.2, 10), muro)
	caixa(Vector3(9.0, 0, 4.5), Vector3(9.2, 2.2, 10), muro)
	# muro da frente com portao em x 1.0..2.4
	caixa(Vector3(-0.2, 0, 10), Vector3(1.0, 2.2, 10.2), muro)
	caixa(Vector3(2.4, 0, 10), Vector3(9.2, 2.2, 10.2), muro)
	# portao de ferro (dobradica em x = 2.4, abre para dentro)
	portao = Node3D.new()
	portao.position = Vector3(2.4, 0, 10.1)
	add_child(portao)
	var ferro := PS1.liso(Color(0.16, 0.14, 0.13))
	caixa(Vector3(-1.4, 0.05, -0.03), Vector3(0, 0.12, 0.03), ferro, true, portao)
	caixa(Vector3(-1.4, 1.95, -0.03), Vector3(0, 2.02, 0.03), ferro, false, portao)
	caixa(Vector3(-1.4, 1.0, -0.03), Vector3(0, 1.05, 0.03), ferro, false, portao)
	for i in 12:
		var x := -1.35 + i * 0.12
		caixa(Vector3(x, 0.05, -0.015), Vector3(x + 0.025, 2.02, 0.015), ferro, false, portao)
	var cs := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.4, 2.0, 0.1)
	col.shape = bs
	cs.add_child(col)
	cs.position = Vector3(-0.7, 1.0, 0)
	portao.add_child(cs)
	# degrau e calcada da porta
	caixa(Vector3(0.8, 0, 4.5), Vector3(2.1, 0.03, 5.2), PS1.mat("cimento", 0.8, Color(0.8, 0.8, 0.8)))
	# vasos e tranqueiras no quintal
	caixa(Vector3(7.8, 0, 8.6), Vector3(8.8, 0.9, 9.8), PS1.mat("madeira", 0.6, Color(0.6, 0.55, 0.5)))
	caixa(Vector3(0.1, 0, 6.0), Vector3(0.5, 0.45, 6.4), PS1.liso(Color(0.35, 0.18, 0.12)))
	caixa(Vector3(0.1, 0, 6.7), Vector3(0.5, 0.45, 7.1), PS1.liso(Color(0.35, 0.18, 0.12)))


func _rua() -> void:
	caixa(Vector3(-12, -0.1, 10.2), Vector3(22, 0.0, 18), PS1.liso(Color(0.09, 0.09, 0.1)))
	# calcada
	caixa(Vector3(-12, -0.02, 10.2), Vector3(22, 0.03, 11.6), PS1.mat("cimento", 1.0, Color(0.75, 0.75, 0.75)))
	# casas vizinhas (muros e fachadas escuras)
	var muro := PS1.mat("muro", 1.0, Color(0.7, 0.7, 0.7))
	var reboco := PS1.mat("reboco", 1.5, Color(0.6, 0.6, 0.65))
	caixa(Vector3(-12, 0, 4.0), Vector3(-0.2, 2.2, 10.2), muro)
	caixa(Vector3(9.2, 0, 4.0), Vector3(22, 2.2, 10.2), muro)
	caixa(Vector3(-12, 0, 0), Vector3(-1.5, 4.0, 4.0), reboco)
	caixa(Vector3(10.5, 0, 0), Vector3(22, 4.5, 4.0), reboco)
	caixa(Vector3(-12, 0, 18), Vector3(22, 2.4, 18.3), muro)
	caixa(Vector3(-12, 0, 21), Vector3(22, 5.0, 21.5), reboco)
	# poste
	var poste := PS1.liso(Color(0.3, 0.3, 0.3))
	caixa(Vector3(4.9, 0, 11.0), Vector3(5.1, 5.2, 11.2), poste)
	caixa(Vector3(4.2, 5.0, 11.05), Vector3(5.1, 5.1, 11.15), poste, false)
	caixa(Vector3(4.15, 4.85, 11.0), Vector3(4.45, 5.0, 11.2), PS1.liso(Color(1.0, 0.7, 0.35), 2.0), false)
	# limites invisiveis
	colisor(Vector3(5, 1, 17.9), Vector3(40, 2, 0.4))
	colisor(Vector3(-6.5, 1, 14), Vector3(0.4, 2, 8))
	colisor(Vector3(15.5, 1, 14), Vector3(0.4, 2, 8))


func _quintal_fundos() -> void:
	caixa(Vector3(-0.2, -0.1, -7), Vector3(9.2, 0, 0), PS1.mat("cimento", 1.5, Color(0.8, 0.8, 0.85)), false)
	var muro := PS1.mat("muro", 1.0)
	caixa(Vector3(-0.2, 0, -7.2), Vector3(9.2, 2.4, -7.0), muro, false)
	caixa(Vector3(9.0, 0, -7), Vector3(9.2, 2.4, 0), muro, false)
	caixa(Vector3(-0.2, 0, -7), Vector3(0, 2.4, 0), muro, false)
	# varal com lencol
	var arame := PS1.liso(Color(0.4, 0.4, 0.4))
	caixa(Vector3(4.5, 0, -3.6), Vector3(4.56, 1.9, -3.54), arame, false)
	caixa(Vector3(9.0, 1.85, -3.58), Vector3(4.5, 1.87, -3.56), arame, false)
	lencol = Node3D.new()
	add_child(lencol)
	caixa(Vector3(6.6, 0.55, -3.57), Vector3(7.5, 1.86, -3.55), PS1.liso(Color(0.62, 0.62, 0.58)), false, lencol)
	# tanque
	caixa(Vector3(0.2, 0, -1.0), Vector3(1.0, 0.9, -0.2), PS1.liso(Color(0.45, 0.45, 0.43)), false)


func _moveis() -> void:
	# --- sala
	modelo("sofa", "res://modelos/sofa.glb", 0.85, Vector3(0.55, 0, 2.2), 90)
	colisor(Vector3(0.55, 0.4, 2.2), Vector3(0.9, 0.8, 2.0))
	modelo("tv", "res://modelos/tv.glb", 1.15, Vector3(4.5, 0, 2.2), -90)
	colisor(Vector3(4.5, 0.55, 2.2), Vector3(0.7, 1.1, 1.0))
	# brilho da tela da TV
	tela_tv = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 0.32)
	tela_tv.mesh = q
	tela_tv.material_override = PS1.liso(Color(0.5, 0.6, 0.9), 1.5)
	tela_tv.position = Vector3(4.12, 0.88, 2.2)
	tela_tv.rotation_degrees.y = -90
	tela_tv.visible = false
	add_child(tela_tv)
	# mesinha do telefone
	caixa(Vector3(0.15, 0, 3.6), Vector3(0.65, 0.7, 4.3), PS1.mat("madeira", 0.6))
	modelo("telefone", "res://modelos/telefone.glb", 0.14, Vector3(0.4, 0.7, 3.95), 90)
	interagivel("telefone", "USAR TELEFONE", Vector3(0.4, 0.8, 3.95), Vector3(0.5, 0.4, 0.6))
	# abajur de pe no canto
	var aj := PS1.liso(Color(0.25, 0.2, 0.15))
	caixa(Vector3(0.4, 0, 0.4), Vector3(0.45, 1.5, 0.45), aj, false)
	caixa(Vector3(0.25, 0, 0.25), Vector3(0.6, 0.04, 0.6), aj)
	caixa(Vector3(0.22, 1.45, 0.22), Vector3(0.63, 1.75, 0.63), PS1.liso(Color(1.0, 0.75, 0.45), 1.2), false)
	# tapete
	caixa(Vector3(1.4, 0, 1.3), Vector3(3.6, 0.015, 3.1), PS1.mat("tecido", 0.7, Color(0.7, 0.4, 0.35)), false)
	# quadro torto na parede
	var quadro := caixa(Vector3(2.0, 1.4, 0.08), Vector3(2.7, 1.9, 0.11), PS1.mat("madeira", 0.3, Color(0.5, 0.45, 0.4)), false)
	quadro.rotation_degrees.z = 4
	# --- cozinha
	modelo("geladeira", "res://modelos/geladeira.glb", 1.7, Vector3(8.55, 0, 0.55), -90)
	colisor(Vector3(8.55, 0.85, 0.55), Vector3(0.75, 1.7, 0.75))
	interagivel("geladeira", "OLHAR GELADEIRA", Vector3(8.2, 1.2, 0.55), Vector3(0.2, 0.8, 0.6))
	modelo("fogao", "res://modelos/fogao.glb", 0.85, Vector3(8.6, 0, 2.0), -90)
	colisor(Vector3(8.6, 0.42, 2.0), Vector3(0.65, 0.85, 0.65))
	modelo("mesa", "res://modelos/mesa.glb", 0.95, Vector3(7.0, 0, 2.5), 0)
	colisor(Vector3(7.0, 0.4, 2.5), Vector3(1.3, 0.8, 1.1))
	# bancada e pia sob a janela
	var banc := PS1.mat("azulejo", 0.4, Color(0.85, 0.85, 0.8))
	caixa(Vector3(5.2, 0, 0.1), Vector3(7.9, 0.88, 0.7), PS1.mat("madeira", 0.6, Color(0.7, 0.6, 0.5)))
	caixa(Vector3(5.15, 0.88, 0.08), Vector3(7.95, 0.92, 0.72), banc, false)
	caixa(Vector3(6.6, 0.84, 0.2), Vector3(7.4, 0.925, 0.6), PS1.liso(Color(0.55, 0.57, 0.6)), false)
	caixa(Vector3(6.97, 0.92, 0.12), Vector3(7.03, 1.2, 0.18), PS1.liso(Color(0.6, 0.6, 0.62)), false)
	interagivel("pia", "BEBER AGUA", Vector3(7.0, 1.0, 0.45), Vector3(0.8, 0.3, 0.5))
	# dinheiro na mesa
	dinheiro = Node3D.new()
	dinheiro.position = Vector3(6.8, 0.97, 2.75)
	add_child(dinheiro)
	var nota := PS1.liso(Color(0.35, 0.55, 0.4))
	caixa(Vector3(-0.08, 0, -0.04), Vector3(0.08, 0.01, 0.04), nota, false, dinheiro)
	var nota2 := caixa(Vector3(-0.07, 0.01, -0.035), Vector3(0.09, 0.02, 0.045), PS1.liso(Color(0.6, 0.45, 0.35)), false, dinheiro)
	nota2.rotation_degrees.y = 15
	dinheiro.visible = false
	interagivel("mesa", "PEGAR DINHEIRO", Vector3(6.8, 1.0, 2.75), Vector3(0.6, 0.3, 0.5))
	# lampada da cozinha (fio + bulbo)
	caixa(Vector3(6.99, 2.3, 2.19), Vector3(7.01, H, 2.21), PS1.liso(Color(0.1, 0.1, 0.1)), false)
	caixa(Vector3(6.94, 2.2, 2.14), Vector3(7.06, 2.32, 2.26), PS1.liso(Color(1.0, 0.9, 0.6), 2.0), false)
	# porta e portao como interagiveis
	interagivel("porta", "PORTA", Vector3(1.45, 1.0, 4.5), Vector3(0.9, 2.0, 0.3))
	interagivel("portao", "PORTÃO", Vector3(1.7, 1.0, 10.1), Vector3(1.4, 2.0, 0.4))
	interagivel("corredor", "PORTA", Vector3(4.0, 1.0, 0.1), Vector3(0.8, 2.0, 0.3))
	interagivel("janela", "OLHAR JANELA", Vector3(3.7, 1.5, 4.45), Vector3(1.4, 1.0, 0.2))
	# a Coisa no quintal dos fundos, meio atras do lencol
	vulto_quintal = modelo("coisa_quintal", "res://modelos/coisa.glb", 2.3, Vector3(7.2, 0, -4.6), 0)
	PS1.tingir(vulto_quintal, Color(0.7, 0.7, 0.78))
	vulto_quintal.visible = false


func _luzes() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.01, 0.02)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.16, 0.17, 0.24)
	e.ambient_light_energy = 0.22
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color(0.0, 0.0, 0.01)
	e.fog_depth_begin = 3.0
	e.fog_depth_end = 16.0
	e.fog_depth_curve = 1.4
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	add_child(env)

	luz_sala = _omni(Vector3(0.45, 1.6, 0.45), Color(1.0, 0.62, 0.32), 1.6, 6.5, true)
	luz_cozinha = _omni(Vector3(7.0, 2.1, 2.2), Color(1.0, 0.84, 0.55), 0.85, 5.5, true)
	luz_tv = _omni(Vector3(3.8, 0.9, 2.2), Color(0.45, 0.55, 1.0), 0.0, 3.5, false)
	luz_varanda = _omni(Vector3(1.45, 2.4, 4.9), Color(1.0, 0.8, 0.5), 0.7, 4.5, false)
	luz_poste = _omni(Vector3(4.3, 4.6, 11.1), Color(1.0, 0.6, 0.25), 2.2, 9.0, false)
	_omni(Vector3(6.6, 2.8, -3.0), Color(0.5, 0.55, 0.8), 1.3, 4.0, false)


func _omni(pos: Vector3, cor: Color, energia: float, alcance: float, sombra: bool) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = cor
	l.light_energy = energia
	l.omni_range = alcance
	l.omni_attenuation = 1.2
	l.shadow_enabled = sombra
	l.light_specular = 0.0
	add_child(l)
	return l


func _garoa() -> void:
	var p := CPUParticles3D.new()
	p.amount = 500
	p.lifetime = 1.2
	p.position = Vector3(4.5, 6.0, 12.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(9, 0.2, 7)
	p.direction = Vector3(0.1, -1, 0)
	p.spread = 3
	p.gravity = Vector3(0, -2, 0)
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 8.0
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.25)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.6, 0.6, 0.7, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	p.mesh = q
	add_child(p)


func _process(dt: float) -> void:
	_t += dt
	if tv_ligada:
		var f := 0.35 + 0.25 * sin(_t * 7.3) * sin(_t * 2.1) + randf() * 0.15
		luz_tv.light_energy = f
		tela_tv.visible = true
	else:
		luz_tv.light_energy = 0.0
		tela_tv.visible = false
