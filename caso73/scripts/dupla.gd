extends Node
## Modo em dupla: NOITE EM DUPLA. Dois jogadores, a mesma casa escura, a mesma Coisa.
## Sala por codigo (rede.gd + servidor/relay.js). O dono da sala (host) roda a IA da Coisa;
## o convidado so recebe a posicao dela. Cada um roda o proprio jogador.
## Sincronizado: posicao/lanterna do parceiro, a Coisa, itens pegos (mesma sorte pela semente),
## fusiveis postos, cadeado, barulho (o convidado correndo chama a Coisa do host), "ela te pegou".
## NAO sincronizado ainda: luzes/portas/escondidos, voz falsa e "casa muda" (so no host), paginas lidas.

var m: Node
var rede: Node
var ativa := false
var convidado := false
var semente := 0
var codigo_sala := ""
var remoto: Node3D
var remoto_pos := Vector3.ZERO
var remoto_yaw := 0.0
var remoto_lant := true
var remoto_corre := false
var _visto_remoto := false
var _t_env := 0.0
var _luz_r: SpotLight3D
var _nome: Label3D
var _ui: Control
var _status: Label
var _inicio_ok := false
var _falhou := ""
var _pego_t := 0.0
var remoto_esc := false
var _portas: Array[Node3D] = []
var _p_env: Array[float] = []
var _p_rec: Array[float] = []
var _p_alvo := {}
var _objs: Array[Node3D] = []
var _t_obj := 0.0
var _passo_t := 0.0
var _ult_remoto := Vector3.ZERO
var _fila_pag: Array[int] = []
var _passos: Array[AudioStream] = []
var _som_passo: AudioStreamPlayer3D


func _init(main: Node) -> void:
	m = main


func _ready() -> void:
	rede = load("res://scripts/rede.gd").new()
	add_child(rede)
	rede.recebido.connect(_recebido)
	rede.parceiro_saiu.connect(_perdeu_parceiro.bind("O parceiro saiu da sala."))
	rede.caiu.connect(_perdeu_parceiro.bind("Conexão perdida."))


## O parceiro sumiu: o jogo continua sozinho. Se era o convidado, a Coisa passa a rodar aqui.
func _perdeu_parceiro(texto: String) -> void:
	if not ativa:
		return
	_visto_remoto = false
	if remoto != null:
		remoto.visible = false
	convidado = false
	_aviso(texto + " Você segue sozinho.")


func _aviso(t: String) -> void:
	if ativa:
		m.hud.cartao("", t, 3.0)


# ---------------------------------------------------------------- lobby

## Tela de sala. Devolve true quando os dois estao dentro e a semente combinada.
## Se der erro, continua na tela (pode tentar de novo ou trocar o endereco do servidor).
func lobby() -> bool:
	var auto := OS.get_environment("CASO73_DUPLA")     # testes: "host" | "guest"
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.hud.add_child(_ui)
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.92)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(fundo)
	# margem: fica longe da barra de status e da borda de baixo do celular
	var mg := MarginContainer.new()
	mg.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mg.add_theme_constant_override("margin_" + lado, 40)
	mg.add_theme_constant_override("margin_top", 36)
	mg.add_theme_constant_override("margin_bottom", 16)
	_ui.add_child(mg)
	var caixa := VBoxContainer.new()
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.add_theme_constant_override("separation", 8)
	mg.add_child(caixa)
	var t := Label.new()
	t.text = "NOITE EM DUPLA"
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(t)
	_status = Label.new()
	_status.text = "Crie uma sala e passe o código, ou digite o código do amigo e entre."
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Color(0.85, 0.7, 0.55))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caixa.add_child(_status)
	var linha := HBoxContainer.new()
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	linha.add_theme_constant_override("separation", 10)
	caixa.add_child(linha)
	var escolha := [""]
	var bs: Array[Button] = []
	var b_criar := _botao("CRIAR SALA", escolha, bs)
	linha.add_child(b_criar)
	var campo := LineEdit.new()
	campo.placeholder_text = "CÓDIGO"
	campo.max_length = 4
	campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	campo.custom_minimum_size = Vector2(110, 32)
	campo.add_theme_font_size_override("font_size", 16)
	linha.add_child(campo)
	linha.add_child(_botao("ENTRAR", escolha, bs))
	var srv_lbl := Label.new()
	srv_lbl.text = "Sem servidor: os dois no MESMO Wi-Fi (ou um celular de roteador). Para jogar pela internet, ponha o endereço wss:// de um servidor:"
	srv_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	srv_lbl.add_theme_font_size_override("font_size", 11)
	srv_lbl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	srv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(srv_lbl)
	var srv := LineEdit.new()
	srv.text = rede.url
	srv.placeholder_text = "(vazio = mesmo Wi-Fi)"
	srv.alignment = HORIZONTAL_ALIGNMENT_CENTER
	srv.custom_minimum_size = Vector2(380, 28)
	srv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	srv.add_theme_font_size_override("font_size", 11)
	caixa.add_child(srv)
	var b_voltar := _botao("VOLTAR", escolha, bs)
	b_voltar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	caixa.add_child(b_voltar)

	var pronto := [false]
	var inicio_recebido := [false]
	rede.erro.connect(func(txt: String) -> void: _falhou = txt)
	rede.sala_criada.connect(func(c: String) -> void:
		codigo_sala = c
		_status.text = ("CÓDIGO DA SALA:  %s\nPasse para o amigo. Ele precisa estar no mesmo Wi-Fi que você. Aguardando..." if rede.url == "" else "CÓDIGO DA SALA:  %s\nPasse para o amigo. Aguardando...") % c
		var arq := OS.get_environment("CASO73_SALA_ARQ")
		if arq != "":
			var f := FileAccess.open(arq, FileAccess.WRITE)
			f.store_string(c)
			f.close())
	rede.entrou_na_sala.connect(func() -> void: _status.text = "Dentro da sala. Aguardando o dono começar...")
	rede.parceiro_entrou.connect(func() -> void:
		semente = randi()
		rede.enviar({"k": "inicio", "s": semente})
		_status.text = "Amigo entrou! Começando..."
		pronto[0] = true)
	rede.recebido.connect(func(d: Dictionary) -> void:
		if d.get("k", "") == "inicio":
			semente = int(d.get("s", 0))
			inicio_recebido[0] = true)

	while true:
		var modo := ""
		var cod_entrar := ""
		if auto == "host":
			modo = "criar"
		elif auto == "guest":
			modo = "entrar"
			var arq2 := OS.get_environment("CASO73_SALA_ARQ")
			for i in 200:
				if FileAccess.file_exists(arq2) and FileAccess.get_file_as_string(arq2).length() == 4:
					break
				await get_tree().create_timer(0.1).timeout
			cod_entrar = FileAccess.get_file_as_string(arq2)
		escolha[0] = ""
		while modo == "":
			await get_tree().process_frame
			match escolha[0]:
				"VOLTAR":
					rede.desconectar()
					_fim_lobby()
					return false
				"CRIAR SALA":
					modo = "criar"
				"ENTRAR":
					cod_entrar = campo.text.to_upper().strip_edges()
					if cod_entrar.length() != 4:
						_status.text = "Digite o código de 4 letras do amigo e toque ENTRAR."
						escolha[0] = ""
					else:
						modo = "entrar"
		# endereco do servidor: guarda o que a pessoa digitou
		var u := srv.text.strip_edges()
		if u != rede.url:
			rede.url = u
			var cfg := ConfigFile.new()
			cfg.set_value("rede", "url", u)
			cfg.save("user://rede.cfg")
		for b in bs:
			b.disabled = b != b_voltar
		campo.editable = false
		srv.editable = false
		_falhou = ""
		pronto[0] = false
		inicio_recebido[0] = false
		convidado = modo == "entrar"
		if rede.url == "":
			_status.text = "Procurando a sala no Wi-Fi..." if convidado else "Abrindo a sala..."
			if convidado:
				rede.entrar_lan(cod_entrar)
			else:
				rede.criar_lan()
		else:
			_status.text = "Conectando a %s ..." % rede.url
			rede.conectar()
			if convidado:
				rede.entrar_sala(cod_entrar)
			else:
				rede.criar_sala()
		var limite := 0.0
		escolha[0] = ""
		while _falhou == "" and not (inicio_recebido[0] if convidado else pronto[0]):
			await get_tree().process_frame
			limite += get_process_delta_time()
			if escolha[0] == "VOLTAR":
				rede.desconectar()
				_fim_lobby()
				return false
			if limite > 600.0:
				_falhou = "ninguém entrou em 10 minutos"
		if _falhou == "":
			break
		# deu erro: fica na tela para tentar de novo
		rede.desconectar()
		var dica := ""
		if _falhou.begins_with("não consegui conectar") and rede.url != "":
			dica = "\nO servidor da dupla precisa estar no ar. Confira o endereço abaixo (começa com wss://)."
		_status.text = "Erro: %s%s" % [_falhou, dica]
		for b in bs:
			b.disabled = false
		campo.editable = true
		srv.editable = true
		if auto != "":
			_fim_lobby()
			return false
	await get_tree().create_timer(0.8).timeout
	_fim_lobby()
	ativa = true
	return true


func _botao(nome: String, escolha: Array, lista: Array[Button]) -> Button:
	var b := Button.new()
	b.text = nome
	b.custom_minimum_size = Vector2(150, 34)
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(func() -> void: escolha[0] = nome)
	lista.append(b)
	return b


func _fim_lobby() -> void:
	if _ui != null:
		_ui.queue_free()
		_ui = null


# ---------------------------------------------------------------- jogo

## Chamado pelo main depois de montar a noite.
func comecar() -> void:
	remoto = Node3D.new()
	remoto.visible = false
	var corpo := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 1.5
	corpo.mesh = cap
	corpo.material_override = PS1.liso(Color(0.25, 0.38, 0.55))
	corpo.position.y = 0.85
	remoto.add_child(corpo)
	var cab := MeshInstance3D.new()
	var esf := SphereMesh.new()
	esf.radius = 0.16
	esf.height = 0.32
	cab.mesh = esf
	cab.material_override = PS1.liso(Color(0.8, 0.65, 0.55))
	cab.position.y = 1.68
	remoto.add_child(cab)
	_luz_r = SpotLight3D.new()
	_luz_r.spot_range = 9.0
	_luz_r.spot_angle = 32.0
	_luz_r.light_energy = 2.2
	_luz_r.position = Vector3(0.15, 1.5, -0.2)
	remoto.add_child(_luz_r)
	_nome = Label3D.new()
	_nome.text = "AMIGO"
	_nome.font_size = 48
	_nome.pixel_size = 0.004
	_nome.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nome.no_depth_test = true
	_nome.modulate = Color(0.7, 0.85, 1.0, 0.8)
	_nome.position.y = 2.1
	remoto.add_child(_nome)
	m.add_child(remoto)
	m.jog.barulho.connect(_meu_barulho)
	for n in m.casa.get_children():
		if n is Node3D and n.has_meta("base"):
			_portas.append(n)
			_p_env.append((n as Node3D).rotation_degrees.y)
			_p_rec.append((n as Node3D).rotation_degrees.y)
	_passos = m.jog.lista_passos()
	_som_passo = AudioStreamPlayer3D.new()
	_som_passo.bus = "Sfx"
	_som_passo.max_distance = 14.0
	_som_passo.unit_size = 1.6
	m.add_child(_som_passo)


func _meu_barulho(pos: Vector3) -> void:
	if ativa and convidado:
		rede.enviar({"k": "b", "x": pos.x, "y": pos.y, "z": pos.z})


func _process(dt: float) -> void:
	if not ativa or remoto == null:
		return
	# interpola o parceiro
	if _visto_remoto:
		remoto.visible = true
		remoto.position = remoto.position.lerp(remoto_pos, clampf(dt * 12.0, 0.0, 1.0))
		remoto.rotation.y = lerp_angle(remoto.rotation.y, remoto_yaw, clampf(dt * 12.0, 0.0, 1.0))
		_luz_r.visible = remoto_lant
		remoto.visible = not remoto_esc
		_passos_remotos(dt)
	_portas_remotas(dt)
	_fila_paginas(dt)
	_t_obj -= dt
	if _t_obj <= 0.0 and not convidado:
		_t_obj = 0.5
		_enviar_objetos()
	_t_env -= dt
	if _t_env <= 0.0:
		_t_env = 0.1
		var jp: Vector3 = m.jog.global_position
		rede.enviar({"k": "p", "x": jp.x, "y": jp.y, "z": jp.z, "r": deg_to_rad(m.jog.yaw_graus()),
			"l": m.noite.lanterna_on, "c": m.jog.correndo, "h": m.escondido})
		_enviar_portas()
		if not convidado and m.coisa_caca != null:
			var c: Node3D = m.coisa_caca
			rede.enviar({"k": "c", "x": c.position.x, "y": c.position.y, "z": c.position.z, "r": c.rotation.y,
				"v": c.visible, "e": m.noite.estado, "a": m.caca_ativa})
	# host: ela alcancou o parceiro
	_pego_t -= dt
	if not convidado and _visto_remoto and m.coisa_caca != null and m.coisa_caca.visible and _pego_t <= 0.0:
		var d := Vector2(m.coisa_caca.global_position.x - remoto_pos.x, m.coisa_caca.global_position.z - remoto_pos.z).length()
		if d < 0.95 and absf(m.coisa_caca.global_position.y - remoto_pos.y) < 1.5 and not remoto_esc:
			_pego_t = 8.0
			rede.enviar({"k": "pego"})


func remoto_ok() -> bool:
	return ativa and _visto_remoto


func _recebido(d: Dictionary) -> void:
	match str(d.get("k", "")):
		"p":
			remoto_pos = Vector3(float(d["x"]), float(d["y"]), float(d["z"]))
			remoto_yaw = float(d["r"])
			remoto_lant = bool(d.get("l", true))
			remoto_corre = bool(d.get("c", false))
			remoto_esc = bool(d.get("h", false))
			if not _visto_remoto:
				_visto_remoto = true
				if remoto != null:
					remoto.position = remoto_pos
		"c":
			if convidado and m.coisa_caca != null:
				m.coisa_caca.position = Vector3(float(d["x"]), float(d["y"]), float(d["z"]))
				m.coisa_caca.rotation.y = float(d["r"])
				m.coisa_caca.visible = bool(d["v"])
				m.caca_ativa = bool(d.get("a", true))
				m.noite.estado = str(d.get("e", "patrulha"))
		"b":
			if not convidado:
				m.noite.ouviu(Vector3(float(d["x"]), float(d["y"]), float(d["z"])))
		"pegou":
			var tp: String = m.noite.item_remoto(str(d["id"]))
			if tp.begins_with("pagina"):
				_fila_pag.append(int(tp.trim_prefix("pagina")))
		"d":
			var i := int(d["i"])
			if i >= 0 and i < _portas.size():
				var r := float(d["r"])
				if absf(_portas[i].rotation_degrees.y - r) > 18.0 and not _p_alvo.has(i):
					m.som3d("rangido", _portas[i].global_position + Vector3(0.4, 1.0, 0), -6)
				_p_alvo[i] = r
				_p_rec[i] = r
				_p_env[i] = r
		"luz":
			if bool(d["on"]):
				m.acender(str(d["c"]), true)
			else:
				m.apagar(str(d["c"]), true)
		"o":
			_lista_objs()
			var arr: Array = d.get("a", [])
			for k in mini(arr.size(), _objs.size()):
				var a: Array = arr[k]
				_objs[k].global_position = Vector3(float(a[0]), float(a[1]), float(a[2]))
				_objs[k].rotation.y = float(a[3])
		"voz":
			var pv := Vector3(float(d["x"]), float(d["y"]), float(d["z"]))
			m.som3d("sussurro", pv + Vector3(0, 1.5, 0), 2)
			m.fala("RAFA (longe)", str(d["t"]))
		"ev":
			if convidado:
				m.perturb.executar(str(d["id"]))
		"item":
			m.noite.item_novo(str(d["tipo"]), str(d["ponto"]), str(d["id"]))
		"posto":
			m.noite.fusiveis_postos += int(d["n"])
			m.noite._atualizar_objetivo()
		"cadeado":
			m.noite.cadeado_remoto()
		"pego":
			if convidado and not m._pego and m.jog.controle:
				m._pegar()


func avisar_pegou(id: String) -> void:
	if ativa:
		rede.enviar({"k": "pegou", "id": id})


func avisar_posto(n: int) -> void:
	if ativa:
		rede.enviar({"k": "posto", "n": n})


func avisar_cadeado() -> void:
	if ativa:
		rede.enviar({"k": "cadeado"})


func avisar_luz(c: String, ligada: bool) -> void:
	if ativa:
		rede.enviar({"k": "luz", "c": c, "on": ligada})


func avisar_voz(p: Vector3, texto: String) -> void:
	if ativa:
		rede.enviar({"k": "voz", "x": p.x, "y": p.y, "z": p.z, "t": texto})


func avisar_evento(id: String) -> void:
	if ativa and not convidado:
		rede.enviar({"k": "ev", "id": id})


func avisar_item(tipo: String, ponto: String, id: String) -> void:
	if ativa:
		rede.enviar({"k": "item", "tipo": tipo, "ponto": ponto, "id": id})


## O parceiro esta olhando para esse ponto? (so o angulo; sem checar parede)
func remoto_ve(p: Vector3, fov: float) -> bool:
	if not _visto_remoto or remoto_esc:
		return false
	var olho := remoto_pos + Vector3(0, 1.6, 0)
	var frente := Vector3(-sin(remoto_yaw), 0.0, -cos(remoto_yaw))
	var dir := p - olho
	if dir.length() > 25.0:
		return false
	dir.y = 0.0
	return dir.length() < 0.01 or frente.angle_to(dir.normalized()) <= deg_to_rad(fov)


# ---------------------------------------------------------------- portas e objetos

## Detecta porta que EU mexi (diferente do ultimo valor enviado ou recebido) e avisa.
func _enviar_portas() -> void:
	for i in _portas.size():
		if _p_alvo.has(i):
			continue
		var r := _portas[i].rotation_degrees.y
		if absf(r - _p_env[i]) > 0.5 and absf(r - _p_rec[i]) > 0.5:
			_p_env[i] = r
			rede.enviar({"k": "d", "i": i, "r": r})


## Porta mexida pelo parceiro: gira suave ate o valor recebido.
func _portas_remotas(dt: float) -> void:
	for i in _p_alvo.keys():
		var n: Node3D = _portas[i]
		var alvo: float = _p_alvo[i]
		var r := n.rotation_degrees.y
		r = move_toward(r, alvo, maxf(60.0, absf(alvo - r) * 8.0) * dt)
		n.rotation_degrees.y = r
		if absf(r - alvo) < 0.2:
			n.rotation_degrees.y = alvo
			_p_alvo.erase(i)


func _lista_objs() -> void:
	if _objs.is_empty():
		var cr: Node3D = m.casa.get_meta("cadeira_rodas") if m.casa.has_meta("cadeira_rodas") else null
		for o in [m.noite.boneca, cr, m.noite.carrinho]:
			if o != null:
				_objs.append(o)


func _enviar_objetos() -> void:
	_lista_objs()
	var a: Array = []
	for o in _objs:
		var p: Vector3 = o.global_position
		a.append([p.x, p.y, p.z, o.rotation.y])
	rede.enviar({"k": "o", "a": a})


## Passos do parceiro (alto se estiver correndo).
func _passos_remotos(dt: float) -> void:
	var v := Vector2(remoto_pos.x - _ult_remoto.x, remoto_pos.z - _ult_remoto.z).length() / maxf(dt, 0.001)
	_ult_remoto = remoto_pos
	_passo_t -= dt
	if remoto_esc or _passos.is_empty() or v < 0.4 or v > 12.0 or _passo_t > 0.0:
		return
	_passo_t = 0.32 if remoto_corre else 0.55
	_som_passo.stream = _passos.pick_random()
	_som_passo.global_position = remoto_pos
	_som_passo.volume_db = -4.0 if remoto_corre else -12.0
	_som_passo.play()


## Paginas do diario que o parceiro achou: voce le quando estiver seguro.
func _fila_paginas(_dt: float) -> void:
	if _fila_pag.is_empty() or m.lendo or not m.jog.controle or m.escondido or m.hud.falando():
		return
	if m.coisa_caca != null and m.coisa_caca.visible and m.caca_ativa \
			and m.coisa_caca.global_position.distance_to(m.jog.global_position) < 9.0:
		return
	var k: int = _fila_pag.pop_front()
	m.hud.cartao("DIÁRIO", "Seu parceiro achou uma página. Leia.", 2.0)
	m.noite._ler_pagina(k)
