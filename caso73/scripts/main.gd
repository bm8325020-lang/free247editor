extends Node3D
## CASO 73 — prototipo: Prologo "Vem dormir aqui".
## Aviso inicial, menu, chegada na casa, pedir pizza no telefone de disco,
## relance no quintal, dinheiro que some, entregador e o primeiro susto forte.

const Casa := preload("res://scripts/casa.gd")
const Jogador := preload("res://scripts/jogador.gd")
const Hud := preload("res://scripts/hud.gd")

var casa: Node3D
var jog: CharacterBody3D
var hud: CanvasLayer
var rafa: Node3D
var entregador: Node3D
var susto_rosto: Node3D

var amb_fora: AudioStreamPlayer
var amb_dentro: AudioStreamPlayer
var musica: AudioStreamPlayer
var tensao: AudioStreamPlayer
var geladeira: AudioStreamPlayer3D
var tv_som: AudioStreamPlayer3D
var _acao_pendente := ""
var _ultima_acao := ""
var _teste := ""


func _ready() -> void:
	randomize()
	_buses()
	casa = Casa.new()
	add_child(casa)
	casa.construir()
	jog = Jogador.new()
	add_child(jog)
	jog.interagiu.connect(_on_interagiu)
	hud = Hud.new()
	add_child(hud)
	hud.jogador = jog
	_personagens()
	_sons()
	if OS.has_feature("web"):
		_teste = str(JavaScriptBridge.eval("window.location.hash", true)).trim_prefix("#")
	for a in OS.get_cmdline_user_args():
		_teste = a.trim_prefix("--")
	_iniciar()


func _iniciar() -> void:
	match _teste:
		"teste-susto":
			await _teste_susto()
		"teste-rafa":
			hud.preto(0.0)
			jog.controle = false
			jog.position = Vector3(4.3, 0, 3.9)
			jog.definir_direcao(48, -8)
			rafa.position = Vector3(1.3, 0, 0.8)
			await espera(1.0)
			print("TOUR 0")
			npc_andar(rafa, [Vector3(3.3, 0, 2.6)], 1.1)
			await espera(1.2)
			print("TOUR 1")
			await espera(2.5)
			print("TOUR 2")
			await espera(2.0)
		"teste-modelos":
			await _teste_modelos()
		"teste-tour":
			await _teste_tour()
		"teste-casa":
			hud.preto(0.0)
			jog.position = Vector3(2.5, 0, 3.6)
			jog.definir_direcao(150)
			_amb_dentro(true)
		"teste-auto":
			Engine.time_scale = 3.0
			hud.toque_tela.connect(func() -> void: pass)
			_auto_toque()
			await abertura()
			await prologo()
		_:
			await abertura()
			await prologo()


# ---------------------------------------------------------------- audio

func _buses() -> void:
	for nome in ["Amb", "Musica", "Sfx", "Susto"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, nome)
		AudioServer.set_bus_send(i, "Master")
	# reverb leve nos efeitos dentro de casa
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.35
	rv.wet = 0.12
	rv.dry = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Sfx"), rv)


func _player(arquivo: String, bus: String, vol: float, tocar := true) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://sons/%s.wav" % arquivo)
	p.bus = bus
	p.volume_db = vol
	add_child(p)
	if tocar:
		p.play()
	return p


func _player3d(arquivo: String, pos: Vector3, vol: float, alcance: float = 8.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://sons/%s.wav" % arquivo)
	p.bus = "Sfx"
	p.volume_db = vol
	p.max_distance = alcance
	p.unit_size = 1.5
	p.position = pos
	add_child(p)
	return p


func som(arquivo: String, vol: float = 0.0, bus: String = "Sfx") -> AudioStreamPlayer:
	var p := _player(arquivo, bus, vol)
	p.finished.connect(p.queue_free)
	return p


func som3d(arquivo: String, pos: Vector3, vol: float = 0.0) -> void:
	var p := _player3d(arquivo, pos, vol)
	p.finished.connect(p.queue_free)
	p.play()


func _sons() -> void:
	amb_fora = _player("garoa", "Amb", -60, false)
	amb_dentro = _player("chuva_telhado", "Amb", -60, false)
	musica = _player("pad_medo", "Musica", -60, false)
	tensao = _player("tensao", "Musica", -60, false)
	geladeira = _player3d("geladeira", Vector3(8.55, 1.0, 0.55), -14, 5)
	tv_som = _player3d("tv", Vector3(4.4, 0.9, 2.2), -18, 4)
	var rua := _player3d("rua", Vector3(5, 1, 14), -6, 14)
	rua.play()
	geladeira.play()
	tv_som.play()


func volume(p: Node, alvo_db: float, tempo: float) -> void:
	if p is AudioStreamPlayer and not (p as AudioStreamPlayer).playing:
		(p as AudioStreamPlayer).play()
	create_tween().tween_property(p, "volume_db", alvo_db, tempo)


func _amb_dentro(dentro: bool) -> void:
	volume(amb_fora, -26.0 if dentro else -8.0, 1.5)
	volume(amb_dentro, -10.0 if dentro else -30.0, 1.5)


func _process(_dt: float) -> void:
	if jog == null:
		return
	# garoa: abafa quando entra em casa
	var dentro := jog.global_position.z < 4.5
	if amb_fora.playing and amb_fora.volume_db > -50:
		amb_fora.volume_db = lerp(amb_fora.volume_db, -26.0 if dentro else -8.0, 0.03)
		amb_dentro.volume_db = lerp(amb_dentro.volume_db, -10.0 if dentro else -30.0, 0.03)


# ---------------------------------------------------------------- personagens

func _personagens() -> void:
	var arq_rafa := "res://modelos/rafa_anim.glb" if ResourceLoader.exists("res://modelos/rafa_anim.glb") else "res://modelos/rafa.glb"
	rafa = casa.modelo("rafa", arq_rafa, 1.74, Vector3(1.45, 0, 3.6), 180)
	anim(rafa, "idle")
	entregador = casa.modelo("entregador", "res://modelos/entregador.glb", 1.78, Vector3(1.7, 0, 11.2), 180)
	entregador.visible = false
	# rosto do susto: a Coisa bem perto da camera (fica escondida)
	susto_rosto = PS1.modelo("res://modelos/coisa.glb", 2.0) if ResourceLoader.exists("res://modelos/coisa.glb") else Node3D.new()
	susto_rosto.visible = false
	jog.camera.add_child(susto_rosto)


## Toca uma animacao do modelo (procura pelo nome: "walk", "idle", "look").
## Devolve false se o modelo nao tem animacoes.
func anim(npc: Node3D, nome: String) -> bool:
	var ap := _anim_player(npc)
	if ap == null:
		return false
	for a in ap.get_animation_list():
		if nome in a.to_lower():
			var an := ap.get_animation(a)
			an.loop_mode = Animation.LOOP_LINEAR
			# tira o deslocamento horizontal da raiz (o codigo e que move o personagem)
			for tr in range(an.get_track_count() - 1, -1, -1):
				if an.track_get_type(tr) == Animation.TYPE_POSITION_3D or an.track_get_type(tr) == Animation.TYPE_SCALE_3D:
					an.remove_track(tr)
			ap.play(a, 0.25)
			return true
	return false


func _anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for f in n.get_children():
		var r := _anim_player(f)
		if r != null:
			return r
	return null


## Faz um personagem andar por pontos (com animacao de andar, se tiver).
func npc_andar(npc: Node3D, pontos: Array, vel: float = 1.3) -> void:
	var animado := anim(npc, "walk")
	for p in pontos:
		var alvo: Vector3 = p
		var d := alvo - npc.position
		d.y = 0
		if d.length() < 0.01:
			continue
		var yaw := atan2(d.x, d.z)
		var tw := create_tween()
		tw.tween_property(npc, "rotation:y", lerp_angle(npc.rotation.y, yaw, 1.0), 0.25)
		await tw.finished
		var dur := d.length() / vel
		var t := 0.0
		var ini := npc.position
		while t < dur:
			t += get_process_delta_time()
			var k: float = min(t / dur, 1.0)
			npc.position = ini.lerp(alvo, k)
			if not animado:
				npc.position.y = abs(sin(t * 7.5)) * 0.035
				npc.rotation.z = sin(t * 7.5) * 0.025
			await get_tree().process_frame
		npc.position = alvo
		npc.rotation.z = 0
	if animado:
		anim(npc, "idle")


func npc_virar_para(npc: Node3D, alvo: Vector3, tempo: float = 0.4) -> void:
	var d := alvo - npc.position
	var yaw := atan2(d.x, d.z)
	var tw := create_tween()
	tw.tween_property(npc, "rotation:y", lerp_angle(npc.rotation.y, yaw, 1.0), tempo)
	await tw.finished


# ---------------------------------------------------------------- fluxo

func _on_interagiu(acao: String) -> void:
	_ultima_acao = acao


## Liga um interagivel e espera o jogador usa-lo. Mostra o objetivo com marcador.
func esperar_usar(acao: String, texto: String, rotulo: String = "") -> void:
	var sb: StaticBody3D = casa.interagiveis[acao]
	sb.set_meta("ativo", true)
	if rotulo != "":
		sb.set_meta("rotulo", rotulo)
	hud.objetivo(texto, sb.global_position)
	print("OBJETIVO ", texto)
	_ultima_acao = ""
	if _teste == "teste-auto":
		await _auto_ir(sb.global_position)
		await jog.virar_para(sb.global_position, 0.4)
		await espera(0.5)
		print("FOCO ", jog.foco != null)
		_ultima_acao = acao
	while _ultima_acao != acao:
		await get_tree().process_frame
	sb.set_meta("ativo", false)
	hud.objetivo("")


func esperar_chegar(pos: Vector3, raio: float, texto: String) -> void:
	hud.objetivo(texto, pos + Vector3(0, 1.0, 0))
	print("OBJETIVO ", texto)
	if _teste == "teste-auto":
		await _auto_ir(pos, 0.0)
	while Vector2(jog.global_position.x - pos.x, jog.global_position.z - pos.z).length() > raio:
		await get_tree().process_frame
	hud.objetivo("")


func espera(s: float) -> void:
	await get_tree().create_timer(s).timeout


func fala(nome: String, texto: String, extra: float = 0.0) -> void:
	await hud.fala(nome, texto, extra)


# ---------------------------------------------------------------- abertura

func abertura() -> void:
	hud.preto(1.0)
	jog.controle = false
	hud.controles_visiveis = false
	await espera(0.6)
	await hud.tela_texto(
		["BASEADO EM FATOS REAIS",
		"Em 1973, uma família de Guarulhos (SP) relatou meses de fenômenos que ninguém conseguiu explicar.",
		"AVISO: este jogo é extremamente perturbador. Contém sustos intensos, sons altos e imagens que podem causar medo e pânico em pessoas sensíveis.",
		"Jogue com fone de ouvido. Por sua conta e risco."],
		[26, 15, 14, 14],
		[Color(0.85, 0.2, 0.15), Color(0.85, 0.85, 0.8), Color(0.95, 0.75, 0.55), Color(0.7, 0.7, 0.7)])
	await espera(0.5)
	volume(musica, -14.0, 3.0)
	await hud.tela_texto(
		["CASO 73", "JOGAR SOZINHO", "JOGAR COM AMIGOS (em breve)"],
		[44, 18, 14],
		[Color(0.85, 0.82, 0.75), Color(1, 0.9, 0.6), Color(0.45, 0.45, 0.45)],
		"TOQUE PARA JOGAR SOZINHO")
	volume(musica, -60.0, 2.0)
	await espera(1.0)


# ---------------------------------------------------------------- prologo

func prologo() -> void:
	# 1. mensagem de audio do Rafa
	som("notificacao", -4)
	await espera(0.8)
	await fala("RAFA (audio)", "Mano, meus pais viajaram. Vem dormir aqui hoje? A gente pede pizza.")
	await fala("RAFA (audio)", "Rua Itapetininga, 73. Casa do portão preto.")
	await hud.cartao("PRÓLOGO", "VEM DORMIR AQUI  —  20:04", 2.0)

	# 2. chegada na rua, com garoa
	jog.position = Vector3(1.7, 0.1, 13.2)
	jog.definir_direcao(0, -4)
	volume(amb_fora, -8.0, 2.0)
	volume(amb_dentro, -30.0, 2.0)
	volume(musica, -24.0, 6.0)
	await hud.fade(0.0, 2.5)
	hud.controles_visiveis = true
	jog.controle = true
	await esperar_usar("portao", "Chame o Rafa no portão", "CHAMAR")
	jog.controle = false
	await fala("VOCÊ", "RAFA!")
	await espera(0.6)
	som3d("porta_abre", Vector3(1.45, 1.0, 4.5), 0)
	await _abrir_porta(true)
	await npc_andar(rafa, [Vector3(1.45, 0, 5.4), Vector3(1.7, 0, 9.4)])
	await fala("RAFA", "Chegou rápido, hein. Entra aí.")
	# ele olha para dentro da casa duas vezes antes de abrir
	await npc_virar_para(rafa, Vector3(1.45, 0, 4.5), 0.5)
	await espera(0.9)
	await npc_virar_para(rafa, Vector3(1.7, 0, 13), 0.3)
	await espera(0.4)
	await npc_virar_para(rafa, Vector3(1.45, 0, 4.5), 0.3)
	await espera(0.6)
	await npc_virar_para(rafa, Vector3(1.7, 0, 13), 0.3)
	som3d("portao", Vector3(1.7, 1.0, 10.1), 0)
	await _abrir_portao(true)
	npc_andar(rafa, [Vector3(1.45, 0, 5.6), Vector3(1.45, 0, 3.8), Vector3(2.6, 0, 2.4)])
	jog.controle = true
	await esperar_chegar(Vector3(1.45, 0, 4.0), 0.7, "Entre na casa")
	_abrir_portao(false)
	som3d("portao", Vector3(1.7, 1.0, 10.1), -6)

	# 3. dentro de casa
	await npc_virar_para(rafa, jog.position, 0.4)
	await fala("RAFA", "Meus pais acharam essa casa baratinha. Mó cara de casa de vó, né?")
	await fala("RAFA", "Pode fechar a porta, que a garoa entra.")
	await esperar_usar("porta", "Feche a porta", "FECHAR")
	som3d("porta_fecha", Vector3(1.45, 1.0, 4.5), -2)
	await _abrir_porta(false)
	volume(musica, -18.0, 4.0)
	await fala("RAFA", "Bora pedir a pizza? Meu celular não pega aqui dentro, sei lá por quê.")
	await fala("RAFA", "Usa o telefone ali. O número da pizzaria tá no ímã da geladeira.")
	npc_andar(rafa, [Vector3(2.0, 0, 2.2), Vector3(1.25, 0, 2.2)])

	# 4. numero na geladeira
	await esperar_usar("geladeira", "Pegue o número da pizzaria na geladeira", "LER ÍMÃ")
	await fala("", "PIZZARIA BELLA NAPOLI — 2408-1973")
	await fala("VOCÊ", "Mil novecentos e setenta e três... que número bizarro.")

	# 5. telefone de disco
	await esperar_usar("telefone", "Ligue para a pizzaria no telefone da sala", "DISCAR")
	jog.controle = false
	await jog.virar_para(Vector3(0.4, 0.8, 3.95), 0.6)
	som("fone", -4)
	await espera(0.5)
	for i in 3:
		som("disco", -6)
		await espera(1.7)
	await espera(0.5)
	var chamando := som("toque_telefone", -22)
	chamando.pitch_scale = 0.8
	await espera(3.0)
	chamando.stop()
	await fala("ATENDENTE", "Bella Napoli, boa noite.")
	await fala("VOCÊ", "Boa noite. Uma calabresa grande, por favor.")
	await fala("ATENDENTE", "Endereço?")
	await fala("VOCÊ", "Rua Itapetininga, setenta e três.")
	await espera(1.2)
	await fala("ATENDENTE", "...")
	await fala("ATENDENTE", "Setenta e três. Tudo bem. Uns quarenta minutos.")
	som("fone", -4)
	jog.controle = true

	# 6. o dinheiro na mesa
	await fala("RAFA", "Vou deixar o dinheiro em cima da mesa da cozinha, beleza?")
	await npc_andar(rafa, [Vector3(2.4, 0, 3.0), Vector3(4.6, 0, 3.7), Vector3(5.6, 0, 3.7), Vector3(6.6, 0, 3.55)])
	casa.dinheiro.visible = true
	som3d("passo_1", Vector3(6.8, 1.0, 2.75), -8)
	await espera(0.5)
	npc_andar(rafa, [Vector3(5.6, 0, 3.7), Vector3(4.6, 0, 3.7), Vector3(2.0, 0, 2.6), Vector3(1.25, 0, 2.2)])
	await fala("RAFA", "Pega uma água pra gente lá? Os copos tão no escorredor.")

	# 7. relance pela janela da cozinha
	await esperar_usar("pia", "Pegue água na pia da cozinha", "PEGAR ÁGUA")
	jog.controle = false
	await jog.virar_para(Vector3(7.0, 1.4, -2.0), 0.7)
	var agua := _player3d("agua", Vector3(7.0, 1.0, 0.4), -8)
	agua.play()
	await espera(1.5)
	casa.vulto_quintal.visible = true
	await espera(0.7)
	som("stinger", -2)
	volume(musica, -30.0, 0.5)
	jog.tremer(0.25)
	await espera(1.2)
	agua.stop()
	agua.queue_free()
	jog.controle = true
	# some quando o jogador desvia o olhar (ou depois de um tempo)
	var t := 0.0
	while t < 6.0 and jog.vendo(Vector3(7.2, 1.6, -4.6), 28.0, false):
		t += get_process_delta_time()
		await get_tree().process_frame
	casa.vulto_quintal.visible = false
	await espera(0.4)
	await fala("VOCÊ", "Rafa... tem alguém no seu quintal.")
	await fala("RAFA", "Quê? Deve ser o lençol no varal, mano.")
	volume(musica, -18.0, 4.0)

	# 8. campainha e o dinheiro sumido
	await espera(2.0)
	som3d("campainha", Vector3(1.7, 1.5, 10.0), 2)
	await espera(1.5)
	await fala("RAFA", "Chegou! Pega o dinheiro aí na mesa?")
	casa.dinheiro.visible = false
	await esperar_usar("mesa", "Pegue o dinheiro na mesa da cozinha", "PEGAR DINHEIRO")
	await fala("VOCÊ", "Rafa... cadê o dinheiro?")
	await fala("RAFA", "Tá aí na mesa, mano.")
	await fala("VOCÊ", "Não tá.")
	await espera(0.8)
	await fala("RAFA", "...deve ter caído. Paga no cartão, depois eu te passo.")

	# 9. o entregador
	entregador.visible = true
	await esperar_chegar(Vector3(1.45, 0, 4.0), 0.8, "Atenda o entregador no portão")
	som3d("porta_abre", Vector3(1.45, 1.0, 4.5), -2)
	await _abrir_porta(true)
	await esperar_chegar(Vector3(1.7, 0, 9.3), 0.6, "Vá até o portão")
	jog.controle = false
	await jog.virar_para(entregador.global_position + Vector3(0, 1.55, 0), 0.7)
	await espera(1.0)
	await fala("VOCÊ", "Boa noite. Vou pagar no cartão.")
	await espera(1.5)
	await fala("", "(ele não diz nada)")
	await fala("ENTREGADOR", "Setenta e três.")
	await fala("VOCÊ", "...isso. Setenta e três.")
	await fala("", "Você paga. Ele entrega a pizza sem tirar os olhos de você.")
	jog.controle = true
	await esperar_chegar(Vector3(1.45, 0, 3.8), 0.6, "Volte para dentro")
	await esperar_usar("porta", "Feche a porta", "FECHAR")
	som3d("porta_fecha", Vector3(1.45, 1.0, 4.5), -2)
	await _abrir_porta(false)
	# o entregador fica parado no portao, de costas, sem moto
	entregador.rotation_degrees.y = 0
	entregador.position = Vector3(1.7, 0, 10.6)
	await espera(1.0)
	await fala("RAFA", "Ele já foi? Nem ouvi a moto.")

	# 10. o susto
	await esperar_usar("janela", "Olhe pela janela da sala", "OLHAR")
	await susto_entregador()
	await final_prototipo()


func susto_entregador() -> void:
	jog.controle = false
	# silencio antes do susto
	volume(musica, -60.0, 1.5)
	volume(amb_dentro, -40.0, 2.0)
	volume(amb_fora, -40.0, 2.0)
	casa.tv_ligada = false
	tv_som.stop()
	geladeira.stop()
	await jog.virar_para(Vector3(1.7, 1.2, 10.6), 1.0)
	jog.controle = true
	hud.controles_visiveis = true
	volume(tensao, -26.0, 4.0)
	await espera(2.5)
	await fala("", "Ele continua parado no portão. De costas. Sem moto.")
	# a luz da sala pisca e ele some
	som("pisca", -4)
	_piscar(casa.luz_sala, 1.0)
	_piscar(casa.luz_varanda, 1.0)
	await espera(0.6)
	entregador.visible = false
	await espera(0.8)
	await fala("VOCÊ", "...Rafa?")
	volume(tensao, -60.0, 0.3)
	# so o coracao, e a luz da sala apaga
	var cor := _player("coracao", "Sfx", -10)
	cor.finished.connect(cor.play)
	casa.luz_sala.light_energy = 0.0
	casa.luz_varanda.light_energy = 0.0
	som("pisca", -10)
	# espera o jogador virar de costas para a janela
	var yaw0: float = jog.yaw_graus()
	var t := 0.0
	while t < 12.0:
		t += get_process_delta_time()
		if abs(wrapf(jog.yaw_graus() - yaw0, -180.0, 180.0)) > 110.0:
			break
		await get_tree().process_frame
	cor.stop()
	await _grito()
	cor.queue_free()


func _grito() -> void:
	jog.controle = false
	print("SUSTO")
	# a Coisa colada no rosto, com grito agudo, pancada grave, tremor e flash vermelho
	susto_rosto.visible = true
	susto_rosto.position = Vector3(0, -1.8, -1.4)
	susto_rosto.rotation_degrees = Vector3(0, 0, 0)
	PS1.tingir(susto_rosto, Color(1.3, 1.25, 1.2), 0.15)
	som("susto_forte", 6.0, "Susto")
	hud.flash_vermelho()
	jog.tremer(1.6)
	Input.vibrate_handheld(700)
	var tw := create_tween()
	tw.tween_property(susto_rosto, "position", Vector3(0, -1.76, -0.62), 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	var fov: float = jog.camera.fov
	jog.camera.fov = fov - 14
	var t := 0.0
	while t < 0.95:
		t += get_process_delta_time()
		susto_rosto.rotation_degrees = Vector3(randf_range(-4, 4), randf_range(-5, 5), randf_range(-7, 7))
		await get_tree().process_frame
	susto_rosto.visible = false
	jog.camera.fov = fov
	hud.preto(1.0)
	som("zumbido", -6)
	await espera(2.4)
	var resp := _player("respiracao", "Sfx", -8)
	resp.finished.connect(resp.play)
	casa.luz_sala.light_energy = 1.6
	casa.tv_ligada = true
	tv_som.play()
	geladeira.play()
	await hud.fade(0.0, 1.5)
	await fala("RAFA", "MANO?! Que grito foi esse?")
	await fala("VOCÊ", "Tinha... tinha alguma coisa aqui. Na minha cara.")
	await fala("RAFA", "...")
	await fala("RAFA", "Mano. Eu preciso te contar uma coisa sobre essa casa.")
	resp.stop()
	resp.queue_free()


func _piscar(luz: OmniLight3D, dur: float) -> void:
	var base := luz.light_energy
	var t := 0.0
	while t < dur:
		luz.light_energy = base * (0.0 if randf() < 0.5 else 1.0)
		var p := randf_range(0.03, 0.12)
		t += p
		await espera(p)
	luz.light_energy = base


func final_prototipo() -> void:
	hud.objetivo("")
	jog.controle = false
	await hud.fade(1.0, 2.0)
	volume(musica, -16.0, 2.0)
	await hud.cartao("FIM DO PROTÓTIPO", "O ATO 1 VEM AÍ  —  CASO 73", 4.0)
	await hud.tela_texto(["Obrigado por testar.", "Conte o que te assustou e o que não assustou."],
		[20, 14], [Color(0.85, 0.82, 0.75), Color(0.6, 0.6, 0.6)], "TOQUE PARA JOGAR DE NOVO")
	get_tree().reload_current_scene()


# ---------------------------------------------------------------- portas

func _abrir_porta(abrir: bool) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(casa.porta_frente, "rotation_degrees:y", -95.0 if abrir else 0.0, 1.0)
	await tw.finished


func _abrir_portao(abrir: bool) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(casa.portao, "rotation_degrees:y", -100.0 if abrir else 0.0, 1.3)
	await tw.finished


# ---------------------------------------------------------------- testes

func _auto_toque() -> void:
	while true:
		await get_tree().create_timer(1.5).timeout
		hud.toque_tela.emit()


## Anda ate perto de um ponto passando pelas portas (so para o teste automatico).
func _auto_ir(alvo: Vector3, folga: float = 0.9) -> void:
	var p := jog.global_position
	var rota: Array[Vector3] = []
	var dentro_a := p.z < 4.5
	var dentro_b := alvo.z < 4.5 or (folga > 0 and alvo.z < 4.7)
	if p.z > 10.1 and alvo.z < 10.1:
		rota.append(Vector3(1.7, 0, 10.8))
		rota.append(Vector3(1.7, 0, 9.4))
		p = Vector3(1.7, 0, 9.4)
	if not dentro_a and dentro_b:
		rota.append(Vector3(1.45, 0, 5.2))
		rota.append(Vector3(1.45, 0, 3.8))
		p = Vector3(1.45, 0, 3.8)
	elif dentro_a and not dentro_b:
		if p.x > 5.0:
			rota.append(Vector3(5.0, 0, 3.7))
		rota.append(Vector3(1.45, 0, 3.8))
		rota.append(Vector3(1.45, 0, 5.2))
		p = Vector3(1.45, 0, 5.2)
		if alvo.z > 10.1:
			rota.append(Vector3(1.7, 0, 9.4))
	if dentro_b and (p.x - 5.0) * (alvo.x - 5.0) < 0.0:
		rota.append(Vector3(4.4 if p.x < 5.0 else 5.6, 0, 3.7))
		rota.append(Vector3(5.6 if p.x < 5.0 else 4.4, 0, 3.7))
	var fim := Vector3(alvo.x, 0, alvo.z)
	if folga > 0.0:
		var d := Vector3(p.x - alvo.x, 0, p.z - alvo.z)
		if rota.size() > 0:
			d = rota[-1] - fim
		d.y = 0
		fim = fim + d.normalized() * folga
	rota.append(fim)
	for r in rota:
		await jog.andar_ate(r, 2.2)


func _teste_modelos() -> void:
	hud.preto(0.0)
	jog.controle = false
	jog.set_physics_process(false)
	var nomes := ["rafa", "entregador"]
	var centro := Vector3(0, 0, 30)
	var ms: Array[Node3D] = []
	for i in nomes.size():
		var m := PS1.modelo("res://modelos/%s.glb" % nomes[i], 1.0)
		m.position = centro
		add_child(m)
		ms.append(m)
	var l := OmniLight3D.new()
	l.position = centro + Vector3(0, 3, 0)
	l.omni_range = 30
	l.omni_attenuation = 0.3
	l.light_energy = 2.5
	add_child(l)
	# camera vinda de +z, +x, -z, -x
	var lados := [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)]
	for k in 2:
		ms[0].visible = k == 0
		ms[1].visible = k == 1
		for i in 4:
			var d: Vector3 = lados[i]
			jog.position = centro + d * 1.6 + Vector3(0, -1.05, 0)
			jog.cabeca.rotation = Vector3(-0.05, atan2(d.x, d.z), 0)
			print("TOUR ", k * 4 + i)
			await espera(2.0)


## Passeio de camera para conferir o visual (usado nos testes automaticos).
func _teste_tour() -> void:
	hud.preto(0.0)
	jog.controle = false
	_amb_dentro(true)
	entregador.visible = true
	casa.dinheiro.visible = true
	var vistas := [
		[Vector3(1.7, 0, 13.5), 0.0, -3.0],     # rua, olhando o portao
		[Vector3(1.7, 0, 9.0), 0.0, 0.0],       # quintal da frente, olhando a casa
		[Vector3(3.8, 0, 3.8), 120.0, -8.0],    # sala: sofa e telefone
		[Vector3(2.6, 0, 2.2), -90.0, -14.0],   # sala: TV de perto
		[Vector3(5.6, 0, 3.6), -60.0, -10.0],   # cozinha
		[Vector3(7.0, 0, 1.0), 0.0, -2.0],      # janela da cozinha (vulto)
		[Vector3(3.7, 0, 3.7), 180.0, 0.0],     # janela da sala (entregador)
		[Vector3(2.5, 0, 6.5), 180.0, 0.0],     # entregador de perto
	]
	for i in vistas.size():
		var v: Array = vistas[i]
		jog.position = v[0]
		jog.definir_direcao(v[1], v[2])
		casa.vulto_quintal.visible = i == 5
		print("TOUR ", i)
		await espera(2.0)
	await _grito()


func _teste_susto() -> void:
	hud.preto(0.0)
	jog.position = Vector3(3.7, 0, 3.7)
	jog.definir_direcao(180)
	entregador.visible = true
	entregador.rotation_degrees.y = 0
	entregador.position = Vector3(1.7, 0, 10.6)
	_amb_dentro(true)
	await espera(1.0)
	await susto_entregador()
