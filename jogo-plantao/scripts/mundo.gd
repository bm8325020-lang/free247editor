extends Node2D
## Cenario fixo do terreo da escola, desenhado em pixel art.
## Mapa (eixo x): rua 0-76 | guarita 76-252 | passagem 252-300 | patio 300-900 | cantina 900-1180


func r(x: float, y: float, w: float, h: float, c) -> void:
	draw_rect(Rect2(x, y, w, h), c if c is Color else Color(c))


func _draw() -> void:
	r(0, 0, 1180, 180, "#090c16")
	_rua()
	_guarita()
	_passagem()
	_patio()
	_cantina()
	_textura()


func _rua() -> void:
	# predios ao fundo, com algumas janelas acesas
	r(0, 64, 22, 86, "#111626")
	r(20, 80, 30, 70, "#0e1321")
	r(46, 70, 14, 80, "#121828")
	for p in [Vector2(5, 72), Vector2(13, 90), Vector2(27, 86), Vector2(35, 100), Vector2(50, 78)]:
		r(p.x, p.y, 2, 2, "#8a7a3e")
	# poste de luz
	r(22, 40, 2, 110, "#26262b")
	r(22, 40, 10, 2, "#26262b")
	r(28, 42, 6, 2, "#ffd9a0")
	# pilares do portao (o portao em si e desenhado no dinamico)
	r(50, 84, 6, 66, "#6a3b2b")
	r(70, 84, 6, 66, "#6a3b2b")
	r(49, 82, 8, 3, "#7d4836")
	r(69, 82, 8, 3, "#7d4836")
	# calcada
	r(0, 150, 76, 30, "#2a2a2e")
	r(0, 150, 76, 2, "#3a3a3f")
	for x in range(0, 76, 12):
		r(x, 152, 1, 28, "#232327")


func _guarita() -> void:
	r(76, 24, 176, 8, "#25221e")
	r(76, 32, 176, 76, "#bdb398")
	r(76, 106, 176, 2, "#2b4a3f")
	r(76, 108, 176, 42, "#3c6555")
	# janela com grade
	r(94, 50, 48, 36, "#5a5a54")
	r(96, 52, 44, 32, "#101928")
	for x in range(99, 140, 6):
		r(x, 52, 1, 32, "#3c3c3c")
	r(97, 53, 1, 6, "#2a3a55")
	# calendario
	r(214, 54, 18, 22, "#d6d2c6")
	r(214, 54, 18, 5, "#9e2a2a")
	for yy in range(62, 74, 3):
		for xx in range(216, 230, 3):
			r(xx, yy, 1, 1, "#6a6a6a")
	# relogio de ponto
	r(192, 88, 18, 26, "#a99d82")
	r(192, 88, 18, 1, "#c6bba0")
	draw_circle(Vector2(201, 96), 5, Color("#e8e2d0"))
	r(201, 92, 1, 4, "#222222")
	r(201, 96, 3, 1, "#222222")
	r(195, 106, 12, 2, "#1d1d1d")
	# mesa, monitor e garrafa termica
	r(104, 126, 64, 4, "#6b4a2e")
	r(106, 130, 4, 20, "#4b3420")
	r(162, 130, 4, 20, "#4b3420")
	r(138, 130, 22, 9, "#5a3e26")
	r(147, 133, 4, 1, "#a08060")
	r(114, 104, 28, 22, "#9b978a")
	r(114, 104, 28, 1, "#b9b5a6")
	r(124, 124, 8, 2, "#7d796e")
	r(150, 113, 6, 13, "#8a2a22")
	r(150, 111, 6, 2, "#202020")
	# cadeira
	r(170, 134, 14, 3, "#2f3640")
	r(181, 118, 3, 16, "#2f3640")
	r(172, 137, 2, 13, "#23282f")
	r(180, 137, 2, 13, "#23282f")
	# batente da porta
	r(244, 32, 8, 118, "#3a2a1c")
	r(76, 150, 176, 30, "#3d3935")


func _passagem() -> void:
	r(252, 24, 48, 84, "#b4ab90")
	r(252, 106, 48, 2, "#2b4a3f")
	r(252, 108, 48, 42, "#37594c")
	# placa da escola
	r(256, 42, 40, 20, "#2b4a3f")
	r(257, 43, 38, 18, "#e6e1d3")
	for i in 3:
		r(260, 47 + i * 4, 32 - i * 6, 1, "#2b4a3f")
	r(252, 150, 48, 30, "#36383a")


func _patio() -> void:
	# fachada ao fundo
	r(300, 18, 600, 90, "#a69d86")
	r(300, 106, 600, 2, "#2b4a3f")
	r(300, 108, 600, 42, "#355749")
	for wx in range(316, 890, 64):
		for wy in [28, 62]:
			r(wx, wy, 30, 22, "#4b4943")
			r(wx + 1, wy + 1, 28, 20, "#0d121e")
			for bx in range(wx + 4, wx + 29, 5):
				r(bx, wy + 1, 1, 20, "#2e2e30")
	# portas de ferro do terreo
	for dx in [386, 626]:
		r(dx, 112, 24, 38, "#262b29")
		for yy in range(115, 150, 4):
			r(dx + 1, yy, 22, 1, "#323836")
	# cartaz da dengue
	r(700, 88, 22, 16, "#e4d34a")
	r(702, 90, 18, 3, "#1c1c1c")
	r(708, 96, 6, 4, "#1c1c1c")
	r(706, 95, 2, 1, "#1c1c1c")
	r(714, 95, 2, 1, "#1c1c1c")
	# pilares
	for px in [300, 420, 540, 660, 780, 900]:
		r(px - 4, 18, 8, 132, "#8a8473")
		r(px + 2, 18, 2, 132, "#6d6859")
	# cobertura de zinco
	r(296, 8, 608, 10, "#2b2d32")
	for x in range(296, 904, 4):
		r(x, 9, 1, 8, "#383b42")
	r(296, 18, 608, 2, "#1d1e22")
	# quadro de energia
	r(411, 98, 18, 22, "#8e9295")
	r(411, 98, 18, 1, "#b0b4b7")
	r(420, 99, 1, 20, "#6c7073")
	r(414, 102, 4, 4, "#e2c33a")
	r(415, 103, 2, 2, "#1c1c1c")
	# bebedouro
	r(494, 126, 20, 3, "#c8ccce")
	r(496, 129, 16, 21, "#a3a7aa")
	r(503, 124, 2, 2, "#c8ccce")
	# trave sem rede
	r(856, 108, 3, 42, "#e6e6de")
	r(887, 108, 3, 42, "#e6e6de")
	r(856, 108, 34, 3, "#e6e6de")
	# piso da quadra
	r(296, 150, 608, 30, "#2e3832")
	r(296, 156, 608, 1, "#bdb48e")
	r(296, 171, 608, 1, "#3c4740")


func _cantina() -> void:
	r(898, 24, 10, 126, "#3a2a1c")
	r(908, 16, 264, 8, "#29271f")
	r(908, 24, 264, 40, "#c2b99e")
	r(908, 64, 264, 86, "#d4d4c8")
	for x in range(908, 1172, 8):
		r(x, 64, 1, 86, "#b1b1a5")
	for y in range(64, 150, 8):
		r(908, y, 264, 1, "#b1b1a5")
	# balcao de inox
	r(928, 122, 174, 3, "#b6babd")
	r(930, 125, 170, 25, "#7e8286")
	for x in range(930, 1100, 34):
		r(x, 125, 1, 25, "#63676b")
	# panelas
	r(940, 108, 20, 14, "#9da2a5")
	r(938, 106, 24, 2, "#b9bdc0")
	r(947, 104, 6, 2, "#6c7073")
	r(964, 112, 14, 10, "#8d9295")
	r(962, 110, 18, 2, "#aab0b3")
	# micro-ondas (a janela acesa e desenhada no dinamico)
	r(1018, 108, 30, 14, "#dadad4")
	r(1021, 110, 18, 10, "#181818")
	r(1041, 110, 5, 10, "#b8b8b2")
	r(1042, 112, 3, 1, "#4a4a4a")
	r(1042, 115, 3, 1, "#4a4a4a")
	# cardapio da merenda
	r(1058, 62, 26, 32, "#eceae2")
	r(1058, 62, 26, 6, "#3c6555")
	for i in 5:
		r(1061, 72 + i * 4, 20 - (i % 2) * 6, 1, "#555555")
	# pia e torneira
	r(1116, 121, 40, 3, "#b6babd")
	r(1118, 124, 36, 26, "#7e8286")
	r(1135, 124, 1, 26, "#63676b")
	r(1134, 100, 2, 14, "#9da2a5")
	r(1134, 100, 8, 2, "#9da2a5")
	r(1140, 102, 2, 2, "#9da2a5")
	# parede do fundo e piso
	r(1172, 16, 8, 164, "#121212")
	r(908, 150, 264, 30, "#5a5954")
	for x in range(908, 1172, 16):
		r(x, 150, 1, 30, "#4c4b47")


func _textura() -> void:
	# sujeira e granulado nas paredes e no chao, sempre igual (semente fixa)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1998
	for i in 3200:
		var x := rng.randi_range(76, 1171)
		var y := rng.randi_range(24, 179)
		draw_rect(Rect2(x, y, 1, 1), Color(0, 0, 0, rng.randf_range(0.05, 0.16)))
	for i in 500:
		var x := rng.randi_range(76, 1171)
		var y := rng.randi_range(150, 179)
		draw_rect(Rect2(x, y, 1, 1), Color(1, 1, 1, 0.05))
	# manchas de umidade
	for c in [Vector2(132, 40), Vector2(470, 30), Vector2(745, 70), Vector2(990, 30)]:
		for i in 40:
			var p: Vector2 = c + Vector2(rng.randf_range(-10, 10), rng.randf_range(0, 18))
			draw_rect(Rect2(p.x, p.y, 1, 1), Color(0.2, 0.18, 0.1, 0.18))
