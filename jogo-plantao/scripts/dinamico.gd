extends Node2D
## Partes do cenario que mudam durante o jogo: portao, lampadas, monitor,
## micro-ondas, agua da torneira, bandeirinhas e a crianca.

var m  # referencia ao main.gd
var t := 0.0
var tex_crianca: ImageTexture

const PALETA_CRIANCA := {
	"h": Color("17120f"), "s": Color("b9875f"), "W": Color("d6d6cc"),
	"n": Color("27325a"), "k": Color("101010"),
}
const CRIANCA := [
	"..hhhh..",
	".hhhhhh.",
	".hsssshh",
	".hssssh.",
	"..ssss..",
	"...ss...",
	".WWWWWW.",
	"WWWWWWWW",
	"sWWWWWWs",
	"sWWWWWWs",
	".nnnnnn.",
	".nnnnnn.",
	"..ss.ss.",
	"..ss.ss.",
	"..kk.kk.",
]
const CORES_BANDEIRA := ["#c23b32", "#e3bd3f", "#3a74c9", "#3f9a5a", "#d8d2c2"]


func _ready() -> void:
	tex_crianca = preload("res://scripts/pixel.gd").textura(CRIANCA, PALETA_CRIANCA)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func r(x: float, y: float, w: float, h: float, c) -> void:
	draw_rect(Rect2(x, y, w, h), c if c is Color else Color(c))


func _draw() -> void:
	if m == null:
		return
	_portao()
	_monitor()
	_lampadas()
	_bandeirinhas()
	_micro_e_agua()
	if m.crianca_visivel:
		draw_texture(tex_crianca, Vector2(826, 135))


func _portao() -> void:
	if m.portao_aberto:
		for x in [56, 58]:
			r(x, 88, 1, 62, "#2c2c2f")
		r(56, 92, 3, 2, "#2c2c2f")
	else:
		for x in range(56, 70, 3):
			r(x, 88, 1, 62, "#2c2c2f")
		r(56, 92, 14, 2, "#2c2c2f")
		r(56, 120, 14, 2, "#2c2c2f")
		r(62, 104, 3, 4, "#6d6a52")


func _monitor() -> void:
	# camera de seguranca em preto e branco, com chiado
	var base := 0.16 + 0.04 * sin(t * 13.0)
	r(118, 107, 20, 15, Color(base, base + 0.03, base, 1))
	r(118, 107 + int(t * 20.0) % 15, 20, 1, Color(0.35, 0.4, 0.35))
	r(127, 107, 1, 15, "#0c120e")
	r(118, 114, 20, 1, "#0c120e")
	r(121, 110, 2, 3, Color(0.4, 0.45, 0.4))
	if m.vulto_monitor:
		r(131, 116, 1, 4, "#050505")
		r(130, 115, 3, 1, "#050505")


func _lampadas() -> void:
	# guarita e cantina
	r(160, 32, 22, 2, "#4a4a4a")
	r(161, 34, 20, 1, "#f4f6ff" if m.luzes["guarita"].energy > 0.5 else "#5a5a5a")
	r(1028, 24, 26, 2, "#4a4a4a")
	r(1029, 26, 24, 1, "#f4f6ff" if m.luzes["cantina"].energy > 0.5 else "#5a5a5a")
	# patio
	for i in m.LAMP_X.size():
		var x: float = m.LAMP_X[i]
		r(x, 20, 1, 9, "#1e1e1e")
		r(x - 6, 29, 13, 2, "#4f4f4f")
		var acesa: bool = m.luz_lamp[i].energy > 0.3
		r(x - 5, 31, 11, 1, "#fff3d2" if acesa else "#3a3a3a")


func _bandeirinhas() -> void:
	var pilares := [300.0, 420.0, 540.0, 660.0, 780.0, 900.0]
	for i in pilares.size() - 1:
		var a: float = pilares[i] + 4
		var b: float = pilares[i + 1] - 4
		var n := 12
		for k in n:
			var u := (k + 0.5) / n
			var x := a + (b - a) * u
			var sag := sin(u * PI) * 9.0
			var y := 36.0 + sag + sin(t * 1.3 + x * 0.05) * 0.8
			var cor := Color(CORES_BANDEIRA[(k + i) % CORES_BANDEIRA.size()])
			draw_colored_polygon(PackedVector2Array([
				Vector2(x - 3, y), Vector2(x + 3, y), Vector2(x + sin(t * 2.0 + k) * 0.7, y + 5)
			]), cor)
		for k in 24:
			var u := k / 23.0
			var x := a + (b - a) * u
			r(x, 36.0 + sin(u * PI) * 9.0 + sin(t * 1.3 + x * 0.05) * 0.8, 1, 1, "#1a1a1a")


func _micro_e_agua() -> void:
	if m.micro_ligado:
		var pulso := 0.85 + 0.15 * sin(t * 9.0)
		r(1021, 110, 18, 10, Color(0.82 * pulso, 0.6 * pulso, 0.22 * pulso))
		var px := 1030 + int(round(sin(t * 3.0) * 5.0))
		r(px - 2, 117, 5, 2, "#6b4a2a")
	if m.torneira_aberta:
		for y in range(104, 121):
			var brilho := 0.55 + 0.45 * sin(t * 30.0 + y * 1.7)
			r(1140, y, 1, 1, Color(0.6, 0.75, 0.85, brilho))
		r(1139, 119 + int(t * 40.0) % 2, 3, 1, Color(0.7, 0.85, 0.95, 0.7))
