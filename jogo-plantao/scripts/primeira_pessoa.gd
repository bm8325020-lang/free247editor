extends Node2D
## Cena em primeira pessoa: o Davi olha para cima, do patio, para a janela do 2o andar.
## fase 1: a mao na janela | fase 2: a mao escorrega e o rosto aparece | fase 3: o susto

var fase := 0
var t := 0.0
var tf := 0.0  # tempo dentro da fase atual

const PIVO := Vector2(186, 92)
const ROSTO := [
	"....pppppppppppp....",
	"..pppppppppppppppp..",
	".pppppppppppppppppp.",
	".ppkkkkppppppkkkkpp.",
	"pppkkwkkppppkkwkkppp",
	"pppkkkkkppppkkkkkppp",
	"ppppkkkppppppkkkpppp",
	"pppppppppddppppppppp",
	"pppppppppddppppppppp",
	"pppppkkkkkkkkkkppppp",
	"ppppkkkkkkkkkkkkpppp",
	"ppppkkkkrrrrkkkkpppp",
	"ppppkkkkkkkkkkkkpppp",
	".ppppkkkkkkkkkkpppp.",
	"..pppppkkkkkkppppp..",
	"....pppppppppppp....",
]
const COR_ROSTO := {"p": Color("cdc5b4"), "k": Color("050505"), "w": Color("ffffff"),
	"r": Color("4a0808"), "d": Color("9c937f")}


func iniciar() -> void:
	fase = 1
	t = 0.0
	tf = 0.0
	visible = true


func mudar_fase(f: int) -> void:
	fase = f
	tf = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	tf += delta
	if fase < 3:
		# aproximacao lenta, como se o Davi apertasse os olhos para enxergar
		var z: float = 1.0 + min(t, 4.5) * 0.055
		scale = Vector2(z, z)
		position = PIVO - PIVO * z
	else:
		scale = Vector2.ONE
		position = Vector2(randf_range(-3, 3), randf_range(-3, 3)) * max(0.0, 1.0 - tf)
	queue_redraw()


func r(x: float, y: float, w: float, h: float, c) -> void:
	draw_rect(Rect2(x, y, w, h), c if c is Color else Color(c))


func borda_e(y: float) -> float:
	return lerp(-40.0, 56.0, 1.0 - y / 180.0)


func borda_d(y: float) -> float:
	return lerp(360.0, 268.0, 1.0 - y / 180.0)


func quad(y0: float, y1: float, u0: float, u1: float, cor: Color) -> void:
	var p := PackedVector2Array([
		Vector2(lerp(borda_e(y0), borda_d(y0), u0), y0),
		Vector2(lerp(borda_e(y0), borda_d(y0), u1), y0),
		Vector2(lerp(borda_e(y1), borda_d(y1), u1), y1),
		Vector2(lerp(borda_e(y1), borda_d(y1), u0), y1),
	])
	draw_colored_polygon(p, cor)


func _draw() -> void:
	if fase >= 3:
		_susto()
		return
	r(-40, -40, 400, 260, "#04050a")
	# fachada em perspectiva (olhando para cima)
	quad(0, 180, 0.0, 1.0, Color("5e5849"))
	quad(128, 180, 0.0, 1.0, Color("22382f"))
	quad(126, 128, 0.0, 1.0, Color("17261f"))
	# janelas: 2 andares x 4 colunas
	var linhas := [[14.0, 52.0], [70.0, 112.0]]
	var cols := [0.08, 0.32, 0.56, 0.80]
	for li in linhas.size():
		for ci in cols.size():
			var y0: float = linhas[li][0]
			var y1: float = linhas[li][1]
			var u0: float = cols[ci]
			quad(y0 - 2, y1 + 2, u0 - 0.01, u0 + 0.15, Color("34322b"))
			quad(y0, y1, u0, u0 + 0.14, Color("0a0e18"))
			for b in 4:
				var ub := u0 + 0.028 + b * 0.028
				quad(y0, y1, ub, ub + 0.004, Color("26262a"))
	# luz alaranjada da rua vindo de baixo
	draw_polygon(PackedVector2Array([Vector2(-40, 180), Vector2(360, 180), Vector2(268, 0), Vector2(56, 0)]),
		PackedColorArray([Color(1, 0.55, 0.2, 0.22), Color(1, 0.55, 0.2, 0.22), Color(1, 0.55, 0.2, 0.0), Color(1, 0.55, 0.2, 0.0)]))
	_mao()
	# beiral da cobertura do patio e bandeirinhas, em silhueta
	r(-40, 162, 400, 30, "#030304")
	draw_colored_polygon(PackedVector2Array([Vector2(-40, 162), Vector2(360, 150), Vector2(360, 156), Vector2(-40, 168)]), Color("030304"))
	for k in 22:
		var x := -20.0 + k * 17.0
		var y := 150.0 + sin(k * 0.7) * 2.0 + (360.0 - x) * 0.02
		draw_colored_polygon(PackedVector2Array([Vector2(x - 5, y), Vector2(x + 5, y), Vector2(x, y + 9)]), Color("070708"))


func _mao() -> void:
	# janela alvo: 2o andar, terceira coluna
	var cx := 186.0
	var cy := 88.0
	var desce := 0.0
	if fase == 2:
		desce = min(tf * 6.0, 7.0)
		# rosto escuro atras do vidro, com dois pontos de olho
		draw_circle(Vector2(cx + 3, cy - 4), 7.0, Color("15130f"))
		if tf > 0.5:
			r(cx, cy - 6, 1, 1, "#e8e8e8")
			r(cx + 5, cy - 6, 1, 1, "#e8e8e8")
		# marca embacada que a mao deixa no vidro
		for i in int(desce):
			r(cx - 3, cy - 2 + i, 7, 1, Color(0.75, 0.75, 0.7, 0.18))
	var y := cy + desce
	var pele := Color("d8cfbd")
	var sombra := Color("8f8676")
	r(cx - 4, y, 9, 8, pele)
	r(cx - 4, y + 7, 9, 1, sombra)
	for i in 4:
		var alt := 6 if i in [1, 2] else 5
		r(cx - 4 + i * 2 + (1 if i > 0 else 0), y - alt, 2, alt, pele)
	r(cx + 5, y + 1, 2, 4, pele)


func _susto() -> void:
	r(-10, -10, 340, 200, "#000000")
	var esc := 9.0
	var ox := 160.0 - 10 * esc
	var oy := 90.0 - 8 * esc + sin(tf * 40.0) * 2.0
	for y in ROSTO.size():
		var linha: String = ROSTO[y]
		for x in linha.length():
			var c := linha[x]
			if COR_ROSTO.has(c):
				draw_rect(Rect2(ox + x * esc, oy + y * esc, esc, esc), COR_ROSTO[c])
	var pisca := 0.35 if int(tf * 14.0) % 2 == 0 else 0.1
	r(-10, -10, 340, 200, Color(0.55, 0.0, 0.0, pisca))
