class_name Chuva
extends Node
## Chuva viva: nunca e um tapete de ruido constante.
## Cinco camadas reais (fraca, media, forte, rajada + calha do telhado) misturadas por uma
## "intensidade" que sobe e desce sozinha: estiagens quase silenciosas, trechos normais,
## temporais, rajadas de vento e pingos esparsos. O diretor de terror mexe nela:
## no crescendo a casa fica estranhamente quieta, o silencio a corta, o alivio pode trazer trovao.
##
## As camadas ficam dentro de AudioStreamSynchronized (um unico player em main.amb_fora),
## entao os codigos antigos de volume(amb_fora, ...) continuam valendo como volume geral.

const CAMADAS := ["chuva_fraca", "chuva_media", "chuva_forte", "chuva_rajada"]
const GANHO_DB := 4.0     # as camadas novas sao normalizadas mais baixo que a garoa antiga
const TETO_DENTRO_HZ := 1800.0

var m: Node
var intensidade := 0.35    # 0 estiagem .. 1 temporal
var alvo := 0.4
var rajada_v := 0.0        # 0..1, envelope da rajada de vento
var ciclo_escala := 1.0    # <1 acelera os ciclos (usado nos testes/videos)
var _prox_alvo := 6.0
var _prox_rajada := 25.0
var _prox_gota := 3.0
var _estiagem := 0.0       # segundos restantes de silencio forcado
var _sync: AudioStreamSynchronized
var _sync_calha: AudioStreamSynchronized
var _bus: int
var _lp: AudioEffectLowPassFilter
var _fase_ant := ""
var _pesos := [0.0, 0.0, 0.0, 0.0]
var _fase_onda := 0.0      # respiracao lenta da chuva (ondas de 6 a 13 s), mesmo num trecho "normal"


func _init(main: Node = null) -> void:
	m = main


func _ready() -> void:
	_bus = AudioServer.get_bus_index("Chuva")
	if _bus >= 0 and AudioServer.get_bus_effect_count(_bus) > 0:
		_lp = AudioServer.get_bus_effect(_bus, 0) as AudioEffectLowPassFilter


## Chamado por main._sons(): monta o stream sincronizado e o loop da calha.
static func montar_streams() -> AudioStreamSynchronized:
	var s := AudioStreamSynchronized.new()
	s.stream_count = CAMADAS.size()
	for i in CAMADAS.size():
		var o := load("res://sons/%s.ogg" % CAMADAS[i]) as AudioStreamOggVorbis
		o.loop = true
		s.set_sync_stream(i, o)
		s.set_sync_stream_volume(i, -60.0)
	return s


static func montar_calha() -> AudioStreamSynchronized:
	var s := AudioStreamSynchronized.new()
	s.stream_count = 1
	var o := load("res://sons/chuva_calha.ogg") as AudioStreamOggVorbis
	o.loop = true
	s.set_sync_stream(0, o)
	s.set_sync_stream_volume(0, -60.0)
	return s


func ligar(sync: AudioStreamSynchronized, calha: AudioStreamSynchronized) -> void:
	_sync = sync
	_sync_calha = calha


static func _suave(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Pesos lineares (0..1) das camadas fraca, media, forte, rajada para uma intensidade.
static func pesos(i: float, raj: float) -> Array:
	var fraca := clampf(i / 0.25, 0.0, 1.0) * (1.0 - 0.7 * _suave(0.5, 0.8, i))
	var media := _suave(0.2, 0.55, i) * (1.0 - 0.5 * _suave(0.75, 1.0, i))
	var forte := _suave(0.5, 0.8, i)
	var rj := maxf(_suave(0.8, 1.0, i), raj * 0.9)
	return [fraca, media, forte, rj]


static func para_db(w: float) -> float:
	if w < 0.002:
		return -80.0
	return maxf(20.0 * log(w) / log(10.0), -60.0)


func _dentro() -> bool:
	return m.jog != null and m.jog.global_position.z < 4.5


func _fase() -> String:
	var t: Node = m.get("terror")
	return t.fase if t != null else "calma"


func _tensao() -> float:
	var t: Node = m.get("terror")
	return t.tensao if t != null else 0.0


## O silencio do diretor corta a chuva por alguns segundos.
func estiagem(s: float) -> void:
	_estiagem = maxf(_estiagem, s)


func rajada() -> void:
	rajada_v = 1.0


## Trovao distante, abafado (passa pelo barramento Chuva). Sem repeticao imediata.
func trovao(vol := -4.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://sons/trovao.ogg")
	p.bus = "Chuva" if _bus >= 0 else "Amb"
	p.volume_db = vol
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	rajada()


func _sortear_alvo() -> void:
	var r := randf()
	if r < 0.3:
		alvo = randf_range(0.04, 0.2)      # estiagem
	elif r < 0.8:
		alvo = randf_range(0.3, 0.6)       # normal
	else:
		alvo = randf_range(0.7, 0.92)      # temporal
	_prox_alvo = randf_range(20.0, 50.0)


func _process(dt: float) -> void:
	if m == null or m.amb_fora == null or _sync == null or m.jog == null:
		return
	var d := dt / ciclo_escala
	# --- intensidade base
	_prox_alvo -= d
	if _prox_alvo <= 0.0:
		_sortear_alvo()
	var alvo_ef := alvo
	var fase := _fase()
	var ten := _tensao()
	if fase == "crescendo":
		alvo_ef *= 1.0 - 0.45 * ten        # a casa fica estranhamente quieta
	if fase != _fase_ant:
		if fase == "alivio" and _fase_ant == "pico" and randf() < 0.5:
			trovao(-8.0)
		_fase_ant = fase
	if _estiagem > 0.0:
		_estiagem -= dt
		alvo_ef = 0.0
	intensidade = move_toward(intensidade, alvo_ef, (0.2 if _estiagem > 0.0 else 0.04) * d)
	# --- rajadas
	_prox_rajada -= d
	if _prox_rajada <= 0.0:
		_prox_rajada = randf_range(35.0, 90.0)
		if intensidade > 0.25 and _estiagem <= 0.0:
			rajada_v = 1.0
	rajada_v = maxf(rajada_v - d / 4.0, 0.0)
	_fase_onda += d
	var onda := 0.06 * sin(_fase_onda * TAU / 6.3) + 0.05 * sin(_fase_onda * TAU / 11.7 + 1.3)
	var ef := clampf(intensidade + 0.3 * rajada_v + onda * clampf(intensidade * 4.0, 0.0, 1.0), 0.0, 1.0)
	# --- camadas
	_pesos = pesos(ef, rajada_v)
	for i in CAMADAS.size():
		_sync.set_sync_stream_volume(i, para_db(_pesos[i]) + GANHO_DB)
	# --- calha do telhado (dentro de casa): acompanha a intensidade, some nas estiagens
	var wc := _suave(0.04, 0.4, ef) * lerpf(0.55, 1.0, ef)
	_sync_calha.set_sync_stream_volume(0, para_db(wc) + GANHO_DB)
	# --- abafamento: dentro de casa a chuva de fora vira rumor
	if _lp != null:
		var hz := TETO_DENTRO_HZ if _dentro() else 20000.0
		_lp.cutoff_hz = move_toward(_lp.cutoff_hz, hz, 14000.0 * dt)
	# --- pingos esparsos nas pausas
	if m.amb_fora.playing and m.amb_fora.volume_db > -50.0:
		_prox_gota -= d
		if _prox_gota <= 0.0:
			_prox_gota = randf_range(0.8, 4.0)
			if ef < 0.45 and randf() < lerpf(1.0, 0.2, ef / 0.45):
				_gota()


func _gota() -> void:
	var o := Vector3(randf_range(-5.0, 5.0), 1.0, randf_range(-5.0, 5.0))
	if o.length() < 2.0:
		o = o.normalized() * 2.5
	m.som3d("gota_%d" % (1 + randi() % 4), m.jog.global_position + o, randf_range(-14.0, -6.0))
