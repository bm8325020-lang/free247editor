extends Node
## Sons que dao informacao. Cada estado da Coisa tem uma assinatura que o jogador aprende a ler:
##   patrulha  passos lentos e pesados (grave). Quanto mais perto, mais alto. Pararam = ela escuta.
##   ouvir     rosnado baixo uma vez, e os passos param. Fique quieto.
##   cacar     rugido e passos rapidos. Corra ou se esconda.
## Uma dica unica, na primeira vez, ensina isso sem tutorial.

var m: Node
var _passo: AudioStreamPlayer3D
var _fala: AudioStreamPlayer3D
var _streams: Array[AudioStream] = []
var _ult_estado := ""
var _ult_pos := Vector3.ZERO
var _prox := 0.0
var _dicas := {}
const ARQ := "user://progresso.cfg"


func _init(main: Node) -> void:
	m = main


func _ready() -> void:
	_passo = AudioStreamPlayer3D.new()
	_passo.bus = "Sfx"
	_passo.max_distance = 16.0
	_passo.unit_size = 2.2
	m.add_child(_passo)
	_fala = AudioStreamPlayer3D.new()
	_fala.bus = "Sfx"
	_fala.max_distance = 14.0
	_fala.unit_size = 2.0
	m.add_child(_fala)
	var cfg := ConfigFile.new()
	if cfg.load(ARQ) == OK:
		for k in ["passos", "ouvir", "cacar"]:
			_dicas[k] = cfg.get_value("dicas", k, false)


func _dica(id: String, titulo: String, sub: String) -> void:
	if _dicas.get(id, false):
		return
	_dicas[id] = true
	var cfg := ConfigFile.new()
	cfg.load(ARQ)
	cfg.set_value("dicas", id, true)
	cfg.save(ARQ)
	m.hud.cartao(titulo, sub, 4.5)


func _process(dt: float) -> void:
	var c: Node3D = m.coisa_caca
	if c == null or not c.visible or not m.caca_ativa or m._pego or not m.noite.ativa:
		_ult_estado = ""
		return
	if _streams.is_empty():
		_streams = m.jog.lista_passos()
		if _streams.is_empty():
			return
	var est: String = m.noite.estado
	var pos: Vector3 = c.global_position
	var andou := Vector2(pos.x - _ult_pos.x, pos.z - _ult_pos.z).length() / maxf(dt, 0.001)
	_ult_pos = pos
	if est != _ult_estado:
		_entrou(est, pos)
		_ult_estado = est
	_prox -= dt
	var anda := andou > 0.5 and est != "emboscada"
	if anda and _prox <= 0.0:
		# passos pesados: grave e longos; mais rapidos quando ela caca
		var rapido := est == "cacar"
		_prox = 0.36 if rapido else 0.95
		_passo.stream = _streams.pick_random()
		_passo.global_position = pos
		_passo.pitch_scale = randf_range(0.5, 0.6) if not rapido else randf_range(0.68, 0.78)
		_passo.volume_db = -1.0 if rapido else -3.0
		_passo.play()
		if not rapido:
			_dica("passos", "PASSOS PESADOS", "É ela rondando. Quanto mais alto, mais perto. Se pararem, ela está escutando.")


func _entrou(est: String, pos: Vector3) -> void:
	match est:
		"ouvir":
			_fala.stream = m.carregar_som("rosnado_coisa")
			_fala.global_position = pos + Vector3(0, 1.6, 0)
			_fala.volume_db = -6.0
			_fala.pitch_scale = 0.8
			_fala.play()
			_dica("ouvir", "ELA OUVIU ALGO", "O rosnado baixo: ela está indo ver. Fique quieto e longe.")
		"cacar":
			_fala.stream = m.carregar_som("rugido")
			_fala.global_position = pos + Vector3(0, 1.6, 0)
			_fala.volume_db = 0.0
			_fala.pitch_scale = 1.0
			_fala.play()
			_dica("cacar", "ELA TE VIU", "O rugido: ela está correndo atrás de você. Esconda-se ou apague a lanterna e fuja.")
