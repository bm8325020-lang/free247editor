extends Node3D
## Monta a casa do Rafa: sala, cozinha, quintal da frente, rua e quintal dos fundos.
## Medidas em metros. Sala x 0..5, cozinha x 5..9, ambas z 0..4.5.
## A frente da casa fica em z = 4.5 (quintal da frente ate z = 10, rua depois).

const H := 2.7        # pe-direito
const E := 0.15       # espessura das paredes
const COISA := "res://modelos/coisa2.glb"
const Y2 := H + 0.15  # piso do andar de cima (sobrado)
const H2 := 2.6       # pe-direito do andar de cima
const ESC_X0 := 0.9   # escada: sobe de x = 3.5 (embaixo) ate x = 0.9 (em cima), z 0..1
const ESC_X1 := 3.5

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
# Ato 1
var porta_corredor: Node3D
var porta_quarto: Node3D
var porta_banheiro: Node3D
var porta_pais: Node3D
var porta_guarda: Node3D      # porta esquerda do guarda-roupa (a fita fica atras dela)
var quadro_corredor: Node3D
var pendente_corredor: Node3D   # pivo da lampada do corredor (balanca)
var espelho: MeshInstance3D
var rasgo_sofa: Node3D
var pizza: Node3D
var fita: Node3D
var coberta: Node3D
var ventilador: Node3D
var vulto_corredor: Node3D
var luz_quarto: OmniLight3D
var luz_corredor: OmniLight3D
var luz_banheiro: OmniLight3D
var luz_fresta: OmniLight3D   # luz fraca atras da porta dos pais (so no relance)
var ventilador_ligado := true
# Ato 2
var balde: Node3D
var fita2: Node3D
var fita3: Node3D
var quadro_luz: Node3D
var tampa_quadro: Node3D
var mao: Node3D
var cortina_sala: Node3D
var fogo: Node3D
var fone: Node3D            # o fone do telefone (sai do gancho e vai ao ouvido)
var fone_gancho: Transform3D
var fone_pai: Node3D
var luz_fogo: OmniLight3D
var lanterna_obj: Node3D
var pratos: Array[Node3D] = []
# Ato 3
var interruptores: Dictionary = {}   # comodo -> Node3D (a alavanca)
var alcapao: Node3D
var buraco_forro: MeshInstance3D
var escada: Node3D
var fitas45: Node3D
var fita_extra: Node3D
# forro (fica longe da casa; o jogador e levado para la ao subir)
const _Ala := preload("res://scripts/ala_oeste.gd")
const FORRO := Vector3(40, 0, 0)
const FORRO_L := 18.0     # comprimento do sotao (era 12.5)
var frestas_chao: Array[MeshInstance3D] = []
var frestas_telha: Array[MeshInstance3D] = []
var luz_sol: OmniLight3D
var luar: Array[OmniLight3D] = []
# casa da Dona Zuleica (vizinha da direita) e a rua
var portao_viz: Node3D
var porta_viz: Node3D
var porta_quarto_viz: Node3D
var velas: Array[OmniLight3D] = []   # as que tremem (vazia = apagadas)
var _velas_todas: Array[OmniLight3D] = []
var luz_poste2: OmniLight3D
var zuleica: Node3D
var vulto_viz: Node3D          # a Coisa na janela da cozinha da vizinha
var moto: Node3D
var rafa_rua: Node3D           # marcador de onde o Rafa aparece na rua   # so acende quando a energia cai (ninguem fica no breu total)
var modelos: Dictionary = {}        # nome -> Node3D
# andar de cima
var porta_quarto_pais2: Node3D
var porta_banheiro2: Node3D
var porta_trancado: Node3D
var luz_corredor2: OmniLight3D
var luz_pais2: OmniLight3D
var luz_trancado: OmniLight3D
var vulto_janela: Node3D       # quase humano parado na janela de cima (visto da rua)
var abajur_luz: OmniLight3D
var cartas_mesa: Node3D
var luz_salao: OmniLight3D      # luz do salao da ala oeste
var vulto_salao: Node3D        # quase humano no fundo do salao (visto pela passagem da sala)
var porta_suite: Node3D
var porta_infantil: Node3D
var vulto_corredor2: Node3D    # quase humano no fim do corredor de cima (vislumbre)

var _t := 0.0
var tv_ligada := true


func construir() -> void:
	_chao_e_teto()
	_paredes()
	_ala_quartos()
	_quintal_frente()
	_rua()
	_quintal_fundos()
	_casa_vizinha()
	_moveis()
	_Ala.construir(self)
	_luzes()
	_garoa()


# ---------------------------------------------------------------- utilidades

func _cama_casal(p: Vector3, rot_y: float, pai: Node3D) -> void:
	## 1,6 x 2,0 m, comprida em z (como os colisores). Cabeceira atras (-z) com rot 0/90, na frente com 180/-90.
	var mad := PS1.mat("madeira", 0.6, Color(0.45, 0.3, 0.2))
	var lencol := PS1.mat("tecido", 0.5, Color(0.85, 0.82, 0.74))
	var colcha := PS1.mat("tecido", 0.4, Color(0.55, 0.35, 0.3))
	var s := -1.0 if (rot_y > 135.0 or rot_y < -45.0) else 1.0     # +1: cabeceira em -z
	var cab := p.z - s * 1.0
	caixa(Vector3(p.x - 0.8, p.y, p.z - 1.0), Vector3(p.x + 0.8, p.y + 0.3, p.z + 1.0), mad, false, pai)
	caixa(Vector3(p.x - 0.76, p.y + 0.3, p.z - 0.96), Vector3(p.x + 0.76, p.y + 0.5, p.z + 0.96), lencol, false, pai)
	# colcha cobrindo dois tercos, caindo um pouco nos lados
	caixa(Vector3(p.x - 0.79, p.y + 0.32, cab + s * 0.55), Vector3(p.x + 0.79, p.y + 0.52, p.z + s * 1.0), colcha, false, pai)
	# travesseiros
	for dx in [-0.38, 0.38]:
		caixa(Vector3(p.x + dx - 0.3, p.y + 0.5, cab + s * 0.1), Vector3(p.x + dx + 0.3, p.y + 0.62, cab + s * 0.45), lencol, false, pai)
	# cabeceira alta e pe baixo
	caixa(Vector3(p.x - 0.85, p.y, cab - s * 0.06), Vector3(p.x + 0.85, p.y + 1.1, cab), mad, false, pai)
	caixa(Vector3(p.x - 0.85, p.y, p.z + s * 1.0), Vector3(p.x + 0.85, p.y + 0.6, p.z + s * 1.06), mad, false, pai)


func _comoda(p: Vector3, altura: float, rot_y: float, pai: Node3D) -> void:
	## comoda de 3 gavetas. A frente segue a regra dos modelos: 0 = +z, 90 = +x, -90 = -x, 180 = -z.
	var mad := PS1.mat("madeira", 0.5, Color(0.42, 0.28, 0.18))
	var gav := PS1.mat("madeira", 0.4, Color(0.5, 0.34, 0.22))
	var puxador := PS1.liso(Color(0.75, 0.65, 0.4))
	var r := deg_to_rad(rot_y)
	var f := Vector3(sin(r), 0, cos(r)).round()                    # para onde a frente aponta
	var lado := Vector3(f.z, 0, -f.x).abs()
	var meia := lado * 0.4 + f.abs() * 0.22
	caixa(p - meia, p + meia + Vector3(0, altura, 0), mad, false, pai)
	for i in 3:
		var y0 := p.y + 0.08 + i * (altura - 0.12) / 3.0
		var y1 := y0 + (altura - 0.12) / 3.0 - 0.04
		var c := p + f * 0.225
		caixa(c - lado * 0.36 + Vector3(0, y0 - p.y, 0), c + lado * 0.36 + f * 0.02 + Vector3(0, y1 - p.y, 0), gav, false, pai)
		var m := c + f * 0.03 + Vector3(0, (y0 + y1) * 0.5 - p.y, 0)
		caixa(m - lado * 0.08 - Vector3(0, 0.015, 0), m + lado * 0.08 + f * 0.02 + Vector3(0, 0.015, 0), puxador, false, pai)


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


## Objeto gerado pela nossa IA 3D (caso73/modelos/<nome>.glb), se existir.
## Devolve false se o arquivo nao existe (ai quem chamou monta a versao de caixas).
func objeto_ia(nome: String, altura: float, pos: Vector3, rot_y: float = 0.0, pai: Node3D = self) -> bool:
	# a cama de casal e a comoda da IA sairam quebradas (colchao derretido, gaveta solta):
	# montadas aqui, limpas. Quem chama continua pondo o colisor.
	if nome == "cama_casal":
		_cama_casal(pos, rot_y, pai)
		return true
	if nome == "comoda":
		_comoda(pos, altura, rot_y, pai)
		return true
	var cam := "res://modelos/%s.glb" % nome
	if not ResourceLoader.exists(cam):
		return false
	var m := PS1.modelo(cam, altura)
	m.position = pos
	m.rotation_degrees.y = rot_y
	pai.add_child(m)
	return true


func colisor(centro: Vector3, tam: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = tam
	cs.shape = bs
	sb.add_child(cs)
	sb.position = centro
	add_child(sb)


# ---------------------------------------------------------------- portas

## Porta que gira na dobradica. rot_base = rotacao (graus) com a porta fechada.
func porta_giratoria(dobradica: Vector3, rot_base: float, larg: float = 0.8,
		cor: Color = Color(0.85, 0.85, 0.85)) -> Node3D:
	var n := Node3D.new()
	n.position = dobradica
	n.rotation_degrees.y = rot_base
	n.set_meta("base", rot_base)
	add_child(n)
	caixa(Vector3(0.02, 0, -0.035), Vector3(larg - 0.02, 2.06, 0.035), PS1.mat("porta", 2.1, cor), true, n)
	var ouro := PS1.liso(Color(0.75, 0.65, 0.3))
	caixa(Vector3(larg - 0.15, 1.0, -0.08), Vector3(larg - 0.1, 1.05, 0.08), ouro, false, n)
	return n


# ---------------------------------------------------------------- pia da cozinha

func _pia_cozinha(banc: Material) -> void:
	var mad := PS1.mat("madeira", 0.6, Color(0.7, 0.6, 0.5))
	# bancada da esquerda (armario de madeira + tampo de azulejo) e sobra da direita
	caixa(Vector3(5.2, 0, 0.1), Vector3(6.4, 0.7, 0.7), mad)
	caixa(Vector3(5.15, 0.7, 0.08), Vector3(6.4, 0.92, 0.72), banc)
	caixa(Vector3(7.6, 0, 0.1), Vector3(7.95, 0.7, 0.7), mad)
	caixa(Vector3(7.6, 0.7, 0.08), Vector3(7.95, 0.92, 0.72), banc)
	# gabinete gerado pela IA 3D (ia3d/): portas de madeira e pes
	modelo("pia_gabinete", "res://modelos/pia_ia.glb", 0.9, Vector3(7.0, 0, 0.4), 0)
	colisor(Vector3(7.0, 0.45, 0.4), Vector3(1.2, 0.9, 0.64))
	# tampo de inox com a cuba (x 6.7..7.3, z 0.2..0.6)
	var inox := PS1.liso(Color(0.66, 0.68, 0.72))
	var inox_esc := PS1.liso(Color(0.4, 0.42, 0.46))
	caixa(Vector3(6.4, 0.9, 0.08), Vector3(6.7, 0.93, 0.72), inox)
	caixa(Vector3(7.3, 0.9, 0.08), Vector3(7.6, 0.93, 0.72), inox)
	caixa(Vector3(6.7, 0.9, 0.08), Vector3(7.3, 0.93, 0.2), inox)
	caixa(Vector3(6.7, 0.9, 0.6), Vector3(7.3, 0.93, 0.72), inox)
	# saia de inox na frente e nos lados do tampo: cobre a emenda com o gabinete
	caixa(Vector3(6.4, 0.84, 0.72), Vector3(7.6, 0.93, 0.735), inox, false)
	caixa(Vector3(6.385, 0.84, 0.08), Vector3(6.4, 0.93, 0.735), inox, false)
	caixa(Vector3(7.6, 0.84, 0.08), Vector3(7.615, 0.93, 0.735), inox, false)
	# borda levantada em volta da cuba
	caixa(Vector3(6.68, 0.93, 0.18), Vector3(7.32, 0.938, 0.2), inox, false)
	caixa(Vector3(6.68, 0.93, 0.6), Vector3(7.32, 0.938, 0.62), inox, false)
	caixa(Vector3(6.68, 0.93, 0.2), Vector3(6.7, 0.938, 0.6), inox, false)
	caixa(Vector3(7.3, 0.93, 0.2), Vector3(7.32, 0.938, 0.6), inox, false)
	# cuba funda: fundo, paredes (mais escuras la dentro) e ralo
	caixa(Vector3(6.7, 0.72, 0.2), Vector3(7.3, 0.74, 0.6), inox_esc, false)
	caixa(Vector3(6.7, 0.74, 0.2), Vector3(6.715, 0.9, 0.6), inox_esc, false)
	caixa(Vector3(7.285, 0.74, 0.2), Vector3(7.3, 0.9, 0.6), inox_esc, false)
	caixa(Vector3(6.7, 0.74, 0.2), Vector3(7.3, 0.9, 0.215), inox_esc, false)
	caixa(Vector3(6.7, 0.74, 0.585), Vector3(7.3, 0.9, 0.6), inox_esc, false)
	_cilindro(Vector3(7.0, 0.741, 0.4), 0.025, 0.004, PS1.liso(Color(0.08, 0.08, 0.08)))
	# prato sujo dentro da cuba
	_cilindro(Vector3(6.86, 0.745, 0.33), 0.1, 0.01, PS1.liso(Color(0.85, 0.83, 0.78)))
	_torneira()
	# escorredor com copos (agora na bancada da esquerda)
	# escorredor de arame cromado sobre bandeja de aluminio: grade fina, copos de boca pra baixo
	var alu := PS1.liso(Color(0.7, 0.71, 0.7))
	var arame := PS1.liso(Color(0.82, 0.82, 0.8))
	caixa(Vector3(5.88, 0.915, 0.18), Vector3(6.37, 0.925, 0.62), alu, false)          # bandeja
	caixa(Vector3(5.88, 0.925, 0.18), Vector3(6.37, 0.94, 0.19), alu, false)           # borda
	caixa(Vector3(5.88, 0.925, 0.61), Vector3(6.37, 0.94, 0.62), alu, false)
	for i in 9:                                                                         # grade do fundo
		var x := 5.91 + i * 0.054
		caixa(Vector3(x, 0.95, 0.2), Vector3(x + 0.006, 0.956, 0.6), arame, false)
	for z in [0.21, 0.4, 0.59]:
		caixa(Vector3(5.9, 0.95, z), Vector3(6.35, 0.956, z + 0.006), arame, false)
	for z in [0.21, 0.59]:                                                              # alcas
		for x in [5.9, 6.344]:
			caixa(Vector3(x, 0.95, z), Vector3(x + 0.006, 1.06, z + 0.006), arame, false)
		caixa(Vector3(5.9, 1.054, z), Vector3(6.35, 1.06, z + 0.006), arame, false)
	for i in 6:                                                                         # dentes dos pratos
		var z := 0.25 + i * 0.05
		caixa(Vector3(6.27, 0.95, z), Vector3(6.276, 1.03, z + 0.006), arame, false)
	var vidro := PS1.liso(Color(0.72, 0.8, 0.78), 0.05)
	for z in [0.27, 0.39, 0.51]:                                                        # copos americanos
		_cilindro(Vector3(6.02, 1.0, z), 0.034, 0.09, vidro)
		_cilindro(Vector3(6.02, 0.958, z), 0.038, 0.008, vidro)
	_cilindro(Vector3(6.13, 1.0, 0.33), 0.04, 0.085, PS1.liso(Color(0.7, 0.3, 0.2)))    # caneca esmaltada
	interagivel("pia", "PEGAR ÁGUA", Vector3(7.0, 1.0, 0.4), Vector3(0.8, 0.4, 0.5))


## Telefone de disco dos anos 70, montado em pecas: o fone sai do gancho.
func _telefone(p: Vector3) -> void:
	var bak := PS1.liso(Color(0.12, 0.1, 0.09))             # baquelite preto
	var t := Node3D.new()
	t.position = p
	t.rotation_degrees.y = 90                                # disco virado para a sala (+x)
	add_child(t)
	caixa(Vector3(-0.11, 0, -0.1), Vector3(0.11, 0.07, 0.1), bak, false, t)
	caixa(Vector3(-0.1, 0.07, -0.08), Vector3(0.1, 0.1, 0.07), bak, false, t)
	# disco: prato branco com o anel de furos
	var d := _cilindro(Vector3(0, 0.095, 0.075), 0.055, 0.01, PS1.liso(Color(0.85, 0.83, 0.78)), t, true)
	d.rotation_degrees.x = 60
	var anel := _cilindro(Vector3(0, 0.097, 0.081), 0.045, 0.006, bak, t, true)
	anel.rotation_degrees.x = 60
	# gancho
	for x in [-0.085, 0.085]:
		caixa(Vector3(x - 0.012, 0.1, -0.05), Vector3(x + 0.012, 0.125, -0.02), bak, false, t)
	# fone: alca + bocal + escuta
	fone = Node3D.new()
	fone.position = Vector3(0, 0.135, -0.035)
	t.add_child(fone)
	caixa(Vector3(-0.1, -0.012, -0.018), Vector3(0.1, 0.012, 0.018), bak, false, fone)
	for x in [-0.09, 0.09]:
		var c := _cilindro(Vector3(x, -0.018, 0), 0.03, 0.03, bak, fone)
	fone_gancho = fone.transform
	fone_pai = t
	# fio enrolado ate a base
	caixa(Vector3(0.1, -0.06, -0.01), Vector3(0.115, 0.0, 0.005), bak, false, t)


func _cilindro(pos: Vector3, raio: float, altura: float, m: Material, pai: Node3D = self, deitado := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = raio
	cm.bottom_radius = raio
	cm.height = altura
	cm.radial_segments = 10
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	if deitado:
		mi.rotation_degrees.x = 90
	pai.add_child(mi)
	return mi


# ---------------------------------------------------------------- torneira que abre

var torneira_aberta := false
var registro: Node3D          # alavanca que gira ao abrir
var agua_jato: Node3D         # filete de agua (cresce de cima para baixo)
var agua_respingo: CPUParticles3D
var agua_cuba: MeshInstance3D # lamina de agua que sobe no fundo da cuba
const BICO := Vector3(7.0, 1.135, 0.36)
const FUNDO_CUBA := 0.742


func _torneira() -> void:
	# torneira de bancada cromada, anos 70: canopla, corpo grosso, bica em pescoco de ganso
	# (tres gomos) com arejador, e registro em cruz com botao de porcelana
	var metal := PS1.liso(Color(0.8, 0.81, 0.84), 0.04)
	var escuro := PS1.liso(Color(0.45, 0.46, 0.48))
	_cilindro(Vector3(7.0, 0.948, 0.14), 0.035, 0.012, metal)          # canopla
	_cilindro(Vector3(7.0, 0.985, 0.14), 0.022, 0.06, metal)           # corpo
	_cilindro(Vector3(7.0, 1.02, 0.14), 0.026, 0.012, escuro)          # anel
	var g1 := _cilindro(Vector3(7.0, 1.075, 0.155), 0.014, 0.11, metal)  # sobe, inclinando
	g1.rotation_degrees.x = 15
	var g2 := _cilindro(Vector3(7.0, 1.14, 0.215), 0.014, 0.1, metal)    # curva
	g2.rotation_degrees.x = 60
	var g3 := _cilindro(Vector3(7.0, 1.158, 0.295), 0.013, 0.12, metal)  # sai para a cuba
	g3.rotation_degrees.x = 95
	var g4 := _cilindro(Vector3(7.0, 1.15, 0.352), 0.014, 0.035, metal)  # desce no bico
	g4.rotation_degrees.x = 20
	_cilindro(Vector3(7.0, 1.135, 0.36), 0.016, 0.014, escuro)         # arejador
	# registro em cruz, no corpo (gira para abrir)
	registro = Node3D.new()
	registro.position = Vector3(7.0, 1.04, 0.14)
	add_child(registro)
	_cilindro(Vector3(0, 0.01, 0), 0.012, 0.02, metal, registro)
	for ang in [0, 90]:
		var braco := Node3D.new()
		braco.rotation_degrees.y = ang
		registro.add_child(braco)
		caixa(Vector3(-0.045, 0.016, -0.006), Vector3(0.045, 0.028, 0.006), metal, false, braco)
		for x in [-0.045, 0.045]:
			_cilindro(Vector3(x, 0.022, 0), 0.009, 0.014, metal, braco)
	_cilindro(Vector3(0, 0.034, 0), 0.011, 0.01, PS1.liso(Color(0.92, 0.92, 0.9)), registro)   # porcelana
	_cilindro(Vector3(0, 0.04, 0), 0.006, 0.003, PS1.liso(Color(0.8, 0.18, 0.14)), registro)    # Q (vermelho)
	# agua (material transparente, sem luz: brilha um pouco no escuro)
	var agua_mat := StandardMaterial3D.new()
	agua_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	agua_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	agua_mat.albedo_color = Color(0.72, 0.82, 0.9, 0.55)
	agua_jato = Node3D.new()
	agua_jato.position = BICO
	add_child(agua_jato)
	var jato := _cilindro(Vector3(0, -(BICO.y - FUNDO_CUBA) / 2.0, 0), 0.006, BICO.y - FUNDO_CUBA, agua_mat, agua_jato)
	jato.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	agua_jato.scale = Vector3(1, 0.001, 1)
	agua_jato.visible = false
	agua_respingo = CPUParticles3D.new()
	agua_respingo.position = Vector3(BICO.x, FUNDO_CUBA + 0.005, BICO.z)
	agua_respingo.emitting = false
	agua_respingo.amount = 28
	agua_respingo.lifetime = 0.35
	agua_respingo.direction = Vector3.UP
	agua_respingo.spread = 70.0
	agua_respingo.initial_velocity_min = 0.25
	agua_respingo.initial_velocity_max = 0.6
	agua_respingo.gravity = Vector3(0, -6.0, 0)
	var gota := QuadMesh.new()
	gota.size = Vector2(0.008, 0.008)
	agua_respingo.mesh = gota
	agua_respingo.material_override = agua_mat
	add_child(agua_respingo)
	agua_cuba = MeshInstance3D.new()
	var lamina := PlaneMesh.new()
	lamina.size = Vector2(0.57, 0.37)
	agua_cuba.mesh = lamina
	agua_cuba.material_override = agua_mat
	agua_cuba.position = Vector3(7.0, FUNDO_CUBA + 0.002, 0.4)
	agua_cuba.visible = false
	add_child(agua_cuba)


## Abre ou fecha a torneira: gira o registro, a agua desce do bico, respinga
## e vai enchendo o fundo da cuba (ate uns 3 cm). Fechada, a cuba esvazia.
func abrir_torneira(aberta: bool) -> void:
	if aberta == torneira_aberta:
		return
	torneira_aberta = aberta
	var tw := create_tween().set_parallel(true)
	tw.tween_property(registro, "rotation_degrees:y", 75.0 if aberta else 0.0, 0.35).set_trans(Tween.TRANS_SINE)
	if aberta:
		agua_jato.position = BICO
		agua_jato.visible = true
		agua_cuba.visible = true
		tw.tween_property(agua_jato, "scale:y", 1.0, 0.18).set_delay(0.2)
		tw.tween_callback(func() -> void: agua_respingo.emitting = torneira_aberta).set_delay(0.38)
		tw.tween_property(agua_cuba, "position:y", FUNDO_CUBA + 0.03, 9.0).set_delay(0.4)
	else:
		agua_respingo.emitting = false
		tw.tween_property(agua_jato, "position:y", FUNDO_CUBA, 0.15)
		tw.tween_property(agua_jato, "scale:y", 0.001, 0.15)
		tw.tween_property(agua_cuba, "position:y", FUNDO_CUBA + 0.002, 4.0)
		await tw.finished
		if not torneira_aberta:
			agua_jato.visible = false
			agua_jato.position = BICO
			agua_cuba.visible = false


# ---------------------------------------------------------------- ala dos quartos (Ato 1)
# Atras da sala (z -6..0): corredor x 3.5..5, quarto do Rafa x 0..3.5 / z -3.4..0,
# banheiro x 0..3.5 / z -6..-3.4.

func _ala_quartos() -> void:
	var papel_q := PS1.mat("parede_sala", 1.2, Color(0.72, 0.8, 0.95))
	var papel_c := PS1.mat("parede_sala", 1.2, Color(0.9, 0.85, 0.8))
	var verde := PS1.mat("azulejo", 0.5, Color(0.55, 0.8, 0.62))
	var reboco := PS1.mat("reboco", 1.5)
	# chao e teto
	caixa(Vector3(0, -0.1, -3.4), Vector3(5, 0, 0), PS1.mat("taco", 1.0))
	caixa(Vector3(3.5, -0.1, -6), Vector3(5, 0, -3.4), PS1.mat("taco", 1.0))
	caixa(Vector3(0, -0.1, -6), Vector3(3.5, 0, -3.4), PS1.mat("lajota", 0.5, Color(0.75, 0.82, 0.78)))
	caixa(Vector3(-0.2, H, -6.2), Vector3(5.2, H + 0.1, -0.2), PS1.mat("teto", 2.0), false)
	caixa(Vector3(-0.4, H + 0.1, -6.4), Vector3(5.4, H + 0.25, -0.2), PS1.liso(Color(0.12, 0.08, 0.07)), false)
	# paredes externas
	parede("z", 0.0, -3.4, 0.0, 0.0, H, papel_q, reboco, 1)
	parede("z", 0.0, -6.0, -3.4, 0.0, H, verde, reboco, 1)
	parede("z", 5.0, -6.0, 0.0, 0.0, H, papel_c, reboco, -1)
	parede("x", -6.0, 0.0, 3.5, 0.0, H, verde, reboco, 1)
	parede_vao("x", -6.0, 3.5, 5.0, 3.85, 4.65, 0.0, 2.1, papel_c, reboco, 1)
	# parede do corredor (x = 3.5) com as portas do quarto e do banheiro
	parede_vao("z", 3.5, -3.4, 0.0, -2.2, -1.4, 0.0, 2.1, papel_c, papel_q, 1)
	parede_vao("z", 3.5, -6.0, -3.4, -5.0, -4.2, 0.0, 2.1, papel_c, verde, 1)
	# divisoria quarto / banheiro
	parede("x", -3.4, 0.0, 3.5, 0.0, H, papel_q, verde, 1)
	# portas
	porta_quarto = porta_giratoria(Vector3(3.5, 0, -1.4), 90.0)
	porta_banheiro = porta_giratoria(Vector3(3.5, 0, -4.2), 90.0, 0.8, Color(0.95, 0.95, 0.9))
	porta_pais = porta_giratoria(Vector3(3.85, 0, -6.0), 0.0, 0.8, Color(0.7, 0.62, 0.55))
	interagivel("porta_corredor", "ABRIR", Vector3(4.0, 1.0, 0.0), Vector3(0.8, 2.0, 0.3))
	interagivel("porta_banheiro", "BATER", Vector3(3.55, 1.0, -4.6), Vector3(0.3, 2.0, 0.8)).set_meta("auto_pos", Vector3(4.05, 0, -4.6))
	interagivel("porta_pais", "TRANCADA", Vector3(4.25, 1.0, -5.95), Vector3(0.8, 2.0, 0.3)).set_meta("auto_pos", Vector3(4.25, 0, -5.2))
	# a Coisa na fresta da porta dos pais (escondida)
	vulto_corredor = modelo("coisa_corredor", COISA, 2.2, Vector3(4.55, 0, -6.4), 0)
	PS1.tingir(vulto_corredor, Color(0.5, 0.47, 0.47))
	vulto_corredor.visible = false
	luz_fresta = _omni(Vector3(4.4, 2.2, -6.9), Color(0.8, 0.4, 0.35), 0.0, 2.8, false)
	_corredor()
	_quarto_rafa()
	_banheiro()


func _corredor() -> void:
	# quadro torto (sempre volta a ficar torto)
	quadro_corredor = Node3D.new()
	quadro_corredor.position = Vector3(4.92, 1.55, -2.7)
	add_child(quadro_corredor)
	caixa(Vector3(-0.03, -0.28, -0.36), Vector3(0.0, 0.28, 0.36), PS1.mat("madeira", 0.3, Color(0.45, 0.35, 0.25)), false, quadro_corredor)
	caixa(Vector3(-0.035, -0.23, -0.31), Vector3(-0.03, 0.23, 0.31), PS1.liso(Color(0.42, 0.45, 0.38)), false, quadro_corredor)
	quadro_corredor.rotation_degrees.x = -9
	# alcapao do forro (Ato 3)
	var esc := PS1.liso(Color(0.25, 0.18, 0.12))
	caixa(Vector3(3.8, H - 0.02, -4.4), Vector3(4.7, H - 0.01, -4.36), esc, false)
	caixa(Vector3(3.8, H - 0.02, -3.64), Vector3(4.7, H - 0.01, -3.6), esc, false)
	caixa(Vector3(3.8, H - 0.02, -4.4), Vector3(3.84, H - 0.01, -3.6), esc, false)
	caixa(Vector3(4.66, H - 0.02, -4.4), Vector3(4.7, H - 0.01, -3.6), esc, false)
	# lampada pendurada (num pivo no teto: ela pode balancar, ver terror/perturbacao.gd)
	pendente_corredor = Node3D.new()
	pendente_corredor.position = Vector3(4.25, H, -2.0)
	add_child(pendente_corredor)
	caixa(Vector3(-0.01, 2.35 - H, -0.01), Vector3(0.01, 0.0, 0.01), PS1.liso(Color(0.1, 0.1, 0.1)), false, pendente_corredor)
	caixa(Vector3(-0.05, 2.25 - H, -0.05), Vector3(0.05, 2.36 - H, 0.05), PS1.liso(Color(1.0, 0.9, 0.6), 2.0), false, pendente_corredor)


func _quarto_rafa() -> void:
	var mad := PS1.mat("madeira", 0.5, Color(0.42, 0.3, 0.22))
	var lencol_azul := PS1.mat("tecido", 0.5, Color(0.45, 0.55, 0.8))
	var colchao := PS1.liso(Color(0.78, 0.76, 0.7))
	var branco := PS1.liso(Color(0.88, 0.88, 0.85))
	# beliche (x 0.1..1.05, z -3.3..-1.35)
	for c in [Vector3(0.1, 0, -3.3), Vector3(0.99, 0, -3.3), Vector3(0.1, 0, -1.41), Vector3(0.99, 0, -1.41)]:
		caixa(c, c + Vector3(0.06, 1.8, 0.06), mad, false)
	for y in [0.25, 1.25]:
		caixa(Vector3(0.1, y, -3.3), Vector3(1.05, y + 0.08, -1.35), mad, false)
		caixa(Vector3(0.14, y + 0.08, -3.26), Vector3(1.01, y + 0.24, -1.39), colchao, false)
		caixa(Vector3(0.13, y + 0.24, -3.0), Vector3(1.02, y + 0.27, -1.38), lencol_azul, false)
		caixa(Vector3(0.25, y + 0.24, -3.22), Vector3(0.9, y + 0.33, -2.95), branco, false)
	caixa(Vector3(0.1, 1.62, -3.3), Vector3(1.05, 1.68, -3.24), mad, false)
	caixa(Vector3(0.1, 1.62, -1.41), Vector3(1.05, 1.68, -1.35), mad, false)
	# escada
	for i in 4:
		var y := 0.45 + i * 0.3
		caixa(Vector3(1.05, y, -1.75), Vector3(1.09, y + 0.04, -1.45), mad, false)
	colisor(Vector3(0.58, 0.25, -2.33), Vector3(0.95, 0.5, 1.95))
	# coberta dobrada na cama de baixo
	coberta = Node3D.new()
	add_child(coberta)
	caixa(Vector3(0.35, 0.57, -1.95), Vector3(0.9, 0.66, -1.5), PS1.mat("tecido", 0.4, Color(0.75, 0.3, 0.25)), false, coberta)
	interagivel("coberta", "PEGAR COBERTA", Vector3(0.6, 0.65, -1.75), Vector3(0.7, 0.3, 0.6))
	# guarda-roupa com espelho (x 1.5..3.1, frente em z = -2.8)
	var gr := PS1.mat("madeira", 0.5, Color(0.35, 0.25, 0.18))
	caixa(Vector3(1.5, 0, -3.38), Vector3(3.1, 2.15, -2.84), gr)
	caixa(Vector3(1.5, 2.15, -3.38), Vector3(3.1, 2.22, -2.8), gr, false)
	# por dentro (fundo escuro, prateleira e a fita)
	caixa(Vector3(1.53, 0.0, -2.86), Vector3(2.03, 2.12, -2.84), PS1.liso(Color(0.03, 0.025, 0.02)), false)
	fita = Node3D.new()
	fita.position = Vector3(1.78, 1.12, -2.92)
	add_child(fita)
	caixa(Vector3(-0.05, 0, -0.032), Vector3(0.05, 0.065, 0.0), PS1.liso(Color(0.15, 0.14, 0.13)), false, fita)
	var et := MeshInstance3D.new()
	var etq := QuadMesh.new()
	etq.size = Vector2(0.1, 0.062)
	et.mesh = etq
	et.material_override = PS1.img("fita", Color.WHITE, 0.4)
	et.position = Vector3(0, 0.033, 0.002)
	fita.add_child(et)
	# porta esquerda (abre), meio com espelho, direita
	porta_guarda = Node3D.new()
	porta_guarda.position = Vector3(1.5, 0, -2.8)
	add_child(porta_guarda)
	caixa(Vector3(0.01, 0.02, -0.04), Vector3(0.53, 2.12, 0.0), gr, true, porta_guarda)
	caixa(Vector3(0.44, 1.0, 0.0), Vector3(0.47, 1.12, 0.03), PS1.liso(Color(0.6, 0.55, 0.4)), false, porta_guarda)
	caixa(Vector3(2.03, 0.02, -2.84), Vector3(2.57, 2.12, -2.8), gr, false)
	caixa(Vector3(2.1, 0.25, -2.8), Vector3(2.5, 1.95, -2.79), PS1.liso(Color(0.24, 0.27, 0.3), 0.15), false)
	caixa(Vector3(2.57, 0.02, -2.84), Vector3(3.09, 2.12, -2.8), gr, false)
	caixa(Vector3(2.63, 1.0, -2.8), Vector3(2.66, 1.12, -2.77), PS1.liso(Color(0.6, 0.55, 0.4)), false)
	interagivel("guarda_roupa", "ABRIR", Vector3(1.8, 1.1, -2.75), Vector3(0.6, 1.4, 0.2))
	# escrivaninha
	caixa(Vector3(1.7, 0.72, -0.55), Vector3(2.9, 0.76, -0.08), mad)
	caixa(Vector3(1.72, 0, -0.5), Vector3(1.78, 0.72, -0.1), mad, false)
	caixa(Vector3(2.82, 0, -0.5), Vector3(2.88, 0.72, -0.1), mad, false)
	# gravador de fita
	caixa(Vector3(2.0, 0.76, -0.4), Vector3(2.35, 0.9, -0.2), PS1.liso(Color(0.18, 0.17, 0.16)), false)
	caixa(Vector3(2.05, 0.82, -0.2), Vector3(2.3, 0.88, -0.195), PS1.liso(Color(0.5, 0.5, 0.5)), false)
	caixa(Vector3(2.04, 0.9, -0.38), Vector3(2.31, 0.92, -0.3), PS1.liso(Color(0.6, 0.15, 0.12)), false)
	interagivel("gravador", "OUVIR", Vector3(2.17, 0.85, -0.3), Vector3(0.45, 0.3, 0.35))
	# ventilador de teto
	ventilador = Node3D.new()
	ventilador.position = Vector3(1.75, H - 0.35, -1.7)
	add_child(ventilador)
	caixa(Vector3(1.735, H - 0.35, -1.715), Vector3(1.765, H, -1.685), PS1.liso(Color(0.3, 0.3, 0.3)), false)
	caixa(Vector3(-0.09, -0.06, -0.09), Vector3(0.09, 0.02, 0.09), PS1.liso(Color(0.75, 0.72, 0.65)), false, ventilador)
	for i in 3:
		var pa := Node3D.new()
		pa.rotation_degrees.y = i * 120
		ventilador.add_child(pa)
		caixa(Vector3(0.08, -0.03, -0.07), Vector3(0.62, -0.01, 0.07), PS1.mat("madeira", 0.3, Color(0.6, 0.5, 0.4)), false, pa)
	luz_quarto = _omni(Vector3(1.75, 2.0, -1.7), Color(1.0, 0.78, 0.5), 0.75, 3.2, false)


func _banheiro() -> void:
	var branco := PS1.liso(Color(0.9, 0.9, 0.87))
	var metal := PS1.liso(Color(0.7, 0.7, 0.72))
	# espelho embacado em cima da pia (parede x = 0)
	espelho = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.48, 0.64)
	espelho.mesh = q
	espelho.material_override = PS1.img("espelho", Color(1, 1, 1), 0.1)
	espelho.position = Vector3(0.08, 1.55, -4.6)
	espelho.rotation_degrees.y = 90
	add_child(espelho)
	# pia de coluna
	caixa(Vector3(0.18, 0, -4.7), Vector3(0.34, 0.78, -4.5), branco, false)
	caixa(Vector3(0.08, 0.78, -4.85), Vector3(0.55, 0.88, -4.35), branco)
	caixa(Vector3(0.1, 0.875, -4.68), Vector3(0.4, 0.882, -4.52), PS1.liso(Color(0.5, 0.52, 0.55)), false)
	caixa(Vector3(0.08, 0.88, -4.62), Vector3(0.18, 1.0, -4.58), metal, false)
	# vaso sanitario
	caixa(Vector3(2.0, 0, -5.9), Vector3(2.4, 0.4, -5.4), branco)
	caixa(Vector3(1.98, 0.4, -5.95), Vector3(2.42, 0.44, -5.35), branco, false)
	caixa(Vector3(2.02, 0.44, -5.98), Vector3(2.38, 0.85, -5.82), branco, false)
	# box com cortina florida (z -6..-5.15, x 0..1.5)
	caixa(Vector3(0.0, 2.0, -5.16), Vector3(1.5, 2.03, -5.13), metal, false)
	var cort := MeshInstance3D.new()
	var cq := QuadMesh.new()
	cq.size = Vector2(1.05, 1.9)
	cort.mesh = cq
	cort.material_override = PS1.mat("cortina", 0.8)
	cort.position = Vector3(0.95, 1.05, -5.14)
	add_child(cort)
	var cort2 := cort.duplicate()
	cort2.rotation_degrees.y = 180
	add_child(cort2)
	# chuveiro eletrico
	caixa(Vector3(0.6, 2.05, -5.98), Vector3(0.64, 2.3, -5.9), metal, false)
	caixa(Vector3(0.5, 1.95, -5.95), Vector3(0.75, 2.1, -5.75), branco, false)
	luz_banheiro = _omni(Vector3(1.75, 2.3, -4.7), Color(0.85, 0.95, 0.9), 0.8, 3.0, false)


# ---------------------------------------------------------------- objetos do Ato 2

func _ato2_moveis() -> void:
	# cortina florida na janela da sala (pega fogo no Ato 2)
	cortina_sala = Node3D.new()
	add_child(cortina_sala)
	for x in [3.25, 4.15]:
		var c := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.55, 1.6)
		c.mesh = q
		c.material_override = PS1.mat("cortina", 0.8, Color(0.95, 0.7, 0.6))
		c.position = Vector3(x, 1.4, 4.38)
		c.rotation_degrees.y = 180
		cortina_sala.add_child(c)
	caixa(Vector3(2.85, 2.2, 4.36), Vector3(4.55, 2.23, 4.4), PS1.liso(Color(0.4, 0.3, 0.2)), false)
	interagivel("cortina", "JOGAR ÁGUA", Vector3(3.7, 1.3, 4.3), Vector3(1.4, 1.4, 0.3))
	# o fogo (particulas + luz que treme)
	fogo = Node3D.new()
	fogo.position = Vector3(3.7, 0.9, 4.32)
	add_child(fogo)
	var p := CPUParticles3D.new()
	p.amount = 160
	p.lifetime = 0.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.65, 0.5, 0.03)
	p.direction = Vector3(0, 1, 0)
	p.spread = 12
	p.gravity = Vector3(0, 1.2, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var cs := Curve.new()
	cs.add_point(Vector2(0, 0.6))
	cs.add_point(Vector2(0.3, 1.0))
	cs.add_point(Vector2(1, 0.1))
	p.scale_amount_curve = cs
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 0.3))
	g.set_color(1, Color(0.8, 0.15, 0.05, 0.0))
	p.color_ramp = g
	var qm := QuadMesh.new()
	qm.size = Vector2(0.12, 0.17)
	var m := StandardMaterial3D.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 16
	gt.height = 16
	var gg := Gradient.new()
	gg.set_color(0, Color(1, 1, 1, 1))
	gg.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gg
	m.albedo_texture = gt
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qm.material = m
	p.mesh = qm
	fogo.add_child(p)
	luz_fogo = OmniLight3D.new()
	luz_fogo.light_color = Color(1.0, 0.55, 0.2)
	luz_fogo.omni_range = 5.0
	luz_fogo.light_energy = 0.0
	luz_fogo.position = Vector3(0, 0.6, -0.4)
	fogo.add_child(luz_fogo)
	fogo.visible = false
	# a lanterna na bancada da cozinha
	lanterna_obj = Node3D.new()
	lanterna_obj.position = Vector3(5.6, 0.92, 0.45)
	add_child(lanterna_obj)
	var lm := PS1.lanterna_modelo()
	lm.position = Vector3(0, 0.032, 0)
	lm.rotation_degrees.y = -90          # deitada na bancada, cabeca para +x
	lanterna_obj.add_child(lm)
	var brilho := OmniLight3D.new()
	brilho.name = "brilho"
	brilho.position = Vector3(0.0, 0.25, 0.1)
	brilho.light_color = Color(0.9, 0.85, 0.6)
	brilho.light_energy = 0.0
	brilho.omni_range = 0.9
	lanterna_obj.add_child(brilho)
	interagivel("lanterna", "PEGAR LANTERNA", Vector3(5.6, 0.98, 0.45), Vector3(0.4, 0.25, 0.4))
	# fita 3, escondida dentro da TV (por tras da tampa)
	fita3 = _fita_obj(Vector3(4.75, 0.95, 2.2), -90.0)
	fita3.visible = false
	interagivel("tv", "OLHAR", Vector3(4.42, 0.75, 2.2), Vector3(0.75, 0.95, 1.05))
	# pratos no escorredor (voam no Ato 2)
	for i in 4:
		var pr := Node3D.new()
		pr.position = Vector3(6.2, 1.02, 0.25 + i * 0.1)
		add_child(pr)
		var disco := _cilindro(Vector3.ZERO, 0.09, 0.012, PS1.liso(Color(0.9, 0.88, 0.82)), pr)
		disco.rotation_degrees.z = 90
		var aro := _cilindro(Vector3(0.007, 0, 0), 0.075, 0.002, PS1.liso(Color(0.35, 0.5, 0.45)), pr)   # friso
		aro.rotation_degrees.z = 90
		pratos.append(pr)


# ---------------------------------------------------------------- objetos do Ato 3

## Interruptor de parede: placa + alavanca. "normal" aponta para onde a placa olha.
func _interruptor(comodo: String, pos: Vector3, normal: Vector3, auto_pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	n.look_at_from_position(pos, pos - normal, Vector3.UP)
	caixa(Vector3(-0.045, -0.07, 0.0), Vector3(0.045, 0.07, 0.012), PS1.liso(Color(0.85, 0.83, 0.76)), false, n)
	var alav := Node3D.new()
	n.add_child(alav)
	alav.position = Vector3(0, 0, 0.012)
	caixa(Vector3(-0.012, -0.03, 0.0), Vector3(0.012, 0.03, 0.025), PS1.liso(Color(0.75, 0.72, 0.65)), false, alav)
	alav.rotation_degrees.x = -20
	interruptores[comodo] = alav
	var sb := interagivel("luz_" + comodo, "ACENDER", pos + normal * 0.08, Vector3(0.35, 0.45, 0.35))
	sb.set_meta("auto_pos", auto_pos)


func _ato3_moveis() -> void:
	var m := E * 0.5 + 0.005
	_interruptor("sala", Vector3(3.25, 1.3, m), Vector3(0, 0, 1), Vector3(3.25, 0, 0.8))
	_interruptor("cozinha", Vector3(5.0 + m, 1.3, 1.3), Vector3(1, 0, 0), Vector3(5.8, 0, 1.3))
	_interruptor("corredor", Vector3(5.0 - m, 1.3, -0.9), Vector3(-1, 0, 0), Vector3(4.2, 0, -0.9))
	_interruptor("quarto", Vector3(3.5 - m, 1.3, -0.8), Vector3(-1, 0, 0), Vector3(2.7, 0, -0.9))
	_interruptor("banheiro", Vector3(3.5 - m, 1.3, -5.35), Vector3(-1, 0, 0), Vector3(2.8, 0, -5.25))
	# o corredor de cima: tem que subir a escada no escuro (no alto, na parede dos quartos)
	_interruptor("cima", Vector3(0.7, Y2 + 1.3, 2.0 - m), Vector3(0, 0, -1), Vector3(0.7, Y2, 1.35))
	_interruptor("salao", Vector3(-3.2, 1.3, m), Vector3(0, 0, 1), Vector3(-3.2, 0, 0.8))
	# alcapao do forro: tampa que abre para baixo + escada
	alcapao = Node3D.new()
	alcapao.position = Vector3(3.84, H - 0.025, -4.0)
	add_child(alcapao)
	caixa(Vector3(0.0, -0.03, -0.36), Vector3(0.82, 0.0, 0.36), PS1.mat("madeira", 0.5, Color(0.4, 0.3, 0.22)), false, alcapao)
	buraco_forro = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.82, 0.72)
	buraco_forro.mesh = q
	buraco_forro.material_override = PS1.liso(Color(0.0, 0.0, 0.0))
	buraco_forro.position = Vector3(4.25, H - 0.012, -4.0)
	buraco_forro.rotation_degrees.x = 90
	buraco_forro.visible = false
	add_child(buraco_forro)
	escada = Node3D.new()
	add_child(escada)
	var mad := PS1.mat("madeira", 0.6, Color(0.5, 0.4, 0.3))
	caixa(Vector3(3.95, 0, -3.72), Vector3(4.0, H, -3.66), mad, false, escada)
	caixa(Vector3(4.5, 0, -3.72), Vector3(4.55, H, -3.66), mad, false, escada)
	for i in 8:
		var y := 0.3 + i * 0.3
		caixa(Vector3(4.0, y, -3.71), Vector3(4.5, y + 0.04, -3.67), mad, false, escada)
	escada.rotation_degrees.x = 0
	escada.visible = false
	interagivel("alcapao", "SUBIR", Vector3(4.25, 1.2, -3.75), Vector3(0.7, 2.0, 0.4)).set_meta("auto_pos", Vector3(4.25, 0, -3.0))
	# fitas 4 e 5 (no chao, onde o Rafa caiu)
	fitas45 = Node3D.new()
	fitas45.position = Vector3(4.25, 0.0, -5.0)
	add_child(fitas45)
	for i in 2:
		var f := Node3D.new()
		f.position = Vector3(i * 0.13 - 0.06, 0.01, 0)
		f.rotation_degrees.y = 20 + i * 35
		fitas45.add_child(f)
		caixa(Vector3(-0.05, 0, -0.032), Vector3(0.05, 0.015, 0.032), PS1.liso(Color(0.15, 0.14, 0.13)), false, f)
		caixa(Vector3(-0.04, 0.015, -0.02), Vector3(0.04, 0.017, 0.02), PS1.img("fita", Color.WHITE, 0.4), false, f)
	fitas45.visible = false
	interagivel("fitas45", "PEGAR FITAS", Vector3(4.25, 0.15, -5.0), Vector3(0.5, 0.4, 0.5)).set_meta("auto_pos", Vector3(4.25, 0, -4.2))
	_recortes()


## Recortes de jornal de 1973 espalhados no chao (opcionais, Ato 3).
const POS_RECORTES := [
	Vector3(2.6, 0, 1.0),     # sala
	Vector3(6.3, 0, 1.6),     # cozinha
	Vector3(4.45, 0, -2.2),   # corredor
	Vector3(2.8, 0, -2.5),    # quarto
	Vector3(6.6, 0, -1.8),    # quintal
]
var recortes: Array[Node3D] = []

func _recortes() -> void:
	for i in POS_RECORTES.size():
		var n := Node3D.new()
		n.position = POS_RECORTES[i] + Vector3(0, 0.004, 0)
		n.rotation_degrees.y = 25.0 + i * 47.0
		add_child(n)
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.22, 0.26)
		mi.mesh = pm
		mi.material_override = PS1.img("recorte%d" % (i + 1), Color(0.9, 0.9, 0.9), 0.15)
		n.add_child(mi)
		n.visible = false
		recortes.append(n)
		interagivel("recorte_%d" % i, "LER RECORTE", POS_RECORTES[i] + Vector3(0, 0.15, 0), Vector3(0.55, 0.35, 0.55))


## Placa girada (para o telhado inclinado do forro).
func placa(centro: Vector3, tam: Vector3, rot_x: float, m: Material, pai: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.material_override = m
	mi.position = centro
	mi.rotation_degrees.x = rot_x
	pai.add_child(mi)
	return mi


func _forro() -> void:
	var f := Node3D.new()
	f.position = FORRO
	add_child(f)
	var mad := PS1.mat("madeira", 0.7, Color(0.45, 0.33, 0.24))
	var mad_esc := PS1.mat("madeira", 0.7, Color(0.28, 0.2, 0.15))
	var tel := PS1.mat("telha", 0.6)
	# assoalho de tabuas com frestas (a luz da casa passa por elas)
	for i in 6:
		var z := -1.6 + i * 0.55
		caixa(Vector3(-0.5, -0.1, z), Vector3(FORRO_L, 0.0, z + 0.5), mad, true, f)
		if i < 5:
			# frestas em pedacos curtos e tortos (uma linha continua parecia defeito de tela)
			var x := -0.3
			while x < FORRO_L - 0.2:
				var comp := randf_range(0.25, 0.9)
				if randf() < 0.55:
					var fr := MeshInstance3D.new()
					var q := QuadMesh.new()
					q.size = Vector2(comp, randf_range(0.012, 0.028))
					fr.mesh = q
					fr.material_override = PS1.liso(Color(0.75, 0.5, 0.28), 0.25)
					fr.position = Vector3(x + comp * 0.5, -0.02, z + 0.525 + randf_range(-0.01, 0.01))
					fr.rotation_degrees = Vector3(-90, randf_range(-1.5, 1.5), 0)
					f.add_child(fr)
					frestas_chao.append(fr)
				x += comp + randf_range(0.1, 0.6)
	# telhado inclinado (duas aguas) com telhas por dentro. Cumeeira a 3 m: com 2,1 m o
	# forro parecia um tunel apertado e a Coisa (2,2 m) batia a cabeca nas telhas
	var ang := 40.0
	var cume := 3.0
	var meia := 2.2
	var tg := tan(deg_to_rad(ang))
	var comp_placa := meia / cos(deg_to_rad(ang)) + 0.15
	var y_meio := cume - meia * 0.5 * tg
	placa(Vector3(FORRO_L * 0.5 - 0.25, y_meio, -meia * 0.5), Vector3(FORRO_L + 0.5, 0.06, comp_placa), -ang, tel, f)
	placa(Vector3(FORRO_L * 0.5 - 0.25, y_meio, meia * 0.5), Vector3(FORRO_L + 0.5, 0.06, comp_placa), ang, tel, f)
	# frestas entre as telhas (de dia, o sol entra por aqui)
	for i in int(FORRO_L / 1.3) - 1:
		for lado in [-1, 1]:
			# so alguns pedacos de cada fresta deixam a luz passar
			for k in 3:
				if randf() < 0.6:
					var d := 0.35 + k * 0.7
					var zz: float = lado * d
					var yy := cume - 0.035 - d * tg
					var fr := placa(Vector3(0.8 + i * 1.3 + randf_range(-0.2, 0.2), yy, zz), Vector3(0.05, 0.075, randf_range(0.2, 0.45)), lado * ang, PS1.liso(Color(0, 0, 0)), f)
					frestas_telha.append(fr)
	# cumeeira e caibros
	caixa(Vector3(-0.5, cume, -0.08), Vector3(FORRO_L, cume + 0.15, 0.08), mad_esc, false, f)
	for i in int(FORRO_L / 2.0) + 1:
		var x := i * 2.0
		placa(Vector3(x, y_meio - 0.06, -meia * 0.5), Vector3(0.1, 0.12, comp_placa - 0.1), -ang, mad_esc, f)
		placa(Vector3(x, y_meio - 0.06, meia * 0.5), Vector3(0.1, 0.12, comp_placa - 0.1), ang, mad_esc, f)
		# linha (viga horizontal) amarrando as duas aguas: da escala e quebra o tunel
		if i % 2 == 0:
			caixa(Vector3(x - 0.05, 2.35, -0.95), Vector3(x + 0.05, 2.45, 0.95), mad_esc, false, f)
	# paredes de fundo e colisao nas laterais (onde o telhado fica baixo)
	caixa(Vector3(-0.6, 0, -2.3), Vector3(-0.5, cume + 0.2, 2.3), mad_esc, true, f)
	caixa(Vector3(FORRO_L, 0, -2.3), Vector3(FORRO_L + 0.1, cume + 0.2, 2.3), mad_esc, true, f)
	caixa(Vector3(-0.5, 0, -1.75), Vector3(FORRO_L, 1.65, -1.6), mad_esc, true, f)
	caixa(Vector3(-0.5, 0, 1.6), Vector3(FORRO_L, 1.65, 1.75), mad_esc, true, f)
	# buraco do alcapao (por onde voce subiu)
	caixa(Vector3(0.0, 0.0, -0.4), Vector3(0.8, 0.005, 0.4), PS1.liso(Color(0.9, 0.75, 0.5), 1.5), false, f)
	# caixas da familia antiga (formam um zigue-zague)
	var pap := PS1.mat("madeira", 0.4, Color(0.62, 0.5, 0.34))
	for c in [[3.0, -1.6, 0.25], [5.6, -0.25, 1.6], [8.2, -1.6, 0.25], [10.8, -0.25, 1.6], [13.4, -1.6, 0.25]]:
		caixa(Vector3(c[0] - 0.45, 0, c[1]), Vector3(c[0] + 0.45, 0.85, c[2]), pap, true, f)
		caixa(Vector3(c[0] - 0.3, 0.85, c[1] + 0.2), Vector3(c[0] + 0.25, 1.2, c[1] + 0.8), pap, false, f)
	# fotos de 1973 espalhadas em cima das caixas
	for fp in [[3.0, 0.86, -0.6, 25.0], [5.6, 0.86, 0.7, -40.0], [8.2, 0.86, -0.3, 70.0], [13.4, 0.86, -0.5, -15.0]]:
		var foto := MeshInstance3D.new()
		var qf := QuadMesh.new()
		qf.size = Vector2(0.24, 0.18)
		foto.mesh = qf
		foto.material_override = PS1.img("foto1973", Color(0.9, 0.9, 0.9), 0.15)
		foto.position = Vector3(fp[0], fp[1], fp[2])
		foto.rotation_degrees = Vector3(-90, fp[3], 0)
		f.add_child(foto)
	# a luz do sol (acende no amanhecer)
	luz_sol = OmniLight3D.new()
	luz_sol.light_color = Color(1.0, 0.75, 0.45)
	luz_sol.omni_range = 18.0
	luz_sol.omni_attenuation = 0.6
	luz_sol.light_energy = 0.0
	luz_sol.position = Vector3(FORRO_L * 0.6, 2.0, 0)
	f.add_child(luz_sol)
	interagivel("rafa_forro", "CHAMAR", FORRO + Vector3(FORRO_L - 1.3, 0.8, 0), Vector3(0.9, 1.6, 0.9)).set_meta("auto_pos", FORRO + Vector3(FORRO_L - 2.2, 0, 0))
	# fita extra (secreta), atras do vaso do banheiro
	fita_extra = Node3D.new()
	fita_extra.position = Vector3(1.75, 0.01, -5.75)
	fita_extra.rotation_degrees.y = 35
	add_child(fita_extra)
	caixa(Vector3(-0.05, 0, -0.032), Vector3(0.05, 0.015, 0.032), PS1.liso(Color(0.5, 0.1, 0.08)), false, fita_extra)
	caixa(Vector3(-0.04, 0.015, -0.02), Vector3(0.04, 0.017, 0.02), PS1.img("fita", Color(1, 0.8, 0.8), 0.4), false, fita_extra)
	interagivel("esconder_beliche", "ESCONDER", Vector3(0.58, 0.35, -2.3), Vector3(0.95, 0.5, 1.8))
	interagivel("esconder_box", "ESCONDER", Vector3(0.75, 1.2, -5.1), Vector3(1.4, 1.8, 0.2))
	interagivel("fita_extra", "PEGAR FITA", Vector3(1.75, 0.15, -5.75), Vector3(0.45, 0.35, 0.45))


## Luz da casa vista pelas frestas do assoalho do forro.
func frestas_casa(acesa: bool) -> void:
	for fr in frestas_chao:
		fr.material_override = PS1.liso(Color(0.75, 0.5, 0.28), 0.25) if acesa else PS1.liso(Color(0.05, 0.04, 0.03), 0.0)


## O sol nascendo entre as telhas (0..1).
func amanhecer(t: float) -> void:
	for fr in frestas_telha:
		fr.material_override = PS1.liso(Color(1.0, 0.8, 0.55).lerp(Color(0, 0, 0), 1.0 - t), 1.3 * t)
	luz_sol.light_energy = 4.5 * t


# ---------------------------------------------------------------- a rua e a casa da vizinha

## Do outro lado da rua: casas escuras, um Fusca parado, a moto largada do entregador.
func _vizinhanca() -> void:
	var cores := [Color(0.55, 0.6, 0.5), Color(0.62, 0.55, 0.5), Color(0.5, 0.55, 0.62), Color(0.6, 0.6, 0.55)]
	# fachadas do outro lado (z 18.3..21): portoes, janelas escuras, uma com luz de TV
	for i in 6:
		var x0 := -9.0 + i * 5.0
		var rb := PS1.mat("reboco", 1.5, cores[i % cores.size()])
		caixa(Vector3(x0 + 0.3, 2.4, 19.5), Vector3(x0 + 4.7, 4.6, 21.0), rb, false)
		var jan := PS1.liso(Color(0.03, 0.03, 0.04))
		caixa(Vector3(x0 + 1.0, 2.9, 19.45), Vector3(x0 + 2.2, 3.8, 19.5), jan, false)
		caixa(Vector3(x0 + 2.8, 2.9, 19.45), Vector3(x0 + 4.0, 3.8, 19.5), jan, false)
		var pt := PS1.liso(Color(0.14, 0.13, 0.12))
		caixa(Vector3(x0 + 1.4, 0.0, 18.25), Vector3(x0 + 2.8, 2.0, 18.33), pt, false)
	# uma janela azulada de TV ligada (alguem acordado... ou nao)
	caixa(Vector3(7.8, 2.9, 19.44), Vector3(9.0, 3.8, 19.5), PS1.liso(Color(0.35, 0.45, 0.8), 1.2), false)
	_omni(Vector3(8.4, 3.3, 19.0), Color(0.4, 0.5, 1.0), 0.6, 4.0, false)
	# segundo poste, mais para a casa da vizinha (este pisca)
	if objeto_ia("poste", 5.2, Vector3(15.0, 0, 11.1), 180):
		colisor(Vector3(15.0, 2.6, 11.1), Vector3(0.25, 5.2, 0.25))
	else:
		var poste := PS1.liso(Color(0.3, 0.3, 0.3))
		caixa(Vector3(14.9, 0, 11.0), Vector3(15.1, 5.2, 11.2), poste)
		caixa(Vector3(14.2, 5.0, 11.05), Vector3(15.1, 5.1, 11.15), poste, false)
		caixa(Vector3(14.15, 4.85, 11.0), Vector3(14.45, 5.0, 11.2), PS1.liso(Color(1.0, 0.75, 0.45), 2.0), false)
	luz_poste2 = _omni(Vector3(14.3, 4.6, 11.1), Color(1.0, 0.6, 0.25), 2.6, 11.0, false)
	# Fusca velho parado, do outro lado da rua
	if objeto_ia("fusca", 1.5, Vector3(-2.75, 0, 17.25), 0):
		colisor(Vector3(-2.75, 0.75, 17.25), Vector3(3.8, 1.5, 1.6))
	else:
		var lata := PS1.liso(Color(0.55, 0.22, 0.16))
		caixa(Vector3(-4.6, 0.25, 16.6), Vector3(-0.9, 0.95, 17.9), lata)
		caixa(Vector3(-3.7, 0.95, 16.75), Vector3(-1.8, 1.45, 17.75), lata, false)
		caixa(Vector3(-3.6, 1.0, 16.72), Vector3(-1.9, 1.4, 16.74), PS1.liso(Color(0.05, 0.06, 0.08)), false)
	# a moto do entregador, largada na rua com o farol aceso
	moto = Node3D.new()
	moto.position = Vector3(10.5, 0, 14.6)
	moto.rotation_degrees = Vector3(0, 30, 82)
	add_child(moto)
	if not objeto_ia("moto", 1.1, Vector3.ZERO, 90, moto):
		var preto := PS1.liso(Color(0.08, 0.08, 0.09))
		caixa(Vector3(-0.9, 0.2, -0.06), Vector3(0.9, 0.45, 0.06), PS1.liso(Color(0.7, 0.1, 0.08)), false, moto)
		caixa(Vector3(-0.95, 0.0, -0.05), Vector3(-0.45, 0.5, 0.05), preto, false, moto)
		caixa(Vector3(0.45, 0.0, -0.05), Vector3(0.95, 0.5, 0.05), preto, false, moto)
		caixa(Vector3(-0.3, 0.45, -0.25), Vector3(0.3, 0.85, 0.25), PS1.liso(Color(0.75, 0.12, 0.08)), false, moto)
		caixa(Vector3(0.85, 0.55, -0.08), Vector3(0.95, 0.7, 0.08), PS1.liso(Color(1, 0.95, 0.7), 3.0), false, moto)
	var farol := SpotLight3D.new()
	farol.position = Vector3(1.0, 0.62, 0)
	farol.rotation_degrees = Vector3(0, -90, 0)
	farol.light_color = Color(1.0, 0.95, 0.75)
	farol.light_energy = 2.0
	farol.spot_range = 7.0
	farol.spot_angle = 22.0
	moto.add_child(farol)
	moto.visible = false
	colisor(Vector3(10.5, 0.4, 14.6), Vector3(1.6, 0.8, 0.8))
	rafa_rua = Node3D.new()
	rafa_rua.position = Vector3(12.6, 0, 13.4)
	add_child(rafa_rua)


## A casa da Dona Zuleica (x 9.4..16.8, z -6..4.4): sala com velas e parede de fotos,
## cozinha, o quarto dela e um quartinho de costura. Ela morava aqui em 1973.
func _casa_vizinha() -> void:
	var X0 := 9.4
	var X1 := 16.8
	var papel := PS1.mat("parede_sala", 1.0, Color(0.62, 0.72, 0.58))
	var papel_q := PS1.mat("parede_sala", 1.0, Color(0.85, 0.7, 0.72))
	var azul := PS1.mat("azulejo", 0.6, Color(0.75, 0.85, 0.95))
	var reboco := PS1.mat("reboco", 1.5, Color(0.8, 0.75, 0.68))
	var muro := PS1.mat("muro", 1.0, Color(0.8, 0.78, 0.75))
	# terreno: chao do quintal da frente e muros
	caixa(Vector3(9.2, -0.1, 4.4), Vector3(17.4, 0, 10.0), PS1.mat("cimento", 1.5, Color(0.75, 0.75, 0.72)))
	caixa(Vector3(17.2, 0, -7.2), Vector3(17.4, 2.2, 10.2), muro)
	caixa(Vector3(9.2, 0, 4.4), Vector3(9.4, 2.2, 10.0), muro)
	caixa(Vector3(9.2, 0, 10.0), Vector3(13.0, 2.2, 10.2), muro)
	caixa(Vector3(14.3, 0, 10.0), Vector3(17.4, 2.2, 10.2), muro)
	caixa(Vector3(9.2, 0, -7.2), Vector3(17.4, 2.4, -7.0), muro)
	caixa(Vector3(9.2, -0.1, -7.0), Vector3(17.2, 0, -6.0), PS1.mat("cimento", 1.5, Color(0.7, 0.7, 0.7)))
	# portao baixo de ferro (abre para dentro, dobradica em x = 14.3)
	portao_viz = Node3D.new()
	portao_viz.position = Vector3(14.3, 0, 10.1)
	add_child(portao_viz)
	var ferro := PS1.liso(Color(0.2, 0.22, 0.2))
	caixa(Vector3(-1.3, 0.05, -0.03), Vector3(0, 0.1, 0.03), ferro, false, portao_viz)
	caixa(Vector3(-1.3, 1.5, -0.03), Vector3(0, 1.56, 0.03), ferro, false, portao_viz)
	for i in 11:
		caixa(Vector3(-1.25 + i * 0.12, 0.05, -0.015), Vector3(-1.23 + i * 0.12, 1.56, 0.015), ferro, false, portao_viz)
	var cs := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.3, 1.6, 0.1)
	col.shape = bs
	cs.add_child(col)
	cs.position = Vector3(-0.65, 0.8, 0)
	portao_viz.add_child(cs)
	# chao e teto
	caixa(Vector3(X0, -0.1, 0), Vector3(13.4, 0, 4.4), PS1.mat("taco", 1.0, Color(0.85, 0.75, 0.7)))
	caixa(Vector3(13.4, -0.1, 0), Vector3(X1, 0, 4.4), PS1.mat("lajota", 0.6, Color(0.9, 0.8, 0.75)))
	caixa(Vector3(X0, -0.1, -6.0), Vector3(X1, 0, 0), PS1.mat("taco", 1.0, Color(0.8, 0.7, 0.62)))
	caixa(Vector3(X0 - 0.1, H, -6.1), Vector3(X1 + 0.1, H + 0.1, 4.5), PS1.mat("teto", 2.0, Color(0.85, 0.82, 0.78)), false)
	caixa(Vector3(X0 - 0.3, H + 0.1, -6.3), Vector3(X1 + 0.3, H + 0.25, 4.7), PS1.liso(Color(0.14, 0.08, 0.07)), false)
	# paredes externas: frente com porta (x 11.0..11.9) e janelas
	parede_vao("x", 4.4, X0, 11.0, 9.9, 10.9, 1.0, 2.0, papel, reboco, -1)
	parede("x", 4.4, 11.0, 11.9, 2.1, H, papel, reboco, -1)          # em cima da porta
	parede("x", 4.4, 11.9, 13.4, 0.0, H, papel, reboco, -1)
	parede_vao("x", 4.4, 13.4, X1, 14.5, 15.9, 1.1, 2.0, azul, reboco, -1)
	parede("z", X0, -6.0, 4.4, 0.0, H, papel, reboco, 1)
	parede("z", X1, -6.0, 4.4, 0.0, H, azul, reboco, -1)
	parede_vao("x", -6.0, X0, X1, 14.6, 15.6, 1.1, 2.0, papel_q, reboco, 1)
	# divisorias: sala | cozinha (x = 13.4, passagem z 1.0..2.0)
	parede_vao("z", 13.4, 0.0, 4.4, 1.0, 2.0, 0.0, 2.1, papel, azul, -1)
	# sala/cozinha | quartos (z = 0): porta do quarto dela x 12.2..13.0, do quartinho x 13.8..14.6
	parede_vao("x", 0.0, X0, 13.4, 12.2, 13.0, 0.0, 2.1, papel, papel_q, 1)
	parede_vao("x", 0.0, 13.4, X1, 13.8, 14.6, 0.0, 2.1, azul, papel_q, 1)
	# quarto | quartinho (x = 13.4)
	parede("z", 13.4, -6.0, 0.0, 0.0, H, papel_q, papel_q, -1)
	porta_viz = porta_giratoria(Vector3(11.9, 0, 4.4), 180.0, 0.85, Color(0.55, 0.42, 0.35))
	porta_quarto_viz = porta_giratoria(Vector3(13.0, 0, 0.0), 180.0, 0.8, Color(0.8, 0.75, 0.7))
	interagivel("porta_viz", "ENTRAR", Vector3(11.45, 1.0, 4.4), Vector3(0.9, 2.0, 0.3)).set_meta("auto_pos", Vector3(11.45, 0, 5.2))
	interagivel("portao_viz", "ABRIR", Vector3(13.65, 1.0, 10.1), Vector3(1.3, 1.6, 0.3)).set_meta("auto_pos", Vector3(13.65, 0, 10.9))
	# --- sala: sofa velho, cadeira de balanco, mesinha com velas e a parede de fotos
	var mad := PS1.mat("madeira", 0.5, Color(0.45, 0.32, 0.22))
	modelo("sofa_viz", "res://modelos/sofa.glb", 0.85, Vector3(10.0, 0, 2.2), 90)
	if objeto_ia("mesinha", 0.45, Vector3(12.875, 0, 2.55), 90):
		colisor(Vector3(12.875, 0.225, 2.55), Vector3(0.75, 0.45, 0.7))
	else:
		caixa(Vector3(12.5, 0, 2.2), Vector3(13.25, 0.45, 2.9), mad)                    # mesinha de centro
	if objeto_ia("cadeira_balanco", 1.0, Vector3(12.85, 0, 3.75), -135):
		colisor(Vector3(12.85, 0.5, 3.75), Vector3(0.6, 1.0, 0.6))
	else:
		caixa(Vector3(12.7, 0, 3.5), Vector3(13.2, 1.0, 4.1), mad)                      # cadeira de balanco (corpo)
		caixa(Vector3(12.7, 1.0, 4.0), Vector3(13.2, 1.5, 4.1), mad, false)
	# velas acesas na mesinha (a unica luz da casa)
	for v in [Vector3(12.7, 0.45, 2.4), Vector3(13.05, 0.45, 2.6), Vector3(12.8, 0.45, 2.75)]:
		caixa(v + Vector3(-0.025, 0, -0.025), v + Vector3(0.025, 0.14, 0.025), PS1.liso(Color(0.95, 0.92, 0.85)), false)
		caixa(v + Vector3(-0.012, 0.14, -0.012), v + Vector3(0.012, 0.18, 0.012), PS1.liso(Color(1, 0.75, 0.3), 4.0), false)
	var lv := _omni(Vector3(12.6, 0.9, 2.55), Color(1.0, 0.6, 0.3), 1.1, 5.0, true)
	velas.append(lv)
	_velas_todas.append(lv)
	# parede de fotos (parede da esquerda, x = X0): a familia de 1973, uma delas e a foto da casa ao lado
	for i in 7:
		var fy := 1.25 + (i % 2) * 0.45
		var fz := 0.6 + i * 0.5
		caixa(Vector3(X0 + 0.07, fy - 0.17, fz - 0.14), Vector3(X0 + 0.09, fy + 0.17, fz + 0.14), mad, false)
		var foto := MeshInstance3D.new()
		var qf := QuadMesh.new()
		qf.size = Vector2(0.22, 0.28)
		foto.mesh = qf
		foto.material_override = PS1.img("foto1973", Color(0.75, 0.7, 0.62) if i != 3 else Color(1, 1, 1), 0.05)
		foto.position = Vector3(X0 + 0.1, fy, fz)
		foto.rotation_degrees.y = 90
		add_child(foto)
	interagivel("fotos_viz", "OLHAR", Vector3(X0 + 0.3, 1.45, 2.1), Vector3(0.5, 0.9, 3.4))
	# recortes de jornal de 1973 na mesinha
	for i in 3:
		var rc := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.22, 0.26)
		rc.mesh = pm
		rc.material_override = PS1.img("recorte%d" % (i + 1), Color(0.85, 0.82, 0.7), 0.1)
		rc.position = Vector3(12.62 + i * 0.2, 0.455, 2.35 + (i % 2) * 0.22)
		rc.rotation_degrees.y = -20 + i * 25
		add_child(rc)
	interagivel("jornais_viz", "LER", Vector3(12.85, 0.6, 2.55), Vector3(0.9, 0.4, 0.9)).set_meta("auto_pos", Vector3(12.0, 0, 2.55))
	# relogio de parede parado
	caixa(Vector3(13.25, 1.7, 3.3), Vector3(13.33, 2.1, 3.7), mad, false)
	caixa(Vector3(13.22, 1.75, 3.35), Vector3(13.25, 2.05, 3.65), PS1.liso(Color(0.9, 0.88, 0.8)), false)
	# --- cozinha: fogao, mesa, filtro de barro, janela (onde ela aparece)
	fogao_esmalte(Vector3(16.35, 0, 1.0), -90, Color(0.86, 0.8, 0.62))
	caixa(Vector3(14.2, 0, 2.6), Vector3(15.4, 0.75, 3.4), PS1.mat("madeira", 0.4, Color(0.7, 0.6, 0.5)))
	caixa(Vector3(16.2, 0, 3.4), Vector3(16.75, 0.9, 4.0), mad)
	if not objeto_ia("filtro_barro", 0.45, Vector3(16.5, 0.9, 3.7), -90):
		caixa(Vector3(16.3, 0.9, 3.5), Vector3(16.7, 1.4, 3.9), PS1.liso(Color(0.62, 0.35, 0.22)), false)
	vulto_viz = modelo("coisa_viz", COISA, 2.2, Vector3(15.2, 0, 5.3), 180)
	PS1.tingir(vulto_viz, Color(0.35, 0.33, 0.33))
	vulto_viz.visible = false
	# --- quarto dela: cama de casal, oratorio, e ela parada no canto
	if objeto_ia("cama_casal", 0.9, Vector3(10.4, 0, -1.5), 90):
		colisor(Vector3(10.4, 0.25, -1.5), Vector3(1.6, 0.5, 2.2))
	else:
		caixa(Vector3(9.6, 0, -2.6), Vector3(11.2, 0.5, -0.4), PS1.liso(Color(0.78, 0.74, 0.66)))
		caixa(Vector3(9.5, 0, -2.7), Vector3(9.6, 1.0, -0.3), mad)
	if objeto_ia("guarda_roupa", 1.9, Vector3(12.95, 0, -5.6), 0):
		colisor(Vector3(12.95, 0.95, -5.6), Vector3(0.7, 1.9, 0.6))
	else:
		caixa(Vector3(12.6, 0, -5.9), Vector3(13.3, 1.9, -5.3), mad)                    # guarda-roupa
	if not objeto_ia("oratorio", 0.6, Vector3(9.75, 0.9, -3.8), 90):
		caixa(Vector3(9.5, 0.9, -4.2), Vector3(9.9, 1.0, -3.4), mad, false)             # oratorio
	if objeto_ia("comoda", 0.9, Vector3(9.7, 0, -3.8), 90):                         # comodinha embaixo
		colisor(Vector3(9.7, 0.45, -3.8), Vector3(0.5, 0.9, 0.7))
	else:
		caixa(Vector3(9.45, 0, -4.15), Vector3(9.95, 0.9, -3.45), mad)
	caixa(Vector3(9.68, 1.0, -3.82), Vector3(9.72, 1.12, -3.78), PS1.liso(Color(1, 0.7, 0.3), 3.0), false)
	var lq := _omni(Vector3(9.95, 1.4, -3.8), Color(1.0, 0.55, 0.3), 0.6, 4.0, false)
	velas.append(lq)
	_velas_todas.append(lq)
	zuleica = modelo("zuleica", "res://modelos/zuleica.glb", 1.55, Vector3(9.85, 0, -5.55), 225)
	PS1.tingir(zuleica, Color(0.95, 0.92, 0.88), 0.22)
	interagivel("zuleica", "CHAMAR", Vector3(10.2, 1.0, -5.1), Vector3(1.0, 1.8, 1.0)).set_meta("auto_pos", Vector3(11.0, 0, -4.2))
	# --- quartinho de costura: maquina, manequim (um falso susto), caixas
	if objeto_ia("maquina_costura", 0.85, Vector3(16.1, 0, -5.45), -90):
		colisor(Vector3(16.1, 0.42, -5.45), Vector3(1.0, 0.85, 0.7))
	else:
		caixa(Vector3(15.6, 0, -5.8), Vector3(16.6, 0.75, -5.1), mad)
		caixa(Vector3(15.9, 0.75, -5.6), Vector3(16.3, 1.0, -5.3), PS1.liso(Color(0.1, 0.1, 0.1)), false)
	var manequim := modelo("manequim", "res://modelos/rafa.glb", 1.6, Vector3(14.2, 0, -4.9), 30)
	PS1.tingir(manequim, Color(0.85, 0.8, 0.72))
	interagivel("costura_viz", "OLHAR", Vector3(16.1, 0.9, -5.4), Vector3(1.0, 0.6, 0.8)).set_meta("auto_pos", Vector3(15.6, 0, -4.4))
	# luz da varanda dela, fraca
	_omni(Vector3(11.45, 2.4, 4.8), Color(1.0, 0.8, 0.5), 0.4, 3.5, false)


func velas_todas() -> Array[OmniLight3D]:
	return _velas_todas


## Faz as velas da vizinha tremerem.
func _tremer_velas(t: float) -> void:
	for i in velas.size():
		velas[i].light_energy = (1.1 if i == 0 else 0.5) * (0.85 + 0.15 * sin(t * 13.0 + i * 2.0) * sin(t * 7.3 + i))


# ---------------------------------------------------------------- sobrado (andar de cima)
# Em cima da sala e da cozinha (x 0..9, z 0..4.5), piso em y = Y2:
#   corredor z 0..2 (x 0..9), com o vao da escada (x 0.9..3.5, z 0..1) e o alcapao do sotao;
#   quarto dos pais x 0..3.5, banheiro x 3.5..5, quarto trancado x 5..9 (todos z 2..4.5).

## Parede de altura alt a partir de y = base, com vaos [v0, v1, y0, y1] (y relativo a base).
func parede_alta(eixo: String, fixo: float, de: float, ate: float, base: float, alt: float,
		m_dentro: Material, m_fora: Material, dentro: int, vaos: Array = []) -> void:
	var x := de
	var ordenados := vaos.duplicate()
	ordenados.sort_custom(func(a, b): return a[0] < b[0])
	for v in ordenados:
		if v[0] > x:
			parede(eixo, fixo, x, v[0], base, base + alt, m_dentro, m_fora, dentro)
		if v[2] > 0.0:
			parede(eixo, fixo, v[0], v[1], base, base + v[2], m_dentro, m_fora, dentro)
		if v[3] < alt:
			parede(eixo, fixo, v[0], v[1], base + v[3], base + alt, m_dentro, m_fora, dentro)
		x = v[1]
	if ate > x:
		parede(eixo, fixo, x, ate, base, base + alt, m_dentro, m_fora, dentro)


func _segundo_andar() -> void:
	var papel := PS1.mat("parede_sala", 1.2, Color(0.82, 0.78, 0.7))
	var papel_p := PS1.mat("parede_sala", 1.2, Color(0.78, 0.7, 0.75))
	var azul := PS1.mat("azulejo", 0.6, Color(0.7, 0.8, 0.85))
	var reboco := PS1.mat("reboco", 1.5)
	var mad := PS1.mat("madeira", 0.6, Color(0.42, 0.3, 0.2))
	var top := Y2 + H2
	# --- escada (15 degraus de x = 3.5 ate x = 0.9) + rampa invisivel para o jogador subir
	var n := 15
	var passo := (ESC_X1 - ESC_X0) / n
	for i in n:
		var x1 := ESC_X1 - i * passo
		var x0 := x1 - passo
		var yt := (i + 1) * Y2 / n
		caixa(Vector3(x0, yt - 0.05, 0.08), Vector3(x1, yt, 0.98), mad, false)
		if x0 >= 1.7:      # embaixo dos ultimos degraus a lateral fica aberta: e por ali que se chega a passagem do salao
			caixa(Vector3(x0, 0.0, 0.96), Vector3(x1, yt, 1.04), reboco)     # lateral fechada
	var comp := sqrt(pow(ESC_X1 - ESC_X0, 2) + Y2 * Y2)
	var ang := atan2(Y2, ESC_X1 - ESC_X0)
	var rampa := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(comp + 0.1, 0.08, 0.9)
	cs.shape = bs
	rampa.add_child(cs)
	rampa.position = Vector3((ESC_X0 + ESC_X1) * 0.5, Y2 * 0.5 - 0.02, 0.53)
	rampa.rotation.z = -ang
	add_child(rampa)
	# corrimao de cima, em volta do vao
	var ferro := PS1.liso(Color(0.15, 0.12, 0.1))
	caixa(Vector3(ESC_X0, Y2, 1.0), Vector3(ESC_X1, Y2 + 0.95, 1.05), ferro)
	caixa(Vector3(ESC_X1, Y2, 0.0), Vector3(ESC_X1 + 0.05, Y2 + 0.95, 1.05), ferro)
	for i in 12:
		var xb := ESC_X0 + 0.2 + i * 0.22
		caixa(Vector3(xb, Y2, 1.0), Vector3(xb + 0.03, Y2 + 0.95, 1.03), ferro, false)
	# --- paredes externas (fachada de dois andares)
	parede_alta("x", 4.5, 0.0, 9.0, Y2, H2, papel_p, reboco, -1,
		[[0.9, 2.4, 1.0, 2.1], [6.6, 8.0, 1.0, 2.1]])
	parede_alta("x", 0.0, 0.0, 9.0, Y2, H2, papel, reboco, 1, [[4.0, 4.8, 1.2, 2.0]])
	parede_alta("z", 0.0, 0.0, 4.5, Y2, H2, papel, papel, 1, [[0.2, 1.2, 0.0, 2.1]])
	parede_alta("z", 9.0, 0.0, 4.5, Y2, H2, papel, reboco, -1, [[0.5, 1.5, 0.9, 2.0]])
	# corredor x quartos (z = 2), portas: pais x 1.2..2.0, banheiro x 3.95..4.75, trancado x 6.2..7.0
	parede_alta("x", 2.0, 0.0, 9.0, Y2, H2, papel, papel_p, -1,
		[[1.2, 2.0, 0.0, 2.1], [3.95, 4.75, 0.0, 2.1], [6.2, 7.0, 0.0, 2.1]])
	parede_alta("z", 3.5, 2.0, 4.5, Y2, H2, papel_p, azul, -1)
	parede_alta("z", 5.0, 2.0, 4.5, Y2, H2, azul, papel, -1)
	# chao do banheiro de cima e teto / telhado
	caixa(Vector3(3.5, Y2, 2.0), Vector3(5.0, Y2 + 0.01, 4.5), PS1.mat("lajota", 0.5, Color(0.8, 0.85, 0.82)), false)
	for r in [[Vector3(-0.2, 0, 1.4), Vector3(9.2, 0, 4.7)], [Vector3(-0.2, 0, -0.2), Vector3(7.0, 0, 1.4)],
			[Vector3(7.8, 0, -0.2), Vector3(9.2, 0, 1.4)], [Vector3(7.0, 0, -0.2), Vector3(7.8, 0, 0.6)]]:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		caixa(Vector3(a.x, top, a.z), Vector3(b.x, top + 0.1, b.z), PS1.mat("teto", 2.0), false)
	caixa(Vector3(-0.5, top + 0.1, -0.5), Vector3(9.5, top + 0.3, 5.0), PS1.liso(Color(0.12, 0.08, 0.07)), false)
	# alcapao do sotao no teto do corredor de cima (x 7.0..7.8, z 0.6..1.4)
	for r in [[7.0, 0.6, 7.8, 0.64], [7.0, 1.36, 7.8, 1.4], [7.0, 0.6, 7.04, 1.4], [7.76, 0.6, 7.8, 1.4]]:
		caixa(Vector3(r[0], top - 0.02, r[1]), Vector3(r[2], top, r[3]), mad, false)
	caixa(Vector3(7.04, top + 0.08, 0.64), Vector3(7.76, top + 0.1, 1.36), PS1.liso(Color(0.02, 0.02, 0.02)), false)
	# --- portas
	porta_quarto_pais2 = porta_giratoria(Vector3(1.2, Y2, 2.0), 0.0, 0.8, Color(0.7, 0.62, 0.55))
	porta_banheiro2 = porta_giratoria(Vector3(3.95, Y2, 2.0), 0.0, 0.8, Color(0.95, 0.95, 0.9))
	porta_trancado = porta_giratoria(Vector3(6.2, Y2, 2.0), 0.0, 0.8, Color(0.5, 0.45, 0.4))
	porta_quarto_pais2.rotation_degrees.y = -70.0      # entreaberta
	porta_banheiro2.rotation_degrees.y = -100.0
	interagivel("porta_trancado", "TRANCADA", Vector3(6.6, Y2 + 1.0, 1.95), Vector3(0.8, 2.0, 0.3))
	# --- moveis (ia3d; se faltar, caixas)
	if objeto_ia("cama_casal", 0.9, Vector3(1.75, Y2, 3.4), 180):
		colisor(Vector3(1.75, Y2 + 0.25, 3.4), Vector3(1.6, 0.5, 2.0))
	else:
		caixa(Vector3(0.95, Y2, 2.5), Vector3(2.55, Y2 + 0.5, 4.4), PS1.liso(Color(0.78, 0.74, 0.66)))
	if objeto_ia("guarda_roupa", 1.9, Vector3(0.35, Y2, 3.2), 90):
		colisor(Vector3(0.35, Y2 + 0.95, 3.2), Vector3(0.6, 1.9, 1.2))
	else:
		caixa(Vector3(0.05, Y2, 2.6), Vector3(0.65, Y2 + 1.9, 3.8), mad)
	if objeto_ia("comoda", 0.9, Vector3(3.15, Y2, 2.6), -90):
		colisor(Vector3(3.15, Y2 + 0.45, 2.6), Vector3(0.6, 0.9, 0.6))
	else:
		caixa(Vector3(2.85, Y2, 2.3), Vector3(3.45, Y2 + 0.9, 2.9), mad)
	# quarto trancado: uma cama de solteiro arrumada, de crianca (so se ve pela fresta)
	if objeto_ia("cama_solteiro", 0.75, Vector3(7.7, Y2, 3.45), 90):
		colisor(Vector3(7.7, Y2 + 0.3, 3.45), Vector3(1.9, 0.6, 1.0))
	# corredor: comoda com retrato no fim, perto do alcapao
	if not objeto_ia("comoda", 0.9, Vector3(8.6, Y2, 1.0), -90):
		caixa(Vector3(8.3, Y2, 0.6), Vector3(8.9, Y2 + 0.9, 1.4), mad)
	# --- luzes (fracas: em cima e o lado "perigoso" da casa)
	luz_corredor2 = _omni(Vector3(4.5, top - 0.4, 1.0), Color(1.0, 0.78, 0.5), 0.35, 4.0, false)
	luz_pais2 = _omni(Vector3(1.8, top - 0.5, 3.2), Color(1.0, 0.7, 0.45), 0.25, 3.5, false)
	# quarto trancado: uma lampada fraca SEMPRE acesa (ninguem entra la...). Da rua, a janela
	# acesa recorta a silhueta de quem esta parado nela.
	luz_trancado = _omni(Vector3(7.3, top - 0.6, 3.0), Color(1.0, 0.62, 0.35), 0.9, 3.2, false)
	# --- os quase humanos (escondidos; o roteiro mostra em vislumbres)
	vulto_janela = modelo("vulto_janela", "res://modelos/criatura_rastejante.glb", 1.75, Vector3(7.3, Y2, 4.15), 0)
	vulto_janela.visible = false
	vulto_corredor2 = modelo("vulto_corredor2", "res://modelos/criatura_boca.glb", 2.15, Vector3(8.5, Y2, 1.0), -90)
	vulto_corredor2.visible = false


# ---------------------------------------------------------------- estrutura

func _chao_e_teto() -> void:
	caixa(Vector3(0, -0.1, 0), Vector3(5, 0, 4.5), PS1.mat("taco", 1.0))
	caixa(Vector3(5, -0.1, 0), Vector3(9, 0, 4.5), PS1.mat("lajota", 0.8))
	# teto da sala/cozinha = piso do andar de cima, com o vao da escada (x 0.9..3.5, z 0..1)
	var teto := PS1.mat("teto", 2.0)
	var taco := PS1.mat("taco", 1.0)
	for r in [[Vector3(-0.2, 0, 1.0), Vector3(9.2, 0, 4.7)], [Vector3(-0.2, 0, -0.2), Vector3(ESC_X0, 0, 1.0)],
			[Vector3(ESC_X1, 0, -0.2), Vector3(9.2, 0, 1.0)]]:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		caixa(Vector3(a.x, H, a.z), Vector3(b.x, H + 0.1, b.z), teto, false)
		caixa(Vector3(a.x, H + 0.1, a.z), Vector3(b.x, Y2, b.z), taco)
	_segundo_andar()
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
	parede_vao("x", 0.0, 0.0, 5.0, 3.6, 4.4, 0.0, 2.1, papel, PS1.mat("parede_sala", 1.2, Color(0.72, 0.8, 0.95)), 1)
	parede_vao("x", 0.0, 5.0, 9.0, 6.3, 7.7, 1.1, 2.0, azul, reboco, 1)
	# laterais
	parede_vao("z", 0.0, 0.0, 4.5, 0.15, 1.05, 0.0, 2.1, papel, PS1.mat("parede_sala", 1.2, Color(0.8, 0.6, 0.5)), 1)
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

	# porta do corredor (abre para dentro do corredor)
	porta_corredor = porta_giratoria(Vector3(3.6, 0, 0.0), 0.0)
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
	caixa(Vector3(-14.2, -0.1, 4.5), Vector3(9.2, 0, 10), PS1.mat("cimento", 1.5))
	var muro := PS1.mat("muro", 1.0)
	caixa(Vector3(-14.4, 0, -7.2), Vector3(-14.2, 2.2, 10.2), muro)
	caixa(Vector3(9.0, 0, 4.5), Vector3(9.2, 2.2, 10), muro)
	# muro da frente com portao em x 1.0..2.4
	caixa(Vector3(-14.4, 0, 10), Vector3(1.0, 2.2, 10.2), muro)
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
	vaso_planta(Vector3(0.3, 0, 6.2), 0.9)
	vaso_planta(Vector3(0.3, 0, 6.9), 0.7)
	colisor(Vector3(0.3, 0.25, 6.55), Vector3(0.45, 0.5, 1.2))


func _rua() -> void:
	caixa(Vector3(-20, -0.1, 10.2), Vector3(22, 0.0, 18), PS1.liso(Color(0.09, 0.09, 0.1)))
	# calcada
	caixa(Vector3(-20, -0.02, 10.2), Vector3(22, 0.03, 11.6), PS1.mat("cimento", 1.0, Color(0.75, 0.75, 0.75)))
	# casas vizinhas (muros e fachadas escuras)
	var muro := PS1.mat("muro", 1.0, Color(0.7, 0.7, 0.7))
	var reboco := PS1.mat("reboco", 1.5, Color(0.6, 0.6, 0.65))
	caixa(Vector3(-20, 0, 4.0), Vector3(-14.4, 2.2, 10.2), muro)
	caixa(Vector3(17.4, 0, 4.0), Vector3(22, 2.2, 10.2), muro)
	caixa(Vector3(-20, 0, -7.2), Vector3(-14.4, 4.0, 4.0), reboco)
	caixa(Vector3(17.6, 0, 0), Vector3(22, 4.5, 4.0), reboco)
	caixa(Vector3(-20, 0, 18), Vector3(22, 2.4, 18.3), muro)
	caixa(Vector3(-20, 0, 21), Vector3(22, 5.0, 21.5), reboco)
	# poste (gerado pela ia3d; se faltar, caixas)
	if objeto_ia("poste", 5.2, Vector3(5.0, 0, 11.1), 180):
		colisor(Vector3(5.0, 2.6, 11.1), Vector3(0.25, 5.2, 0.25))
	else:
		var poste := PS1.liso(Color(0.3, 0.3, 0.3))
		caixa(Vector3(4.9, 0, 11.0), Vector3(5.1, 5.2, 11.2), poste)
		caixa(Vector3(4.2, 5.0, 11.05), Vector3(5.1, 5.1, 11.15), poste, false)
		caixa(Vector3(4.15, 4.85, 11.0), Vector3(4.45, 5.0, 11.2), PS1.liso(Color(1.0, 0.7, 0.35), 2.0), false)
	# limites invisiveis
	colisor(Vector3(5, 1, 17.9), Vector3(40, 2, 0.4))
	colisor(Vector3(-15.5, 1, 14), Vector3(0.4, 2, 8))
	colisor(Vector3(20.5, 1, 14), Vector3(0.4, 2, 8))
	_vizinhanca()


func _quintal_fundos() -> void:
	caixa(Vector3(-0.2, -0.1, -7), Vector3(9.2, 0, -6.0), PS1.mat("cimento", 1.5, Color(0.8, 0.8, 0.85)))
	caixa(Vector3(5.0, -0.1, -6.0), Vector3(9.2, 0, 0), PS1.mat("cimento", 1.5, Color(0.8, 0.8, 0.85)))
	caixa(Vector3(-14.2, -0.1, -7), Vector3(-8.0, 0, 0), PS1.mat("cimento", 1.5, Color(0.8, 0.8, 0.85)))
	caixa(Vector3(-8.0, -0.1, -7), Vector3(-0.2, 0, -6.0), PS1.mat("cimento", 1.5, Color(0.8, 0.8, 0.85)))
	caixa(Vector3(-14.4, 0, -7.2), Vector3(-0.2, 2.4, -7.0), PS1.mat("muro", 1.0))
	caixa(Vector3(-14.2, -0.1, 0), Vector3(-13.0, 0, 4.5), PS1.mat("cimento", 1.5, Color(0.8, 0.8, 0.85)))
	var muro := PS1.mat("muro", 1.0)
	caixa(Vector3(-0.2, 0, -7.2), Vector3(9.2, 2.4, -7.0), muro)
	caixa(Vector3(9.0, 0, -7), Vector3(9.2, 2.4, 0), muro)
	caixa(Vector3(-0.2, 0, -7), Vector3(0, 2.4, -6.0), muro)
	# varal com lencol
	var arame := PS1.liso(Color(0.4, 0.4, 0.4))
	caixa(Vector3(5.3, 0, -3.6), Vector3(5.36, 1.9, -3.54), arame)
	caixa(Vector3(9.0, 1.85, -3.58), Vector3(5.3, 1.87, -3.56), arame, false)
	lencol = Node3D.new()
	add_child(lencol)
	caixa(Vector3(6.6, 0.55, -3.57), Vector3(7.5, 1.86, -3.55), PS1.liso(Color(0.62, 0.62, 0.58)), false, lencol)
	# tanque (com o balde e a fita 2 dentro)
	# tanque de cimento de quintal: dois pes, a cuba de um lado e o esfregador de frisos do outro,
	# torneira de metal no cano que sobe atras. Encardido, com limo na base.
	var conc := PS1.mat("cimento", 0.5, Color(0.62, 0.6, 0.56))
	var conc_esc := PS1.mat("cimento", 0.5, Color(0.36, 0.37, 0.33))      # molhado, limo
	var metal := PS1.liso(Color(0.55, 0.55, 0.52))
	colisor(Vector3(8.55, 0.45, -0.6), Vector3(0.8, 0.9, 0.8))
	for zp in [-0.95, -0.4]:                                               # pes
		caixa(Vector3(8.2, 0, zp), Vector3(8.9, 0.55, zp + 0.15), conc, false)
	caixa(Vector3(8.2, 0, -0.95), Vector3(8.9, 0.12, -0.25), conc_esc, false)   # limo no pe
	caixa(Vector3(8.15, 0.55, -1.0), Vector3(8.95, 0.62, -0.2), conc, false)     # laje
	# cuba (z -0.62..-0.2): paredes grossas, fundo escuro e molhado
	caixa(Vector3(8.15, 0.62, -0.26), Vector3(8.95, 0.92, -0.2), conc, false)
	caixa(Vector3(8.15, 0.62, -0.66), Vector3(8.95, 0.92, -0.6), conc, false)
	caixa(Vector3(8.15, 0.62, -0.6), Vector3(8.21, 0.92, -0.26), conc, false)
	caixa(Vector3(8.89, 0.62, -0.6), Vector3(8.95, 0.92, -0.26), conc, false)
	caixa(Vector3(8.21, 0.62, -0.6), Vector3(8.89, 0.64, -0.26), conc_esc, false)
	# esfregador (z -1.0..-0.66): rampa com frisos
	caixa(Vector3(8.15, 0.62, -1.0), Vector3(8.95, 0.8, -0.66), conc, false)
	for i in 6:
		var z0 := -0.98 + i * 0.053
		caixa(Vector3(8.2, 0.8, z0), Vector3(8.9, 0.825, z0 + 0.022), conc, false)
	# cano e torneira
	caixa(Vector3(8.92, 0.0, -0.45), Vector3(8.96, 1.25, -0.41), metal, false)
	caixa(Vector3(8.72, 1.1, -0.45), Vector3(8.96, 1.14, -0.41), metal, false)
	caixa(Vector3(8.72, 1.02, -0.45), Vector3(8.76, 1.14, -0.41), metal, false)
	caixa(Vector3(8.78, 1.14, -0.47), Vector3(8.84, 1.2, -0.39), PS1.liso(Color(0.6, 0.15, 0.12)), false)   # registro
	# pingando: uma mancha de agua parada no fundo da cuba
	caixa(Vector3(8.4, 0.641, -0.5), Vector3(8.75, 0.645, -0.3), PS1.liso(Color(0.16, 0.2, 0.24)), false)
	balde = Node3D.new()
	balde.position = Vector3(7.85, 0, -0.6)
	add_child(balde)
	if not objeto_ia("balde", 0.32, Vector3.ZERO, 0, balde):
		caixa(Vector3(-0.14, 0, -0.14), Vector3(0.14, 0.3, 0.14), PS1.liso(Color(0.2, 0.35, 0.75)), false, balde)
	# a agua dentro (aparece por cima da boca do balde)
	caixa(Vector3(-0.12, 0.27, -0.12), Vector3(0.12, 0.28, 0.12), PS1.liso(Color(0.25, 0.4, 0.55)), false, balde)
	interagivel("tanque", "PEGAR BALDE", Vector3(8.2, 0.7, -0.6), Vector3(1.2, 0.6, 0.9))
	fita2 = _fita_obj(Vector3(8.5, 0.65, -0.42), 90.0)
	# quadro de luz no muro da vizinha (x = 9), com uma fresta do lado
	quadro_luz = Node3D.new()
	quadro_luz.position = Vector3(8.98, 1.35, -2.3)
	add_child(quadro_luz)
	caixa(Vector3(-0.1, -0.25, -0.2), Vector3(0.0, 0.25, 0.2), PS1.liso(Color(0.5, 0.52, 0.5)), false, quadro_luz)
	tampa_quadro = Node3D.new()
	tampa_quadro.position = Vector3(-0.1, 0, -0.2)
	quadro_luz.add_child(tampa_quadro)
	caixa(Vector3(-0.02, -0.24, 0.0), Vector3(0.0, 0.24, 0.4), PS1.liso(Color(0.62, 0.64, 0.6)), false, tampa_quadro)
	# frisos de ventilacao, trinco e a plaquinha amarela de perigo (tudo na tampa)
	var ferrugem := PS1.liso(Color(0.36, 0.24, 0.16))
	for i in 4:
		var yv := 0.1 + i * 0.028
		caixa(Vector3(-0.026, yv, 0.08), Vector3(-0.02, yv + 0.01, 0.32), PS1.liso(Color(0.3, 0.31, 0.3)), false, tampa_quadro)
	caixa(Vector3(-0.04, -0.03, 0.34), Vector3(-0.02, 0.03, 0.37), PS1.liso(Color(0.2, 0.2, 0.2)), false, tampa_quadro)
	caixa(Vector3(-0.024, -0.16, 0.14), Vector3(-0.02, -0.07, 0.26), PS1.liso(Color(0.85, 0.7, 0.1)), false, tampa_quadro)
	caixa(Vector3(-0.026, -0.13, 0.19), Vector3(-0.024, -0.09, 0.21), PS1.liso(Color(0.08, 0.08, 0.08)), false, tampa_quadro)
	caixa(Vector3(-0.022, -0.24, 0.0), Vector3(-0.02, -0.2, 0.4), ferrugem, false, tampa_quadro)
	# conduite que sobe do quadro ate o telhado
	caixa(Vector3(-0.06, 0.25, -0.03), Vector3(-0.02, 1.4, 0.01), PS1.liso(Color(0.25, 0.25, 0.24)), false, quadro_luz)
	caixa(Vector3(-0.09, -0.06, -0.12), Vector3(-0.07, 0.06, 0.12), PS1.liso(Color(0.15, 0.15, 0.15)), false, quadro_luz)
	interagivel("quadro_luz", "ABRIR", Vector3(8.85, 1.35, -2.3), Vector3(0.3, 0.6, 0.6))
	caixa(Vector3(8.99, 0.2, -1.84), Vector3(9.0, 2.0, -1.8), PS1.liso(Color(0.03, 0.03, 0.03)), false)
	# a mao comprida que sai da fresta (escondida)
	mao = Node3D.new()
	mao.position = Vector3(8.99, 1.3, -1.82)
	add_child(mao)
	var pele := PS1.liso(Color(0.42, 0.38, 0.35))
	caixa(Vector3(-0.75, -0.035, -0.03), Vector3(0.0, 0.035, 0.03), pele, false, mao)
	caixa(Vector3(-0.85, -0.05, -0.05), Vector3(-0.72, 0.03, 0.05), pele, false, mao)
	for i in 4:
		var z := -0.04 + i * 0.027
		caixa(Vector3(-1.08, -0.03, z - 0.008), Vector3(-0.84, -0.01, z + 0.008), pele, false, mao)
	mao.visible = false


## Fogao de esmalte dos anos 70, de 4 bocas: corpo esmaltado, mesa preta com trempes,
## espelho com os botoes e o forno com visor e puxador cromado. Frente local = +z.
func fogao_esmalte(pos: Vector3, rot_y: float, cor := Color(0.9, 0.88, 0.82)) -> Node3D:
	var f := Node3D.new()
	f.position = pos
	f.rotation_degrees.y = rot_y
	add_child(f)
	var esmalte := PS1.liso(cor)
	var preto := PS1.liso(Color(0.07, 0.07, 0.07))
	var ferro := PS1.liso(Color(0.3, 0.29, 0.27))
	var cromo := PS1.liso(Color(0.7, 0.7, 0.68))
	var vidro := PS1.liso(Color(0.05, 0.06, 0.07))
	var w := 0.28
	caixa(Vector3(-w, 0.06, -0.3), Vector3(w, 0.8, 0.3), esmalte, false, f)            # corpo
	caixa(Vector3(-w + 0.02, 0.0, -0.28), Vector3(w - 0.02, 0.06, 0.26), preto, false, f)  # rodape
	caixa(Vector3(-w, 0.8, -0.3), Vector3(w, 0.83, 0.3), preto, false, f)              # mesa
	caixa(Vector3(-w, 0.83, -0.3), Vector3(w, 1.02, -0.26), esmalte, false, f)         # espelho
	# 4 bocas: queimador + trempe em cruz
	for bx in [-0.13, 0.13]:
		for bz in [-0.13, 0.12]:
			_cilindro(Vector3(bx, 0.84, bz), 0.055, 0.02, ferro, f)
			_cilindro(Vector3(bx, 0.85, bz), 0.03, 0.02, preto, f)
			caixa(Vector3(bx - 0.1, 0.85, bz - 0.008), Vector3(bx + 0.1, 0.865, bz + 0.008), ferro, false, f)
			caixa(Vector3(bx - 0.008, 0.85, bz - 0.1), Vector3(bx + 0.008, 0.865, bz + 0.1), ferro, false, f)
	# painel de botoes na frente, logo abaixo da mesa
	caixa(Vector3(-w, 0.7, 0.3), Vector3(w, 0.8, 0.31), PS1.liso(cor.darkened(0.15)), false, f)
	for i in 5:
		var k := _cilindro(Vector3(-0.2 + i * 0.1, 0.75, 0.325), 0.018, 0.03, preto, f, true)
		k.rotation_degrees.x = 90
	# porta do forno: moldura, visor escuro e puxador
	caixa(Vector3(-w + 0.03, 0.14, 0.3), Vector3(w - 0.03, 0.66, 0.315), PS1.liso(cor.darkened(0.06)), false, f)
	caixa(Vector3(-0.15, 0.3, 0.315), Vector3(0.15, 0.5, 0.32), vidro, false, f)
	caixa(Vector3(-0.19, 0.6, 0.33), Vector3(0.19, 0.62, 0.35), cromo, false, f)
	caixa(Vector3(-0.19, 0.58, 0.315), Vector3(-0.17, 0.62, 0.35), cromo, false, f)
	caixa(Vector3(0.17, 0.58, 0.315), Vector3(0.19, 0.62, 0.35), cromo, false, f)
	# encardido de gordura perto da mesa
	caixa(Vector3(-w - 0.002, 0.62, -0.3), Vector3(-w, 0.8, 0.3), PS1.liso(cor.darkened(0.3)), false, f)
	caixa(Vector3(w, 0.62, -0.3), Vector3(w + 0.002, 0.8, 0.3), PS1.liso(cor.darkened(0.3)), false, f)
	return f


## Vaso de barro com uma planta de folhas compridas (comigo-ninguem-pode / espada).
func vaso_planta(pos: Vector3, alt := 0.8) -> Node3D:
	var v := Node3D.new()
	v.position = pos
	add_child(v)
	var barro := PS1.mat("cimento", 0.3, Color(0.62, 0.33, 0.2))
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.19
	cm.bottom_radius = 0.13
	cm.height = 0.36
	cm.radial_segments = 9
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = barro
	mi.position = Vector3(0, 0.18, 0)
	v.add_child(mi)
	_cilindro(Vector3(0, 0.37, 0), 0.205, 0.04, PS1.liso(Color(0.5, 0.27, 0.17)), v)   # borda
	_cilindro(Vector3(0, 0.36, 0), 0.17, 0.02, PS1.liso(Color(0.16, 0.11, 0.07)), v)   # terra
	var verde := PS1.liso(Color(0.16, 0.3, 0.12))
	var verde2 := PS1.liso(Color(0.24, 0.38, 0.14))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.z * 100)
	for i in 9:
		var folha := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var h := alt * rng.randf_range(0.55, 1.0)
		bm.size = Vector3(0.07, h, 0.012)
		folha.mesh = bm
		folha.material_override = verde if i % 2 == 0 else verde2
		var piv := Node3D.new()
		piv.position = Vector3(rng.randf_range(-0.05, 0.05), 0.37, rng.randf_range(-0.05, 0.05))
		piv.rotation_degrees = Vector3(rng.randf_range(8, 28), i * 40.0 + rng.randf_range(-12, 12), 0)
		v.add_child(piv)
		folha.position = Vector3(0, h * 0.5, 0)
		piv.add_child(folha)
	return v


func _fita_obj(pos: Vector3, rot: float) -> Node3D:
	var f := Node3D.new()
	f.position = pos
	f.rotation_degrees.y = rot
	add_child(f)
	caixa(Vector3(-0.05, 0, -0.032), Vector3(0.05, 0.065, 0.0), PS1.liso(Color(0.15, 0.14, 0.13)), false, f)
	var et := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.1, 0.062)
	et.mesh = q
	et.material_override = PS1.img("fita", Color.WHITE, 0.4)
	et.position = Vector3(0, 0.033, 0.002)
	f.add_child(et)
	f.rotation_degrees.x = -80
	return f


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
	_telefone(Vector3(0.4, 0.7, 3.95))
	interagivel("telefone", "USAR TELEFONE", Vector3(0.4, 0.8, 3.95), Vector3(0.5, 0.4, 0.6))
	# abajur de pe no canto (ia3d; se faltar, caixas)
	if objeto_ia("abajur", 1.6, Vector3(4.7, 0, 3.05), 45):
		colisor(Vector3(4.7, 0.8, 3.05), Vector3(0.3, 1.6, 0.3))
	else:
		var aj := PS1.liso(Color(0.25, 0.2, 0.15))
		caixa(Vector3(4.45, 0, 0.45), Vector3(4.5, 1.5, 0.5), aj, false)
		caixa(Vector3(4.3, 0, 0.3), Vector3(4.65, 0.04, 0.65), aj)
		caixa(Vector3(4.27, 1.45, 0.27), Vector3(4.68, 1.75, 0.68), PS1.liso(Color(1.0, 0.75, 0.45), 1.2), false)
	# a luz do abajur: apagado no comeco; no ato 3 aparece aceso, e ninguem acendeu
	abajur_luz = OmniLight3D.new()
	abajur_luz.light_color = Color(1.0, 0.7, 0.4)
	abajur_luz.light_energy = 0.0
	abajur_luz.omni_range = 2.6
	abajur_luz.position = Vector3(4.7, 1.45, 3.05)
	add_child(abajur_luz)
	interagivel("sofa", "SENTAR", Vector3(0.75, 0.6, 2.2), Vector3(0.7, 0.5, 1.7)).set_meta("auto_pos", Vector3(1.4, 0, 3.15))
	rasgo_sofa = Node3D.new()
	rasgo_sofa.position = Vector3(0.72, 0.5, 2.45)
	add_child(rasgo_sofa)
	var rq := MeshInstance3D.new()
	var rqm := QuadMesh.new()
	rqm.size = Vector2(0.5, 0.25)
	rq.mesh = rqm
	rq.material_override = PS1.img("rasgo")
	rq.rotation_degrees = Vector3(-90, 90, 0)
	rasgo_sofa.add_child(rq)
	rasgo_sofa.visible = false
	# mesinha de centro com a pizza
	var mc := PS1.mat("madeira", 0.5, Color(0.55, 0.42, 0.32))
	caixa(Vector3(1.75, 0.36, 1.75), Vector3(2.45, 0.41, 2.65), mc)
	for c in [Vector3(1.78, 0, 1.78), Vector3(2.38, 0, 1.78), Vector3(1.78, 0, 2.58), Vector3(2.38, 0, 2.58)]:
		caixa(c, c + Vector3(0.05, 0.36, 0.05), mc, false)
	pizza = Node3D.new()
	pizza.position = Vector3(2.1, 0.41, 2.2)
	add_child(pizza)
	caixa(Vector3(-0.2, 0, -0.2), Vector3(0.2, 0.05, 0.2), PS1.liso(Color(0.72, 0.62, 0.48)), false, pizza)
	var tampa := MeshInstance3D.new()
	var tq := QuadMesh.new()
	tq.size = Vector2(0.4, 0.4)
	tampa.mesh = tq
	tampa.material_override = PS1.img("pizza")
	tampa.position.y = 0.052
	tampa.rotation_degrees.x = -90
	pizza.add_child(tampa)
	interagivel("pizza", "COMER", Vector3(2.1, 0.5, 2.2), Vector3(0.5, 0.25, 0.5))
	# tapete
	caixa(Vector3(1.4, 0, 1.3), Vector3(3.6, 0.015, 3.1), PS1.mat("tecido", 0.7, Color(0.7, 0.4, 0.35)), false)
	# quadro torto na parede
	var quadro := caixa(Vector3(2.0, 1.4, 0.08), Vector3(2.7, 1.9, 0.11), PS1.mat("madeira", 0.3, Color(0.5, 0.45, 0.4)), false)
	quadro.rotation_degrees.z = 4
	# --- cozinha
	modelo("geladeira", "res://modelos/geladeira.glb", 1.7, Vector3(8.55, 0, 0.55), -90)
	colisor(Vector3(8.55, 0.85, 0.55), Vector3(0.75, 1.7, 0.75))
	interagivel("geladeira", "OLHAR GELADEIRA", Vector3(8.2, 1.2, 0.55), Vector3(0.2, 0.8, 0.6))
	fogao_esmalte(Vector3(8.6, 0, 2.0), -90)
	colisor(Vector3(8.6, 0.42, 2.0), Vector3(0.65, 0.85, 0.65))
	modelo("mesa", "res://modelos/mesa.glb", 0.95, Vector3(7.0, 0, 2.5), 0)
	colisor(Vector3(7.0, 0.4, 2.5), Vector3(1.3, 0.8, 1.1))
	# bancada e pia sob a janela
	var banc := PS1.mat("azulejo", 0.4, Color(0.85, 0.85, 0.8))
	_pia_cozinha(banc)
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
	# cartas do truco: tres montes (o do lugar vazio com o zap virado)
	cartas_mesa = Node3D.new()
	add_child(cartas_mesa)
	var verso := PS1.liso(Color(0.55, 0.12, 0.1))
	var branco := PS1.liso(Color(0.92, 0.9, 0.84))
	for c in [[Vector3(7.0, 0.965, 2.9), 8.0], [Vector3(7.0, 0.965, 2.1), -12.0], [Vector3(6.5, 0.965, 2.5), 75.0]]:
		var monte := Node3D.new()
		monte.position = c[0]
		monte.rotation_degrees.y = c[1]
		cartas_mesa.add_child(monte)
		caixa(Vector3(-0.03, 0, -0.045), Vector3(0.03, 0.008, 0.045), verso, false, monte)
	var zap := Node3D.new()
	zap.position = Vector3(6.42, 0.975, 2.56)
	zap.rotation_degrees.y = 60
	cartas_mesa.add_child(zap)
	caixa(Vector3(-0.03, 0, -0.045), Vector3(0.03, 0.003, 0.045), branco, false, zap)
	caixa(Vector3(-0.012, 0.003, -0.012), Vector3(0.012, 0.005, 0.012), PS1.liso(Color(0.05, 0.05, 0.06)), false, zap)
	cartas_mesa.visible = false
	# lampada da cozinha (fio + bulbo)
	caixa(Vector3(6.99, 2.3, 2.19), Vector3(7.01, H, 2.21), PS1.liso(Color(0.1, 0.1, 0.1)), false)
	caixa(Vector3(6.94, 2.2, 2.14), Vector3(7.06, 2.32, 2.26), PS1.liso(Color(1.0, 0.9, 0.6), 2.0), false)
	# porta e portao como interagiveis
	interagivel("porta", "PORTA", Vector3(1.45, 1.0, 4.5), Vector3(0.9, 2.0, 0.3))
	interagivel("portao", "PORTÃO", Vector3(1.7, 1.0, 10.1), Vector3(1.4, 2.0, 0.4))
	interagivel("janela", "OLHAR JANELA", Vector3(3.7, 1.5, 4.45), Vector3(1.4, 1.0, 0.2))
	_ato2_moveis()
	_ato3_moveis()
	_forro()
	# a Coisa no quintal dos fundos, meio atras do lencol
	vulto_quintal = modelo("coisa_quintal", COISA, 2.35, Vector3(7.75, 0, -4.1), -12)   # metade atras do lencol
	vulto_quintal.rotation_degrees.z = 7     # cabeca torta
	PS1.tingir(vulto_quintal, Color(0.78, 0.8, 0.86))
	# o shader da Coisa e escuro de proposito; pela janela ela precisa ser LIDA: corpo, nao so olhos
	PS1.parametro(vulto_quintal, "escuro", 0.62)
	PS1.parametro(vulto_quintal, "emissao", 0.12)
	PS1.parametro(vulto_quintal, "borda_cor", Vector3(0.42, 0.48, 0.6))
	# luar frio por tras e de cima: recorta a silhueta (antes so se viam os olhos)
	var luar_v := OmniLight3D.new()
	luar_v.light_color = Color(0.6, 0.7, 0.95)
	luar_v.light_energy = 1.6
	luar_v.omni_range = 3.2
	luar_v.position = Vector3(0.6, 2.6, -0.9)
	vulto_quintal.add_child(luar_v)
	var frente_v := OmniLight3D.new()                   # o pouco da luz da cozinha que chega nela
	frente_v.light_color = Color(1.0, 0.85, 0.6)
	frente_v.light_energy = 0.5
	frente_v.omni_range = 2.2
	frente_v.position = Vector3(0, 1.6, 1.2)
	vulto_quintal.add_child(frente_v)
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
	env.add_to_group("ambiente")
	add_child(env)

	luz_sala = _omni(Vector3(0.45, 1.6, 0.45), Color(1.0, 0.62, 0.32), 1.6, 6.5, true)
	luz_cozinha = _omni(Vector3(7.0, 2.1, 2.2), Color(1.0, 0.84, 0.55), 0.85, 5.5, true)
	luz_tv = _omni(Vector3(3.8, 0.9, 2.2), Color(0.45, 0.55, 1.0), 0.0, 3.5, false)
	luz_varanda = _omni(Vector3(1.45, 2.4, 4.9), Color(1.0, 0.8, 0.5), 0.7, 4.5, false)
	luz_poste = _omni(Vector3(4.3, 4.6, 11.1), Color(1.0, 0.6, 0.25), 2.2, 9.0, false)
	_omni(Vector3(6.6, 2.8, -3.0), Color(0.5, 0.55, 0.8), 1.3, 4.0, false)
	luz_corredor = _omni(Vector3(4.25, 2.1, -2.0), Color(1.0, 0.82, 0.55), 0.6, 3.4, false)
	for p in [Vector3(7.0, 1.7, 0.5), Vector3(3.7, 1.7, 4.0), Vector3(2.2, 1.9, -1.5)]:
		var l := _omni(p, Color(0.45, 0.55, 0.85), 0.0, 4.5, false)
		luar.append(l)


func luar_ligado(sim: bool) -> void:
	for l in luar:
		l.light_energy = 0.32 if sim else 0.0
	# a lanterna em cima da pia brilha um pouco para ser achada no escuro
	if lanterna_obj and lanterna_obj.has_node("brilho"):
		(lanterna_obj.get_node("brilho") as OmniLight3D).light_energy = 0.35 if sim else 0.0


func _omni(pos: Vector3, cor: Color, energia: float, alcance: float, sombra: bool) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = cor
	l.light_energy = energia
	l.omni_range = alcance
	l.omni_attenuation = 1.2
	l.shadow_enabled = sombra
	if sombra:
		l.add_to_group("sombra")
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
	if ventilador_ligado and ventilador != null:
		ventilador.rotation.y += dt * 4.5
	if not velas.is_empty():
		_tremer_velas(_t)
	if tv_ligada:
		var f := 0.35 + 0.25 * sin(_t * 7.3) * sin(_t * 2.1) + randf() * 0.15
		luz_tv.light_energy = f
		tela_tv.visible = true
	else:
		luz_tv.light_energy = 0.0
		tela_tv.visible = false
