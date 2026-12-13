extends Node
## A casa aprende. Ela registra o que o jogador FAZ (so o que este script realmente anota)
## e usa isso para escolher onde e como se manifestar. Nada de onisciencia: sem registro,
## sem reacao. E nunca na hora: a resposta vem minutos depois, e nem sempre.
##
## O que ela anota:
##   zonas        tempo em cada comodo (amostra a cada 1 s) -> a "rota" de sempre
##   esconderijo  quantas vezes usou cada um                -> o preferido deixa de ser seguro
##   olhar_tras   quando o jogador vira para olhar atras     -> ela passa a aparecer NA FRENTE
##   luzes        qual comodo ele acende primeiro / mais    -> e essa que ela apaga
##   fotos        quantas fotos ele tirou com o celular      -> o celular tira uma foto sozinho
##   examinou     o que ele olhou de perto (descobertas)     -> o espelho passa a responder
##
## Eventos que entram no catalogo do diretor (eventos_terror.gd):
##   na_frente         passos vindo da frente, que param a 3 m. Nada la.
##   apaga_luz_habito  a luz que ele sempre acende apaga, com ele longe
##   foto_sozinha      o celular vibra: "1 foto nova". E o lugar onde ele esta, visto de tras.
## E dois modificadores:
##   esconderijo manjado: ela ouve mais longe (raio maior) e arranha a madeira antes de chegar
##   zona da rota: eventos pesam mais no comodo onde ele mais passa (eventos_terror.escolher)

var m: Node
var tempo_zona := {}            # zona -> segundos
var esconderijos := {}          # onde -> vezes
var olhares: Array[float] = []  # tempos (s) em que olhou para tras
var luzes := {}                 # comodo -> vezes que acendeu
var primeira_luz := ""
var fotos := 0
var examinou := {}              # id -> vezes
var _t := 0.0
var _luz_apagadas := 0
var _timer: Timer


func _init(main: Node) -> void:
	m = main


func _ready() -> void:
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_amostra)
	add_child(_timer)
	_timer.start()


func _amostra() -> void:
	_t += 1.0
	if m.jog == null or not m.jog.controle or m.ato_atual < 1:
		return
	var z: String = m._zona(m.jog.global_position)
	tempo_zona[z] = float(tempo_zona.get(z, 0.0)) + 1.0


# ---------------------------------------------------------------- registros (main chama)

func escondeu(onde: String) -> void:
	esconderijos[onde] = int(esconderijos.get(onde, 0)) + 1
	print("MEMORIA esconderijo ", onde, " x", esconderijos[onde])


func olhou_atras() -> void:
	olhares.append(_t)
	while not olhares.is_empty() and _t - olhares[0] > 300.0:
		olhares.pop_front()


func acendeu(c: String) -> void:
	if primeira_luz == "":
		primeira_luz = c
	luzes[c] = int(luzes.get(c, 0)) + 1


func fotografou() -> void:
	fotos += 1


func examinou_obj(id: String) -> void:
	examinou[id] = int(examinou.get(id, 0)) + 1


# ---------------------------------------------------------------- leitura

## O comodo onde ele mais fica (so conta depois de 2 min de dados).
func zona_favorita() -> String:
	var tot := 0.0
	var melhor := ""
	var mx := 0.0
	for z: String in tempo_zona:
		var v: float = tempo_zona[z]
		tot += v
		if v > mx:
			mx = v
			melhor = z
	if tot < 120.0 or mx < tot * 0.3:
		return ""
	return melhor


## Ela ja sabe desse esconderijo? (usou 2 vezes ou mais)
func manjado(onde: String) -> bool:
	return int(esconderijos.get(onde, 0)) >= 2


func olha_muito_pra_tras() -> bool:
	return olhares.size() >= 3


func luz_preferida() -> String:
	var melhor := primeira_luz
	var mx := 0
	for c: String in luzes:
		if int(luzes[c]) > mx:
			mx = luzes[c]
			melhor = c
	return melhor


func resumo() -> String:
	return "rota=%s esconderijos=%s olhou_tras=%d luz=%s fotos=%d examinou=%s" % [
		zona_favorita(), str(esconderijos), olhares.size(), luz_preferida(), fotos, str(examinou)]


# ---------------------------------------------------------------- eventos

func trata(id: String) -> bool:
	return id in ["na_frente", "apaga_luz_habito", "foto_sozinha"]


func pode(id: String) -> bool:
	match id:
		"na_frente":
			return olha_muito_pra_tras() and m.presenca.estado == "ausente" and _frente_livre() != Vector3.INF
		"apaga_luz_habito":
			var c := luz_preferida()
			if c == "" or _luz_apagadas >= 2 or m.dupla.ativa or not m.luz_acesa.get(c, false):
				return false
			var l: OmniLight3D = m._luz_comodo(c)
			return m._zona(m.jog.global_position) != c and l.global_position.distance_to(m.jog.global_position) > 5.0
		"foto_sozinha":
			return m.celular.ativo and fotos >= 2 and not m.celular.aberto
	return false


func executar(id: String) -> void:
	match id:
		"na_frente":
			await _na_frente()
		"apaga_luz_habito":
			var c := luz_preferida()
			_luz_apagadas += 1
			print("MEMORIA apagou a luz de sempre: ", c)
			await m.apagar(c, true)
		"foto_sozinha":
			await _foto_sozinha()


## Para onde ele olha (pelo yaw do corpo: a camera chega atrasada depois de um giro).
func _frente_dir() -> Vector3:
	var yaw := deg_to_rad(m.jog.yaw_graus())
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func _frente_livre() -> Vector3:
	for d in [5.0, 4.2, 3.6]:
		var p := _ponto_frente(d)
		if p != Vector3.INF:
			return p
	return Vector3.INF


## Um ponto livre na frente do jogador (sem parede no caminho), ou INF.
func _ponto_frente(dist: float) -> Vector3:
	var f := _frente_dir()
	var de: Vector3 = m.jog.camera.global_position
	var para := de + f * dist
	var q := PhysicsRayQueryParameters3D.create(de, para)
	q.exclude = [m.jog.get_rid()]
	q.collision_mask = 1
	var hit: Dictionary = m.jog.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		return Vector3.INF
	return Vector3(para.x, 0.05, para.z)


## Ele aprendeu a olhar para tras. Entao ela vem pela frente: passos que se aproximam
## do escuro a frente e param a uns 3 m. Nao tem nada ali.
func _na_frente() -> void:
	var p0 := _frente_livre()
	if p0 == Vector3.INF:
		return
	print("MEMORIA na_frente (olhou pra tras ", olhares.size(), "x)")
	var passos: Array[AudioStream] = m.jog.lista_passos()
	if passos.is_empty():
		return
	var s := AudioStreamPlayer3D.new()
	s.bus = "Sfx"
	s.max_distance = 14.0
	s.unit_size = 1.8
	s.position = p0
	m.add_child(s)
	var alvo: Vector3 = m.jog.global_position
	for i in 4:
		if not is_inside_tree() or not m.jog.controle:
			break
		s.stream = passos[randi() % passos.size()]
		s.volume_db = -8.0 + i * 2.0
		s.play()
		# cada passo um pouco mais perto, parando a 3 m
		var d: Vector3 = alvo - s.position
		d.y = 0
		if d.length() > 3.2:
			s.position += d.normalized() * minf(0.6, d.length() - 3.0)
		await m.espera(randf_range(0.7, 0.95))
	await m.espera(1.2)
	s.queue_free()
	m.medo.forcar(0.6, 2.0)


## O celular tira uma foto sozinho: o comodo onde voce esta, visto de tras. Voce nao aparece.
func _foto_sozinha() -> void:
	m.som("notificacao", -6)
	m.celular._mostrar_toast("Câmera: 1 foto nova")
	await m.espera(2.0)
	if not m.jog.controle or m.lendo:
		return
	var f := _frente_dir()
	var olho: Vector3 = m.jog.camera.global_position
	var de: Vector3 = olho - f * 2.2 + Vector3(0, 0.35, 0)
	var q := PhysicsRayQueryParameters3D.create(olho, de)
	q.exclude = [m.jog.get_rid()]
	q.collision_mask = 1
	var hit: Dictionary = m.jog.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var hp: Vector3 = hit["position"]
		de = hp + (olho - hp).normalized() * 0.25
	var tex: Texture2D = await capturar(de, olho + f * 2.0, Vector2i(320, 200))
	m.celular._toast.visible = false
	m.celular._toast_t = 0.0
	m.lendo = true
	m.jog.controle = false
	print("MEMORIA foto_sozinha")
	if tex != null:
		await m.hud.mostrar_imagem(tex, "Você não tirou essa foto. É o lugar onde você está agora, visto de trás. Você não aparece nela.")
	else:
		await m.fala("", "Na galeria, uma foto que você não tirou. O lugar onde você está. Visto de trás.")
	m.lendo = false
	m.jog.controle = true
	m.medo.forcar(0.5, 2.0)


## Foto de um ponto qualquer da casa (SubViewport renderizado uma vez). null sem placa de video.
func capturar(de: Vector3, para: Vector3, tam: Vector2i, extra: Node3D = null) -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null
	var sv := SubViewport.new()
	sv.size = tam
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	m.add_child(sv)
	var cam := Camera3D.new()
	cam.fov = 70
	sv.add_child(cam)
	cam.global_position = de
	cam.look_at(para)
	cam.current = true
	if extra != null:
		extra.visible = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	if extra != null:
		extra.visible = false
	sv.queue_free()
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


## Espelho do banheiro: de madrugada, o reflexo mostra alguem atras de voce que nao esta la.
## Chamado por descobertas.gd ao examinar o espelho (versao 2+), uma vez por partida.
var _reflexo_feito := false


func reflexo() -> bool:
	if _reflexo_feito or DisplayServer.get_name() == "headless":
		return false
	_reflexo_feito = true
	var esp := Vector3(0.15, 1.55, -4.6)
	var olho: Vector3 = m.jog.camera.global_position
	var d := olho - esp
	d.y = 0
	d = d.normalized()
	var atras := Vector3(olho.x, 0, olho.z) + d * 0.9
	var v: Node3D = m.casa.modelo("coisa_espelho", m.casa.COISA, 2.1, atras, 0)
	PS1.tingir(v, Color(0.28, 0.27, 0.27))
	v.rotation.y = atan2(esp.x - atras.x, esp.z - atras.z)
	v.visible = false
	var tex: Texture2D = await capturar(esp + Vector3(0.05, 0, 0), olho, Vector2i(260, 300), v)
	v.queue_free()
	if tex == null:
		return false
	var img := tex.get_image()
	img.flip_x()
	print("MEMORIA reflexo")
	await m.hud.mostrar_imagem(ImageTexture.create_from_image(img), "No espelho, atrás do seu ombro, alguém. Você vira. A cortina do box. Mais nada.")
	m.medo.forcar(0.8, 2.5)
	return true
