extends Node
## O medo no corpo. Quando ela esta perto, o jogador SENTE antes de ver:
## coracao que acelera, bordas da tela escurecendo, folego curto, camera tremendo, lanterna falhando.
## Funciona o tempo todo (nao so em susto roteirizado). Tudo sai de um numero: p (0..1),
## calculado pela distancia da Coisa quando ela esta cacando/rondando.
## Tambem liga o botao "olhar para tras" so quando faz sentido.

var m: Node
var p := 0.0
var _forcado := 0.0
var _forcado_t := 0.0
var _cor: AudioStreamPlayer
var _resp: AudioStreamPlayer


func _init(main: Node) -> void:
	m = main


func _ready() -> void:
	_cor = m._player("coracao", "Sfx", -60)
	_cor.finished.connect(_cor.play)
	_resp = m._player("respiracao", "Sfx", -60)
	_resp.finished.connect(_resp.play)


## Um susto/evento pode levantar o medo por alguns segundos.
func forcar(valor: float, seg: float) -> void:
	_forcado = maxf(_forcado, valor)
	_forcado_t = maxf(_forcado_t, seg)


func _dist_coisa() -> float:
	var c: Node3D = m.coisa_caca
	if c == null or not c.visible or not m.caca_ativa or m._pego:
		return 99.0
	var a: Vector3 = c.global_position
	var b: Vector3 = m.jog.global_position
	return Vector2(a.x - b.x, a.z - b.z).length()


func _process(dt: float) -> void:
	if m.jog == null or m.hud == null:
		return
	var alvo := 0.0
	var livre: bool = not m.escondido and not m._pego and not m.lendo
	if livre:
		var d := _dist_coisa()
		alvo = clampf((9.0 - d) / 7.0, 0.0, 1.0)
		if m.noite.ativa and m.noite.estado == "cacar":
			alvo = minf(1.0, alvo * 1.25 + 0.15)
		if _forcado_t > 0.0:
			_forcado_t -= dt
			alvo = maxf(alvo, _forcado)
		else:
			_forcado = 0.0
	p = move_toward(p, alvo, dt * (0.6 if alvo > p else 0.25))
	_aplicar(dt)
	# botao de olhar para tras: so quando ha o que temer
	var teme: bool = m.noite.ativa or m.caca_ativa or m.presenca.estado == "seguindo"
	m.hud.tras_visivel = teme and m.jog.controle and livre


func _aplicar(dt: float) -> void:
	m.hud.medo = p
	m.noite.medo_p = p
	if p > 0.04:
		var k := pow(p, 0.8)
		_cor.volume_db = lerpf(-40.0, -7.0, k)
		_cor.pitch_scale = 0.85 + 0.6 * p
	else:
		_cor.volume_db = -60.0
	# folego curto: aparece com medo alto
	_resp.volume_db = lerpf(-60.0, -15.0, clampf((p - 0.45) / 0.55, 0.0, 1.0)) if p > 0.45 else -60.0
	_resp.pitch_scale = 0.9 + 0.35 * p
	if p > 0.55 and m.jog.controle:
		m.jog.tremer((p - 0.55) * 0.35)
