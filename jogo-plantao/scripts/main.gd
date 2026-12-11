extends Node2D
## PLANTAO - prototipo do Capitulo 1 (A Escola): guarita, patio e cantina.
## Tudo e montado por codigo: mundo, luzes, som, interface e a historia.

const Pixel = preload("res://scripts/pixel.gd")
const Mundo = preload("res://scripts/mundo.gd")
const Dinamico = preload("res://scripts/dinamico.gd")
const PrimeiraPessoa = preload("res://scripts/primeira_pessoa.gd")

signal usado(id: String)
signal chegou

const CHAO := 150.0
const LARGURA_MUNDO := 1180.0
const LAMP_X := [360.0, 480.0, 600.0, 720.0, 840.0]
const ALVOS := {
	"ponto": {"x": 201.0, "y": 84.0, "rotulo": "Bater ponto"},
	"quadro": {"x": 420.0, "y": 92.0, "rotulo": "Ligar luzes"},
	"micro": {"x": 1033.0, "y": 100.0, "rotulo": "Esquentar"},
	"torneira": {"x": 1140.0, "y": 94.0, "rotulo": "Fechar"},
	"patio": {"x": 620.0, "y": 118.0, "rotulo": ""},
}

const PALETA_DAVI := {
	"h": Color("1b1511"), "s": Color("c48d63"), "k": Color("120c0a"), "b": Color("2c3f72"),
	"B": Color("1f2c52"), "y": Color("d9b444"), "p": Color("2b2b33"), "w": Color("0f0f12"),
}
const DAVI_TOPO := [
	"...hhhh...",
	"..hhhhhh..",
	"..hhssss..",
	"..hsssks..",
	"..hsssss..",
	"..hsssss..",
	"...ssss...",
	"....ss....",
	"..bbbbbb..",
	".bbbbbbyb.",
	".BbbbbbbB.",
	".BbbbbbbB.",
	".BbbbbbbB.",
	".BbbbbbbB.",
	".sbbbbbbs.",
	"..pppppp..",
]
const DAVI_PERNAS := [
	["..pp..pp..", "..pp..pp..", "..pp..pp..", "..pp..pp..", "..ww..ww..", "..www.www."],
	["..ppp.pp..", "..pp...pp.", ".pp....pp.", ".pp.....pp", ".ww.....ww", "www.....ww"],
	["...pppp...", "...pppp...", "...pp.pp..", "...pp.pp..", "...ww.ww..", "...wwwwww."],
	["..pp.ppp..", ".pp...pp..", ".pp....pp.", "pp.....pp.", "ww.....ww.", "ww.....www"],
]

# ---------------- estado do jogo ----------------
var jx := 18.0
var jdir := 1
var controle := false
var limite_esq := 4.0
var limite_dir := 1166.0
var auto_alvo := -1.0
var anim_t := 0.0
var quadro := 0
var correndo := false
var foco_x := -1.0
var tremor_t := 0.0
var tremor_forca := 0.0
var drone_alvo := -60.0
var no_titulo := true

var portao_aberto := false
var micro_ligado := false
var torneira_aberta := false
var crianca_visivel := false
var vulto_monitor := false
var lampadas := [false, false, false, false, false]
var hora := "22:47"
var alvo := ""
var tarefas: Array = []

# ---------------- nos ----------------
var jogador: Sprite2D
var frames: Array = []
var camera: Camera2D
var luzes := {}
var luz_lamp: Array = []
var luz_micro: PointLight2D
var tex_luz: GradientTexture2D
var piscando := {}
var sons := {}
var loops := {}
var pp: Node2D
var fonte: FontFile

var painel: PanelContainer
var lbl_hora: Label
var caixa_tarefas: VBoxContainer
var legenda: PanelContainer
var legenda_txt: RichTextLabel
var cartao: VBoxContainer
var cartao_a: Label
var cartao_b: Label
var btn_usar: TouchScreenButton
var lbl_usar: Label
var btn_correr: TouchScreenButton
var fade: ColorRect
var titulo: Control
var fim: Control
var joy_vis: Node2D
var marcador: Node2D

var joy_idx := -1
var joy_origem := Vector2.ZERO
var joy_pos := Vector2.ZERO
var joy_val := 0.0
var fala_ativa := false
var fala_pular := false


func _ready() -> void:
	randomize()
	_acoes()
	fonte = load("res://fonts/VT323-Regular.ttf")
	fonte.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	fonte.hinting = TextServer.HINTING_NONE
	fonte.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	_montar_mundo()
	_montar_jogador()
	_montar_luzes()
	_montar_audio()
	_montar_ui()
	_atualizar_jogador()
	camera.position = Vector2(160, 90)
	camera.reset_smoothing()
	loops["tema"].play()


func _acoes() -> void:
	var mapa := {
		"esq": [KEY_A, KEY_LEFT], "dir": [KEY_D, KEY_RIGHT],
		"usar": [KEY_E, KEY_SPACE, KEY_ENTER], "correr": [KEY_SHIFT],
	}
	for a in mapa:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in mapa[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)


# ================= montagem =================

func _montar_mundo() -> void:
	var cm := CanvasModulate.new()
	cm.color = Color(0.15, 0.16, 0.24)
	add_child(cm)
	add_child(Mundo.new())
	var din := Dinamico.new()
	din.m = self
	add_child(din)
	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_right = int(LARGURA_MUNDO)
	camera.limit_top = 0
	camera.limit_bottom = 180
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 4.0
	add_child(camera)
	camera.make_current()


func _montar_jogador() -> void:
	for pernas in DAVI_PERNAS:
		frames.append(Pixel.textura(DAVI_TOPO + pernas, PALETA_DAVI))
	jogador = Sprite2D.new()
	jogador.centered = false
	jogador.texture = frames[0]
	add_child(jogador)


func _luz(x: float, y: float, raio: float, cor: Color, energia: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = tex_luz
	l.texture_scale = raio / 128.0
	l.color = cor
	l.energy = energia
	l.position = Vector2(x, y)
	add_child(l)
	return l


func _montar_luzes() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.55))
	tex_luz = GradientTexture2D.new()
	tex_luz.gradient = g
	tex_luz.fill = GradientTexture2D.FILL_RADIAL
	tex_luz.fill_from = Vector2(0.5, 0.5)
	tex_luz.fill_to = Vector2(0.5, 0.0)
	tex_luz.width = 256
	tex_luz.height = 256
	luzes["poste"] = _luz(30, 46, 110, Color("ffb066"), 1.15)
	luzes["guarita"] = _luz(171, 40, 95, Color("dfe7ff"), 1.0)
	luzes["crt"] = _luz(128, 115, 28, Color("8fb4ff"), 0.6)
	luzes["passagem"] = _luz(276, 30, 60, Color("ffb066"), 0.45)
	luzes["cantina"] = _luz(1041, 30, 120, Color("e6efff"), 1.05)
	for x in LAMP_X:
		luz_lamp.append(_luz(x, 36, 92, Color("fff0cc"), 0.0))
	luz_micro = _luz(1031, 116, 26, Color("ffc66a"), 0.0)
	var luz_davi := PointLight2D.new()
	luz_davi.texture = tex_luz
	luz_davi.texture_scale = 38.0 / 128.0
	luz_davi.color = Color("7f8fb8")
	luz_davi.energy = 0.45
	luz_davi.position = Vector2(5, 10)
	jogador.add_child(luz_davi)
	piscando = {"guarita": 0.0, "cantina": 0.0}


func _montar_audio() -> void:
	for n in ["amb_vento", "amb_rua", "hum_fluorescente", "drone", "passo_1", "passo_2", "passo_3",
			"passo_4", "ponto", "disjuntor", "lampada", "micro_loop", "micro_ding", "agua_loop",
			"radio_chiado", "radio_click", "coracao", "portao", "sinal", "susto", "crianca_passos",
			"subida", "tema_leo"]:
		sons[n] = load("res://sons/%s.wav" % n)
	loops["vento"] = _loop("amb_vento", -15.0)
	loops["rua"] = _loop("amb_rua", -10.0)
	loops["drone"] = _loop("drone", -60.0)
	loops["coracao"] = _loop("coracao", -4.0)
	loops["chiado"] = _loop("radio_chiado", -22.0)
	loops["tema"] = _loop("tema_leo", -7.0)
	loops["hum_g"] = _loop2d("hum_fluorescente", Vector2(171, 40), -10.0)
	loops["hum_c"] = _loop2d("hum_fluorescente", Vector2(1041, 30), -9.0)
	loops["agua"] = _loop2d("agua_loop", Vector2(1140, 112), -6.0)
	loops["micro"] = _loop2d("micro_loop", Vector2(1033, 115), -6.0)


func _loop(nome: String, vol: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = sons[nome]
	p.volume_db = vol
	add_child(p)
	return p


func _loop2d(nome: String, pos: Vector2, vol: float) -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.stream = sons[nome]
	p.volume_db = vol
	p.position = pos
	p.max_distance = 300.0
	p.attenuation = 1.6
	add_child(p)
	return p


func som(nome: String, vol := 0.0, tom := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = sons[nome]
	p.volume_db = vol
	p.pitch_scale = tom
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func som2d(nome: String, pos: Vector2, vol := 0.0) -> void:
	var p := AudioStreamPlayer2D.new()
	p.stream = sons[nome]
	p.volume_db = vol
	p.position = pos
	p.max_distance = 420.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


# ================= interface =================

func _estilo(fundo: Color, borda: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fundo
	s.border_color = borda
	s.set_border_width_all(1)
	s.set_corner_radius_all(2)
	s.content_margin_left = 5
	s.content_margin_right = 5
	s.content_margin_top = 2
	s.content_margin_bottom = 3
	return s


func _label(texto: String, tam := 16, cor := Color("e8e0cc")) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	return l


func _montar_ui() -> void:
	var tema := Theme.new()
	tema.default_font = fonte
	tema.default_font_size = 16

	# primeira pessoa (camada propria, fora da iluminacao do mundo)
	var cam_pp := CanvasLayer.new()
	cam_pp.layer = 3
	add_child(cam_pp)
	pp = PrimeiraPessoa.new()
	pp.visible = false
	cam_pp.add_child(pp)

	# vinheta e granulado
	var cam_v := CanvasLayer.new()
	cam_v.layer = 5
	add_child(cam_v)
	var vin := ColorRect.new()
	vin.set_anchors_preset(Control.PRESET_FULL_RECT)
	vin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float d = distance(UV, vec2(0.5));
	float vig = smoothstep(0.32, 0.82, d);
	float n = hash(floor(UV * vec2(320.0, 180.0)) + vec2(floor(TIME * 24.0) * 3.1, 7.0));
	vec3 c = mix(vec3(n), vec3(0.0), clamp(vig * 1.6, 0.0, 1.0));
	COLOR = vec4(c, max(vig * 0.72, 0.025));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	vin.material = mat
	cam_v.add_child(vin)

	# HUD
	var cam_ui := CanvasLayer.new()
	cam_ui.layer = 10
	add_child(cam_ui)
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.theme = tema
	cam_ui.add_child(raiz)

	painel = PanelContainer.new()
	painel.position = Vector2(4, 4)
	painel.add_theme_stylebox_override("panel", _estilo(Color(0.03, 0.04, 0.06, 0.84), Color("2e3644")))
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -4)
	lbl_hora = _label("22:47  PLANTÃO", 16, Color("8fa3bf"))
	caixa_tarefas = VBoxContainer.new()
	caixa_tarefas.add_theme_constant_override("separation", -5)
	vb.add_child(lbl_hora)
	vb.add_child(caixa_tarefas)
	painel.add_child(vb)
	raiz.add_child(painel)

	legenda = PanelContainer.new()
	legenda.add_theme_stylebox_override("panel", _estilo(Color(0, 0, 0, 0.78), Color(0, 0, 0, 0)))
	legenda.anchor_left = 0.5
	legenda.anchor_right = 0.5
	legenda.anchor_top = 1.0
	legenda.anchor_bottom = 1.0
	legenda.offset_left = -122
	legenda.offset_right = 122
	legenda.offset_bottom = -40
	legenda.grow_vertical = Control.GROW_DIRECTION_BEGIN
	legenda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legenda.visible = false
	legenda_txt = RichTextLabel.new()
	legenda_txt.bbcode_enabled = true
	legenda_txt.fit_content = true
	legenda_txt.scroll_active = false
	legenda_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legenda_txt.custom_minimum_size = Vector2(234, 0)
	legenda_txt.add_theme_constant_override("line_separation", -4)
	legenda_txt.add_theme_font_override("normal_font", fonte)
	legenda_txt.add_theme_font_size_override("normal_font_size", 16)
	legenda_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legenda.add_child(legenda_txt)
	raiz.add_child(legenda)

	cartao = VBoxContainer.new()
	cartao.set_anchors_preset(Control.PRESET_FULL_RECT)
	cartao.alignment = BoxContainer.ALIGNMENT_CENTER
	cartao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cartao.modulate.a = 0.0
	cartao_a = _label("", 32, Color("e8e0cc"))
	cartao_b = _label("", 16, Color("8fa3bf"))
	for l in [cartao_a, cartao_b]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cartao.add_child(l)
	raiz.add_child(cartao)

	btn_usar = TouchScreenButton.new()
	btn_usar.texture_normal = Pixel.caixa(64, 26, Color(0.05, 0.06, 0.09, 0.88), Color("f2d16b"))
	btn_usar.texture_pressed = Pixel.caixa(64, 26, Color(0.25, 0.2, 0.08, 0.95), Color("f2d16b"))
	btn_usar.action = "usar"
	btn_usar.position = Vector2(250, 148)
	btn_usar.visible = false
	lbl_usar = _label("Usar", 16, Color("f2d16b"))
	lbl_usar.position = Vector2(0, 3)
	lbl_usar.size = Vector2(64, 20)
	lbl_usar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_usar.theme = tema
	btn_usar.add_child(lbl_usar)
	cam_ui.add_child(btn_usar)

	btn_correr = TouchScreenButton.new()
	btn_correr.texture_normal = Pixel.caixa(44, 20, Color(0.05, 0.06, 0.09, 0.7), Color("5d6a80"))
	btn_correr.texture_pressed = Pixel.caixa(44, 20, Color(0.15, 0.18, 0.25, 0.9), Color("8fa3bf"))
	btn_correr.action = "correr"
	btn_correr.position = Vector2(270, 122)
	btn_correr.visible = false
	var lc := _label("Correr", 16, Color("8fa3bf"))
	lc.position = Vector2(0, 0)
	lc.size = Vector2(44, 20)
	lc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lc.theme = tema
	btn_correr.add_child(lc)
	cam_ui.add_child(btn_correr)

	joy_vis = JoyVis.new()
	joy_vis.m = self
	cam_ui.add_child(joy_vis)
	marcador = Marcador.new()
	marcador.m = self
	cam_ui.add_child(marcador)

	# fade preto
	var cam_f := CanvasLayer.new()
	cam_f.layer = 20
	add_child(cam_f)
	fade = ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cam_f.add_child(fade)

	# telas de titulo e de fim
	var cam_t := CanvasLayer.new()
	cam_t.layer = 25
	add_child(cam_t)
	titulo = _tela(tema, "PLANTÃO", "Capítulo 1 · A Escola", "Demonstração jogável",
		"Começar plantão", _comecar, "Jogue com fone de ouvido.\nCelular: arraste no lado esquerdo para andar.\nTeclado: A/D andar · E usar · Shift correr")
	cam_t.add_child(titulo)
	fim = _tela(tema, "Continua...", "Fim da demonstração",
		"O Capítulo 1 segue na sala dos professores.", "Jogar de novo", _reiniciar, "")
	fim.visible = false
	cam_t.add_child(fim)


func _tela(tema: Theme, a: String, b: String, c: String, botao: String, acao: Callable, rodape: String) -> Control:
	var tela := Control.new()
	tela.set_anchors_preset(Control.PRESET_FULL_RECT)
	tela.theme = tema
	var fundo := ColorRect.new()
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.color = Color(0, 0, 0, 0.74)
	tela.add_child(fundo)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	tela.add_child(vb)
	var la := _label(a, 48, Color("ddd5c2"))
	var lb := _label(b, 16, Color("8fa3bf"))
	var lcc := _label(c, 16, Color("7a7466"))
	for l in [la, lb, lcc]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(l)
	var esp := Control.new()
	esp.custom_minimum_size = Vector2(0, 8)
	vb.add_child(esp)
	var bt := Button.new()
	bt.text = botao
	bt.custom_minimum_size = Vector2(120, 22)
	bt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bt.add_theme_stylebox_override("normal", _estilo(Color("10141c"), Color("8fa3bf")))
	bt.add_theme_stylebox_override("hover", _estilo(Color("1a2230"), Color("c8d4e6")))
	bt.add_theme_stylebox_override("pressed", _estilo(Color("2a3446"), Color("c8d4e6")))
	bt.add_theme_stylebox_override("focus", _estilo(Color("1a2230"), Color("f2d16b")))
	bt.add_theme_color_override("font_color", Color("e8e0cc"))
	bt.pressed.connect(acao)
	vb.add_child(bt)
	if rodape != "":
		var esp2 := Control.new()
		esp2.custom_minimum_size = Vector2(0, 6)
		vb.add_child(esp2)
		var lr := _label(rodape, 16, Color("6c7686"))
		lr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lr.add_theme_constant_override("line_spacing", -5)
		vb.add_child(lr)
	return tela


# ================= laco principal =================

func _input(event: InputEvent) -> void:
	if no_titulo or fim.visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if fala_ativa and legenda.get_global_rect().has_point(event.position):
				fala_pular = true
			elif controle and event.position.x < 150 and joy_idx == -1:
				joy_idx = event.index
				joy_origem = event.position
				joy_pos = event.position
		elif event.index == joy_idx:
			joy_idx = -1
			joy_val = 0.0
	elif event is InputEventScreenDrag and event.index == joy_idx:
		joy_pos = event.position
		joy_val = clamp((joy_pos.x - joy_origem.x) / 14.0, -1.0, 1.0)


func _process(delta: float) -> void:
	_mover(delta)
	_atualizar_jogador()
	var cx: float = foco_x if foco_x >= 0.0 else jx + 5.0
	camera.position = Vector2(cx, 90)
	if tremor_t > 0.0:
		tremor_t -= delta
		camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * tremor_forca
	else:
		camera.offset = Vector2.ZERO

	var perto := false
	if controle and alvo != "" and alvo != "patio":
		perto = abs(jx + 5.0 - float(ALVOS[alvo]["x"])) < 18.0
	btn_usar.visible = perto
	if perto:
		lbl_usar.text = ALVOS[alvo]["rotulo"]
		if Input.is_action_just_pressed("usar"):
			usado.emit(alvo)
	btn_correr.visible = controle
	if fala_ativa and Input.is_action_just_pressed("usar"):
		fala_pular = true

	_luzes(delta)
	var d: AudioStreamPlayer = loops["drone"]
	if drone_alvo > -59.0 and not d.playing:
		d.play()
	d.volume_db = move_toward(d.volume_db, drone_alvo, 14.0 * delta)
	_loop_ativo(loops["agua"], torneira_aberta)
	_loop_ativo(loops["micro"], micro_ligado)
	lbl_hora.text = "%s  PLANTÃO" % hora


func _loop_ativo(p: Node, ativo: bool) -> void:
	if ativo and not p.playing:
		p.play()
	elif not ativo and p.playing:
		p.stop()


func _mover(delta: float) -> void:
	var dir := 0.0
	var vel := 40.0
	correndo = false
	if auto_alvo >= 0.0:
		vel = 34.0
		var falta := auto_alvo - jx
		if abs(falta) <= vel * delta:
			jx = auto_alvo
			auto_alvo = -1.0
			chegou.emit()
		else:
			dir = sign(falta)
	elif controle:
		dir = clamp(Input.get_axis("esq", "dir") + joy_val, -1.0, 1.0)
		if abs(dir) < 0.25:
			dir = 0.0
		correndo = Input.is_action_pressed("correr") and dir != 0.0
		if correndo:
			vel = 74.0
	jx = clamp(jx + dir * vel * delta, limite_esq, limite_dir)
	if dir != 0.0:
		jdir = 1 if dir > 0 else -1
		anim_t += delta * vel / 40.0
		if anim_t > 0.15:
			anim_t = 0.0
			quadro = (quadro + 1) % 4
			if quadro % 2 == 1:
				som("passo_%d" % randi_range(1, 4), -7.0 if correndo else -11.0, randf_range(0.9, 1.1))
	else:
		quadro = 0
		anim_t = 0.0


func _atualizar_jogador() -> void:
	jogador.texture = frames[quadro]
	jogador.flip_h = jdir < 0
	jogador.position = Vector2(round(jx), CHAO - 22.0)


func _luzes(delta: float) -> void:
	for nome in piscando:
		var l: PointLight2D = luzes[nome]
		if piscando[nome] > 0.0:
			piscando[nome] -= delta
			l.energy = 0.15
		else:
			l.energy = 1.0 if nome == "guarita" else 1.05
			if randf() < 0.0025:
				piscando[nome] = randf_range(0.04, 0.14)
	for i in LAMP_X.size():
		var alvo_e := 1.0 if lampadas[i] else 0.0
		luz_lamp[i].energy = alvo_e
	luz_micro.energy = 0.75 if micro_ligado else 0.0
	luzes["crt"].energy = 0.5 + 0.1 * sin(Time.get_ticks_msec() * 0.02)


# ================= ferramentas da historia =================

func espera(s: float) -> void:
	await get_tree().create_timer(s).timeout


func andar_ate(x: float) -> void:
	auto_alvo = x
	await chegou


func usar(id: String) -> void:
	alvo = id
	controle = true
	while true:
		var r: String = await usado
		if r == id:
			break
	controle = false
	alvo = ""


func chegar(a: float, b: float) -> void:
	alvo = "patio"
	controle = true
	while not (jx >= a and jx <= b):
		await get_tree().process_frame
	controle = false
	alvo = ""


func fala(quem: String, texto: String, radio := false) -> void:
	fala_ativa = true
	fala_pular = false
	var cor := "#9fd0a2" if radio else "#f2d16b"
	var nome := ("[rádio] " + quem) if radio else quem
	legenda_txt.text = "[color=%s]%s:[/color] %s" % [cor, nome, texto]
	legenda_txt.visible_characters = 0
	legenda.visible = true
	var total := legenda_txt.get_total_character_count()
	var c := float(nome.length() + 2)
	while c < total:
		if fala_pular:
			break
		c += get_process_delta_time() * 42.0
		legenda_txt.visible_characters = int(c)
		await get_tree().process_frame
	fala_pular = false
	legenda_txt.visible_characters = -1
	var segura: float = max(1.4, texto.length() * 0.05)
	var tt := 0.0
	while tt < segura and not fala_pular:
		tt += get_process_delta_time()
		await get_tree().process_frame
	fala_pular = false
	legenda.visible = false
	fala_ativa = false
	await espera(0.18)


func radio(texto: String) -> void:
	som("radio_click", -8.0)
	loops["chiado"].play()
	await fala("Seu Valdir", texto, true)
	loops["chiado"].stop()
	som("radio_click", -10.0, 0.9)


func tremor(forca: float, dur: float) -> void:
	tremor_forca = forca
	tremor_t = dur


func tarefa_add(id: String, texto: String) -> void:
	tarefas.append({"id": id, "texto": texto, "feita": false})
	_mostrar_tarefas()
	painel.visible = true
	painel.modulate = Color(2, 2, 1.4)
	create_tween().tween_property(painel, "modulate", Color.WHITE, 0.6)


func tarefa_ok(id: String) -> void:
	for t in tarefas:
		if t["id"] == id:
			t["feita"] = true
			t["quando"] = Time.get_ticks_msec()
	_mostrar_tarefas()
	# a tarefa feita fica riscada por um instante e depois some do painel
	get_tree().create_timer(1.6).timeout.connect(_mostrar_tarefas)


func _mostrar_tarefas() -> void:
	for c in caixa_tarefas.get_children():
		caixa_tarefas.remove_child(c)
		c.queue_free()
	var agora := Time.get_ticks_msec()
	for t in tarefas:
		var feita: bool = t["feita"]
		if feita and agora - int(t.get("quando", 0)) > 1500:
			continue
		var l := _label(("[x] " if feita else "[ ] ") + t["texto"], 16, Color("5d6675") if feita else Color("e8e0cc"))
		caixa_tarefas.add_child(l)
	painel.reset_size()


func mostrar_cartao(a: String, b: String) -> void:
	cartao_a.text = a
	cartao_b.text = b
	var tw := create_tween()
	tw.tween_property(cartao, "modulate:a", 1.0, 0.9)
	tw.tween_interval(2.2)
	tw.tween_property(cartao, "modulate:a", 0.0, 0.9)
	await tw.finished


func fade_para(a: float, dur: float) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", a, dur)
	await tw.finished


func volume_para(p: Node, db: float, dur: float) -> void:
	create_tween().tween_property(p, "volume_db", db, dur)


# ================= a historia =================

func _comecar() -> void:
	if not no_titulo:
		return
	no_titulo = false
	var tw := create_tween()
	tw.tween_property(titulo, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func(): titulo.visible = false)
	volume_para(loops["tema"], -40.0, 2.5)
	get_tree().create_timer(2.6).timeout.connect(func(): loops["tema"].stop())
	historia()


func _reiniciar() -> void:
	get_tree().reload_current_scene()


func historia() -> void:
	loops["vento"].play()
	loops["rua"].play()
	loops["hum_g"].play()
	loops["hum_c"].play()
	await espera(1.0)
	await mostrar_cartao("22:47", "Escola Estadual Prof.ª Iracema Lopes")
	await andar_ate(44.0)
	await espera(0.3)
	som("portao", -4.0)
	portao_aberto = true
	await espera(1.0)
	await andar_ate(96.0)
	portao_aberto = false
	som("portao", -12.0, 1.2)
	limite_esq = 80.0
	volume_para(loops["rua"], -24.0, 4.0)
	await fala("Davi", "Primeira noite. É só bater o ponto e não dormir.")
	tarefa_add("ponto", "Bater o ponto na guarita")
	await usar("ponto")
	som("ponto", -2.0)
	tarefa_ok("ponto")
	await espera(0.8)
	vulto_monitor = true
	await radio("Davi? Aqui é o Valdir, da Sentinela. Chegou certinho?")
	vulto_monitor = false
	await fala("Davi", "Cheguei. Tá tudo fechado.")
	await radio("Beleza. Acende as luz do pátio, esquenta tua janta e faz a ronda. Moleza.")
	tarefa_add("luzes", "Acender as luzes do pátio")
	tarefa_add("marmita", "Esquentar a marmita na cantina")
	await usar("quadro")
	som("disjuntor", -2.0)
	await espera(0.5)
	# as lampadas acendem uma por uma; a camera acompanha
	foco_x = jx
	create_tween().tween_property(self, "foco_x", 690.0, 2.6).set_trans(Tween.TRANS_SINE)
	for i in LAMP_X.size():
		await espera(0.55)
		lampadas[i] = true
		som2d("lampada", Vector2(LAMP_X[i], 36), -6.0)
		if i == 4:
			crianca_visivel = true
	await espera(1.4)
	som("subida", -10.0)
	drone_alvo = -18.0
	await espera(1.2)
	lampadas[4] = false
	som2d("crianca_passos", Vector2(830, 140), -2.0)
	await espera(0.4)
	crianca_visivel = false
	await espera(0.3)
	lampadas[4] = true
	await espera(0.6)
	create_tween().tween_property(self, "foco_x", jx + 5.0, 1.4).set_trans(Tween.TRANS_SINE)
	await espera(1.4)
	foco_x = -1.0
	drone_alvo = -30.0
	await fala("Davi", "...Oi?")
	await espera(0.9)
	await fala("Davi", "Tem alguém aí?")
	await espera(1.5)
	await fala("Davi", "Gato. Deve ser gato.")
	tarefa_ok("luzes")
	drone_alvo = -40.0
	await usar("micro")
	jdir = 1
	micro_ligado = true
	await espera(1.0)
	await radio("Ah, Davi. Uma coisa.")
	await radio("Se ouvir criança, é gato.")
	await fala("Davi", "...")
	await radio("E não sobe no terceiro andar depois das duas. Combinado?")
	await fala("Davi", "Por quê?")
	loops["chiado"].volume_db = -12.0
	loops["chiado"].play()
	await espera(2.0)
	loops["chiado"].stop()
	loops["chiado"].volume_db = -22.0
	await espera(0.6)
	micro_ligado = false
	som("micro_ding", -6.0)
	tarefa_ok("marmita")
	hora = "00:31"
	await espera(0.8)
	torneira_aberta = true
	await espera(1.6)
	await fala("Davi", "Eu não abri essa torneira.")
	tarefa_add("torneira", "Fechar a torneira")
	await usar("torneira")
	torneira_aberta = false
	tarefa_ok("torneira")
	await espera(2.0)
	hora = "01:47"
	som("sinal", 0.0)
	tremor(0.6, 2.0)
	drone_alvo = -20.0
	await espera(3.0)
	await fala("Davi", "O sinal? Uma hora dessas?")
	tarefa_add("patio", "Ver o que foi isso no pátio")
	await chegar(560.0, 680.0)
	tarefa_ok("patio")
	await espera(0.5)
	await fala("Davi", "...")
	await primeira_pessoa()
	await tela_fim()


func primeira_pessoa() -> void:
	await fade_para(1.0, 0.25)
	pp.iniciar()
	painel.visible = false
	loops["coracao"].play()
	drone_alvo = -12.0
	await fade_para(0.0, 0.4)
	await espera(2.8)
	pp.mudar_fase(2)
	await espera(1.8)
	# silencio antes do impacto
	drone_alvo = -60.0
	loops["drone"].volume_db = -60.0
	loops["coracao"].stop()
	for n in ["vento", "rua", "hum_g", "hum_c"]:
		loops[n].volume_db = -60.0
	await espera(0.55)
	pp.mudar_fase(3)
	som("susto", 2.0)
	await espera(0.9)
	fade.color.a = 1.0
	pp.visible = false
	for n in loops:
		loops[n].stop()
	await espera(1.6)


func tela_fim() -> void:
	fim.visible = true
	fim.modulate.a = 0.0
	loops["tema"].volume_db = -9.0
	loops["tema"].play()
	create_tween().tween_property(fim, "modulate:a", 1.0, 1.2)


# ================= desenhos da interface =================

class JoyVis extends Node2D:
	var m

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if m == null or not m.controle:
			return
		if m.joy_idx >= 0:
			draw_arc(m.joy_origem, 16, 0, TAU, 24, Color(1, 1, 1, 0.35), 1.0)
			var dx: float = clamp(m.joy_pos.x - m.joy_origem.x, -16.0, 16.0)
			draw_circle(m.joy_origem + Vector2(dx, 0), 6, Color(1, 1, 1, 0.45))
		else:
			var c := Vector2(34, 152)
			draw_arc(c, 15, 0, TAU, 24, Color(1, 1, 1, 0.16), 1.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-11, 0), c + Vector2(-6, -4), c + Vector2(-6, 4)]), Color(1, 1, 1, 0.25))
			draw_colored_polygon(PackedVector2Array([c + Vector2(11, 0), c + Vector2(6, -4), c + Vector2(6, 4)]), Color(1, 1, 1, 0.25))


class Marcador extends Node2D:
	var m
	var t := 0.0

	func _process(d: float) -> void:
		t += d
		queue_redraw()

	func _draw() -> void:
		if m == null or not m.controle or m.alvo == "":
			return
		var a: Dictionary = m.ALVOS[m.alvo]
		var esq: float = m.camera.get_screen_center_position().x - 160.0
		var sx: float = float(a["x"]) - esq
		var sy: float = float(a["y"]) + sin(t * 4.0) * 2.0
		var cor := Color("f2d16b")
		if sx > 10 and sx < 310:
			draw_colored_polygon(PackedVector2Array([Vector2(sx - 5, sy - 6), Vector2(sx + 5, sy - 6), Vector2(sx, sy)]), cor)
			draw_polyline(PackedVector2Array([Vector2(sx - 5, sy - 6), Vector2(sx + 5, sy - 6), Vector2(sx, sy), Vector2(sx - 5, sy - 6)]), Color(0, 0, 0, 0.8), 1.0)
		else:
			var x := 306.0 if sx >= 310 else 14.0
			var s := 1.0 if sx >= 310 else -1.0
			var y := 90.0 + sin(t * 4.0) * 2.0
			x += s * sin(t * 5.0) * 2.0
			draw_colored_polygon(PackedVector2Array([Vector2(x + 6 * s, y), Vector2(x - 2 * s, y - 6), Vector2(x - 2 * s, y + 6)]), cor)
