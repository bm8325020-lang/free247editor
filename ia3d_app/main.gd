extends Control
## IA 3D no celular: o pedido vai para a GPU gratis do Kaggle (conta do proprio usuario),
## que roda a ia3d inteira (SDXL -> recorte -> TripoSG -> textura). O app espera, baixa o GLB
## e mostra o modelo para girar. O token do Kaggle fica so neste aparelho (user://).

const API := "https://api.kaggle.com/v1/kernels.KernelsApiService/"
const SLUG := "ia3d-app"
const CONFIG := "user://config.cfg"
const PASTA := "user://modelos/"

var usuario: LineEdit
var token: LineEdit
var pedido: TextEdit
var altura: SpinBox
var qualidade: OptionButton
var botao: Button
var estado: Label
var lista: ItemList
var dica_visor: Label
var bfoto: Button
var _foto_b64 := ""     # foto escolhida (jpg em base64): se tiver, a IA pula a geracao de imagem
var visor: SubViewport
var pivo: Node3D
var cam: Camera3D
var modelo_atual: Node3D
var rotulo_ref: TextureRect
var config_box: VBoxContainer

var _trabalho := {}        # nome, inicio
var _yaw := 0.6
var _pitch := -0.25
var _dist := 3.0
var _toques := {}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(PASTA)
	_montar_tela()
	_carregar_config()
	_atualizar_lista()
	# teste automatico (so no PC de desenvolvimento): conta vem de variaveis de ambiente
	if "--teste-app" in OS.get_cmdline_user_args():
		usuario.text = OS.get_environment("IA3D_USUARIO")
		token.text = OS.get_environment("IA3D_TOKEN")
		pedido.text = "cadeira de balanco de madeira velha"
		altura.value = 1.0
		if OS.get_environment("IA3D_FOTO") != "":
			_foto_escolhida(true, PackedStringArray([OS.get_environment("IA3D_FOTO")]), 0)
			pedido.text = OS.get_environment("IA3D_FOTO_TEXTO")
			altura.value = float(OS.get_environment("IA3D_FOTO_ALTURA")) if OS.get_environment("IA3D_FOTO_ALTURA") != "" else 1.0
		qualidade.select(0)
		await _gerar()
		while not _trabalho.is_empty():
			await get_tree().create_timer(5.0).timeout
		print("TESTE APP FIM modelo=", modelo_atual != null)
		get_tree().quit()
		return
	if usuario.text == "" or token.text == "":
		config_box.visible = true
		_status("Primeiro: coloque seu usuario e token do Kaggle (kaggle.com > Settings > API).")
	else:
		config_box.visible = false
		_status("Pronto. Escreva o que quer criar e toque em GERAR.")


# ---------------------------------------------------------------- tela
func _montar_tela() -> void:
	var fundo := ColorRect.new()
	fundo.color = Color(0.07, 0.07, 0.09)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var margem := MarginContainer.new()
	margem.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 18)
	add_child(margem)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margem.add_child(col)

	var topo := HBoxContainer.new()
	col.add_child(topo)
	var titulo := Label.new()
	titulo.text = "IA 3D"
	titulo.add_theme_font_size_override("font_size", 38)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(titulo)
	var bconf := Button.new()
	bconf.text = "CONTA"
	bconf.custom_minimum_size = Vector2(130, 60)
	bconf.pressed.connect(func(): config_box.visible = not config_box.visible)
	topo.add_child(bconf)

	config_box = VBoxContainer.new()
	col.add_child(config_box)
	usuario = _campo(config_box, "Usuario do Kaggle")
	token = _campo(config_box, "Token da API do Kaggle")
	token.secret = true
	var bsalva := Button.new()
	bsalva.text = "SALVAR CONTA"
	bsalva.custom_minimum_size.y = 60
	bsalva.pressed.connect(_salvar_config)
	config_box.add_child(bsalva)

	var visor_box := SubViewportContainer.new()
	visor_box.stretch = true
	visor_box.custom_minimum_size = Vector2(0, 380)
	visor_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	visor_box.gui_input.connect(_girar)
	col.add_child(visor_box)
	visor = SubViewport.new()
	visor.own_world_3d = true
	visor_box.add_child(visor)
	_montar_cena()

	dica_visor = Label.new()
	dica_visor.text = "Seu modelo aparece aqui.\nArraste para girar, pinça para zoom."
	dica_visor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dica_visor.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dica_visor.add_theme_color_override("font_color", Color(0.6, 0.6, 0.68))
	dica_visor.set_anchors_preset(Control.PRESET_FULL_RECT)
	dica_visor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visor_box.add_child(dica_visor)

	rotulo_ref = TextureRect.new()
	rotulo_ref.custom_minimum_size = Vector2(150, 150)
	rotulo_ref.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rotulo_ref.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rotulo_ref.position = Vector2(8, 8)
	visor_box.add_child(rotulo_ref)

	pedido = TextEdit.new()
	pedido.placeholder_text = "O que criar? ex.: mulher palida de camisola, cabelo preto cobrindo o rosto"
	pedido.custom_minimum_size.y = 120
	pedido.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	pedido.add_theme_font_size_override("font_size", 24)
	col.add_child(pedido)

	var linha := HBoxContainer.new()
	col.add_child(linha)
	var la := Label.new()
	la.text = "Altura (m)"
	linha.add_child(la)
	altura = SpinBox.new()
	altura.min_value = 0.1
	altura.max_value = 10.0
	altura.step = 0.1
	altura.value = 1.7
	altura.custom_minimum_size.x = 150
	linha.add_child(altura)
	qualidade = OptionButton.new()
	qualidade.add_item("Rapido (30 passos)", 30)
	qualidade.add_item("Maximo (50 passos)", 50)
	qualidade.select(1)
	qualidade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(qualidade)

	var linha_b := HBoxContainer.new()
	col.add_child(linha_b)
	bfoto = Button.new()
	bfoto.text = "FOTO"
	bfoto.custom_minimum_size = Vector2(170, 80)
	bfoto.add_theme_font_size_override("font_size", 26)
	bfoto.pressed.connect(_escolher_foto)
	linha_b.add_child(bfoto)
	botao = Button.new()
	botao.text = "GERAR"
	botao.custom_minimum_size.y = 80
	botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao.add_theme_font_size_override("font_size", 30)
	botao.pressed.connect(_gerar)
	linha_b.add_child(botao)

	estado = Label.new()
	estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	estado.add_theme_font_size_override("font_size", 20)
	col.add_child(estado)

	var lt := Label.new()
	lt.text = "Meus modelos (toque para ver)"
	col.add_child(lt)
	lista = ItemList.new()
	lista.custom_minimum_size.y = 170
	lista.item_selected.connect(func(i): _mostrar(lista.get_item_metadata(i)))
	col.add_child(lista)
	var bexp := Button.new()
	bexp.text = "SALVAR GLB EM DOWNLOADS"
	bexp.custom_minimum_size.y = 60
	bexp.pressed.connect(_exportar)
	col.add_child(bexp)


func _campo(pai: Control, dica: String) -> LineEdit:
	var c := LineEdit.new()
	c.placeholder_text = dica
	c.custom_minimum_size.y = 56
	pai.add_child(c)
	return c


func _montar_cena() -> void:
	var amb := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.13, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.6)
	env.ambient_light_energy = 0.8
	amb.environment = env
	visor.add_child(amb)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-40, 35, 0)
	sol.light_energy = 1.1
	visor.add_child(sol)
	var chao := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6, 6)
	chao.mesh = pm
	var mc := StandardMaterial3D.new()
	mc.albedo_color = Color(0.2, 0.2, 0.23)
	chao.material_override = mc
	visor.add_child(chao)
	pivo = Node3D.new()
	visor.add_child(pivo)
	cam = Camera3D.new()
	visor.add_child(cam)
	_camera()


func _camera() -> void:
	var alvo := Vector3(0, _altura_modelo() * 0.5, 0)
	var dir := Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch))
	cam.position = alvo + dir * _dist
	cam.look_at(alvo)


func _altura_modelo() -> float:
	if modelo_atual != null:
		return float(modelo_atual.get_meta("altura", 1.7))
	return altura.value if altura != null else 1.7


func _girar(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			_toques[t.index] = t.position
		else:
			_toques.erase(t.index)
	elif ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		if _toques.size() >= 2:
			var outro: Vector2 = Vector2.ZERO
			for k in _toques:
				if k != d.index:
					outro = _toques[k]
			var antes: float = (_toques[d.index] as Vector2).distance_to(outro)
			var agora: float = d.position.distance_to(outro)
			if antes > 1.0:
				_dist = clampf(_dist * antes / agora, 0.3, 30.0)
		else:
			_yaw -= d.relative.x * 0.01
			_pitch = clampf(_pitch - d.relative.y * 0.01, -1.3, 0.6)
		_toques[d.index] = d.position
		_camera()
	elif ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		var m := ev as InputEventMouseMotion
		_yaw -= m.relative.x * 0.01
		_pitch = clampf(_pitch - m.relative.y * 0.01, -1.3, 0.6)
		_camera()
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		var b := ev as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = maxf(0.3, _dist * 0.9)
		elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = minf(30.0, _dist * 1.1)
		_camera()


func _status(t: String) -> void:
	estado.text = t
	print("STATUS ", t)


# ---------------------------------------------------------------- conta
func _carregar_config() -> void:
	var c := ConfigFile.new()
	if c.load(CONFIG) == OK:
		usuario.text = c.get_value("kaggle", "usuario", "")
		token.text = c.get_value("kaggle", "token", "")


func _salvar_config() -> void:
	var c := ConfigFile.new()
	c.set_value("kaggle", "usuario", usuario.text.strip_edges().to_lower())
	c.set_value("kaggle", "token", token.text.strip_edges())
	c.save(CONFIG)
	usuario.text = usuario.text.strip_edges().to_lower()
	config_box.visible = false
	_status("Conta salva neste aparelho.")


# ---------------------------------------------------------------- Kaggle
func _chamar(metodo: String, corpo: Dictionary) -> Dictionary:
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = 60
	var cab := PackedStringArray(["Content-Type: application/json",
		"Authorization: Bearer " + token.text.strip_edges()])
	var err := http.request(API + metodo, cab, HTTPClient.METHOD_POST, JSON.stringify(corpo))
	if err != OK:
		http.queue_free()
		return {"_erro": "sem conexao (%d)" % err}
	var r: Array = await http.request_completed
	http.queue_free()
	var codigo: int = r[1]
	var texto: String = (r[3] as PackedByteArray).get_string_from_utf8()
	var j: Variant = JSON.parse_string(texto)
	if codigo != 200:
		return {"_erro": "Kaggle respondeu %d: %s" % [codigo, texto.left(300)]}
	return j if j is Dictionary else {}


func _baixar(url: String, destino: String) -> bool:
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = 300
	http.download_file = destino
	if http.request(url) != OK:
		http.queue_free()
		return false
	var r: Array = await http.request_completed
	http.queue_free()
	return r[1] == 200


## FOTO: escolhe uma imagem do celular (no Android vem um endereco content://, lido com FileAccess).
func _escolher_foto() -> void:
	if _foto_b64 != "":
		_foto_b64 = ""
		bfoto.text = "FOTO"
		rotulo_ref.texture = null
		_status("Foto removida: a IA volta a criar a imagem pelo texto.")
		return
	var err := DisplayServer.file_dialog_show("Escolha uma foto do objeto", "", "", false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(["*.jpg, *.jpeg, *.png, *.webp ; Imagens"]),
		_foto_escolhida)
	if err != OK:
		_status("Este aparelho nao abriu o seletor de fotos (erro %d)." % err)


func _foto_escolhida(ok: bool, caminhos: PackedStringArray, _filtro: int) -> void:
	if not ok or caminhos.is_empty():
		return
	var dados := FileAccess.get_file_as_bytes(caminhos[0])
	if dados.is_empty():
		_status("Nao consegui ler a foto.")
		return
	var img := Image.new()
	var e := img.load_jpg_from_buffer(dados)
	if e != OK:
		e = img.load_png_from_buffer(dados)
	if e != OK:
		e = img.load_webp_from_buffer(dados)
	if e != OK:
		_status("Formato de foto nao suportado (use JPG ou PNG).")
		return
	var lado := maxf(img.get_width(), img.get_height())
	if lado > 768.0:
		img.resize(int(img.get_width() * 768.0 / lado), int(img.get_height() * 768.0 / lado), Image.INTERPOLATE_LANCZOS)
	_foto_b64 = Marshalls.raw_to_base64(img.save_jpg_to_buffer(0.88))
	rotulo_ref.texture = ImageTexture.create_from_image(img)
	bfoto.text = "SEM FOTO"
	_status("Foto pronta. Escreva o que é e a altura, e aperte GERAR. A IA recorta o fundo sozinha.")


func _gerar() -> void:
	if not _trabalho.is_empty():
		return
	var texto := pedido.text.strip_edges()
	if texto == "" and _foto_b64 == "":
		_status("Escreva o que quer criar (ou escolha uma FOTO).")
		return
	if texto == "":
		texto = "objeto da foto"
	if usuario.text == "" or token.text == "":
		config_box.visible = true
		_status("Falta a conta do Kaggle.")
		return
	var nome := "m%d" % Time.get_unix_time_from_system()
	var ped := [{"nome": nome, "texto": texto, "altura": altura.value,
		"passos": qualidade.get_selected_id(), "semente": randi() % 1000}]
	if _foto_b64 != "":
		ped[0]["imagem"] = _foto_b64
	var modelo := FileAccess.get_file_as_string("res://modelo_gpu.txt")
	if modelo == "":
		_status("Erro: o app esta sem o modelo do script.")
		return
	var script := modelo.replace("__PEDIDOS__", Marshalls.utf8_to_base64(JSON.stringify(ped)))
	botao.disabled = true
	_status("Enviando para a GPU do Kaggle...")
	var r := await _chamar("SaveKernel", {
		"slug": usuario.text + "/" + SLUG, "newTitle": SLUG, "text": script,
		"language": "python", "kernelType": "script", "isPrivate": true,
		"enableGpu": true, "enableInternet": true, "machineShape": "NvidiaTeslaT4"})
	if r.has("_erro") or (r.get("error", "") as String) != "":
		botao.disabled = false
		_status("Nao deu para enviar: %s" % r.get("_erro", r.get("error", "")))
		return
	_trabalho = {"nome": nome, "inicio": Time.get_unix_time_from_system(), "texto": texto,
		"altura": altura.value}
	_acompanhar()


func _acompanhar() -> void:
	while not _trabalho.is_empty():
		await get_tree().create_timer(20.0).timeout
		var seg := int(Time.get_unix_time_from_system() - float(_trabalho["inicio"]))
		var r := await _chamar("GetKernelSessionStatus", {"userName": usuario.text, "kernelSlug": SLUG})
		if r.has("_erro"):
			_status("(%d s) sem resposta do Kaggle, tentando de novo..." % seg)
			continue
		var st := str(r.get("status", ""))
		_status("(%d min %02d s) GPU trabalhando: %s\nUns 10-15 min. Pode deixar o app aberto." % [seg / 60, seg % 60, st])
		if "ERROR" in st or "CANCEL" in st:
			_fim("Deu erro na GPU: %s" % r.get("failureMessage", st))
			return
		if "COMPLETE" in st:
			await _resultado()
			return


func _resultado() -> void:
	_status("Baixando o modelo...")
	var nome: String = _trabalho["nome"]
	var r := await _chamar("ListKernelSessionOutput", {"userName": usuario.text, "kernelSlug": SLUG})
	var pasta := PASTA + nome + "/"
	DirAccess.make_dir_recursive_absolute(pasta)
	var achou := false
	for f in r.get("files", []):
		var fn: String = f.get("fileName", "")
		var base := fn.get_file()
		if not fn.contains("/" + nome + "/") or base not in ["modelo.glb", "miniatura.png", "referencia.png", "info.json", "ERRO.txt"]:
			continue
		if await _baixar(f.get("url", ""), pasta + base) and base == "modelo.glb":
			achou = true
	var info := FileAccess.open(pasta + "pedido.json", FileAccess.WRITE)
	info.store_string(JSON.stringify(_trabalho))
	info.close()
	if achou:
		_fim("Pronto! Gire com o dedo, belisque para zoom.")
		_atualizar_lista()
		_mostrar(nome)
	else:
		_fim("A GPU terminou mas nao saiu modelo. " + FileAccess.get_file_as_string(pasta + "ERRO.txt").right(300))


func _fim(t: String) -> void:
	_trabalho = {}
	botao.disabled = false
	_status(t)


# ---------------------------------------------------------------- modelos
func _atualizar_lista() -> void:
	lista.clear()
	var d := DirAccess.open(PASTA)
	if d == null:
		return
	var nomes := Array(d.get_directories())
	nomes.sort()
	nomes.reverse()
	for n in nomes:
		if not FileAccess.file_exists(PASTA + n + "/modelo.glb"):
			continue
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(PASTA + n + "/pedido.json"))
		var txt: String = (j as Dictionary).get("texto", n) if j is Dictionary else n
		var i := lista.add_item(txt.left(60))
		lista.set_item_metadata(i, n)


func _mostrar(nome: String) -> void:
	dica_visor.visible = false
	var arq := PASTA + nome + "/modelo.glb"
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(arq), st) != OK:
		_status("Nao consegui abrir o modelo.")
		return
	var cena := doc.generate_scene(st) as Node3D
	if modelo_atual:
		modelo_atual.queue_free()
	modelo_atual = Node3D.new()
	modelo_atual.add_child(cena)
	var alt := 1.0
	var aabb := _caixa(cena)
	if aabb.size.y > 0.0:
		alt = aabb.size.y
	modelo_atual.set_meta("altura", alt)
	modelo_atual.set_meta("nome", nome)
	modelo_atual.rotation_degrees.y = -90   # a ia3d entrega com a frente em +X
	pivo.add_child(modelo_atual)
	_dist = maxf(alt, maxf(aabb.size.x, aabb.size.z)) * 1.6 + 0.4
	_camera()
	var ref := PASTA + nome + "/referencia.png"
	rotulo_ref.texture = ImageTexture.create_from_image(Image.load_from_file(ref)) if FileAccess.file_exists(ref) else null


func _caixa(n: Node) -> AABB:
	var total := AABB()
	var primeiro := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var b := m.global_transform * m.get_aabb() if m.is_inside_tree() else m.get_aabb()
		total = b if primeiro else total.merge(b)
		primeiro = false
	return total


func _exportar() -> void:
	if modelo_atual == null:
		_status("Abra um modelo da lista primeiro.")
		return
	var nome: String = modelo_atual.get_meta("nome")
	if OS.get_name() == "Android":
		OS.request_permissions()
	var dest_dir := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	var dest := dest_dir.path_join("ia3d_%s.glb" % nome)
	var e := DirAccess.copy_absolute(ProjectSettings.globalize_path(PASTA + nome + "/modelo.glb"), dest)
	_status("Salvo em %s" % dest if e == OK else "Nao consegui salvar em Downloads (erro %d). Permita o acesso a arquivos." % e)
