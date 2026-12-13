extends Node
## Segurar a porta. Ela te ouviu no quarto ou no banheiro e esta no corredor, do outro lado.
## A macaneta gira. Ela empurra em ondas. SEGURE A TELA durante a onda para a porta nao ceder;
## segurar cansa (a forca acaba), entao nao adianta segurar o tempo todo.
## Se a porta ceder, ela entra e te pega. Depois de algumas ondas, ela desiste e vai embora.
## Maximo 3 por partida, com intervalo, para nao virar rotina.

var m: Node
var feitas := 0
var _recarga := 40.0
var ocupado := false   # enquanto true, a Coisa fica parada do outro lado (main._cacar sai cedo)
var resultado := ""      # "segurou" | "pego" (para o teste)
const MAX := 3


func _init(main: Node) -> void:
	m = main


func _process(dt: float) -> void:
	_recarga -= dt
	if ocupado or _recarga > 0.0 or feitas >= MAX:
		return
	if not m.caca_ativa or m.coisa_caca == null or not m.coisa_caca.visible or m._pego:
		return
	if m.escondido or m.lendo or not m.jog.controle:
		return
	var zj: String = m._zona(m.jog.global_position)
	if zj != "quarto" and zj != "banheiro":
		return
	if m._zona(m.coisa_caca.global_position) != "corredor":
		return
	var d := Vector2(m.coisa_caca.global_position.x - m.jog.global_position.x, m.coisa_caca.global_position.z - m.jog.global_position.z).length()
	if d > 4.6:
		return
	# ela precisa ter ouvido ou visto voce, nao so estar passando
	var est: String = m.noite.estado
	if m.noite.ativa and est == "patrulha" and d > 3.2:
		return
	ocupado = true
	feitas += 1
	await _evento(zj)
	ocupado = false
	_recarga = 90.0


func _evento(zj: String) -> void:
	var porta: Node3D = m.casa.porta_quarto if zj == "quarto" else m.casa.porta_banheiro
	var base: float = porta.get_meta("base", 0.0)
	var cz: float = porta.global_position.z - 0.4
	var centro: Vector3 = porta.global_position + Vector3(0.0, 1.0, -0.4)
	m.analise.marcar("evento", "segurar_porta")
	m.jog.controle = false
	m.hud.controles_visiveis = false
	# fecha a porta (se estava aberta) e a Coisa chega do outro lado
	var tw := m.create_tween()
	tw.tween_property(porta, "rotation_degrees:y", base, 0.25)
	m.som3d("porta_fecha", centro, -2)
	var fora := Vector3(4.35, 0.0, cz)
	if not (m.dupla.ativa and m.dupla.convidado):
		# (no convidado a Coisa e a do dono da sala: nao mexe nela)
		var tc := m.create_tween()
		tc.tween_property(m.coisa_caca, "position", fora, 1.0)
	m.jog.virar_para(centro, 0.5)
	m.hud.objetivo("")
	await m.espera(1.2)
	# a macaneta gira
	m.som3d("interruptor", centro, 2)
	await m.espera(0.5)
	m.som3d("rangido", centro, 0)
	m.jog.tremer(0.3)
	m.hud.folego = 1.0
	m.hud.barra_txt = "SEGURE A PORTA"
	m.hud.segurando = false
	m.medo.forcar(0.9, 30.0)
	var abertura := 0.0
	var forca := 1.0
	var ondas := 5
	var cedeu := false
	for k in ondas:
		# pausa curta, ela escuta
		var t := randf_range(1.1, 2.2)
		while t > 0.0 and not cedeu:
			await m.get_tree().process_frame
			var dt: float = m.get_process_delta_time()
			t -= dt
			_auto(false)
			forca = minf(1.0, forca + dt * (0.1 if m.hud.segurando else 0.25))
			abertura = maxf(0.0, abertura - dt * 0.5)
			_porta(porta, base, abertura)
			m.hud.folego = 1.0 - abertura
		# empurrao
		m.som3d("batida_porta", centro, 3)
		m.jog.tremer(0.8)
		var dur := randf_range(1.8, 2.6)
		var taxa := 0.9 + 0.1 * k
		while dur > 0.0 and not cedeu:
			await m.get_tree().process_frame
			var dt2: float = m.get_process_delta_time()
			dur -= dt2
			_auto(true)
			if m.hud.segurando and forca > 0.0:
				forca = maxf(0.0, forca - dt2 * 0.12)
				abertura = maxf(0.0, abertura + dt2 * (taxa - 1.6 * (0.6 + 0.4 * forca)))
			else:
				abertura += dt2 * taxa
			_porta(porta, base, abertura)
			m.hud.folego = 1.0 - abertura
			m.jog.tremer(0.25)
			if abertura >= 1.0:
				cedeu = true
		if cedeu:
			break
	m.hud.folego = -1.0
	m.hud.barra_txt = ""
	m.hud.segurando = false
	if cedeu:
		resultado = "pego"
		print("PORTA CEDEU")
		var tp := m.create_tween()
		tp.tween_property(porta, "rotation_degrees:y", base - 95.0, 0.15)
		m.som3d("batida_porta", centro, 6)
		m.hud.controles_visiveis = true
		m.noite.estado = "cacar"
		ocupado = false
		await m._pegar()
		return
	resultado = "segurou"
	print("PORTA SEGUROU")
	# ela desiste: passos se afastam
	tw = m.create_tween()
	tw.tween_property(porta, "rotation_degrees:y", base, 0.3)
	m.hud.controles_visiveis = true
	m.jog.controle = true
	if m.noite.ativa:
		m.noite.estado = "patrulha"
		m.noite._alvo = m.noite.PATRULHA.pick_random()
	m.hud.cartao("ELA DESISTIU", "Aguenta. Ela volta.", 2.5)


func _porta(porta: Node3D, base: float, abertura: float) -> void:
	porta.rotation_degrees.y = base - clampf(abertura, 0.0, 1.0) * 22.0


## Nos testes automaticos o "jogador" segura durante a onda (ou nao, no teste que deve perder).
func _auto(onda: bool) -> void:
	if m._teste == "teste-porta" or m._teste == "teste-porta-auto":
		m.hud.segurando = onda
