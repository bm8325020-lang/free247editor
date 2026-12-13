extends Node
## Entity AI fora da cacada: a presenca. Ela quase nunca se mostra; voce percebe que ela esta perto.
## Estados:
##   ausente    nada
##   rondando   ("vizinho_ronda") passos lentos no comodo ao lado, atras da porta
##   seguindo   ("seguindo") passos atras de voce, no seu ritmo. Voce para: ela da mais um passo e para.
##              Voce vira para olhar: os passos somem na hora. Nao tem nada la.
## A cacada (main._cacar / noite.gd) continua sendo a IA de quando ela vem de verdade.
## Coerencia: nada daqui acontece com a Coisa cacando (eventos_terror marca caca=false).

var m: Node
var estado := "ausente"
var _passos: Array[AudioStream] = []
var _som: AudioStreamPlayer3D
var _ult_passo_jog := 0.0
var _contou := 0
var _vultos := 0
var _vulto: Node3D


func _init(main: Node) -> void:
	m = main


func _ready() -> void:
	_som = AudioStreamPlayer3D.new()
	_som.bus = "Sfx"
	_som.max_distance = 12.0
	_som.unit_size = 1.6
	m.add_child(_som)
	m.jog.passo_dado.connect(_on_passo)


func _streams() -> Array[AudioStream]:
	if _passos.is_empty():
		_passos = m.jog.lista_passos()
	return _passos


func trata(id: String) -> bool:
	return id in ["seguindo", "vizinho_ronda"]


func pode(id: String) -> bool:
	if _streams().is_empty() or estado != "ausente":
		return false
	match id:
		"seguindo":
			return true
		"vizinho_ronda":
			return _ponto_ao_lado() != Vector3.INF
	return false


func executar(id: String) -> void:
	match id:
		"seguindo":
			await _seguir()
		"vizinho_ronda":
			await _rondar()


func _on_passo(_pos: Vector3) -> void:
	_ult_passo_jog = Time.get_ticks_msec() / 1000.0
	if estado != "seguindo":
		return
	_contou += 1
	# o passo dela vem um pouco depois do seu, como um eco que nao e eco
	_passo_atras(randf_range(0.22, 0.34))


func _atras(dist: float) -> Vector3:
	var v: Vector3 = m.jog.velocity
	v.y = 0
	var tras: Vector3 = -v.normalized() if v.length() > 0.2 else m.jog.cabeca.global_transform.basis.z
	tras.y = 0
	return m.jog.global_position + tras.normalized() * dist + Vector3(0, 0.1, 0)


func _passo_atras(atraso: float) -> void:
	await m.espera(atraso)
	if estado != "seguindo":
		return
	_som.global_position = _atras(randf_range(2.2, 2.9))
	_som.stream = _streams().pick_random()
	_som.pitch_scale = randf_range(0.78, 0.86)   # mais pesado que o seu
	_som.volume_db = -9.0
	_som.play()


func _seguir() -> void:
	estado = "seguindo"
	_contou = 0
	print("PRESENCA seguindo")
	# so comeca quando voce anda (espera ate 20 s; parado demais, ela desiste)
	var espera_andar := 0.0
	while m.jog.velocity.length() < 0.5 and espera_andar < 20.0:
		await m.get_tree().process_frame
		espera_andar += m.get_process_delta_time()
		if not m.jog.controle or m.caca_ativa:
			estado = "ausente"
			return
	if espera_andar >= 20.0:
		estado = "ausente"
		return
	var t := 0.0
	var parado := 0.0
	var ponto_olhar := _atras(2.5)
	while t < 16.0 and estado == "seguindo":
		await m.get_tree().process_frame
		var dt: float = m.get_process_delta_time()
		t += dt
		if m.jog.velocity.length() > 0.5:
			parado = 0.0
			ponto_olhar = _atras(2.5) + Vector3(0, 1.2, 0)
		else:
			parado += dt
		# virou para olhar: some na hora
		if m.jog.vendo(ponto_olhar, 35.0, false) and t > 1.0:
			print("PRESENCA olhou para tras: sumiu")
			break
		# voce parou: ela da mais UM passo... e para tambem
		if parado > 1.2:
			_som.global_position = ponto_olhar - Vector3(0, 1.1, 0)
			_som.stream = _streams().pick_random()
			_som.pitch_scale = 0.8
			_som.volume_db = -7.0
			_som.play()
			print("PRESENCA parou quando voce parou")
			await m.espera(2.5)
			break
		if not m.jog.controle or m.caca_ativa:
			break
	print("PRESENCA fim, passos dela: ", _contou)
	estado = "ausente"


## Um ponto do outro lado de uma porta do comodo do jogador.
func _ponto_ao_lado() -> Vector3:
	var zj: String = m._zona(m.jog.global_position)
	var ops: Array = []
	for k: String in m._PORTAS:
		var par := k.split("|")
		if par.size() != 2 or not zj in par:
			continue
		var outro: String = par[1] if par[0] == zj else par[0]
		if not outro in ["sala", "cozinha", "corredor", "quarto", "banheiro", "salao", "hospedes", "biblioteca"]:
			continue
		var pts: Array = m._PORTAS[k]
		var p: Vector3 = pts[-1] if par[0] == zj else pts[0]   # o lado de la
		if p.distance_to(m.jog.global_position) < 9.0 and p.distance_to(m.jog.global_position) > 2.0:
			ops.append(p)
	return Vector3.INF if ops.is_empty() else ops.pick_random()


func _rondar() -> void:
	var p := _ponto_ao_lado()
	if p == Vector3.INF:
		return
	estado = "rondando"
	print("PRESENCA rondando no comodo ao lado ", m._zona(p))
	var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	for i in randi_range(2, 4):
		_som.global_position = p + dir * (0.5 * i) + Vector3(0, 0.1, 0)
		_som.stream = _streams().pick_random()
		_som.pitch_scale = randf_range(0.8, 0.88)
		_som.volume_db = -12.0
		_som.play()
		await m.espera(randf_range(0.9, 1.3))   # lento: ninguem anda assim
	estado = "ausente"


## Voce usou o botao de olhar para tras. Com ela seguindo, as vezes ela esta la:
## parada, 3,5 m atras, por menos de um segundo. Depois nao tem nada. Maximo 2 por partida.
func olhou_atras() -> void:
	if estado != "seguindo" or _vultos >= 2 or _vulto != null:
		return
	if _vultos == 1 and randf() > 0.5:
		return
	var cam: Camera3D = m.jog.camera
	var yaw: float = deg_to_rad(m.jog.yaw_graus())
	var f := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var de: Vector3 = cam.global_position
	var para: Vector3 = de + f * 3.5
	var q := PhysicsRayQueryParameters3D.create(de, para)
	q.exclude = [m.jog.get_rid()]
	q.collision_mask = 1   # so paredes e moveis (nao as areas de interacao)
	if not m.jog.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return      # parede no caminho: nao aparece (nada de vulto dentro da parede)
	_vultos += 1
	_vulto = m.casa.modelo("coisa_vulto", m.casa.COISA, 2.15, Vector3(para.x, 0.0, para.z), 0)
	PS1.tingir(_vulto, Color(0.3, 0.29, 0.29))
	_vulto.rotation.y = atan2(de.x - para.x, de.z - para.z)
	print("VULTO ATRAS")
	m.medo.forcar(1.0, 2.5)
	m.jog.tremer(0.6)
	await m.espera(0.7)
	_vulto.queue_free()
	_vulto = null
