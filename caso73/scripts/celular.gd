extends Node
## O celular do jogador (estilo "Garagem de Mistvale"): conversas por mensagem que andam junto com a historia.
## Contatos: Rafa, Mãe, Bella Napoli. Dentro da casa quase nao tem sinal: a mensagem fica "presa" e chega
## quando voce vai para a frente/rua. A excecao e o que nao devia chegar: de madrugada, as mensagens
## do "Rafa" chegam SEM sinal nenhum. No amanhecer, o Rafa diz que o celular dele morreu as oito.
##
## API (main): msg(contato, texto, respostas, depois, sem_sinal) | historico(...) | hora = "22:14"

const CONTATOS := ["Rafa", "Mãe", "Bella Napoli"]
const ZONAS_SINAL := ["frente", "rua", "frente_viz", "quintal"]

var m: Node
var ativo := false              # aparece o botao (depois que a historia comeca)
var hora := "20:04"
var conversas := {}             # contato -> Array[{eu, txt, hora}]
var nao_lidas := {}             # contato -> int
var respostas := {}             # contato -> {"op": Array, "depois": Array}
var _fila: Array = []           # mensagens esperando sinal
var aberto := false
var _aberto_em := ""            # "" = lista de conversas
var _ui: Control
var _botao: Button
var _tela: PanelContainer
var _toast: PanelContainer
var _toast_lbl: Label
var _toast_t := 0.0
var _ctrl_antes := true
## Ferramentas do celular: lanterna fraca (gasta a bateria do celular) e camera.
## A camera ve o que o olho nao ve: de madrugada, as vezes tem alguem no fundo da foto.
var bateria_cel := 0.64
var luz_cel: SpotLight3D
var luz_on := false
var fotos := 0
var _foto_vulto_em := -999.0
var _tirando := false
var forcar_vulto := false   # testes


func _init(main: Node) -> void:
	m = main
	for c in CONTATOS:
		conversas[c] = []
		nao_lidas[c] = 0


func _ready() -> void:
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.hud.add_child(_ui)
	_botao = Button.new()
	_botao.focus_mode = Control.FOCUS_NONE
	_botao.add_theme_font_size_override("font_size", 13)
	_botao.custom_minimum_size = Vector2(64, 34)
	_estilo(_botao, Color(0.06, 0.06, 0.08, 0.75), Color(0.6, 0.6, 0.65, 0.7))
	_botao.pressed.connect(abrir)
	_ui.add_child(_botao)
	_toast = PanelContainer.new()
	_estilo_painel(_toast, Color(0.95, 0.95, 0.97, 0.95), 8)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_lbl = Label.new()
	_toast_lbl.add_theme_font_size_override("font_size", 13)
	_toast_lbl.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_lbl.custom_minimum_size.x = 300
	_toast.add_child(_toast_lbl)
	_toast.visible = false
	_ui.add_child(_toast)


func _estilo(b: Button, fundo: Color, borda: Color) -> void:
	for nome in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = fundo if nome != "pressed" else fundo.lightened(0.2)
		sb.border_color = borda
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		b.add_theme_stylebox_override(nome, sb)


func _estilo_painel(p: PanelContainer, cor: Color, raio: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = cor
	sb.set_corner_radius_all(raio)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)


func tem_sinal() -> bool:
	if m.jog == null:
		return false
	return m._zona(m.jog.global_position) in ZONAS_SINAL


func total_nao_lidas() -> int:
	var n := 0
	for c in nao_lidas:
		n += int(nao_lidas[c])
	return n


# ---------------------------------------------------------------- mensagens

## Mensagem ja trocada antes (sem notificacao). eu=true: mensagem do jogador.
func historico(contato: String, texto: String, eu := false, h := "") -> void:
	conversas[contato].append({"eu": eu, "txt": texto, "hora": h if h != "" else hora})


## Mensagem nova. respostas: opcoes do jogador; depois[i]: o que o contato responde depois da opcao i.
## sem_sinal: chega mesmo sem sinal (as do "Rafa" de madrugada).
func msg(contato: String, texto: String, resp: Array = [], depois: Array = [], sem_sinal := false) -> void:
	var item := {"c": contato, "txt": texto, "resp": resp, "depois": depois}
	if sem_sinal or tem_sinal():
		_entregar(item)
	else:
		_fila.append(item)


func _entregar(item: Dictionary) -> void:
	var c: String = item["c"]
	conversas[c].append({"eu": false, "txt": item["txt"], "hora": hora})
	if not (item["resp"] as Array).is_empty():
		respostas[c] = {"op": item["resp"], "depois": item["depois"]}
	if aberto and _aberto_em == c:
		_mostrar_conversa(c)
	else:
		nao_lidas[c] = int(nao_lidas[c]) + 1
	m.som("notificacao", -8)
	_mostrar_toast("%s: %s" % [c, item["txt"]])
	if m.analise != null:
		m.analise.marcar("evento", "msg_" + c)
	print("CELULAR ", c, ": ", item["txt"])


func _mostrar_toast(t: String) -> void:
	_toast_lbl.text = t if t.length() < 90 else t.substr(0, 87) + "..."
	_toast.visible = true
	_toast_t = 4.0


func _process(dt: float) -> void:
	var tam := _ui.get_viewport_rect().size
	# mensagens presas: chegam quando tem sinal
	if not _fila.is_empty() and tem_sinal():
		_entregar(_fila.pop_front())
	var livre: bool = ativo and m.hud.controles_visiveis and m.jog.controle and not m.escondido and not m.lendo
	_botao.visible = livre and not aberto
	var n := total_nao_lidas()
	_botao.text = "CELULAR" + (" (%d)" % n if n > 0 else "")
	_botao.size = _botao.get_combined_minimum_size()
	_botao.position = Vector2(tam.x - _botao.size.x - 72, 16)
	var pisca := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.008) if n > 0 else 1.0
	_botao.modulate = Color(1, 0.92, 0.75, pisca) if n > 0 else Color(1, 1, 1, 0.8)
	if _toast_t > 0.0:
		_toast_t -= dt
		_toast.size = _toast.get_combined_minimum_size()
		_toast.position = Vector2(tam.x / 2.0 - _toast.size.x / 2.0, 56)
		_toast.modulate.a = clampf(_toast_t * 2.0, 0.0, 1.0)
		if _toast_t <= 0.0:
			_toast.visible = false
	# o jogo nao para com o celular aberto (ela pode chegar). So nao anda.
	if aberto and (m._pego or m.lendo):
		fechar()
	if luz_on:
		bateria_cel = maxf(0.05, bateria_cel - dt / 1100.0)
		if bateria_cel <= 0.05:
			_luz(false)
			m.fala("", "Bateria fraca. A lanterna do celular desligou sozinha.")


# ---------------------------------------------------------------- tela do celular

func abrir() -> void:
	if aberto:
		return
	aberto = true
	_ctrl_antes = m.jog.controle
	m.jog.controle = false
	m.hud.controles_visiveis = false
	m.som("clique", -14)
	_aberto_em = ""
	_montar()
	_mostrar_lista()


func fechar() -> void:
	if not aberto:
		return
	aberto = false
	if _tela != null:
		_tela.queue_free()
		_tela = null
	m.hud.controles_visiveis = true
	m.jog.controle = true


var _corpo: VBoxContainer
var _titulo: Label
var _rodape: VBoxContainer
var _rolagem: ScrollContainer


func _montar() -> void:
	var tam := _ui.get_viewport_rect().size
	_tela = PanelContainer.new()
	_estilo_painel(_tela, Color(0.97, 0.97, 0.98), 14)
	var alt := minf(tam.y - 24.0, 420.0)
	_tela.custom_minimum_size = Vector2(minf(300.0, tam.x * 0.5), alt)
	_tela.size = _tela.custom_minimum_size
	_tela.position = Vector2(tam.x - _tela.size.x - 20, (tam.y - alt) / 2.0)
	_ui.add_child(_tela)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_tela.add_child(vb)
	# barra de status: hora e sinal
	var st := HBoxContainer.new()
	vb.add_child(st)
	var lh := _rotulo(hora, 11, Color(0.2, 0.2, 0.25))
	lh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st.add_child(lh)
	st.add_child(_rotulo("▂▄▆ 4G" if tem_sinal() else "SEM SINAL", 11, Color(0.2, 0.2, 0.25) if tem_sinal() else Color(0.75, 0.2, 0.15)))
	st.add_child(_rotulo("   %d%%" % int(bateria_cel * 100.0), 11, Color(0.75, 0.2, 0.15) if bateria_cel < 0.15 else Color(0.2, 0.2, 0.25)))
	var topo := HBoxContainer.new()
	vb.add_child(topo)
	var voltar := Button.new()
	voltar.text = "<"
	voltar.focus_mode = Control.FOCUS_NONE
	voltar.custom_minimum_size = Vector2(36, 30)
	_estilo(voltar, Color(0.9, 0.9, 0.93), Color(0.8, 0.8, 0.85))
	voltar.add_theme_color_override("font_color", Color(0.2, 0.3, 0.7))
	voltar.pressed.connect(func() -> void:
		if _aberto_em == "":
			fechar()
		else:
			_aberto_em = ""
			_mostrar_lista())
	topo.add_child(voltar)
	_titulo = _rotulo("Mensagens", 15, Color(0.1, 0.1, 0.15))
	_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(_titulo)
	var fechar_b := Button.new()
	fechar_b.text = "FECHAR"
	fechar_b.focus_mode = Control.FOCUS_NONE
	_estilo(fechar_b, Color(0.9, 0.9, 0.93), Color(0.8, 0.8, 0.85))
	fechar_b.add_theme_color_override("font_color", Color(0.3, 0.3, 0.35))
	fechar_b.add_theme_font_size_override("font_size", 11)
	fechar_b.pressed.connect(fechar)
	topo.add_child(fechar_b)
	_rolagem = ScrollContainer.new()
	_rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(_rolagem)
	_corpo = VBoxContainer.new()
	_corpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_corpo.add_theme_constant_override("separation", 6)
	_rolagem.add_child(_corpo)
	_rodape = VBoxContainer.new()
	_rodape.add_theme_constant_override("separation", 4)
	vb.add_child(_rodape)


func _rotulo(t: String, tam: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	return l


func _limpar() -> void:
	for n in _corpo.get_children():
		n.queue_free()
	for n in _rodape.get_children():
		n.queue_free()


func _mostrar_lista() -> void:
	_limpar()
	_titulo.text = "Mensagens"
	# ferramentas
	var ferr := HBoxContainer.new()
	ferr.add_theme_constant_override("separation", 6)
	_corpo.add_child(ferr)
	for nome in ["LANTERNA: " + ("ON" if luz_on else "OFF"), "CÂMERA"]:
		var fb := Button.new()
		fb.text = nome
		fb.focus_mode = Control.FOCUS_NONE
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.add_theme_font_size_override("font_size", 12)
		fb.add_theme_color_override("font_color", Color(0.1, 0.1, 0.15))
		fb.add_theme_color_override("font_hover_color", Color(0.1, 0.1, 0.15))
		_estilo(fb, Color(1.0, 0.95, 0.75) if (luz_on and nome.begins_with("L")) else Color(0.9, 0.92, 0.95), Color(0.75, 0.75, 0.8))
		if nome.begins_with("L"):
			fb.pressed.connect(func() -> void:
				_luz(not luz_on)
				_mostrar_lista())
		else:
			fb.pressed.connect(tirar_foto)
		ferr.add_child(fb)
	for c in CONTATOS:
		var conv: Array = conversas[c]
		if conv.is_empty():
			continue
		var b := Button.new()
		var ult: String = conv[-1]["txt"]
		var n: int = nao_lidas[c]
		b.text = "%s%s\n%s" % [c, ("   (%d nova%s)" % [n, "s" if n > 1 else ""]) if n > 0 else "", ult if ult.length() < 34 else ult.substr(0, 32) + "..."]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", Color(0.1, 0.1, 0.15))
		b.add_theme_color_override("font_hover_color", Color(0.1, 0.1, 0.15))
		b.add_theme_color_override("font_pressed_color", Color(0.1, 0.1, 0.15))
		_estilo(b, Color(0.88, 0.9, 1.0) if n > 0 else Color(0.93, 0.93, 0.95), Color(0.8, 0.8, 0.85))
		b.pressed.connect(func() -> void:
			_aberto_em = c
			_mostrar_conversa(c))
		_corpo.add_child(b)
	if _corpo.get_child_count() == 0:
		_corpo.add_child(_rotulo("Nenhuma mensagem.", 12, Color(0.4, 0.4, 0.45)))


func _mostrar_conversa(c: String) -> void:
	_limpar()
	_titulo.text = c
	nao_lidas[c] = 0
	for item in conversas[c]:
		var eu: bool = item["eu"]
		var linha := HBoxContainer.new()
		linha.alignment = BoxContainer.ALIGNMENT_END if eu else BoxContainer.ALIGNMENT_BEGIN
		var bolha := PanelContainer.new()
		_estilo_painel(bolha, Color(0.27, 0.47, 0.92) if eu else Color(0.88, 0.88, 0.9), 10)
		var l := _rotulo(str(item["txt"]), 12, Color.WHITE if eu else Color(0.1, 0.1, 0.12))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 170
		bolha.add_child(l)
		linha.add_child(bolha)
		_corpo.add_child(linha)
		var lh := _rotulo(str(item["hora"]), 9, Color(0.5, 0.5, 0.55))
		lh.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if eu else HORIZONTAL_ALIGNMENT_LEFT
		_corpo.add_child(lh)
	if respostas.has(c):
		var r: Dictionary = respostas[c]
		var ops: Array = r["op"]
		for i in ops.size():
			var b := Button.new()
			b.text = str(ops[i])
			b.focus_mode = Control.FOCUS_NONE
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.add_theme_font_size_override("font_size", 12)
			_estilo(b, Color(0.27, 0.47, 0.92), Color(0.2, 0.35, 0.8))
			var idx := i
			b.pressed.connect(func() -> void: responder(c, idx))
			_rodape.add_child(b)
	await m.get_tree().process_frame
	if _rolagem != null and is_instance_valid(_rolagem):
		_rolagem.scroll_vertical = int(_rolagem.get_v_scroll_bar().max_value)


## O jogador escolheu uma resposta.
func responder(c: String, i: int) -> void:
	if not respostas.has(c):
		return
	var r: Dictionary = respostas[c]
	respostas.erase(c)
	var ops: Array = r["op"]
	var dep: Array = r["depois"]
	conversas[c].append({"eu": true, "txt": ops[i], "hora": hora})
	if aberto and _aberto_em == c:
		_mostrar_conversa(c)
	if i < dep.size() and str(dep[i]) != "":
		await m.espera(randf_range(2.0, 4.0))
		msg(c, str(dep[i]), [], [], true)


## Testes: responde sozinho a primeira opcao pendente.
func auto_responder() -> void:
	for c in respostas.keys():
		responder(c, 0)


## Abre o celular numa conversa durante uma cena (sem mexer no controle).
func mostrar(c: String) -> void:
	if aberto:
		return
	aberto = true
	_montar()
	_aberto_em = c
	_mostrar_conversa(c)


func fechar_mostrar() -> void:
	if _tela != null:
		_tela.queue_free()
		_tela = null
	aberto = false


func entregar_tudo() -> void:
	while not _fila.is_empty():
		_entregar(_fila.pop_front())


# ---------------------------------------------------------------- ferramentas

func _luz(ligar: bool) -> void:
	if ligar and bateria_cel <= 0.05:
		m.som("clique", -14)
		return
	if luz_cel == null:
		luz_cel = SpotLight3D.new()
		luz_cel.light_color = Color(0.85, 0.9, 1.0)
		luz_cel.light_energy = 1.1
		luz_cel.spot_range = 6.5
		luz_cel.spot_angle = 38.0
		luz_cel.spot_attenuation = 1.6
		luz_cel.light_specular = 0.0
		m.jog.camera.add_child(luz_cel)
		luz_cel.position = Vector3(0.15, -0.15, 0)
	luz_on = ligar
	luz_cel.visible = ligar
	m.som("clique", -10)
	m.analise.marcar("evento", "luz_cel_" + ("on" if ligar else "off"))


## Tira uma foto do que esta na frente. De madrugada (e com calma entre uma e outra),
## a foto pode mostrar alguem parado no escuro que nao esta la.
func tirar_foto() -> void:
	if _tirando:
		return
	_tirando = true
	fechar()
	m.jog.controle = false
	await m.get_tree().process_frame
	fotos += 1
	m.memoria.fotografou()
	var vulto: Node3D = null
	var agora := Time.get_ticks_msec() / 1000.0
	var madrugada := hora >= "22" or hora < "06"
	if forcar_vulto or madrugada and agora - _foto_vulto_em > 70.0 and randf() < (0.6 if fotos == 1 else 0.35):
		vulto = _vulto_na_foto()
		if vulto != null:
			_foto_vulto_em = agora
	# o flash ilumina o comodo na foto
	var flash_luz := OmniLight3D.new()
	flash_luz.light_color = Color(0.92, 0.95, 1.0)
	flash_luz.light_energy = 2.2
	flash_luz.omni_range = 8.0
	m.jog.camera.add_child(flash_luz)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := m.get_viewport().get_texture().get_image()
	flash_luz.queue_free()
	var com_vulto := vulto != null
	if com_vulto:
		vulto.queue_free()
	m.som("clique", -2)
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.9)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(flash)
	var tw := flash.create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.35)
	tw.tween_callback(flash.queue_free)
	await m.espera(0.4)
	m.lendo = true
	var leg := "Nada. Só o escuro e o granulado da câmera."
	if com_vulto:
		leg = "Lá no fundo da foto, alguém em pé. Alto demais. Você olha pra frente: não tem ninguém."
		print("FOTO VULTO")
	print("FOTO ", fotos)
	m.analise.marcar("evento", "foto" + ("_vulto" if com_vulto else ""))
	await m.hud.mostrar_imagem(ImageTexture.create_from_image(img), leg)
	if com_vulto:
		m.medo.forcar(0.8, 2.0)
	m.lendo = false
	m.jog.controle = true
	_tirando = false


func _vulto_na_foto() -> Node3D:
	var cam: Camera3D = m.jog.camera
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	var de: Vector3 = cam.global_position
	for dist in [4.5, 3.4, 2.6, 2.0]:
		var para: Vector3 = de + f * dist
		var q := PhysicsRayQueryParameters3D.create(de, para + f * 0.5)
		q.exclude = [m.jog.get_rid()]
		q.collision_mask = 1   # so paredes e moveis (nao as areas de interacao)
		var hit: Dictionary = m.jog.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			var piso: float = 0.0 if de.y < m.casa.Y2 + 0.5 else m.casa.Y2
			var v: Node3D = m.casa.modelo("coisa_foto", m.casa.COISA, 2.15, Vector3(para.x, piso, para.z), 0)
			PS1.tingir(v, Color(0.35, 0.33, 0.32))
			v.rotation.y = atan2(de.x - para.x, de.z - para.z)
			return v
	return null
