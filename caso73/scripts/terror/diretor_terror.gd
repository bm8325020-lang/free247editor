extends Node
## Horror Director + Horror Pacing.
## Controla a tensao em ciclos: CALMA -> CRESCENDO -> PICO -> ALIVIO.
##   calma      a casa so respira (no maximo um evento sutil)
##   crescendo  eventos sutis e medios, cada vez mais perto; o som ambiente vai fechando
##   pico       silencio, e ai o forte (ou nada: alarme falso)
##   alivio     nada acontece; o som volta. O descanso e o que faz o proximo pico assustar.
## Roda num Timer de 0,5 s (nada por quadro). Nada durante fala, leitura, esconderijo,
## susto roteirizado ou logo depois de cumprir um objetivo (o roteiro tem prioridade).

const Eventos := preload("res://scripts/terror/eventos_terror.gd")

## Tudo que da para ajustar sem mexer na logica.
const CFG := {
	"calma": Vector2(55.0, 100.0),        # duracao da fase (s, sorteada)
	"crescendo": Vector2(30.0, 55.0),
	"alivio": Vector2(40.0, 80.0),
	"intervalo_crescendo": Vector2(14.0, 24.0),   # entre eventos do crescendo
	"silencio_pico": Vector2(2.0, 5.5),  # silencio antes do forte
	"chance_falso": 0.38,                # pico que vira alarme falso
	"chance_calma": 0.2,                 # chance de 1 evento sutil na calma
	"escuro_acelera": 0.7,               # no escuro a calma dura menos
	"acompanhado_freia": 1.35,           # com luz e o Rafa perto, dura mais
	"pausa_objetivo": 15.0,              # depois de cumprir um objetivo
	"pausa_susto_roteiro": 45.0,         # depois de um susto forte do roteiro
}
const ZONAS_CASA := ["sala", "cozinha", "corredor", "quarto", "banheiro", "cima", "salao", "biblioteca", "hospedes"]

var m: Node
var ev := Eventos.new()
var fase := "calma"
var tensao := 0.0          # 0..1 (o audio dinamico le daqui)
var t := 0.0               # tempo de jogo com o diretor rodando (para as recargas)
var ocupado := false
var _t_fase := 0.0
var _dur_fase := 40.0
var _prox := 0.0           # proximo evento do crescendo
var _calma_usou := false
var _segurar := 0.0
var _ult_evento_t := -999.0
var _timer: Timer
var forcar_ativo := false  # so nos testes
var _ultimo_pico_falso := false
var atencao := 0.0         # 0..0.3: cada descoberta chama a atencao dela (calma mais curta)


func _init(main: Node) -> void:
	m = main


func _ready() -> void:
	_timer = Timer.new()
	_timer.wait_time = 0.5
	_timer.timeout.connect(_tick)
	add_child(_timer)
	_timer.start()
	_mudar("calma")


func _mudar(f: String) -> void:
	fase = f
	_t_fase = 0.0
	var r: Vector2 = CFG.get(f, Vector2(0, 0))
	_dur_fase = randf_range(r.x, r.y)
	_calma_usou = false
	if f == "crescendo":
		_prox = randf_range(4.0, 9.0)
	print("TERROR fase ", f, " ", snappedf(_dur_fase, 1.0), " s")


## O diretor pode agir agora?
func ativo() -> bool:
	if not forcar_ativo and not m.modo_livre():
		return false
	if not m.jog.controle or m.hud.falando() or m.lendo or m.escondido or m._pego:
		return false
	return m._zona(m.jog.global_position) in ZONAS_CASA


## Pausa o diretor (o roteiro vai fazer algo).
func segurar(s: float) -> void:
	_segurar = maxf(_segurar, s)


## Algo de fora (a noite, o roteiro) acabou de acontecer: conta como evento.
func externo(id: String, intens: int = 2) -> void:
	_ult_evento_t = t
	ev.registrar(id, t)
	if intens >= 3 and fase != "alivio":
		_mudar("alivio")


func evento_recente(s: float) -> bool:
	return t - _ult_evento_t < s or ocupado


func _escuro() -> bool:
	var z: String = m._zona(m.jog.global_position)
	return not m._aceso(z)


func _acompanhado() -> bool:
	return m.rafa != null and m.rafa.visible and m.rafa.global_position.distance_to(m.jog.global_position) < 4.0


func _tick() -> void:
	var dt := 0.5
	if not ativo():
		tensao = move_toward(tensao, 0.0, dt * 0.05)
		return
	t += dt
	if _segurar > 0.0:
		_segurar -= dt
		return
	# susto forte do roteiro: descanso obrigatorio
	if Time.get_ticks_msec() - m._ultimo_susto_ms < int(CFG["pausa_susto_roteiro"] * 1000.0) and fase != "alivio":
		_mudar("alivio")
	if ocupado:
		return
	_t_fase += dt
	var mult := 1.0
	if _escuro():
		mult *= CFG["escuro_acelera"]
	if _acompanhado():
		mult *= CFG["acompanhado_freia"]
	mult *= 1.0 - atencao
	var alvo := 0.1
	match fase:
		"calma":
			alvo = 0.15
			if not _calma_usou and _t_fase > 12.0 and randf() < 0.02:
				_calma_usou = true
				if randf() < CFG["chance_calma"]:
					_disparar(1, 1)
			if _t_fase > _dur_fase * mult:
				_mudar("crescendo")
		"crescendo":
			alvo = lerpf(0.3, 0.85, clampf(_t_fase / _dur_fase, 0.0, 1.0))
			_prox -= dt
			if _prox <= 0.0:
				var r: Vector2 = CFG["intervalo_crescendo"]
				_prox = randf_range(r.x, r.y)
				# comeca sutil; na segunda metade ja pode ser algo mexendo perto
				_disparar(1, 2 if _t_fase > _dur_fase * 0.4 else 1)
			if _t_fase > _dur_fase:
				_mudar("pico")
		"pico":
			alvo = 1.0
			_pico()
		"alivio":
			alvo = 0.05
			if _t_fase > _dur_fase:
				_mudar("calma")
	if _escuro():
		alvo += 0.1
	tensao = move_toward(tensao, clampf(alvo, 0.0, 1.0), dt * 0.12)


func _pode(id: String) -> bool:
	return m.terror_pode(id)


func _disparar(i_min: int, i_max: int) -> void:
	var zona: String = m._zona(m.jog.global_position)
	var id := ev.escolher(i_min, i_max, zona, t, m.caca_ativa, _pode, m.memoria.zona_favorita())
	if id == "":
		return
	_executar(id)


## Tensao de 0 a 100 e o nome do momento (para o relatorio e os testes).
func tensao_100() -> int:
	return int(round(tensao * 100.0))


func estado_nome() -> String:
	match fase:
		"calma":
			return "estranheza" if _calma_usou else "normalidade"
		"crescendo":
			return "suspeita" if _t_fase < _dur_fase * 0.5 else "tensao"
		"pico":
			return "manifestacao"
	return "recuperacao"


func _executar(id: String) -> void:
	ocupado = true
	ev.registrar(id, t)
	_ult_evento_t = t
	print("TERROR evento ", id, " (", estado_nome(), ", tensao ", tensao_100(), "/100)")
	await m.terror_executar(id)
	ocupado = false


func _pico() -> void:
	ocupado = true
	var zona: String = m._zona(m.jog.global_position)
	# alarme falso: nunca dois seguidos (senao o jogador aprende que o pico e vazio)
	var falso := randf() < CFG["chance_falso"] and not _ultimo_pico_falso
	var id := ""
	if not falso:
		for i in [3, 2, 1]:
			id = ev.escolher(i, i, zona, t, m.caca_ativa, _pode)
			if id != "":
				break
		if id == "":
			print("TERROR pico sem opcao na zona ", zona)
	_ultimo_pico_falso = falso or id == "" or id == "falso"
	var r: Vector2 = CFG["silencio_pico"]
	var sil := randf_range(r.x, r.y)
	print("TERROR pico ", "FALSO" if falso or id == "" else id, " silencio ", snappedf(sil, 0.1))
	# os visuais ja fazem o proprio silencio (main._evento); os outros ganham um aqui
	if id == "" or not id in m._VISUAIS:
		m.audio_terror.silencio(sil)
		await m.espera(sil)
	if id != "" and ativo():
		ev.registrar(id, t)
		_ult_evento_t = t
		print("TERROR evento ", id, " (pico)")
		await m.terror_executar(id)
	elif falso:
		ev.registrar("falso", t)
		_ult_evento_t = t
		await m.terror_executar("falso")
		# o alivio baixa a guarda: as vezes algo pequeno logo depois
		if randf() < 0.4:
			await m.espera(randf_range(6.0, 10.0))
			if ativo():
				var id2 := ev.escolher(2, 2, m._zona(m.jog.global_position), t, m.caca_ativa, _pode)
				if id2 != "":
					ev.registrar(id2, t)
					print("TERROR evento ", id2, " (depois do falso)")
					await m.terror_executar(id2)
	ocupado = false
	_mudar("alivio")
