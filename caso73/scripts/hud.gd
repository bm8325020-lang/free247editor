extends CanvasLayer
## Interface: controles de toque, mira, botao de usar, objetivo com marcador,
## legendas com nome de quem fala, cartoes de capitulo, fade e flash do susto.

signal toque_tela   # qualquer toque (para "toque para continuar")
signal glitch_tv    # o quadro estranho apareceu na TV (o main toca o som)
signal virar_tocado   # botao de olhar para tras
signal lanterna_tocada   # botao da lanterna (so na noite)

const SENS_OLHAR := 0.0085

var jogador: Node = null
var filtro_pai: Node = null        # o filtro PS1 fica dentro do mundo 3D (baixa resolucao)
var alvo: Variant = null          # Vector3 do objetivo atual, ou null
var controles_visiveis := true
var bateria := -1.0          # 0..1 mostra o botao da lanterna e a pilha; < 0 esconde
var lanterna_ligada := true
var _lant_rect := Rect2()
var _tras_rect := Rect2()
var tras_visivel := false      # o botao so aparece quando ha algo do que olhar para tras (noite/cacada)
var segurando := false       # dedo apertando a tela (ou espaco): prender a respiracao
var relatorio: Callable          # texto do relatorio da partida (terror/analise.gd)
var seta_objetivo := true       # marcador do objetivo na tela (opcao do menu)
var medo := 0.0              # 0..1 bordas escuras (ela esta perto)
var barra_txt := ""          # texto da barra de folego (vazio = padrao)
var folego := -1.0           # 0..1 barra de folego no esconderijo; < 0 esconde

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
var _pausa_rect := Rect2()
const _ARQ_CONFIG := "user://config.cfg"
const _SENS := [0.5, 0.75, 1.0, 1.5, 2.0]
const _VOLUMES := [1.0, 0.75, 0.5, 0.25, 0.0]
const _BRILHOS := [1.0, 1.25, 1.5, 0.8]
var volume_geral := 1.0
var brilho := 1.0
var sens_mult := 1.0
var sombras := true
var _pausa_ui: CanvasLayer
var _t := 0.0
# minigame de penalti
var _jogo: Control
var _jogo_toque := false
## PC (sem tela de toque): mouse captura e gira a camera, WASD anda, E usa, F lanterna, B olha pra tras, ESC pausa.
var modo_pc := false
var _j := {}
var _glitch: TextureRect


func _ready() -> void:
	layer = 10
	modo_pc = OS.has_feature("pc") and not DisplayServer.is_touchscreen_available() and not OS.has_feature("web")
	if modo_pc:
		Input.emulate_touch_from_mouse = false
	var cfg := ConfigFile.new()
	if cfg.load(_ARQ_CONFIG) == OK:
		sens_mult = float(cfg.get_value("op", "sens", 1.0))
		sombras = bool(cfg.get_value("op", "sombras", true))
		volume_geral = float(cfg.get_value("op", "volume", 1.0))
		brilho = float(cfg.get_value("op", "brilho", 1.0))
		seta_objetivo = bool(cfg.get_value("op", "seta", true))
	_aplicar_sombras.call_deferred()
	_aplicar_volume()
	get_tree().create_timer(0.3).timeout.connect(_aplicar_brilho)
	fonte = load("res://fonts/VT323-Regular.ttf")
	fonte.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	fonte.hinting = TextServer.HINTING_NONE
	fonte.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED

	# filtro de tela PS1 (fica embaixo da interface)
	var cl := CanvasLayer.new()
	cl.layer = 5
	(filtro_pai if filtro_pai != null else self).add_child(cl)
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
	_leg_texto.custom_minimum_size.x = 330
	# mede o texto inteiro desde o inicio (senao a caixa cresce letra por letra)
	_leg_texto.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	# ancorada embaixo no centro; a posicao e recalculada em _posicionar_legenda()
	_leg_caixa.anchor_left = 0.5
	_leg_caixa.anchor_right = 0.5
	_leg_caixa.anchor_top = 1.0
	_leg_caixa.anchor_bottom = 1.0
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
	_leg_nome.text = nome
	_leg_nome.visible = nome != ""
	_leg_texto.text = texto
	_leg_texto.visible_characters = 0
	await _posicionar_legenda()
	var n := texto.length()
	for i in n:
		_leg_texto.visible_characters = i + 1
		if i % 3 == 0 and texto[i] != " ":
			_blip.pitch_scale = randf_range(0.9, 1.1) * (0.8 if nome == "RAFA" else 1.0)
			_blip.play()
		await get_tree().create_timer(0.028, false).timeout
	await get_tree().create_timer(1.1 + n * 0.035 + extra, false).timeout
	_leg_caixa.visible = false


func legenda_fixa(nome: String, texto: String) -> void:
	_leg_nome.text = nome
	_leg_nome.visible = nome != ""
	_leg_texto.text = texto
	_leg_texto.visible_characters = -1
	await _posicionar_legenda()


## Encaixa a caixa da legenda no rodape, crescendo para cima conforme o numero de linhas.
func _posicionar_legenda() -> void:
	_leg_caixa.modulate.a = 0.0
	_leg_caixa.visible = true
	for i in 2:
		await get_tree().process_frame
		var ms := _leg_caixa.get_combined_minimum_size()
		_leg_caixa.offset_left = -ms.x / 2.0
		_leg_caixa.offset_right = ms.x / 2.0
		_leg_caixa.offset_bottom = -8.0
		_leg_caixa.offset_top = -8.0 - ms.y
	_leg_caixa.modulate.a = 1.0


func falando() -> bool:
	return _leg_caixa.visible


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
	await get_tree().create_timer(0.8, false).timeout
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


## Pausa o jogo (tudo para, ate as falas) e mostra CONTINUAR / MENU.
func pausar() -> void:
	if get_tree().paused:
		return
	_joy_id = -1
	_olhar_id = -1
	if jogador != null:
		jogador.mover = Vector2.ZERO
	get_tree().paused = true
	_pausa_ui = CanvasLayer.new()
	_pausa_ui.layer = 20
	_pausa_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pausa_ui)
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.78)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pausa_ui.add_child(fundo)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	_pausa_ui.add_child(vb)
	var t := _label(24, Color(0.85, 0.2, 0.15))
	t.text = "PAUSADO"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	for i in 8:
		var b := Button.new()
		b.text = ["CONTINUAR", _txt_sens(), _txt_volume(), _txt_brilho(), _txt_sombras(), _txt_seta(), "RELATÓRIO DA PARTIDA", "SAIR PARA O MENU"][i]
		b.custom_minimum_size = Vector2(240, 26)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_override("font", fonte)
		b.add_theme_font_size_override("font_size", 15)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.05, 0.05, 0.9)
		sb.border_color = Color(0.5, 0.15, 0.1)
		sb.set_border_width_all(1)
		for st in ["normal", "hover", "focus", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		match i:
			0:
				b.pressed.connect(_despausar)
			1:
				b.pressed.connect(func() -> void:
					sens_mult = _SENS[(_SENS.find(sens_mult) + 1) % _SENS.size()]
					b.text = _txt_sens()
					_salvar_config())
			2:
				b.pressed.connect(func() -> void:
					volume_geral = _VOLUMES[(_VOLUMES.find(volume_geral) + 1) % _VOLUMES.size()]
					_aplicar_volume()
					b.text = _txt_volume()
					_salvar_config())
			3:
				b.pressed.connect(func() -> void:
					brilho = _BRILHOS[(_BRILHOS.find(brilho) + 1) % _BRILHOS.size()]
					_aplicar_brilho()
					b.text = _txt_brilho()
					_salvar_config())
			4:
				b.pressed.connect(func() -> void:
					sombras = not sombras
					_aplicar_sombras()
					b.text = _txt_sombras()
					_salvar_config())
			5:
				b.pressed.connect(func() -> void:
					seta_objetivo = not seta_objetivo
					b.text = _txt_seta()
					_salvar_config())
			6:
				b.pressed.connect(_mostrar_relatorio.bind(vb))
			7:
				b.pressed.connect(_sair_menu)
		vb.add_child(b)
	var r := _label(12, Color(0.5, 0.5, 0.5))
	r.text = "O progresso é salvo automaticamente."
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(r)


## Relatorio da partida (para quem testa tirar print e mandar).
func _mostrar_relatorio(vb: VBoxContainer) -> void:
	vb.visible = false
	var caixa := VBoxContainer.new()
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.offset_left = 60
	caixa.offset_right = -60
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	_pausa_ui.add_child(caixa)
	var t := _label(18, Color(0.85, 0.2, 0.15))
	t.text = "RELATÓRIO DA PARTIDA"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(t)
	var txt := _label(12, Color(0.85, 0.85, 0.8))
	txt.text = relatorio.call() if relatorio.is_valid() else "(sem dados)"
	txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.size_flags_horizontal = Control.SIZE_FILL
	caixa.add_child(txt)
	var r := _label(11, Color(0.55, 0.55, 0.55))
	r.text = "Tire um print desta tela e mande para quem está fazendo o jogo."
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(r)
	var b := Button.new()
	b.text = "VOLTAR"
	b.custom_minimum_size = Vector2(160, 26)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", fonte)
	b.pressed.connect(func() -> void:
		caixa.queue_free()
		vb.visible = true)
	caixa.add_child(b)


func _aplicar_sombras() -> void:
	if not is_inside_tree():
		return
	for l in get_tree().get_nodes_in_group("sombra"):
		(l as Light3D).shadow_enabled = sombras


func _salvar_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("op", "sens", sens_mult)
	cfg.set_value("op", "sombras", sombras)
	cfg.set_value("op", "volume", volume_geral)
	cfg.set_value("op", "brilho", brilho)
	cfg.set_value("op", "seta", seta_objetivo)
	cfg.save(_ARQ_CONFIG)


func _aplicar_volume() -> void:
	var m := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(m, volume_geral <= 0.0)
	if volume_geral > 0.0:
		AudioServer.set_bus_volume_db(m, linear_to_db(volume_geral))


func _aplicar_brilho() -> void:
	if not is_inside_tree():
		return
	for n in get_tree().get_nodes_in_group("ambiente"):
		(n as WorldEnvironment).environment.tonemap_exposure = brilho


func _txt_volume() -> String:
	return "VOLUME: %d%%" % int(volume_geral * 100)


func _txt_brilho() -> String:
	return "BRILHO: %d%%" % int(brilho * 100)


func _txt_sens() -> String:
	return "SENSIBILIDADE: %sx" % str(sens_mult)


func _txt_seta() -> String:
	return "SETA DO OBJETIVO: " + ("LIGADA" if seta_objetivo else "DESLIGADA (EXPLORE)")


func _txt_sombras() -> String:
	return "SOMBRAS: " + ("LIGADAS" if sombras else "DESLIGADAS (MAIS LEVE)")


func _despausar() -> void:
	_pausa_ui.queue_free()
	get_tree().paused = false


func _sair_menu() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


## Mostra uma imagem grande (ex.: a foto de 1973) com uma legenda e espera um toque.
func mostrar_imagem(tex: Texture2D, legenda: String) -> void:
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.82)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var caixa := VBoxContainer.new()
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.add_theme_constant_override("separation", 8)
	add_child(fundo)
	fundo.add_child(caixa)
	fundo.modulate.a = 0
	var tw0 := create_tween()
	tw0.tween_property(fundo, "modulate:a", 1.0, 0.6)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.custom_minimum_size = Vector2(260, 190)
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	caixa.add_child(tr)
	var l := _label(13, Color(0.85, 0.82, 0.75))
	l.text = legenda
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 380
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	caixa.add_child(l)
	caixa.modulate.a = 0
	var tw := create_tween()
	tw.tween_property(caixa, "modulate:a", 1.0, 1.5)
	await tw.finished
	await get_tree().create_timer(1.5, false).timeout
	await toque_tela
	var tw2 := create_tween()
	tw2.tween_property(caixa, "modulate:a", 0.0, 1.0)
	tw2.parallel().tween_property(fundo, "modulate:a", 0.0, 1.0)
	await tw2.finished
	fundo.queue_free()


## Menu com botoes grandes (toque). Devolve o indice escolhido.
## "auto" escolhe o primeiro sozinho (testes).
func escolher(titulo: String, opcoes: Array, rodape: String = "", auto := false) -> int:
	var caixa := VBoxContainer.new()
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.add_theme_constant_override("separation", 10)
	add_child(caixa)
	var t := _label(44, Color(0.85, 0.82, 0.75))
	t.text = titulo
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(t)
	var escolha := [-1]
	for i in opcoes.size():
		var b := Button.new()
		b.text = opcoes[i]
		b.custom_minimum_size = Vector2(260, 34)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_color_override("font_color", Color(1, 0.9, 0.6) if i == 0 else Color(0.85, 0.82, 0.75))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.05, 0.05, 0.85)
		sb.border_color = Color(0.5, 0.15, 0.1)
		sb.set_border_width_all(1)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("focus", sb)
		var sp := sb.duplicate()
		sp.bg_color = Color(0.3, 0.06, 0.05, 0.9)
		b.add_theme_stylebox_override("pressed", sp)
		var fonte: Font = t.get_theme_font("font")
		if fonte != null:
			b.add_theme_font_override("font", fonte)
		b.pressed.connect(func() -> void: escolha[0] = i)
		caixa.add_child(b)
	if rodape != "":
		var r := _label(13, Color(0.45, 0.45, 0.45))
		r.text = rodape
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caixa.add_child(r)
	caixa.modulate.a = 0
	var tw := create_tween()
	tw.tween_property(caixa, "modulate:a", 1.0, 1.0)
	await tw.finished
	if auto:
		escolha[0] = 0
	while escolha[0] < 0:
		await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(caixa, "modulate:a", 0.0, 0.6)
	await tw2.finished
	caixa.queue_free()
	return escolha[0]


## Botao no estilo do menu (fundo escuro, borda vermelha).
func _botao(texto: String, tam: Vector2, fsize: int = 17) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = tam
	b.add_theme_font_size_override("font_size", fsize)
	b.add_theme_color_override("font_color", Color(0.9, 0.86, 0.78))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.05, 0.05, 0.85)
	sb.border_color = Color(0.5, 0.15, 0.1)
	sb.set_border_width_all(1)
	for k in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(k, sb)
	var sp := sb.duplicate()
	sp.bg_color = Color(0.3, 0.06, 0.05, 0.9)
	b.add_theme_stylebox_override("pressed", sp)
	if fonte != null:
		b.add_theme_font_override("font", fonte)
	return b


## Cadeado de segredo: n rodinhas (0-9). Devolve o numero montado, ou "" se saiu.
## auto: (testes) ja devolve esse codigo.
func cadeado(n: int, auto: String = "") -> String:
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.7)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var caixa := VBoxContainer.new()
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.add_theme_constant_override("separation", 8)
	fundo.add_child(caixa)
	var t := _label(22, Color(0.85, 0.82, 0.75))
	t.text = "CADEADO"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(t)
	var linha := HBoxContainer.new()
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	linha.add_theme_constant_override("separation", 14)
	caixa.add_child(linha)
	var dig: Array[int] = []
	var rotulos: Array[Label] = []
	for i in n:
		dig.append(0)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		linha.add_child(col)
		var cima := _botao("▲", Vector2(54, 34))
		var l := _label(34, Color(1, 0.9, 0.6))
		l.text = "0"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var baixo := _botao("▼", Vector2(54, 34))
		col.add_child(cima)
		col.add_child(l)
		col.add_child(baixo)
		rotulos.append(l)
		cima.pressed.connect(func() -> void:
			dig[i] = (dig[i] + 1) % 10
			rotulos[i].text = str(dig[i])
			_blip.play())
		baixo.pressed.connect(func() -> void:
			dig[i] = (dig[i] + 9) % 10
			rotulos[i].text = str(dig[i])
			_blip.play())
	var botoes := HBoxContainer.new()
	botoes.alignment = BoxContainer.ALIGNMENT_CENTER
	botoes.add_theme_constant_override("separation", 12)
	caixa.add_child(botoes)
	var res := [null]
	var abrir := _botao("ABRIR", Vector2(110, 32))
	var sair := _botao("SAIR", Vector2(110, 32))
	botoes.add_child(abrir)
	botoes.add_child(sair)
	abrir.pressed.connect(func() -> void:
		var c := ""
		for d in dig:
			c += str(d)
		res[0] = c)
	sair.pressed.connect(func() -> void: res[0] = "")
	if auto != "":
		await get_tree().create_timer(0.5, false).timeout
		res[0] = auto
	while res[0] == null:
		await get_tree().process_frame
	fundo.queue_free()
	return res[0]


# ---------------------------------------------------------------- toque

func _input(e: InputEvent) -> void:
	var tam := get_viewport().get_visible_rect().size
	if modo_pc and _input_pc(e):
		return
	if e is InputEventKey and (e as InputEventKey).keycode == KEY_SPACE and not e.echo:
		segurando = e.pressed
	if e is InputEventScreenTouch:
		segurando = (e as InputEventScreenTouch).pressed
	if e is InputEventKey and e.pressed and not e.echo:
		if (e as InputEventKey).keycode == KEY_ESCAPE and _pausa_rect.has_area():
			pausar()
			return
		if (e as InputEventKey).keycode == KEY_F and _lant_rect.has_area():
			lanterna_tocada.emit()
			return
		if (e as InputEventKey).keycode == KEY_B and _tras_rect.has_area():
			virar_tocado.emit()
			return
		toque_tela.emit()
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			if _pausa_rect.has_point(t.position):
				pausar()
				return
			toque_tela.emit()
			if not controles_visiveis or jogador == null:
				return
			if _btn_rect.has_point(t.position) and jogador.foco != null:
				jogador.usar()
				return
			if _lant_rect.has_point(t.position):
				lanterna_tocada.emit()
				return
			if _tras_rect.has_point(t.position):
				virar_tocado.emit()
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
			jogador.olhar(delta.x * SENS_OLHAR * sens_mult, delta.y * SENS_OLHAR * sens_mult)


## Mouse no PC. Devolve true quando o evento ja foi tratado.
func _input_pc(e: InputEvent) -> bool:
	var preso := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if e is InputEventMouseMotion and preso:
		if jogador != null and controles_visiveis:
			var r := (e as InputEventMouseMotion).relative
			jogador.olhar(r.x * SENS_OLHAR * 0.5 * sens_mult, r.y * SENS_OLHAR * 0.5 * sens_mult)
		return true
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		var b := e as InputEventMouseButton
		if b.button_index != MOUSE_BUTTON_LEFT and b.button_index != MOUSE_BUTTON_RIGHT:
			return false
		toque_tela.emit()
		if preso:
			if b.button_index == MOUSE_BUTTON_RIGHT:
				lanterna_tocada.emit()
			elif jogador != null and jogador.foco != null and controles_visiveis:
				jogador.usar()
			return true
		if controles_visiveis and jogador != null and get_viewport().gui_get_hovered_control() == null:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return true
	if e is InputEventKey and e.pressed and (e as InputEventKey).keycode == KEY_ESCAPE and preso:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return false


func _process(dt: float) -> void:
	_t += dt
	if modo_pc and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and (not controles_visiveis or get_tree().paused):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_filtro_mat.set_shader_parameter("tempo", fmod(_t, 100.0))
	_tela.queue_redraw()


## Barra de folego do esconderijo: cai enquanto voce prende a respiracao.
func _desenhar_folego(tam: Vector2) -> void:
	var larg := 220.0
	var r := Rect2(tam.x / 2.0 - larg / 2.0, tam.y - 70, larg, 10)
	var baixo := folego < 0.3
	var pisca := 0.55 + 0.45 * sin(_t * 12.0) if baixo else 1.0
	_tela.draw_rect(r.grow(2), Color(0, 0, 0, 0.6))
	var cor := Color(0.85, 0.88, 0.95, 0.85) if not baixo else Color(0.95, 0.2, 0.15, pisca)
	_tela.draw_rect(Rect2(r.position, Vector2(larg * clampf(folego, 0.0, 1.0), r.size.y)), cor)
	_tela.draw_rect(r, Color(1, 1, 1, 0.35), false, 1.0)
	var txt := "FÔLEGO" if segurando else "SEGURE A TELA"
	if barra_txt != "":
		txt = barra_txt
	var w := fonte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_tela.draw_string(fonte, Vector2(tam.x / 2.0 - w / 2.0, r.position.y - 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.8))


## Bordas que escurecem e pulsam com o medo.
func _desenhar_medo(tam: Vector2) -> void:
	var pulso := 0.8 + 0.2 * sin(_t * (6.0 + 6.0 * medo))
	var n := 8
	var passo := tam.y * 0.055
	for i in n:
		var a := medo * 0.5 * pow(1.0 - float(i) / n, 2.0) * pulso
		var ins := passo * i
		var c := Color(0.04, 0.0, 0.0, a)
		_tela.draw_rect(Rect2(ins, ins, tam.x - 2.0 * ins, passo), c)
		_tela.draw_rect(Rect2(ins, tam.y - ins - passo, tam.x - 2.0 * ins, passo), c)
		_tela.draw_rect(Rect2(ins, ins + passo, passo, tam.y - 2.0 * ins - 2.0 * passo), c)
		_tela.draw_rect(Rect2(tam.x - ins - passo, ins + passo, passo, tam.y - 2.0 * ins - 2.0 * passo), c)


func _desenhar() -> void:
	var tam := get_viewport().get_visible_rect().size
	var ctrl_ok: bool = controles_visiveis and jogador != null and jogador.controle
	if medo > 0.03:
		_desenhar_medo(tam)
	if folego >= 0.0:
		_desenhar_folego(tam)
	if not ctrl_ok:
		_btn_rect = Rect2()
		_pausa_rect = Rect2()
		_lant_rect = Rect2()
		_tras_rect = Rect2()
		return
	_desenhar_lanterna(tam)
	_desenhar_tras(tam)
	# botao de pausa (canto de cima, a direita)
	_pausa_rect = Rect2(tam.x - 44, 2, 42, 34)
	_tela.draw_rect(Rect2(tam.x - 28, 10, 4, 14), Color(1, 1, 1, 0.45))
	_tela.draw_rect(Rect2(tam.x - 20, 10, 4, 14), Color(1, 1, 1, 0.45))
	var c := tam / 2.0
	var tem_foco: bool = jogador.foco != null
	# mira
	if tem_foco:
		_tela.draw_arc(c, 4, 0, TAU, 12, Color(1, 1, 1, 0.9), 1.0)
	else:
		_tela.draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 1, 0.55))
	# joystick
	if modo_pc:
		pass
	elif _joy_id != -1:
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
	if alvo != null and seta_objetivo:
		var cam: Camera3D = jogador.camera
		var p: Vector3 = alvo
		var atras := cam.is_position_behind(p)
		# a camera esta no mundo 3D (outra resolucao): converte para a tela da interface
		var esc := tam / cam.get_viewport().get_visible_rect().size
		var s := cam.unproject_position(p) * esc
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
		var a := 0.6 + 0.35 * sin(_t * 4.0)
		var r := 9.0
		if fora:
			# seta apontando para onde fica o objetivo
			var d2 := (s - c).normalized()
			if d2.length() < 0.1:
				d2 = Vector2.DOWN
			var lado := Vector2(-d2.y, d2.x)
			var ponta := s + d2 * 4.0
			var seta := PackedVector2Array([ponta, ponta - d2 * 22.0 + lado * 11.0, ponta - d2 * 15.0, ponta - d2 * 22.0 - lado * 11.0])
			_tela.draw_colored_polygon(seta, Color(1, 0.85, 0.4, a))
			seta.append(seta[0])
			_tela.draw_polyline(seta, Color(0, 0, 0, 0.6), 1.5)
		else:
			var pts := PackedVector2Array([s + Vector2(0, -r), s + Vector2(r, 0), s + Vector2(0, r), s + Vector2(-r, 0)])
			_tela.draw_colored_polygon(pts, Color(1, 0.85, 0.4, a * 0.55))
			pts.append(pts[0])
			_tela.draw_polyline(pts, Color(1, 0.9, 0.6, a), 1.5)
			var dist := (p - cam.global_position).length()
			_tela.draw_string(fonte, s + Vector2(-10, 24), "%dm" % int(round(dist)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.9, 0.6, a))


## Botao "olhar para tras" (acima da lanterna): vira a camera rapido. So na noite e na cacada.
func _desenhar_tras(tam: Vector2) -> void:
	if not tras_visivel:
		_tras_rect = Rect2()
		return
	_tras_rect = Rect2(tam.x - 62, tam.y - 194, 48, 48)
	var cor := Color(1, 1, 1, 0.65)
	_tela.draw_rect(_tras_rect, Color(0, 0, 0, 0.45))
	_tela.draw_rect(_tras_rect, cor, false, 1.0)
	# seta de retorno (U): sobe, vira e desce
	var c := _tras_rect.position + Vector2(24, 24)
	_tela.draw_arc(c + Vector2(0, -2), 9, PI, TAU, 12, cor, 2.0)
	_tela.draw_line(c + Vector2(9, -2), c + Vector2(9, 9), cor, 2.0)
	_tela.draw_line(c + Vector2(-9, -2), c + Vector2(-9, 9), cor, 2.0)
	_tela.draw_colored_polygon(PackedVector2Array([c + Vector2(-14, 8), c + Vector2(-4, 8), c + Vector2(-9, 16)]), cor)


## Botao da lanterna (acima do botao usar) com a pilha embaixo. Pilha fraca pisca vermelho.
func _desenhar_lanterna(tam: Vector2) -> void:
	if bateria < 0.0:
		_lant_rect = Rect2()
		return
	_lant_rect = Rect2(tam.x - 62, tam.y - 136, 48, 48)
	var cor := Color(1, 0.9, 0.6, 0.75) if lanterna_ligada else Color(1, 1, 1, 0.3)
	_tela.draw_rect(_lant_rect, Color(0, 0, 0, 0.45))
	_tela.draw_rect(_lant_rect, cor, false, 1.0)
	# lanterna desenhada: corpo, cabeca e o facho
	var o := _lant_rect.position + Vector2(10, 18)
	_tela.draw_rect(Rect2(o, Vector2(16, 8)), cor)
	_tela.draw_colored_polygon(PackedVector2Array([o + Vector2(16, -2), o + Vector2(22, -4), o + Vector2(22, 12), o + Vector2(16, 10)]), cor)
	if lanterna_ligada:
		_tela.draw_colored_polygon(PackedVector2Array([o + Vector2(22, -4), o + Vector2(30, -9), o + Vector2(30, 17), o + Vector2(22, 12)]), Color(1, 0.9, 0.6, 0.25))
	# pilha
	var b := Rect2(_lant_rect.position + Vector2(6, 36), Vector2(36, 6))
	var fraca := bateria < 0.2
	var cb := Color(1, 0.25, 0.2, 0.5 + 0.5 * absf(sin(_t * 6.0))) if fraca else Color(0.8, 1, 0.7, 0.8)
	_tela.draw_rect(b, Color(1, 1, 1, 0.25), false, 1.0)
	_tela.draw_rect(Rect2(b.position, Vector2(b.size.x * clampf(bateria, 0, 1), b.size.y)), cb)


# ---------------------------------------------------------------- minigame: penaltis na TV

func _on_toque_jogo() -> void:
	_jogo_toque = true


## Tres penaltis contra o Rafa na TV de tubo. Toque para chutar quando a mira
## estiver longe do goleiro. No chute "chute_glitch", a TV mostra por um instante
## a imagem "img" (a sala em preto e branco). Devolve quantos gols.
func penaltis(img: Texture2D, chute_glitch: int) -> int:
	_jogo = Control.new()
	_jogo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jogo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_jogo.draw.connect(_desenhar_jogo)
	add_child(_jogo)
	move_child(_jogo, _fade.get_index())
	_glitch = TextureRect.new()
	_glitch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glitch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_glitch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glitch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float tempo;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float g = dot(c.rgb, vec3(0.3, 0.59, 0.11)) * 1.5 + 0.06;
	g += (fract(sin(dot(UV * 300.0 + tempo, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.28;
	g *= 0.75 + 0.25 * step(0.5, fract(UV.y * 90.0));
	COLOR = vec4(vec3(g), 1.0);
}"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_glitch.material = sm
	_glitch.texture = img
	_glitch.visible = false
	_jogo.add_child(_glitch)
	toque_tela.connect(_on_toque_jogo)
	var gols := 0
	var rafa := 0
	for i in 3:
		_j = {"mira": 0.0, "goleiro": 0.0, "bola": Vector2(0.5, 0.86), "msg": "", "placar": "VOCÊ %d x %d RAFA" % [gols, rafa],
			"dica": "TOQUE PARA CHUTAR", "rodada": "PÊNALTI %d/3" % (i + 1)}
		await get_tree().create_timer(0.6, false).timeout
		_jogo_toque = false
		var t := randf() * 3.0
		while not _jogo_toque:
			t += get_process_delta_time()
			_j["mira"] = sin(t * 2.7)
			_j["goleiro"] = sin(t * 1.3) * 0.25
			_jogo.queue_redraw()
			await get_tree().process_frame
		_j["dica"] = ""
		var mira: float = _j["mira"]
		# o goleiro escolhe um canto (as vezes adivinha)
		var canto: float = [-0.7, 0.0, 0.7].pick_random()
		if randf() < 0.35:
			canto = clamp(mira, -0.7, 0.7)
		if i == chute_glitch and img != null:
			glitch_tv.emit()
			await mostrar_glitch(0.5)
		var tw := create_tween().set_parallel(true)
		var destino := Vector2(0.5 + mira * 0.3, 0.15)
		tw.tween_method(_mover_bola, _j["bola"], destino, 0.35)
		tw.tween_method(_mover_goleiro, _j["goleiro"], canto, 0.3)
		await tw.finished
		if abs(mira - canto) > 0.42 and abs(mira) < 0.98:
			gols += 1
			_j["msg"] = "GOOOL!"
		elif abs(mira) >= 0.98:
			_j["msg"] = "PRA FORA!"
		else:
			rafa += 1
			_j["msg"] = "DEFENDEU!"
		_j["placar"] = "VOCÊ %d x %d RAFA" % [gols, rafa]
		_jogo.queue_redraw()
		await get_tree().create_timer(1.4, false).timeout
	toque_tela.disconnect(_on_toque_jogo)
	var tw2 := create_tween()
	tw2.tween_property(_jogo, "modulate:a", 0.0, 0.6)
	await tw2.finished
	_jogo.queue_free()
	return gols


## Mostra a imagem estranha (preto e branco, chiado) por cima da tela do jogo.
func mostrar_glitch(dur: float) -> void:
	_glitch.visible = true
	(_glitch.material as ShaderMaterial).set_shader_parameter("tempo", randf() * 10.0)
	await get_tree().create_timer(dur, false).timeout
	_glitch.visible = false


func _mover_bola(v: Vector2) -> void:
	_j["bola"] = v
	_jogo.queue_redraw()


func _mover_goleiro(v: float) -> void:
	_j["goleiro"] = v
	_jogo.queue_redraw()


func _desenhar_jogo() -> void:
	var tam := get_viewport().get_visible_rect().size
	# moldura da TV de tubo
	_jogo.draw_rect(Rect2(Vector2.ZERO, tam), Color(0.16, 0.11, 0.08))
	var tela := Rect2(tam.x * 0.12, tam.y * 0.08, tam.x * 0.76, tam.y * 0.84)
	_jogo.draw_rect(tela, Color(0.1, 0.42, 0.16))
	var c := Color(0.85, 0.95, 0.85, 0.7)
	var gx := tela.position.x + tela.size.x * 0.2
	var gw := tela.size.x * 0.6
	var gy := tela.position.y + tela.size.y * 0.22
	# area e gol
	_jogo.draw_rect(Rect2(tela.position.x + tela.size.x * 0.08, gy, tela.size.x * 0.84, tela.size.y * 0.42), c, false, 1.0)
	_jogo.draw_rect(Rect2(gx, gy - tela.size.y * 0.12, gw, tela.size.y * 0.12), Color(0.9, 0.9, 0.9), false, 2.0)
	for k in 7:
		var x := gx + gw * k / 6.0
		_jogo.draw_line(Vector2(x, gy - tela.size.y * 0.12), Vector2(x, gy), Color(0.8, 0.8, 0.8, 0.3))
	# goleiro
	var gol_x := tela.position.x + tela.size.x * (0.5 + float(_j.get("goleiro", 0.0)) * 0.3)
	_jogo.draw_rect(Rect2(gol_x - 9, gy - 26, 18, 26), Color(0.95, 0.75, 0.1))
	_jogo.draw_rect(Rect2(gol_x - 5, gy - 33, 10, 8), Color(0.85, 0.65, 0.5))
	# mira
	if _j.get("dica", "") != "":
		var mx := tela.position.x + tela.size.x * (0.5 + float(_j.get("mira", 0.0)) * 0.3)
		_jogo.draw_rect(Rect2(mx - 4, gy - tela.size.y * 0.12 - 8, 8, 6), Color(1, 0.2, 0.2))
	# bola
	var b: Vector2 = _j.get("bola", Vector2(0.5, 0.86))
	var bp := tela.position + Vector2(tela.size.x * b.x, tela.size.y * b.y)
	_jogo.draw_circle(bp, 5, Color.WHITE)
	# linhas de TV
	var y := tela.position.y
	while y < tela.end.y:
		_jogo.draw_line(Vector2(tela.position.x, y), Vector2(tela.end.x, y), Color(0, 0, 0, 0.18))
		y += 3
	# textos
	_jogo.draw_string(fonte, tela.position + Vector2(10, 18), str(_j.get("placar", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 0.8))
	_jogo.draw_string(fonte, tela.position + Vector2(tela.size.x - 90, 18), str(_j.get("rodada", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 0.8))
	var msg: String = _j.get("msg", "")
	if msg == "":
		msg = _j.get("dica", "")
	_jogo.draw_string(fonte, Vector2(tela.position.x, tela.end.y - 14), msg, HORIZONTAL_ALIGNMENT_CENTER, tela.size.x, 20, Color(1, 1, 1))
