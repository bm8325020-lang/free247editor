extends Node
## Environmental Disturbance: objetos da casa que se mexem DE VERDADE, com o som junto.
## Movimento com aceleracao plausivel (comeca devagar, tranco, assenta), nada de teleporte
## na frente do jogador. O que mudou fica mudado (a casa lembra).
##   cadeira_arrasta  a cadeira da cozinha arrasta para longe da mesa (ou volta)
##   copo_cai         o copo treme, escorrega ate a borda, cai e quebra (uma vez)
##   lampada_balanca  a lampada do corredor balanca sozinha, e a luz balanca junto
##   porta_abre       uma porta fechada perto abre devagar, rangendo
##   quadro_cai       o quadro do corredor solta do prego e cai (uma vez)

var m: Node
var casa: Node3D
var cadeira: Node3D
var _cadeira_longe := false
var copo: Node3D
var copo_caiu := false
var quadro_caiu := false
var _balancando := false
var _luz_base := Vector3.ZERO

const MESA_TAMPO := 0.95
const CADEIRA_POS := Vector3(8.5, 0, 3.72)   # no canto da cozinha, encostada na parede


func _init(main: Node) -> void:
	m = main


func _ready() -> void:
	casa = m.casa
	_montar_cadeira()
	_montar_copo()
	if casa.luz_corredor != null:
		_luz_base = casa.luz_corredor.position


func _montar_cadeira() -> void:
	cadeira = Node3D.new()
	cadeira.position = CADEIRA_POS
	cadeira.rotation_degrees.y = 90.0    # encosto na parede, assento para o meio da cozinha
	casa.add_child(cadeira)
	var mad := PS1.mat("madeira", 0.4, Color(0.4, 0.28, 0.18))
	for p in [Vector2(-0.19, -0.19), Vector2(0.19, -0.19), Vector2(-0.19, 0.19), Vector2(0.19, 0.19)]:
		casa.caixa(Vector3(p.x - 0.02, 0, p.y - 0.02), Vector3(p.x + 0.02, 0.44, p.y + 0.02), mad, false, cadeira)
	casa.caixa(Vector3(-0.22, 0.44, -0.22), Vector3(0.22, 0.48, 0.22), mad, false, cadeira)
	casa.caixa(Vector3(-0.21, 0.48, 0.17), Vector3(-0.17, 0.95, 0.21), mad, false, cadeira)
	casa.caixa(Vector3(0.17, 0.48, 0.17), Vector3(0.21, 0.95, 0.21), mad, false, cadeira)
	casa.caixa(Vector3(-0.21, 0.72, 0.18), Vector3(0.21, 0.92, 0.2), mad, false, cadeira)


func _montar_copo() -> void:
	copo = Node3D.new()
	copo.position = Vector3(7.25, MESA_TAMPO, 2.88)
	casa.add_child(copo)
	casa.caixa(Vector3(-0.032, 0, -0.032), Vector3(0.032, 0.11, 0.032), PS1.liso(Color(0.78, 0.84, 0.86), 0.05), false, copo)
	casa.caixa(Vector3(-0.026, 0.005, -0.026), Vector3(0.026, 0.06, 0.026), PS1.liso(Color(0.5, 0.42, 0.3)), false, copo)   # resto de cafe


## Sem som e sem animacao: a cadeira aparece puxada da mesa, virada para a porta da sala
## (usado pelas cadeias de eventos: "a TV mostrou", "o barulho na cozinha").
func cadeira_puxada() -> void:
	_cadeira_longe = true
	cadeira.position = CADEIRA_POS + Vector3(-0.85, 0, -0.35)
	cadeira.rotation_degrees.y = 135.0


## O evento pode acontecer agora?
func pode(id: String) -> bool:
	var pj: Vector3 = m.jog.global_position
	match id:
		"cadeira_arrasta":
			return pj.distance_to(cadeira.global_position) < 8.0 and pj.distance_to(cadeira.global_position) > 1.6
		"copo_cai":
			# precisa ver (ou quase): de longe, ouvir quebrar tambem funciona
			return not copo_caiu and pj.distance_to(copo.global_position) < 7.0 and pj.distance_to(copo.global_position) > 1.4
		"lampada_balanca":
			return not _balancando and casa.pendente_corredor != null and pj.distance_to(casa.pendente_corredor.global_position) < 7.0
		"quadro_cai":
			return not quadro_caiu and pj.distance_to(casa.quadro_corredor.global_position) < 7.0
		"porta_abre":
			return _porta_perto() != null
	return false


func trata(id: String) -> bool:
	return id in ["cadeira_arrasta", "copo_cai", "lampada_balanca", "quadro_cai", "porta_abre"]


func executar(id: String) -> void:
	match id:
		"cadeira_arrasta":
			await _cadeira_arrasta()
		"copo_cai":
			await _copo_cai()
		"lampada_balanca":
			await _lampada_balanca()
		"quadro_cai":
			await _quadro_cai()
		"porta_abre":
			await _porta_abre()


func _cadeira_arrasta() -> void:
	# arrasto curto e irregular (dois trancos), como alguem puxando para sentar
	var dir := Vector3(-1, 0, 0) if not _cadeira_longe else Vector3(1, 0, 0)
	_cadeira_longe = not _cadeira_longe
	var p0 := cadeira.position
	var giro := randf_range(10.0, 22.0) * (1.0 if randf() < 0.5 else -1.0)
	if not _cadeira_longe:
		giro = 90.0 - cadeira.rotation_degrees.y   # volta alinhada
	m.som3d("cadeira", cadeira.global_position + Vector3(0, 0.4, 0), 0)
	var tw := m.create_tween()
	tw.tween_property(cadeira, "position", p0 + dir * 0.18, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.12)
	tw.tween_property(cadeira, "position", p0 + dir * 0.46, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(cadeira, "rotation_degrees:y", cadeira.rotation_degrees.y + giro, 0.38)
	await tw.finished


func _copo_cai() -> void:
	copo_caiu = true
	var p := copo.position
	# treme (algo bateu na mesa por baixo)
	m.som3d("clique", copo.global_position, -14)
	for i in 6:
		copo.position = p + Vector3(randf_range(-0.006, 0.006), 0, randf_range(-0.006, 0.006))
		await m.espera(0.05)
	copo.position = p
	await m.espera(0.6)
	# escorrega ate a borda, cada vez mais rapido
	var borda := Vector3(p.x, p.y, 3.06)
	var tw := m.create_tween()
	tw.tween_property(copo, "position", borda, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	# cai: queda livre (~0.44 s de 0.95 m), girando
	var queda := m.create_tween().set_parallel(true)
	queda.tween_property(copo, "position:y", 0.02, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	queda.tween_property(copo, "position:z", borda.z + 0.22, 0.44)
	queda.tween_property(copo, "rotation_degrees:x", 110.0, 0.44)
	await queda.finished
	var s: AudioStreamPlayer3D = m._player3d("prato_quebra", copo.global_position + Vector3(0, 0.1, 0), -2, 9)
	s.pitch_scale = 1.5
	s.finished.connect(s.queue_free)
	s.play()
	copo.visible = false
	# cacos no chao (ficam)
	var vidro := PS1.liso(Color(0.78, 0.84, 0.86), 0.05)
	for i in 7:
		var c := Vector3(copo.position.x + randf_range(-0.25, 0.25), 0.003, copo.position.z + randf_range(-0.2, 0.3))
		var t := randf_range(0.012, 0.03)
		var caco: MeshInstance3D = casa.caixa(c - Vector3(t, 0, t * 0.6), c + Vector3(t, 0.006, t * 0.6), vidro, false)
		caco.rotation_degrees.y = randf() * 180.0


func _lampada_balanca() -> void:
	_balancando = true
	var piv: Node3D = casa.pendente_corredor
	var luz: OmniLight3D = casa.luz_corredor
	var amp := randf_range(16.0, 24.0)
	var ang := randf() * TAU   # direcao do empurrao
	var dur := 9.0
	var t := 0.0
	m.som3d("rangido", piv.global_position, -16)
	while t < dur:
		var dt: float = m.get_process_delta_time()
		t += dt
		var a := deg_to_rad(amp * exp(-t * 0.38) * sin(t * TAU / 1.6))
		piv.rotation = Vector3(a * cos(ang), 0, a * sin(ang))
		if luz != null:
			# a luz acompanha a lampada (o claro balanca pelo corredor)
			luz.position = piv.position + piv.basis * Vector3(0, -0.6, 0)
		await m.get_tree().process_frame
	piv.rotation = Vector3.ZERO
	if luz != null:
		luz.position = _luz_base
	_balancando = false


func _quadro_cai() -> void:
	quadro_caiu = true
	var q: Node3D = casa.quadro_corredor
	# escorrega um pouco no prego... e solta
	m.som3d("rangido", q.global_position, -12)
	var tw := m.create_tween()
	tw.tween_property(q, "rotation_degrees:x", q.rotation_degrees.x - 8.0, 0.5).set_trans(Tween.TRANS_SINE)
	await tw.finished
	await m.espera(randf_range(0.6, 1.4))
	var queda := m.create_tween().set_parallel(true)
	queda.tween_property(q, "position:y", 0.3, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	queda.tween_property(q, "position:x", q.position.x - 0.06, 0.5)
	queda.tween_property(q, "rotation_degrees:z", -14.0, 0.5)
	await queda.finished
	m.som3d("batida_porta", q.global_position, -2)
	# vidro do quadro trinca no impacto
	var s: AudioStreamPlayer3D = m._player3d("prato_quebra", q.global_position, -10, 7)
	s.pitch_scale = 1.8
	s.finished.connect(s.queue_free)
	s.play()
	# assenta inclinado contra a parede
	var tw2 := m.create_tween()
	tw2.tween_property(q, "rotation_degrees:z", -20.0, 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await tw2.finished


## Uma porta fechada, perto (ate 7 m), no comodo do jogador ou ao lado.
func _porta_perto() -> Node3D:
	var pj: Vector3 = m.jog.global_position
	var ops: Array = []
	for pn in [casa.porta_quarto, casa.porta_banheiro, casa.porta_corredor, casa.porta_quarto_pais2,
			casa.porta_banheiro2, casa.porta_suite, casa.porta_infantil]:
		var p: Node3D = pn
		if p == null or not p.is_inside_tree():
			continue
		var base: float = p.get_meta("base", 0.0)
		if absf(p.rotation_degrees.y - base) > 8.0:
			continue
		var d := p.global_position.distance_to(pj)
		if d < 1.8 or d > 7.0 or absf(p.global_position.y - pj.y) > 1.5:
			continue
		ops.append(p)
	return null if ops.is_empty() else ops.pick_random()


func _porta_abre() -> void:
	var p := _porta_perto()
	if p == null:
		return
	var base: float = p.get_meta("base", 0.0)
	var meio: Vector3 = p.global_position + p.global_basis * Vector3(0.4, 1.0, 0)
	m.som3d("rangido", meio, -4)
	# o trinco solta (estalo), abre uma fresta, para... e continua devagar
	var tw := m.create_tween()
	tw.tween_property(p, "rotation_degrees:y", base - 6.0, 0.15)
	tw.tween_interval(randf_range(0.8, 1.6))
	tw.tween_property(p, "rotation_degrees:y", base - randf_range(32.0, 48.0), 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
