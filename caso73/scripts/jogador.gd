extends CharacterBody3D
## Jogador em primeira pessoa. Recebe movimento e olhar do HUD (toque)
## ou do teclado/mouse, e avisa quando interage com algo.

signal interagiu(acao: String)
signal barulho(pos: Vector3)    # passo correndo (a Coisa ouve)
signal passo_dado(pos: Vector3)  # todo passo (a presenca anda no seu ritmo)

const VEL := 1.9
const ALTURA_OLHO := 1.58

var camera: Camera3D
var cabeca: Node3D
var raio: RayCast3D
var controle := true            # false durante cenas
var mover := Vector2.ZERO       # vindo do joystick (-1..1)
var foco: StaticBody3D = null   # interagivel na mira
var chao := "taco"              # para o som de passo

var _yaw := 0.0
var _pitch := 0.0
var _bob := 0.0
var _prox_passo := 0.0
var _tremor := 0.0
var _passos: Array[AudioStream] = []
var _passos_molhados: Array[AudioStream] = []
var _som_passo: AudioStreamPlayer3D
var _fov_base := 70.0
var _andando_sozinho := false
var lanterna: SpotLight3D
var pode_correr := false      # so na noite: joystick no talo = corre (e faz barulho)
var correndo := false
var mao_lanterna: Node3D


func _ready() -> void:
	floor_snap_length = 0.2
	floor_max_angle = deg_to_rad(50)
	var cap := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.28
	cs.height = 1.7
	cap.shape = cs
	cap.position.y = 0.85
	add_child(cap)
	cabeca = Node3D.new()
	cabeca.position.y = ALTURA_OLHO
	add_child(cabeca)
	camera = Camera3D.new()
	camera.fov = _fov_base
	camera.near = 0.05
	camera.far = 40.0
	camera.current = true
	cabeca.add_child(camera)
	# lanterna de pilha velha: luz amarelada, centro forte e borda que se desfaz (nada de disco
	# recortado), um halo fraco em volta, e ela atrasa um pouco atras do olhar, como na mao.
	lanterna = SpotLight3D.new()
	lanterna.light_color = Color(1.0, 0.88, 0.66)
	lanterna.light_energy = 3.0
	lanterna.spot_range = 11.0
	lanterna.spot_angle = 30.0
	lanterna.spot_angle_attenuation = 2.4
	lanterna.spot_attenuation = 1.3
	lanterna.light_specular = 0.0
	lanterna.shadow_enabled = true
	lanterna.add_to_group("sombra")
	lanterna.visible = false
	lanterna.top_level = true
	camera.add_child(lanterna)
	var halo := SpotLight3D.new()
	halo.light_color = Color(1.0, 0.85, 0.62)
	halo.light_energy = 0.35
	halo.spot_range = 7.0
	halo.spot_angle = 52.0
	halo.spot_angle_attenuation = 1.6
	halo.spot_attenuation = 1.6
	halo.light_specular = 0.0
	lanterna.add_child(halo)
	mao_lanterna = PS1.lanterna_modelo()
	mao_lanterna.position = Vector3(0.27, -0.23, -0.45)
	mao_lanterna.rotation_degrees = Vector3(6, 9, 0)
	camera.add_child(mao_lanterna)
	raio = RayCast3D.new()
	raio.target_position = Vector3(0, 0, -1.7)
	raio.collision_mask = 1 | 2
	raio.collide_with_areas = false
	camera.add_child(raio)
	# passos gravados (ElevenLabs). Sem eles o jogo fica sem som de passo:
	# os sintetizados antigos soavam falsos demais.
	for i in 4:
		var a := "res://sons/passo_piso_%d.mp3" % (i + 1)
		var b := "res://sons/passo_molhado_el_%d.mp3" % (i + 1)
		if ResourceLoader.exists(a):
			_passos.append(load(a))
		if ResourceLoader.exists(b):
			_passos_molhados.append(load(b))
	# sem os do ElevenLabs: passos reais CC0 (sons/CREDITOS.txt)
	if _passos.is_empty():
		for i in 4:
			var c := "res://sons/passo_casa_%d.wav" % (i + 1)
			if ResourceLoader.exists(c):
				_passos.append(load(c))
	if _passos_molhados.is_empty():
		_passos_molhados = _passos
	_som_passo = AudioStreamPlayer3D.new()
	_som_passo.position.y = 0.1
	_som_passo.volume_db = -8
	_som_passo.bus = "Sfx"
	add_child(_som_passo)


## Os sons de passo do piso de dentro (a presenca usa os mesmos, mais graves).
func lista_passos() -> Array[AudioStream]:
	return _passos


func olhar(dx: float, dy: float) -> void:
	if not controle:
		return
	_yaw -= dx
	_pitch = clamp(_pitch - dy, deg_to_rad(-80), deg_to_rad(80))


func definir_direcao(yaw_graus: float, pitch_graus: float = 0.0) -> void:
	_yaw = deg_to_rad(yaw_graus)
	_pitch = deg_to_rad(pitch_graus)


func yaw_graus() -> float:
	return rad_to_deg(_yaw)


func tremer(forca: float) -> void:
	_tremor = max(_tremor, forca)


## Vira a camera suavemente para um ponto (para cenas guiadas).
func virar_para(alvo: Vector3, tempo: float = 0.8) -> void:
	var d := alvo - camera.global_position
	var yaw_alvo := atan2(-d.x, -d.z)
	var pitch_alvo := atan2(d.y, Vector2(d.x, d.z).length())
	# menor caminho
	while yaw_alvo - _yaw > PI:
		yaw_alvo -= TAU
	while yaw_alvo - _yaw < -PI:
		yaw_alvo += TAU
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "_yaw", yaw_alvo, tempo)
	tw.tween_property(self, "_pitch", pitch_alvo, tempo)
	await tw.finished


## Anda sozinho ate um ponto (cena guiada).
func andar_ate(alvo: Vector3, vel: float = 1.6) -> void:
	var antes := controle
	controle = false
	_andando_sozinho = true
	var limite := 12.0
	while limite > 0.0:
		limite -= get_physics_process_delta_time()
		var d := alvo - global_position
		d.y = 0
		if d.length() < 0.12:
			break
		var dir := d.normalized()
		var alvo_yaw := atan2(-dir.x, -dir.z)
		_yaw = lerp_angle(_yaw, alvo_yaw, 0.08)
		velocity.x = dir.x * vel
		velocity.z = dir.z * vel
		await get_tree().physics_frame
	velocity = Vector3.ZERO
	_andando_sozinho = false
	if limite <= 0.0:
		print("PRESO em ", global_position, " indo para ", alvo)
	controle = antes


## true se o ponto esta dentro do cone de visao (angulo em graus) e sem parede na frente.
func vendo(ponto: Vector3, angulo: float = 25.0, checar_parede: bool = true) -> bool:
	var frente := -camera.global_transform.basis.z
	var d := ponto - camera.global_position
	if d.length() < 0.01:
		return true
	if frente.angle_to(d.normalized()) > deg_to_rad(angulo):
		return false
	if checar_parede:
		var q := PhysicsRayQueryParameters3D.create(camera.global_position, ponto, 1)
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		if not r.is_empty() and (r.position as Vector3).distance_to(ponto) > 0.4:
			return false
	return true


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_E or e.keycode == KEY_SPACE or e.keycode == KEY_ENTER:
			usar()


func usar() -> void:
	if controle and foco != null:
		interagiu.emit(str(foco.get_meta("acao")))


func _physics_process(dt: float) -> void:
	_seguir_lanterna(dt)
	var entrada := mover
	if controle:
		var k := Vector2(
			Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
			Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up"))
		if Input.is_key_pressed(KEY_W): k.y -= 1
		if Input.is_key_pressed(KEY_S): k.y += 1
		if Input.is_key_pressed(KEY_A): k.x -= 1
		if Input.is_key_pressed(KEY_D): k.x += 1
		if k.length() > 0.0:
			entrada = k.limit_length(1.0)
	else:
		entrada = Vector2.ZERO
		# em cena guiada o jogador para na hora (so andar_ate move sozinho)
		if not _andando_sozinho:
			velocity.x = 0.0
			velocity.z = 0.0
	if controle:
		var base := Basis(Vector3.UP, _yaw)
		var dir := base * Vector3(entrada.x, 0, entrada.y)
		correndo = pode_correr and (entrada.length() > 0.93 or Input.is_key_pressed(KEY_SHIFT)) and entrada.length() > 0.5
		var vel := VEL * (1.6 if correndo else 1.0)
		velocity.x = dir.x * vel
		velocity.z = dir.z * vel
	velocity.y -= 9.8 * dt if not is_on_floor() else 0.0
	move_and_slide()

	rotation.y = 0
	cabeca.rotation = Vector3(_pitch, _yaw, 0)
	# balanco da cabeca e passos
	var v := Vector2(velocity.x, velocity.z).length()
	if v > 0.2:
		_bob += dt * v * 4.2
		_prox_passo -= dt * v
		if _prox_passo <= 0.0:
			_prox_passo = 0.78
			_passo()
	else:
		_bob = lerp(_bob, round(_bob / PI) * PI, 0.1)
	var t := Time.get_ticks_msec() / 1000.0
	camera.position = Vector3(cos(_bob * 0.5) * 0.025, abs(sin(_bob)) * 0.04 - 0.02, 0)
	camera.position.y += sin(t * 1.3) * 0.004
	if _tremor > 0.0:
		camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _tremor * 0.06
		camera.rotation.z = randf_range(-1, 1) * _tremor * 0.05
		_tremor = max(0.0, _tremor - dt * 1.6)
	else:
		camera.rotation.z = 0.0

	# o que esta na mira
	# (interagiveis desligados nao bloqueiam a mira dos que estao atras deles)
	foco = null
	if controle:
		raio.clear_exceptions()
		for i in 4:
			raio.force_raycast_update()
			if not raio.is_colliding():
				break
			var c := raio.get_collider()
			if c is StaticBody3D and c.has_meta("acao"):
				if c.get_meta("ativo", false):
					foco = c
					break
				raio.add_exception(c)
				continue
			break


func _passo() -> void:
	var lista := _passos_molhados if global_position.z > 4.6 else _passos
	if lista.is_empty():
		return
	_som_passo.stream = lista[randi() % lista.size()]
	_som_passo.pitch_scale = randf_range(0.9, 1.08)
	_som_passo.volume_db = -5.0 if correndo else -12.0
	_som_passo.play()
	passo_dado.emit(global_position)
	if correndo:
		barulho.emit(global_position)


func _seguir_lanterna(dt: float) -> void:
	mao_lanterna.visible = lanterna.visible
	if not lanterna.visible:
		lanterna.global_transform = mao_lanterna.global_transform
		return
	var ponta: Transform3D = mao_lanterna.global_transform
	lanterna.global_position = ponta.origin + ponta.basis.z * -0.14
	var q_atual := lanterna.global_basis.get_rotation_quaternion()
	var q_alvo := camera.global_basis.get_rotation_quaternion()
	lanterna.global_basis = Basis(q_atual.slerp(q_alvo, clampf(dt * 14.0, 0.0, 1.0)))
	mao_lanterna.rotation_degrees = Vector3(6, 9, 0)
