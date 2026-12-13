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


func _init(main: Node) -> void:
	m = main


func _ready() -> void:
	rede = load("res://scripts/rede.gd").new()
	add_child(rede)
	rede.recebido.connect(_recebido)
	rede.parceiro_saiu.connect(func() -> void: _aviso("O parceiro saiu da sala."))
	rede.caiu.connect(func() -> void: _aviso("Conexão perdida."))


func _aviso(t: String) -> void:
	if ativa:
		m.hud.cartao("", t, 3.0)


# ---------------------------------------------------------------- lobby

## Tela de sala. Devolve true quando os dois estao dentro e a semente combinada.
func lobby() -> bool:
	var auto := OS.get_environment("CASO73_DUPLA")     # testes: "host" | "guest"
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.hud.add_child(_ui)
	var caixa := VBoxContainer.new()
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.add_theme_constant_override("separation", 10)
	_ui.add_child(caixa)
	var t := Label.new()
	t.text = "NOITE EM DUPLA"
	t.add_theme_font_size_override("font_size", 34)
	t.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(t)
	_status = Label.new()
	_status.text = "Crie uma sala e passe o código, ou entre com o código do amigo."
	_status.add_theme_font_size_override("font_size", 15)
	_status.add_theme_color_override("font_color", Color(0.85, 0.7, 0.55))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(300, 40)
	caixa.add_child(_status)
	var campo := LineEdit.new()
	campo.placeholder_text = "CÓDIGO"
	campo.max_length = 4
	campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	campo.custom_minimum_size = Vector2(160, 36)
	campo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	campo.add_theme_font_size_override("font_size", 22)
	caixa.add_child(campo)
	var escolha := [""]
	var bs := {}
	for nome in ["CRIAR SALA", "ENTRAR NA SALA", "VOLTAR"]:
		var b := Button.new()
		b.text = nome
		b.custom_minimum_size = Vector2(260, 36)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 17)
		caixa.add_child(b)
		bs[nome] = b
		b.pressed.connect(func() -> void: escolha[0] = nome)
	rede.erro.connect(func(txt: String) -> void: _falhou = txt)
	rede.sala_criada.connect(func(c: String) -> void:
		codigo_sala = c
		_status.text = "CÓDIGO DA SALA:  %s\nPasse para o amigo. Aguardando..." % c
		var arq := OS.get_environment("CASO73_SALA_ARQ")
		if arq != "":
			var f := FileAccess.open(arq, FileAccess.WRITE)
			f.store_string(c)
			f.close())
	var pronto := [false]
	rede.entrou_na_sala.connect(func() -> void: _status.text = "Dentro da sala. Aguardando o dono começar...")
	rede.parceiro_entrou.connect(func() -> void:
		semente = randi()
		rede.enviar({"k": "inicio", "s": semente})
		_status.text = "Amigo entrou! Começando..."
		pronto[0] = true)
	var inicio_recebido := [false]
	var ao_msg := func(d: Dictionary) -> void:
		if d.get("k", "") == "inicio":
			semente = int(d.get("s", 0))
			inicio_recebido[0] = true
	rede.recebido.connect(ao_msg)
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
	while true:
		await get_tree().process_frame
		if modo == "":
			match escolha[0]:
				"VOLTAR":
					_fim_lobby()
					return false
				"CRIAR SALA":
					modo = "criar"
				"ENTRAR NA SALA":
					cod_entrar = campo.text.to_upper().strip_edges()
					if cod_entrar.length() != 4:
						_status.text = "Digite o código de 4 letras do amigo."
						escolha[0] = ""
						continue
					modo = "entrar"
			if modo == "":
				continue
		break
	for b in bs.values():
		(b as Button).disabled = true
	campo.editable = false
	_status.text = "Conectando ao servidor..."
	rede.conectar()
	if modo == "criar":
		rede.criar_sala()
		convidado = false
	else:
		rede.entrar_sala(cod_entrar)
		convidado = true
	var limite := 0.0
	while _falhou == "" and not (pronto[0] if not convidado else inicio_recebido[0]):
		await get_tree().process_frame
		limite += get_process_delta_time()
		if limite > 600.0:
			_falhou = "tempo esgotado"
	if _falhou != "":
		_status.text = "Erro: %s" % _falhou
		await get_tree().create_timer(2.5).timeout
		rede.desconectar()
		_fim_lobby()
		return false
	await get_tree().create_timer(0.8).timeout
	_fim_lobby()
	ativa = true
	return true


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
	_t_env -= dt
	if _t_env <= 0.0:
		_t_env = 0.1
		var jp: Vector3 = m.jog.global_position
		rede.enviar({"k": "p", "x": jp.x, "y": jp.y, "z": jp.z, "r": deg_to_rad(m.jog.yaw_graus()),
			"l": m.noite.lanterna_on, "c": m.jog.correndo})
		if not convidado and m.coisa_caca != null:
			var c: Node3D = m.coisa_caca
			rede.enviar({"k": "c", "x": c.position.x, "y": c.position.y, "z": c.position.z, "r": c.rotation.y,
				"v": c.visible, "e": m.noite.estado, "a": m.caca_ativa})
	# host: ela alcancou o parceiro
	_pego_t -= dt
	if not convidado and _visto_remoto and m.coisa_caca != null and m.coisa_caca.visible and _pego_t <= 0.0:
		var d := Vector2(m.coisa_caca.global_position.x - remoto_pos.x, m.coisa_caca.global_position.z - remoto_pos.z).length()
		if d < 0.95 and absf(m.coisa_caca.global_position.y - remoto_pos.y) < 1.5:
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
			m.noite.item_remoto(str(d["id"]))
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
