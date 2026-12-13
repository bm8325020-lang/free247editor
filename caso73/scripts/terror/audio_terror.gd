extends Node
## Dynamic Audio: o som acompanha a tensao do diretor.
##   - o ambiente (bus Amb) vai abafando e baixando no crescendo (efeitos no bus, nao mexe
##     no volume do bus: nao briga com o _vacuo do main)
##   - um grave de presenca sobe com a tensao
##   - silencio(s): antes do pico, o ambiente some quase todo
##   - a geladeira para de zumbir de repente (e o silencio que assusta) e volta depois
## Atualiza a cada 0,25 s. Os efeitos ficam desligados quando nao fazem nada.

var m: Node
var _amb := -1
var _amp: AudioEffectAmplify
var _lp: AudioEffectLowPassFilter
var _drone: AudioStreamPlayer
var _sil_ate := 0.0
var _t := 0.0
var geladeira_parada := false


func _init(main: Node) -> void:
	m = main


func _ready() -> void:
	_amb = AudioServer.get_bus_index("Amb")
	_amp = AudioEffectAmplify.new()
	_lp = AudioEffectLowPassFilter.new()
	_lp.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(_amb, _amp)
	AudioServer.add_bus_effect(_amb, _lp)
	_drone = m._player("drone", "Musica", -80.0, false)
	var tm := Timer.new()
	tm.wait_time = 0.25
	tm.timeout.connect(_tick)
	add_child(tm)
	tm.start()


func silencio(s: float) -> void:
	_sil_ate = _t + s
	if m.get("chuva") != null:
		m.chuva.estiagem(s)


func _tick() -> void:
	var dt := 0.25
	_t += dt
	var d: Node = m.terror
	var ten: float = d.tensao if d != null else 0.0
	var fase: String = d.fase if d != null else "calma"
	var sil := _t < _sil_ate
	# ambiente: quanto maior a tensao, mais fechado
	var alvo_db := 0.0
	var alvo_hz := 20000.0
	if fase == "crescendo" or fase == "pico":
		alvo_db = -9.0 * clampf((ten - 0.3) / 0.7, 0.0, 1.0)
		alvo_hz = lerpf(20000.0, 2200.0, clampf((ten - 0.35) / 0.65, 0.0, 1.0))
	if sil:
		alvo_db = -40.0
	var vel_db := 30.0 if sil else 6.0
	_amp.volume_db = move_toward(_amp.volume_db, alvo_db, vel_db * dt)
	_lp.cutoff_hz = move_toward(_lp.cutoff_hz, alvo_hz, 9000.0 * dt)
	var usa := _amp.volume_db < -0.2 or _lp.cutoff_hz < 19900.0
	AudioServer.set_bus_effect_enabled(_amb, 0, usa)
	AudioServer.set_bus_effect_enabled(_amb, 1, usa)
	# grave de presenca: so com a tensao alta, e some no silencio (o vazio total)
	var alvo_dr := -80.0
	if (fase == "crescendo" or fase == "pico") and ten > 0.45 and not sil:
		alvo_dr = lerpf(-34.0, -18.0, clampf((ten - 0.45) / 0.55, 0.0, 1.0))
	_drone.volume_db = move_toward(_drone.volume_db, alvo_dr, (40.0 if sil else 5.0) * dt)
	if _drone.volume_db > -70.0 and not _drone.playing:
		_drone.play()
	elif _drone.volume_db <= -79.0 and _drone.playing:
		_drone.stop()


func pode_geladeira() -> bool:
	return not geladeira_parada and m.geladeira != null and m.geladeira.playing


## A geladeira desliga de repente. Volta sozinha depois (com o tranco do motor).
func geladeira_para() -> void:
	geladeira_parada = true
	var g: AudioStreamPlayer3D = m.geladeira
	m.som3d("interruptor", g.global_position, -12)
	g.stop()
	print("AUDIO geladeira parou")
	get_tree().create_timer(randf_range(40.0, 75.0), false).timeout.connect(_geladeira_volta)


func _geladeira_volta() -> void:
	var g: AudioStreamPlayer3D = m.geladeira
	if not g.playing and not m.noite.ativa:
		m.som3d("interruptor", g.global_position, -14)
		g.play()
	geladeira_parada = false
