extends RefCounted
## A ala oeste da casa: a parte que a familia do Rafa "nunca usa". No terreo, o salao
## (liga pela passagem ao lado da escada), a biblioteca e o quarto de hospedes. Em cima,
## um corredor longo, a suite e o quarto de crianca. Medidas em metros, no mesmo sistema
## da casa (x para a direita, z para a frente; a casa original vai de x = 0 a 9).
##
## Tudo e montado a partir de casa.gd, que passa a si mesma em construir().

const X_OESTE := -13.0       # parede de fundo da biblioteca
const X_DIV := -8.0          # divisoria salao/biblioteca e hospedes/exterior


static func construir(c: Node3D) -> void:
	_terreo(c)
	_cima(c)
	_luzes(c)


static func _estante(c: Node3D, x: float, z0: float, z1: float, lado: float, base: float, altura: float, eixo_z: bool) -> void:
	## Estante de madeira escura com livros. "lado" = +1/-1: para onde a frente aponta.
	## eixo_z = true: corre ao longo de z (encostada numa parede x = const).
	var mad := PS1.mat("madeira", 0.8, Color(0.3, 0.21, 0.15))
	var prof := 0.32
	# lombadas velhas e desbotadas (couro, tecido), com textura: nada de bloco colorido liso
	var cores := [Color(0.42, 0.2, 0.16), Color(0.24, 0.27, 0.32), Color(0.28, 0.32, 0.22), Color(0.5, 0.4, 0.26), Color(0.32, 0.24, 0.26), Color(0.55, 0.5, 0.42)]
	var mats: Array = cores.map(func(k: Color) -> Material: return PS1.mat("tecido", 0.25, k))
	if eixo_z:
		c.caixa(Vector3(x, base, z0), Vector3(x + lado * prof, base + altura, z1), mad)
	else:
		c.caixa(Vector3(z0, base, x), Vector3(z1, base + altura, x + lado * prof), mad)
	var n := int((z1 - z0) / 0.18)
	for fila in 5:
		var y := base + 0.25 + fila * (altura - 0.35) / 5.0
		for i in n:
			var p := z0 + 0.06 + i * 0.18
			var h := 0.22 + 0.06 * float((i * 7 + fila * 3) % 4)
			var cor: Material = mats[(i * 5 + fila * 2) % mats.size()]
			var a := lado * (prof + 0.005)
			if eixo_z:
				c.caixa(Vector3(x + lado * 0.04, y, p), Vector3(x + a + lado * 0.03, y + h, p + 0.13), cor, false)
			else:
				c.caixa(Vector3(p, y, x + lado * 0.04), Vector3(p + 0.13, y + h, x + a + lado * 0.03), cor, false)


static func _grade(c: Node3D, eixo: String, fixo: float, de: float, ate: float, y0: float, y1: float, fora: float) -> void:
	var ferro := PS1.liso(Color(0.12, 0.12, 0.13))
	var n := int((ate - de) / 0.25)
	for i in n:
		var p := de + 0.12 + i * 0.25
		if eixo == "x":
			c.caixa(Vector3(p, y0, fixo + fora * 0.05), Vector3(p + 0.03, y1, fixo + fora * 0.08), ferro, false)
		else:
			c.caixa(Vector3(fixo + fora * 0.05, y0, p), Vector3(fixo + fora * 0.08, y1, p + 0.03), ferro, false)


static func _quadro(c: Node3D, pos: Vector3, tam: Vector2, rot_y: float, tex: String, cor: Color) -> void:
	var mad := PS1.mat("madeira", 0.3, Color(0.4, 0.3, 0.2))
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot_y
	c.add_child(n)
	c.caixa(Vector3(-tam.x * 0.5 - 0.04, -tam.y * 0.5 - 0.04, -0.03), Vector3(tam.x * 0.5 + 0.04, tam.y * 0.5 + 0.04, 0.0), mad, false, n)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = tam
	q.mesh = qm
	q.material_override = PS1.img(tex, cor, 0.05)
	q.position = Vector3(0, 0, 0.003)
	n.add_child(q)


# ---------------------------------------------------------------- terreo

static func _terreo(c: Node3D) -> void:
	var H: float = c.H
	var Y2: float = c.Y2
	var papel_s := PS1.mat("parede_sala", 1.2, Color(0.8, 0.6, 0.5))      # salao: vinho desbotado
	var painel := PS1.mat("madeira", 0.8, Color(0.4, 0.29, 0.21))         # biblioteca: lambri
	var verde := PS1.mat("parede_sala", 1.2, Color(0.62, 0.76, 0.68))     # hospedes
	var reboco := PS1.mat("reboco", 1.5)
	var teto := PS1.mat("teto", 2.0)
	var taco := PS1.mat("taco", 1.0, Color(0.85, 0.75, 0.65))
	var taco_e := PS1.mat("taco", 1.0, Color(0.6, 0.5, 0.42))
	var mad := PS1.mat("madeira", 0.5, Color(0.42, 0.3, 0.22))
	# --- pisos, tetos e o piso do andar de cima por cima
	c.caixa(Vector3(-8, -0.1, 0), Vector3(0, 0, 4.5), taco)
	c.caixa(Vector3(-13, -0.1, 0), Vector3(-8, 0, 4.5), taco_e)
	c.caixa(Vector3(-8, -0.1, -6), Vector3(0, 0, 0), taco)
	c.caixa(Vector3(-13.2, H, -0.2), Vector3(0.0, H + 0.1, 4.7), teto, false)
	c.caixa(Vector3(-13.2, H + 0.1, -0.2), Vector3(0.0, Y2, 4.7), PS1.mat("taco", 1.0))
	c.caixa(Vector3(-8.2, H, -6.2), Vector3(0.0, H + 0.1, -0.2), teto, false)
	c.caixa(Vector3(-8.4, H + 0.1, -6.4), Vector3(0.0, H + 0.25, -0.2), PS1.liso(Color(0.12, 0.08, 0.07)), false)
	# --- salao (x -8..0, z 0..4.5)
	c.parede_vao("x", 4.5, -8.0, -4.0, -6.6, -5.2, 1.0, 2.0, papel_s, reboco, -1)
	c.parede_vao("x", 4.5, -4.0, 0.0, -2.8, -1.4, 1.0, 2.0, papel_s, reboco, -1)
	_grade(c, "x", 4.5, -6.6, -5.2, 1.0, 2.0, 1.0)
	_grade(c, "x", 4.5, -2.8, -1.4, 1.0, 2.0, 1.0)
	c.parede_vao("x", 0.0, -8.0, 0.0, -4.6, -3.8, 0.0, 2.1, papel_s, verde, 1)
	c.parede_vao("z", X_DIV, 0.0, 4.5, 1.8, 2.7, 0.0, 2.1, papel_s, painel, 1)
	# --- biblioteca (x -13..-8)
	c.parede_vao("x", 4.5, -13.0, -8.0, -11.6, -9.4, 1.0, 2.0, painel, reboco, -1)
	_grade(c, "x", 4.5, -11.6, -9.4, 1.0, 2.0, 1.0)
	c.parede("x", 0.0, -13.0, -8.0, 0.0, H, painel, reboco, 1)
	c.parede("z", X_OESTE, 0.0, 4.5, 0.0, H, painel, reboco, 1)
	# --- hospedes (x -8..0, z -6..0)
	c.parede_vao("x", -6.0, -8.0, 0.0, -5.8, -3.6, 1.0, 2.0, verde, reboco, 1)
	_grade(c, "x", -6.0, -5.8, -3.6, 1.0, 2.0, -1.0)
	c.parede("z", X_DIV, -6.0, 0.0, 0.0, H, verde, reboco, 1)
	# a parede do quarto do Rafa e do banheiro, vista de dentro dos hospedes
	c.caixa(Vector3(-0.1, 0, -5.99), Vector3(-0.077, H, -0.01), verde, false)
	# rodape do salao
	var rod := PS1.mat("madeira", 0.5, Color(0.5, 0.4, 0.35))
	c.caixa(Vector3(-7.92, 0, 0.08), Vector3(-0.1, 0.1, 0.12), rod, false)
	c.caixa(Vector3(-7.92, 0, 4.38), Vector3(-0.1, 0.1, 4.42), rod, false)

	# ============ salao: sala de estar de gente rica de 1973 ============
	var tapete := PS1.liso(Color(0.33, 0.09, 0.09))
	c.caixa(Vector3(-6.6, 0.0, 0.9), Vector3(-1.6, 0.025, 3.6), tapete, false)
	c.caixa(Vector3(-6.4, 0.025, 1.1), Vector3(-1.8, 0.03, 3.4), PS1.liso(Color(0.5, 0.38, 0.2)), false)
	if c.objeto_ia("mesinha", 0.45, Vector3(-4.2, 0, 2.3), 90):
		c.colisor(Vector3(-4.2, 0.225, 2.3), Vector3(0.75, 0.45, 0.7))
	c.modelo("sofa_salao1", "res://modelos/sofa.glb", 0.85, Vector3(-4.6, 0, 4.0), 180)
	c.colisor(Vector3(-4.6, 0.4, 4.0), Vector3(2.0, 0.8, 0.9))
	c.modelo("sofa_salao2", "res://modelos/sofa.glb", 0.85, Vector3(-6.4, 0, 0.75), 0)
	c.colisor(Vector3(-6.4, 0.4, 0.75), Vector3(2.0, 0.8, 0.9))
	if c.objeto_ia("cadeira_balanco", 1.0, Vector3(-0.9, 0, 2.6), -90):
		c.colisor(Vector3(-0.9, 0.5, 2.6), Vector3(0.6, 1.0, 0.6))
	if c.objeto_ia("oratorio", 1.5, Vector3(-7.55, 0, 3.6), 90):
		c.colisor(Vector3(-7.55, 0.75, 3.6), Vector3(0.5, 1.5, 0.7))
	if c.objeto_ia("comoda", 0.9, Vector3(-0.5, 0, 3.9), -90):
		c.colisor(Vector3(-0.5, 0.45, 3.9), Vector3(0.6, 0.9, 0.7))
	if c.objeto_ia("abajur", 1.6, Vector3(-7.5, 0, 0.55), 45):
		c.colisor(Vector3(-7.5, 0.8, 0.55), Vector3(0.35, 1.6, 0.35))
	# relogio de pendulo no canto (ia3d). Ele faz tique-taque, e PARA quando a Coisa chega perto.
	if ResourceLoader.exists("res://modelos/relogio_pendulo.glb"):
		var rel_m := PS1.modelo("res://modelos/relogio_pendulo.glb", 1.95)
		rel_m.position = Vector3(-0.38, 0, 1.75)
		rel_m.rotation_degrees.y = 180
		c.add_child(rel_m)
		c.set_meta("relogio", rel_m)
	else:
		var rel := PS1.mat("madeira", 0.5, Color(0.32, 0.22, 0.15))
		c.caixa(Vector3(-0.55, 0, 1.55), Vector3(-0.15, 2.0, 1.95), rel, false)
	c.colisor(Vector3(-0.35, 1.0, 1.75), Vector3(0.45, 2.0, 0.45))
	# cadeira de rodas velha no quarto de hospedes (ela anda quando ninguem olha)
	if ResourceLoader.exists("res://modelos/cadeira_rodas.glb"):
		var cr := PS1.modelo("res://modelos/cadeira_rodas.glb", 1.0)
		cr.position = Vector3(-5.6, 0, -2.2)
		cr.rotation_degrees.y = 200
		c.add_child(cr)
		c.set_meta("cadeira_rodas", cr)
	# o vulto que a passagem da sala deixa ver no fim do salao (escondido; o diretor mostra)
	c.vulto_salao = c.modelo("vulto_salao", "res://modelos/criatura_boca.glb", 2.1, Vector3(-6.9, 0, 0.6), 90)
	c.vulto_salao.visible = false
	# lustre
	c.caixa(Vector3(-4.01, 2.2, 2.24), Vector3(-3.99, H, 2.26), PS1.liso(Color(0.1, 0.1, 0.1)), false)
	c.caixa(Vector3(-4.3, 2.05, 1.95), Vector3(-3.7, 2.2, 2.55), PS1.liso(Color(0.8, 0.7, 0.4)), false)
	for p in [Vector3(-4.3, 2.2, 1.95), Vector3(-3.7, 2.2, 1.95), Vector3(-4.3, 2.2, 2.55), Vector3(-3.7, 2.2, 2.55)]:
		c.caixa(p + Vector3(-0.03, 0, -0.03), p + Vector3(0.03, 0.16, 0.03), PS1.liso(Color(1.0, 0.9, 0.6), 2.0), false)
	# retratos de familia nas paredes: os olhos nao sao de 1973
	_quadro(c, Vector3(-6.2, 1.6, 0.09), Vector2(0.5, 0.65), 0, "foto1973", Color(0.7, 0.65, 0.58))
	_quadro(c, Vector3(-5.2, 1.6, 0.09), Vector2(0.5, 0.65), 0, "foto1973", Color(0.7, 0.65, 0.58))
	_quadro(c, Vector3(-1.9, 1.6, 0.09), Vector2(0.9, 0.6), 0, "foto1973", Color(0.62, 0.58, 0.52))
	_quadro(c, Vector3(-7.9, 1.6, 3.9), Vector2(0.55, 0.7), 90, "foto1973", Color(0.7, 0.65, 0.58))
	# o espelho grande do salao (a Coisa passa nele nas ultimas horas)
	_quadro(c, Vector3(-2.4, 1.5, 4.42), Vector2(0.8, 1.2), 180, "espelho", Color(0.8, 0.85, 0.9))

	# ============ biblioteca ============
	_estante(c, X_OESTE + 0.075, 0.35, 4.15, 1.0, 0.0, 2.3, true)
	_estante(c, 0.075, -12.85, -8.35, 1.0, 0.0, 2.3, false)
	_estante(c, 4.425, -12.9, -11.7, -1.0, 0.0, 2.3, false)
	c.caixa(Vector3(-10.7, 0.72, 0.5), Vector3(-9.2, 0.78, 1.2), mad)
	c.caixa(Vector3(-10.65, 0, 0.55), Vector3(-10.5, 0.72, 0.7), mad, false)
	c.caixa(Vector3(-9.4, 0, 0.55), Vector3(-9.25, 0.72, 0.7), mad, false)
	c.caixa(Vector3(-10.65, 0, 1.0), Vector3(-10.5, 0.72, 1.15), mad, false)
	c.caixa(Vector3(-9.4, 0, 1.0), Vector3(-9.25, 0.72, 1.15), mad, false)
	c.caixa(Vector3(-10.3, 0.78, 0.65), Vector3(-9.8, 0.80, 1.05), PS1.liso(Color(0.5, 0.15, 0.12)), false)
	c.caixa(Vector3(-10.2, 0, 1.3), Vector3(-9.8, 0.45, 1.7), mad, false)       # cadeira do escritorio
	c.caixa(Vector3(-10.2, 0.45, 1.65), Vector3(-9.8, 1.0, 1.7), mad, false)
	c.objeto_ia("abajur", 0.9, Vector3(-9.6, 0.8, 0.65), 0)
	c.modelo("sofa_biblioteca", "res://modelos/sofa.glb", 0.85, Vector3(-9.0, 0, 3.9), 180)
	c.colisor(Vector3(-9.0, 0.4, 3.9), Vector3(2.0, 0.8, 0.9))
	c.colisor(Vector3(-9.95, 0.4, 0.85), Vector3(1.6, 0.8, 0.8))
	# globo de mesa
	c.caixa(Vector3(-10.6, 0.8, 0.6), Vector3(-10.45, 0.95, 0.75), PS1.liso(Color(0.25, 0.4, 0.55)), false)

	# ============ quarto de hospedes ============
	if c.objeto_ia("cama_casal", 0.9, Vector3(-4.0, 0, -4.7), 0):
		c.colisor(Vector3(-4.0, 0.25, -4.7), Vector3(1.6, 0.5, 2.0))
	if c.objeto_ia("guarda_roupa", 1.9, Vector3(-7.55, 0, -2.0), 90):
		c.colisor(Vector3(-7.55, 0.95, -2.0), Vector3(0.6, 1.9, 1.2))
	if c.objeto_ia("comoda", 0.9, Vector3(-7.55, 0, -4.7), 90):
		c.colisor(Vector3(-7.55, 0.45, -4.7), Vector3(0.6, 0.9, 0.7))
	if c.objeto_ia("mesinha", 0.5, Vector3(-5.5, 0, -5.55), 0):
		c.colisor(Vector3(-5.5, 0.25, -5.55), Vector3(0.6, 0.5, 0.6))
	if c.objeto_ia("cadeira_balanco", 1.0, Vector3(-1.0, 0, -1.3), 60):
		c.colisor(Vector3(-1.0, 0.5, -1.3), Vector3(0.6, 1.0, 0.6))
	if c.objeto_ia("abajur", 1.5, Vector3(-2.4, 0, -5.6), 0):
		c.colisor(Vector3(-2.4, 0.75, -5.6), Vector3(0.35, 1.5, 0.35))
	c.caixa(Vector3(-6.2, 0.0, -4.2), Vector3(-1.8, 0.02, -1.2), PS1.liso(Color(0.22, 0.28, 0.25)), false)
	_quadro(c, Vector3(-7.9, 1.55, -4.0), Vector2(0.6, 0.45), 90, "foto1973", Color(0.65, 0.6, 0.55))


# ---------------------------------------------------------------- andar de cima

static func _cima(c: Node3D) -> void:
	var Y2: float = c.Y2
	var H2: float = c.H2
	var top := Y2 + H2
	var papel := PS1.mat("parede_sala", 1.2, Color(0.75, 0.68, 0.58))
	var papel_r := PS1.mat("parede_sala", 1.2, Color(0.72, 0.6, 0.68))
	var papel_a := PS1.mat("parede_sala", 1.2, Color(0.62, 0.72, 0.78))
	var reboco := PS1.mat("reboco", 1.5)
	var taco := PS1.mat("taco", 1.0, Color(0.7, 0.6, 0.5))
	var mad := PS1.mat("madeira", 0.5, Color(0.4, 0.29, 0.2))
	# passagem do corredor de cima para a ala (a parede x = 0 existente ganha um vao, ver casa.gd)
	# corredor: z 0..1.4, de x = -13 ate 0. Quartos: z 1.4..4.5.
	# paredes externas (fachada e fundos)
	c.parede_alta("x", 4.5, -13.0, 0.0, Y2, H2, papel_r, reboco, -1, [[-11.6, -9.4, 1.0, 2.1], [-5.8, -3.6, 1.0, 2.1]])
	c.parede_alta("x", 0.0, -13.0, 0.0, Y2, H2, papel, reboco, 1, [[-6.6, -5.2, 1.1, 2.0]])
	c.parede_alta("z", X_OESTE, 0.0, 4.5, Y2, H2, papel, reboco, 1, [[0.2, 1.2, 1.0, 2.1]])
	# corredor x quartos (z = 1.4): portas da suite (x -5.0..-4.1) e do quarto de crianca (x -10.5..-9.6)
	c.parede_alta("x", 1.4, -13.0, 0.0, Y2, H2, papel, papel_r, -1, [[-10.5, -9.6, 0.0, 2.1], [-5.0, -4.1, 0.0, 2.1]])
	# divisoria entre a suite e o quarto de crianca
	c.parede_alta("z", -7.5, 1.4, 4.5, Y2, H2, papel_r, papel_a, 1)
	# telhado
	c.caixa(Vector3(-13.2, top, -0.2), Vector3(0.0, top + 0.1, 4.7), PS1.mat("teto", 2.0), false)
	c.caixa(Vector3(-13.5, top + 0.1, -0.5), Vector3(0.2, top + 0.3, 5.0), PS1.liso(Color(0.12, 0.08, 0.07)), false)
	# grades das janelas de cima
	for j in [[-11.6, -9.4], [-5.8, -3.6]]:
		_grade(c, "x", 4.5, j[0], j[1], Y2 + 1.0, Y2 + 2.1, 1.0)
	# portas entreabertas (decoracao: ficam como estao)
	var p1: Node3D = c.porta_giratoria(Vector3(-5.0, Y2, 1.4), 0.0, 0.8, Color(0.7, 0.62, 0.55))
	p1.rotation_degrees.y = -95.0
	var p2: Node3D = c.porta_giratoria(Vector3(-10.5, Y2, 1.4), 0.0, 0.8, Color(0.82, 0.8, 0.7))
	p2.rotation_degrees.y = -70.0
	c.porta_suite = p1
	c.porta_infantil = p2
	# ---- corredor
	c.caixa(Vector3(-12.6, Y2, 0.2), Vector3(-0.4, Y2 + 0.02, 1.2), PS1.liso(Color(0.3, 0.1, 0.1)), false)   # tapete comprido
	if c.objeto_ia("oratorio", 1.5, Vector3(-12.55, Y2, 0.7), 90):
		c.colisor(Vector3(-12.55, Y2 + 0.75, 0.7), Vector3(0.5, 1.5, 0.7))
	_quadro(c, Vector3(-8.0, Y2 + 1.6, 0.09), Vector2(0.5, 0.65), 0, "foto1973", Color(0.65, 0.6, 0.55))
	_quadro(c, Vector3(-3.0, Y2 + 1.6, 0.09), Vector2(0.5, 0.65), 0, "foto1973", Color(0.65, 0.6, 0.55))
	if c.objeto_ia("comoda", 0.9, Vector3(-1.2, Y2, 1.05), 180):
		c.colisor(Vector3(-1.2, Y2 + 0.45, 1.05), Vector3(0.7, 0.9, 0.6))
	# relogio de parede do fim do corredor: o unico que anda
	# ---- suite (x -7.5..0, z 1.4..4.5)
	if c.objeto_ia("cama_casal", 0.9, Vector3(-3.7, Y2, 3.65), 180):
		c.colisor(Vector3(-3.7, Y2 + 0.25, 3.65), Vector3(1.6, 0.5, 2.0))
	if c.objeto_ia("guarda_roupa", 1.9, Vector3(-7.15, Y2, 3.0), 90):
		c.colisor(Vector3(-7.15, Y2 + 0.95, 3.0), Vector3(0.6, 1.9, 1.2))
	if c.objeto_ia("comoda", 0.9, Vector3(-1.2, Y2, 4.1), 180):
		c.colisor(Vector3(-1.2, Y2 + 0.45, 4.1), Vector3(0.7, 0.9, 0.6))
	if c.objeto_ia("cadeira_balanco", 1.0, Vector3(-6.4, Y2, 1.9), 135):
		c.colisor(Vector3(-6.4, Y2 + 0.5, 1.9), Vector3(0.6, 1.0, 0.6))
	if c.objeto_ia("abajur", 1.2, Vector3(-2.3, Y2, 4.2), 0):
		pass
	c.caixa(Vector3(-6.0, Y2, 2.2), Vector3(-1.4, Y2 + 0.02, 4.2), PS1.liso(Color(0.25, 0.2, 0.3)), false)
	# penteadeira com espelho
	c.caixa(Vector3(-6.9, Y2, 1.5), Vector3(-6.2, Y2 + 0.75, 1.9), mad)
	_quadro(c, Vector3(-6.55, Y2 + 1.4, 1.46), Vector2(0.55, 0.8), 0, "espelho", Color(0.8, 0.85, 0.9))
	# ---- quarto de crianca (x -13..-7.5)
	if c.objeto_ia("cama_solteiro", 0.75, Vector3(-12.2, Y2, 3.3), 90):
		c.colisor(Vector3(-12.2, Y2 + 0.3, 3.3), Vector3(1.9, 0.6, 1.0))
	if c.objeto_ia("cama_solteiro", 0.75, Vector3(-12.2, Y2, 2.2), 90):
		c.colisor(Vector3(-12.2, Y2 + 0.3, 2.2), Vector3(1.9, 0.6, 1.0))
	if c.objeto_ia("balde", 0.32, Vector3(-9.0, Y2, 4.0), 0):
		pass
	if c.objeto_ia("maquina_costura", 0.8, Vector3(-8.2, Y2, 3.6), -90):
		c.colisor(Vector3(-8.2, Y2 + 0.4, 3.6), Vector3(0.6, 0.8, 0.9))
	c.caixa(Vector3(-11.4, Y2, 1.7), Vector3(-9.6, Y2 + 0.02, 2.4), PS1.liso(Color(0.35, 0.3, 0.15)), false)
	# blocos de brinquedo no chao (alguem brincou aqui ha pouco)
	var cores := [Color(0.7, 0.15, 0.12), Color(0.15, 0.35, 0.7), Color(0.85, 0.7, 0.2)]
	for i in 6:
		var p := Vector3(-11.0 + (i % 3) * 0.35, Y2, 2.0 + int(i / 3) * 0.3)
		c.caixa(p, p + Vector3(0.22, 0.22, 0.22), PS1.liso(cores[i % 3]), false)


# ---------------------------------------------------------------- luzes

static func _luzes(c: Node3D) -> void:
	var Y2: float = c.Y2
	# a luz do salao (a que o jogador acende no Ato 3); apagada por padrao, luz_geral cuida dela
	c.luz_salao = c._omni(Vector3(-4.0, 2.2, 2.25), Color(1.0, 0.8, 0.5), 0.9, 7.5, false)
	# luar fraco para a ala nao ficar um breu quando a energia cai
	for p in [Vector3(-3.5, 1.9, 3.0), Vector3(-10.5, 1.9, 3.0), Vector3(-4.0, 1.9, -3.0),
			Vector3(-7.0, Y2 + 1.7, 0.8), Vector3(-3.5, Y2 + 1.7, 3.0), Vector3(-10.5, Y2 + 1.7, 3.0)]:
		c.luar.append(c._omni(p, Color(0.45, 0.55, 0.85), 0.0, 4.5, false))
