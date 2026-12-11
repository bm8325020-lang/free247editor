extends CanvasLayer
## Interface: controles de toque, mira, botao de usar, objetivo com marcador,
## legendas com nome de quem fala, cartoes de capitulo, fade e flash do susto.

signal toque_tela   # qualquer toque (para "toque para continuar")

const SENS_OLHAR := 0.0085

var jogador: Node = null
var alvo: Variant = null          # Vector3 do objetivo atual, ou null
var controles_visiveis := true

var fonte: FontFile
var _tela: Control
var _obj: Label
var _leg_caixa: PanelContainer
var _leg_nome: Label
var _leg_texto: Label
var _cartao: Label
var _cartao_sub: Label
var _fade: ColorRect
var _filtro: ColorRect
var _filtro_mat: ShaderMaterial
var _aviso: Control
var _blip: AudioStreamPlayer

# toques
var _joy_id := -1
var _joy_origem := Vector2.ZERO
var _joy_pos := Vector2.ZERO
var _olhar_id := -1
var _olhar_ult := Vector2.ZERO
var _btn_rect := Rect2()
var _t := 0.0


func _ready() -> void:
	layer = 10
	fonte = load("res://fonts/VT323-Regular.ttf")
	fonte.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	fonte.hinting = TextServer.HINTING_NONE
	fonte.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED

	# filtro de tela PS1 (fica embaixo da interface)
	var cl := CanvasLayer.new()
	cl.layer = 5
	add_child(cl)
	_filtro = ColorRect.new()
	_filtro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_filtro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_filtro_mat = ShaderMaterial.new()
	_filtro_mat.shader = load("res://shaders/tela.gdshader")
	_filtro.material = _filtro_mat
	cl.add_child(_filtro)

	_tela = Control.new()
	_tela.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tela.draw.connect(_desenhar)
	add_child(_tela)

	_obj = _label(13, Color(0.95, 0.9, 0.7))
	_obj.position = Vector2(8, 6)
	_obj.add_theme_color_override("font_outline_color", Color.BLACK)
	_obj.add_theme_constant_override("outline_size", 3)
	add_child(_obj)

	# legenda
	_leg_caixa = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.72)
	sb.border_color = Color(0.5, 0.45, 0.38, 0.9)
	sb.set_border_width_all(1)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 4
	_leg_caixa.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	_leg_caixa.add_child(vb)
	_leg_nome = _label(14, Color(1.0, 0.82, 0.35))
	_leg_texto = _label(14, Color(0.95, 0.95, 0.92))
	_leg_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_leg_texto.custom_minimum_size.x = 300
	vb.add_child(_leg_nome)
	vb.add_child(_leg_texto)
	_leg_caixa.visible = false

	_cartao = _label(30, Color(0.9, 0.85, 0.75))
	_cartao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cartao.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cartao.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cartao.offset_bottom = -20
	_cartao_sub = _label(16, Color(0.7, 0.65, 0.6))
	_cartao_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cartao_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cartao_sub.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cartao_sub.offset_top = 36

	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	add_child(_leg_caixa)
	add_child(_cartao)
	add_child(_cartao_sub)
	_cartao.modulate.a = 0
	_cartao_sub.modulate.a = 0

	_blip = AudioStreamPlayer.new()
	_blip.stream = load("res://sons/blip.wav")
	_blip.volume_db = -14
	_blip.bus = "Sfx"
	add_child(_blip)


func _label(tam: int, cor: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", fonte)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ---------------------------------------------------------------- textos

func objetivo(texto: String, pos: Variant = null) -> void:
	_obj.text = ("> " + texto) if texto != "" else ""
	alvo = pos


## Mostra uma fala com efeito de maquina de escrever e espera um tempo de leitura.
func fala(nome: String, texto: String, extra: float = 0.0) -> void:
	var tam := get_viewport().get_visible_rect().size
	_leg_nome.text = nome
	_leg_nome.visible = nome != ""
	_leg_texto.text = texto
	_leg_texto.visible_characters = 0
	_leg_caixa.visible = true
	_leg_caixa.reset_size()
	await get_tree().process_frame
	_leg_caixa.position = Vector2((tam.x - _leg_caixa.size.x) / 2.0, tam.y - _leg_caixa.size.y - 10)
	var n := texto.length()
	for i in n:
		_leg_texto.visible_characters = i + 1
		if i % 3 == 0 and texto[i] != " ":
			_blip.pitch_scale = randf_range(0.9, 1.1) * (0.8 if nome == "RAFA" else 1.0)
			_blip.play()
		await get_tree().create_timer(0.028).timeout
	await get_tree().create_timer(1.1 + n * 0.035 + extra).timeout
	_leg_caixa.visible = false


func legenda_fixa(nome: String, texto: String) -> void:
	_leg_nome.text = nome
	_leg_nome.visible = nome != ""
	_leg_texto.text = texto
	_leg_texto.visible_characters = -1
	_leg_caixa.visible = true
	_leg_caixa.reset_size()
	await get_tree().process_frame
	var tam := get_viewport().get_visible_rect().size
	_leg_caixa.position = Vector2((tam.x - _leg_caixa.size.x) / 2.0, tam.y - _leg_caixa.size.y - 10)


func esconder_legenda() -> void:
	_leg_caixa.visible = false


func cartao(titulo: String, sub: String, dur: float = 3.0) -> void:
	_cartao.text = titulo
	_cartao_sub.text = sub
	var tw := create_tween()
	tw.tween_property(_cartao, "modulate:a", 1.0, 1.0)
	tw.parallel().tween_property(_cartao_sub, "modulate:a", 1.0, 1.4)
	tw.tween_interval(dur)
	tw.tween_property(_cartao, "modulate:a", 0.0, 1.0)
	tw.parallel().tween_property(_cartao_sub, "modulate:a", 0.0, 1.0)
	await tw.finished


func fade(alpha: float, tempo: float = 1.0) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, tempo)
	await tw.finished


func preto(a: float) -> void:
	_fade.color.a = a


func flash_vermelho() -> void:
	_filtro_mat.set_shader_parameter("vermelho", 1.0)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _filtro_mat.set_shader_parameter("vermelho", v), 1.0, 0.0, 0.9)


## Tela de texto centralizado que espera um toque (aviso inicial, titulo).
func tela_texto(linhas: Array, tamanhos: Array, cores: Array, rodape: String = "TOQUE PARA CONTINUAR") -> void:
	_aviso = VBoxContainer.new()
	_aviso.set_anchors_preset(Control.PRESET_FULL_RECT)
	(_aviso as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	_aviso.add_theme_constant_override("separation", 6)
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_aviso)
	for i in linhas.size():
		var l := _label(tamanhos[i], cores[i])
		l.text = linhas[i]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 400
		l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_aviso.add_child(l)
	var r := _label(13, Color(0.6, 0.6, 0.6))
	r.text = rodape
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.add_child(r)
	_aviso.modulate.a = 0
	var tw := create_tween()
	tw.tween_property(_aviso, "modulate:a", 1.0, 1.2)
	await tw.finished
	await get_tree().create_timer(0.8).timeout
	# pisca o rodape ate tocar
	var pisca := create_tween().set_loops()
	pisca.tween_property(r, "modulate:a", 0.25, 0.7)
	pisca.tween_property(r, "modulate:a", 1.0, 0.7)
	await toque_tela
	pisca.kill()
	var tw2 := create_tween()
	tw2.tween_property(_aviso, "modulate:a", 0.0, 0.8)
	await tw2.finished
	_aviso.queue_free()


# ---------------------------------------------------------------- toque

func _input(e: InputEvent) -> void:
	var tam := get_viewport().get_visible_rect().size
	if e is InputEventKey and e.pressed and not e.echo:
		toque_tela.emit()
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			toque_tela.emit()
			if not controles_visiveis or jogador == null:
				return
			if _btn_rect.has_point(t.position) and jogador.foco != null:
				jogador.usar()
				return
			if t.position.x < tam.x * 0.45 and _joy_id == -1:
				_joy_id = t.index
				_joy_origem = t.position
				_joy_pos = t.position
			elif _olhar_id == -1:
				_olhar_id = t.index
				_olhar_ult = t.position
		else:
			if t.index == _joy_id:
				_joy_id = -1
				if jogador != null:
					jogador.mover = Vector2.ZERO
			if t.index == _olhar_id:
				_olhar_id = -1
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if d.index == _joy_id:
			_joy_pos = d.position
			var v := (_joy_pos - _joy_origem) / 32.0
			if v.length() > 1.0:
				_joy_origem = _joy_pos - v.normalized() * 32.0
				v = v.normalized()
			if jogador != null:
				jogador.mover = v
		elif d.index == _olhar_id and jogador != null:
			var delta := d.position - _olhar_ult
			_olhar_ult = d.position
			jogador.olhar(delta.x * SENS_OLHAR, delta.y * SENS_OLHAR)


func _process(dt: float) -> void:
	_t += dt
	_filtro_mat.set_shader_parameter("tempo", fmod(_t, 100.0))
	_tela.queue_redraw()


func _desenhar() -> void:
	var tam := get_viewport().get_visible_rect().size
	var ctrl_ok: bool = controles_visiveis and jogador != null and jogador.controle
	if not ctrl_ok:
		_btn_rect = Rect2()
		return
	var c := tam / 2.0
	var tem_foco: bool = jogador.foco != null
	# mira
	if tem_foco:
		_tela.draw_arc(c, 4, 0, TAU, 12, Color(1, 1, 1, 0.9), 1.0)
	else:
		_tela.draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 1, 0.55))
	# joystick
	if _joy_id != -1:
		_tela.draw_arc(_joy_origem, 32, 0, TAU, 24, Color(1, 1, 1, 0.35), 1.0)
		_tela.draw_circle(_joy_pos, 11, Color(1, 1, 1, 0.3))
	else:
		var base := Vector2(58, tam.y - 58)
		_tela.draw_arc(base, 32, 0, TAU, 24, Color(1, 1, 1, 0.16), 1.0)
		_tela.draw_circle(base, 11, Color(1, 1, 1, 0.12))
	# botao usar (so quando ha algo na mira)
	if tem_foco:
		var rotulo: String = str(jogador.foco.get_meta("rotulo"))
		var larg := fonte.get_string_size(rotulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 18
		_btn_rect = Rect2(tam.x - larg - 14, tam.y - 74, larg, 30)
		var pulso := 0.75 + 0.25 * sin(_t * 5.0)
		_tela.draw_rect(_btn_rect, Color(0, 0, 0, 0.6))
		_tela.draw_rect(_btn_rect, Color(1, 0.85, 0.4, pulso), false, 1.0)
		_tela.draw_string(fonte, _btn_rect.position + Vector2(9, 20), rotulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.92, 0.7))
	else:
		_btn_rect = Rect2()
	# marcador do objetivo
	if alvo != null:
		var cam: Camera3D = jogador.camera
		var p: Vector3 = alvo
		var atras := cam.is_position_behind(p)
		var s := cam.unproject_position(p)
		if atras:
			s = tam - s
		var margem := 16.0
		var fora := atras or s.x < margem or s.x > tam.x - margem or s.y < margem or s.y > tam.y - margem
		if fora:
			var dir := (s - c).normalized()
			if atras and dir.length() < 0.1:
				dir = Vector2.DOWN
			var k: float = min(
				(tam.x / 2.0 - margem) / max(abs(dir.x), 0.001),
				(tam.y / 2.0 - margem) / max(abs(dir.y), 0.001))
			s = c + dir * k
		var a := 0.55 + 0.35 * sin(_t * 4.0)
		var r := 5.0
		var pts := PackedVector2Array([s + Vector2(0, -r), s + Vector2(r, 0), s + Vector2(0, r), s + Vector2(-r, 0)])
		_tela.draw_colored_polygon(pts, Color(1, 0.85, 0.4, a * 0.5))
		pts.append(pts[0])
		_tela.draw_polyline(pts, Color(1, 0.9, 0.6, a), 1.0)
		if not fora:
			var dist := (p - cam.global_position).length()
			_tela.draw_string(fonte, s + Vector2(-8, 16), "%dm" % int(round(dist)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.9, 0.6, a))
