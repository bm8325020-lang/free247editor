extends Control
## Truco mineiro com o Rafa na mesa da cozinha (2 maos), e a terceira mao que o
## Rafa da sem querer para tres pessoas. Visto de cima, em 2D, por cima do jogo.
## Manilhas fixas: 4 de paus (zap), 7 de copas, as de espadas, 7 de ouros.

signal susto      # a carta da terceira mao virou sozinha (o main toca o som)

const RANKS := ["4", "5", "6", "7", "Q", "J", "K", "A", "2", "3"]
const NAIPES := ["paus", "copas", "espadas", "ouros"]
const CARTA := Vector2(40, 58)

var hud: CanvasLayer
var auto := false

var _mao: Array = []          # cartas do jogador [rank, naipe]
var _mao_rafa: Array = []
var _mesa_eu: Variant = null
var _mesa_rafa: Variant = null
var _pontos := [0, 0]         # voce, rafa
var _vale := 1
var _rodadas: Array = []      # 1 voce, 2 rafa, 0 empate
var _msg := ""
var _botoes: Array = []       # [rect, id, texto]
var _toque: Variant = null    # id do que foi tocado
var _terceira := false        # a mao fantasma esta na mesa
var _virada := false          # a carta da mao fantasma virou
var _escuro := 0.0
var _cartas_ativas := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_ajustar)
	_ajustar()


func _ajustar() -> void:
	position = Vector2.ZERO
	size = get_viewport().get_visible_rect().size
	queue_redraw()


func _input(e: InputEvent) -> void:
	var pos: Variant = null
	if e is InputEventScreenTouch and (e as InputEventScreenTouch).pressed:
		pos = (e as InputEventScreenTouch).position
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		pos = (e as InputEventMouseButton).position
	if pos == null:
		return
	for i in (_mao.size() if _cartas_ativas else 0):
		if _rect_mao(i).has_point(pos):
			_toque = i
			return
	for b in _botoes:
		if (b[0] as Rect2).has_point(pos):
			_toque = b[1]
			return


func forca(c: Array) -> int:
	var k := "%s %s" % c
	match k:
		"4 paus": return 14
		"7 copas": return 13
		"A espadas": return 12
		"7 ouros": return 11
	return RANKS.find(c[0])


func _baralho() -> Array:
	var b := []
	for r in RANKS:
		for n in NAIPES:
			b.append([r, n])
	b.shuffle()
	return b


func _esperar(s: float) -> void:
	await get_tree().create_timer(s, false).timeout


func _fala(texto: String, quem := "RAFA") -> void:
	await hud.fala(quem, texto)


## Espera o jogador escolher: uma carta (int) ou um botao (String).
func _escolha(botoes: Array, cartas := true) -> Variant:
	_botoes = botoes
	_cartas_ativas = cartas
	_toque = null
	queue_redraw()
	if auto:
		await _esperar(0.4)
		_toque = 0 if cartas else botoes[0][1]
	while _toque == null:
		await get_tree().process_frame
	var t: Variant = _toque
	_botoes = []
	_cartas_ativas = false
	queue_redraw()
	return t


func _botoes_jogada() -> Array:
	var tam := size
	var bs := []
	if _vale == 1:
		bs.append([Rect2(tam.x - 92, tam.y * 0.5 - 16, 82, 30), "truco", "TRUCO!"])
	return bs


## Uma partida: duas maos. Devolve [pontos voce, pontos rafa].
func jogar() -> Array:
	var comeca_eu := true
	for m in 2:
		await _jogar_mao(comeca_eu, m)
		comeca_eu = not comeca_eu
		await _esperar(1.0)
		if m == 0:
			if _pontos[0] > _pontos[1]:
				await _fala("Tá com sorte, hein. A próxima é minha.")
			else:
				await _fala("Eu te falei. Em truco ninguém me ganha.")
	return _pontos


func _jogar_mao(comeca_eu: bool, n: int) -> void:
	var b := _baralho()
	_mao = [b[0], b[2], b[4]]
	_mao_rafa = [b[1], b[3], b[5]]
	_vale = 1
	_rodadas = []
	_mesa_eu = null
	_mesa_rafa = null
	_msg = "MÃO %d  —  SUA VEZ" % (n + 1) if comeca_eu else "MÃO %d" % (n + 1)
	queue_redraw()
	var rafa_trucou := false
	var vez_eu := comeca_eu
	while true:
		_mesa_eu = null
		_mesa_rafa = null
		queue_redraw()
		for lado in 2:
			if vez_eu:
				_msg = "SUA VEZ: ESCOLHA UMA CARTA"
				var t: Variant = await _escolha(_botoes_jogada())
				if t is String and t == "truco":
					var fim := await _voce_truca()
					if fim:
						return
					_msg = "SUA VEZ: ESCOLHA UMA CARTA"
					t = await _escolha([])
				_mesa_eu = _mao[t]
				_mao.remove_at(t)
			else:
				await _esperar(0.7)
				# o Rafa pede truco quando tem manilha (uma vez por mao)
				if _vale == 1 and not rafa_trucou and _tem_manilha(_mao_rafa) and randf() < 0.75:
					rafa_trucou = true
					var corri := await _rafa_truca()
					if corri:
						return
				_mesa_rafa = _rafa_joga()
			vez_eu = not vez_eu
			queue_redraw()
		await _esperar(0.9)
		var fe := forca(_mesa_eu)
		var fr := forca(_mesa_rafa)
		var r := 0
		if fe > fr:
			r = 1
			_msg = "VOCÊ FEZ A RODADA"
		elif fr > fe:
			r = 2
			_msg = "O RAFA FEZ A RODADA"
		else:
			_msg = "EMPACHOU"
		_rodadas.append(r)
		# quem fez a rodada comeca a proxima
		if r != 0:
			vez_eu = r == 1
		queue_redraw()
		await _esperar(1.1)
		var ganhou := _vencedor()
		if ganhou != 0:
			_pontos[ganhou - 1] += _vale
			_msg = ("VOCÊ GANHOU A MÃO (+%d)" if ganhou == 1 else "O RAFA GANHOU A MÃO (+%d)") % _vale
			_mesa_eu = null
			_mesa_rafa = null
			queue_redraw()
			await _esperar(1.0)
			return


func _vencedor() -> int:
	var v := [0, 0]
	for r in _rodadas:
		if r > 0:
			v[r - 1] += 1
	if v[0] >= 2:
		return 1
	if v[1] >= 2:
		return 2
	if _rodadas.size() >= 2:
		# empate em uma: vale quem fez a primeira que nao empatou
		var nao_empate := _rodadas.filter(func(x: int) -> bool: return x != 0)
		if _rodadas[0] == 0 and nao_empate.size() > 0:
			return nao_empate[0]
		if _rodadas[0] != 0 and _rodadas[1] == 0:
			return _rodadas[0]
	if _rodadas.size() >= 3:
		var nao := _rodadas.filter(func(x: int) -> bool: return x != 0)
		return nao[0] if nao.size() > 0 else 2
	return 0


func _tem_manilha(m: Array) -> bool:
	for c in m:
		if forca(c) >= 11:
			return true
	return false


func _rafa_joga() -> Array:
	var ordem := _mao_rafa.duplicate()
	ordem.sort_custom(func(a: Array, b: Array) -> bool: return forca(a) < forca(b))
	var c: Array = ordem[ordem.size() - 1]
	if _mesa_eu != null:
		c = ordem[0]
		for o in ordem:
			if forca(o) > forca(_mesa_eu):
				c = o
				break
	_mao_rafa.erase(c)
	return c


## Devolve true se a mao acabou (o Rafa correu).
func _voce_truca() -> bool:
	_msg = "VOCÊ PEDIU TRUCO!"
	queue_redraw()
	await _fala("TRUCO, LADRÃO!", "VOCÊ")
	var soma := 0
	for c in _mao_rafa:
		soma += forca(c)
	if soma >= 15 or randf() < 0.35:
		await _fala("Desce! Bora, vale três.")
		_vale = 3
		return false
	await _fala("...Corro. Pode ficar com esse.")
	_pontos[0] += 1
	_msg = "O RAFA CORREU (+1)"
	_mesa_eu = null
	_mesa_rafa = null
	queue_redraw()
	await _esperar(1.0)
	return true


## Devolve true se voce correu.
func _rafa_truca() -> bool:
	_msg = "O RAFA PEDIU TRUCO!"
	queue_redraw()
	await _fala(["TRUCO! Seis, marreco!", "TRUCO! Bate na mesa e pede!", "TRUCO! Quero ver tu aceitar."].pick_random())
	var tam := size
	var t: Variant = await _escolha([
		[Rect2(tam.x - 92, tam.y * 0.5 - 36, 82, 30), "aceito", "ACEITO"],
		[Rect2(tam.x - 92, tam.y * 0.5 + 2, 82, 30), "corro", "CORRO"]], false)
	if t == "corro":
		_pontos[1] += 1
		_msg = "VOCÊ CORREU (+1 PRO RAFA)"
		_mesa_eu = null
		_mesa_rafa = null
		queue_redraw()
		await _fala("Arregão.")
		return true
	_vale = 3
	_msg = "VALE TRÊS"
	queue_redraw()
	return false


## A terceira mao: o Rafa embaralha e da carta para tres. A do lugar vazio vira sozinha.
func terceira_mao() -> void:
	_mao = []
	_mao_rafa = []
	_mesa_eu = null
	_mesa_rafa = null
	_vale = 1
	_rodadas = []
	_msg = ""
	queue_redraw()
	await _fala("Mais uma. Melhor de três.")
	await _esperar(0.6)
	var b := _baralho()
	b.erase(["4", "paus"])
	_terceira = true
	for i in 3:
		_mao.append(b[i * 3])
		_mao_rafa.append(b[i * 3 + 1])
		queue_redraw()
		await _esperar(0.35)
	await _esperar(1.2)
	await _fala("...")
	await _fala("Ué.")
	await _fala("Dei carta pra três.")
	await _fala("Para de olhar pra lá. Eu errei, só isso.", "RAFA")
	await _esperar(0.8)
	_virada = true
	susto.emit()
	queue_redraw()
	await _esperar(2.2)
	await _fala("Zap.", "")
	await _fala("...Recolhe isso. Perdi a vontade de jogar.")


# ---------------------------------------------------------------- desenho

func _rect_mao(i: int) -> Rect2:
	var n := _mao.size()
	var x0 := size.x * 0.5 - (n * (CARTA.x + 8) - 8) * 0.5
	return Rect2(Vector2(x0 + i * (CARTA.x + 8), size.y - CARTA.y - 62), CARTA)


func _draw() -> void:
	var tam := size
	# tampo da mesa de madeira, com tabuas e um pano de prato no meio
	draw_rect(Rect2(Vector2.ZERO, tam), Color(0.27, 0.17, 0.1))
	var y := 0.0
	var k := 0
	while y < tam.y:
		draw_rect(Rect2(0, y, tam.x, 44), Color(0.3, 0.19, 0.11) if k % 2 == 0 else Color(0.25, 0.16, 0.09))
		draw_line(Vector2(0, y), Vector2(tam.x, y), Color(0.12, 0.07, 0.04), 1.0)
		y += 44
		k += 1
	draw_rect(Rect2(tam.x * 0.3, tam.y * 0.26, tam.x * 0.4, tam.y * 0.34), Color(0.62, 0.58, 0.5, 0.5))
	# placar
	var fonte: Font = hud.fonte
	draw_string(fonte, Vector2(10, 18), "VOCÊ %d  x  %d RAFA" % _pontos, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.95, 0.8))
	draw_string(fonte, Vector2(10, 34), "VALE %d" % _vale, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.75, 0.4))
	for i in _rodadas.size():
		var cor: Color = [Color(0.6, 0.6, 0.6), Color(0.4, 0.9, 0.4), Color(0.9, 0.3, 0.25)][_rodadas[i]]
		draw_circle(Vector2(14 + i * 14, 46), 4, cor)
	# mao do Rafa (de costas), em cima
	for i in _mao_rafa.size():
		var x := tam.x * 0.5 - (_mao_rafa.size() * 30) * 0.5 + i * 30
		_costas(Rect2(Vector2(x, 8), CARTA * 0.8))
	draw_string(fonte, Vector2(tam.x * 0.5 - 100, 22), "RAFA", HORIZONTAL_ALIGNMENT_RIGHT, 60, 14, Color(0.9, 0.85, 0.75))
	# a mao do lugar vazio, a esquerda
	if _terceira:
		for i in 3:
			var r := Rect2(Vector2(14 + i * 12, tam.y * 0.38 + i * 5), CARTA * 0.8)
			if i == 2 and _virada:
				_frente(r, ["4", "paus"])
			else:
				_costas(r)
	# cartas jogadas
	if _mesa_rafa != null:
		_frente(Rect2(Vector2(tam.x * 0.5 - CARTA.x - 6, tam.y * 0.3), CARTA), _mesa_rafa)
	if _mesa_eu != null:
		_frente(Rect2(Vector2(tam.x * 0.5 + 6, tam.y * 0.3 + 8), CARTA), _mesa_eu)
	# sua mao
	for i in _mao.size():
		_frente(_rect_mao(i), _mao[i])
	# botoes
	for b in _botoes:
		var r: Rect2 = b[0]
		draw_rect(r, Color(0.25, 0.05, 0.04, 0.92))
		draw_rect(r, Color(0.95, 0.7, 0.3), false, 1.0)
		draw_string(fonte, r.position + Vector2(0, 21), b[2], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color(1, 0.9, 0.6))
	if _msg != "":
		draw_string(fonte, Vector2(0, tam.y * 0.26 - 5), _msg, HORIZONTAL_ALIGNMENT_CENTER, tam.x, 16, Color(1, 1, 0.9))
	if _escuro > 0:
		draw_rect(Rect2(Vector2.ZERO, tam), Color(0, 0, 0, _escuro))


func _costas(r: Rect2) -> void:
	draw_rect(r, Color(0.92, 0.9, 0.85))
	var d := r.grow(-3)
	draw_rect(d, Color(0.55, 0.12, 0.1))
	var x := d.position.x
	while x < d.end.x:
		draw_line(Vector2(x, d.position.y), Vector2(min(x + d.size.y * 0.5, d.end.x), d.end.y), Color(0.7, 0.25, 0.2), 1.0)
		x += 5
	draw_rect(r, Color(0.1, 0.05, 0.03), false, 1.0)


func _frente(r: Rect2, c: Array) -> void:
	draw_rect(r, Color(0.95, 0.93, 0.87))
	draw_rect(r, Color(0.15, 0.1, 0.05), false, 1.0)
	var vermelho: bool = c[1] == "copas" or c[1] == "ouros"
	var cor := Color(0.75, 0.08, 0.08) if vermelho else Color(0.08, 0.08, 0.1)
	var fonte: Font = hud.fonte
	draw_string(fonte, r.position + Vector2(3, 15), c[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, cor)
	_naipe(r.position + Vector2(r.size.x - 8, 9), 5.0, c[1], cor)
	_naipe(r.get_center() + Vector2(0, 4), r.size.x * 0.3, c[1], cor)
	if forca(c) >= 11:
		draw_rect(r.grow(-2), Color(0.85, 0.65, 0.15), false, 1.0)


func _naipe(p: Vector2, s: float, n: String, cor: Color) -> void:
	match n:
		"copas":
			draw_circle(p + Vector2(-s * 0.32, -s * 0.2), s * 0.38, cor)
			draw_circle(p + Vector2(s * 0.32, -s * 0.2), s * 0.38, cor)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.7, -s * 0.05), p + Vector2(s * 0.7, -s * 0.05), p + Vector2(0, s * 0.75)]), cor)
		"ouros":
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 0.8), p + Vector2(s * 0.55, 0), p + Vector2(0, s * 0.8), p + Vector2(-s * 0.55, 0)]), cor)
		"espadas":
			draw_circle(p + Vector2(-s * 0.32, s * 0.15), s * 0.38, cor)
			draw_circle(p + Vector2(s * 0.32, s * 0.15), s * 0.38, cor)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.7, s * 0.05), p + Vector2(s * 0.7, s * 0.05), p + Vector2(0, -s * 0.8)]), cor)
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, s * 0.2), p + Vector2(s * 0.25, s * 0.8), p + Vector2(-s * 0.25, s * 0.8)]), cor)
		"paus":
			draw_circle(p + Vector2(0, -s * 0.38), s * 0.32, cor)
			draw_circle(p + Vector2(-s * 0.36, s * 0.12), s * 0.32, cor)
			draw_circle(p + Vector2(s * 0.36, s * 0.12), s * 0.32, cor)
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, 0), p + Vector2(s * 0.25, s * 0.8), p + Vector2(-s * 0.25, s * 0.8)]), cor)
