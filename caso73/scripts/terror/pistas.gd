extends Node
## Pistas no lugar de susto (estilo "Garagem de Mistvale"): coisas que o jogador PERCEBE e liga sozinho.
## Nada pula na tela. Sao opcionais: quem olha, entende mais.
##   pegadas   (ato 2) barro, pes descalcos compridos demais: vem do quintal e sobem a escada.
##   capacete  (ato 2) o capacete do entregador encostado no muro, do lado de dentro do portao.
##             Junto com o SMS da pizzaria ("ele nao voltou"), o entregador estranho vira vitima.
##   bilhete   (ato 2) "NAO DEIXEM A CASA NO ESCURO. Z." por baixo da porta: parece ameaca da vizinha.
##             Na parte da vizinha, ela diz a mesma coisa: era aviso.
##   celular   (ato 2) o celular do Edson caido no quintal, tocando. Foto do filho na tela.
##   janela    (vizinha) da rua, luz acesa no quarto trancado de cima. Ninguem tem a chave.

var m: Node
var _nos: Array[Node3D] = []
var vistas := {}


func _init(main: Node) -> void:
	m = main


func trata(acao: String) -> bool:
	if not acao.begins_with("pista_"):
		return false
	if not m.lendo and m.jog.controle:
		_ver(acao.trim_prefix("pista_"))
	return true


func _ver(id: String) -> void:
	m.lendo = true
	m.jog.controle = false
	vistas[id] = true
	m.analise.marcar("evento", "pista_" + id)
	match id:
		"pegadas":
			await m.fala("", "Pegadas de barro. Pé descalço. Compridas demais pra ser de gente.")
			await m.fala("", "Vêm do quintal, passam pelo corredor... e sobem a escada.")
			await m.fala("VOCÊ", "O Rafa tava de tênis. Eu tô de tênis.")
		"capacete":
			await m.fala("", "Um capacete encostado no muro. Do lado de DENTRO do portão. Adesivo da Bella Napoli.")
			await m.fala("", "Ainda está morno por dentro.")
		"bilhete":
			await m.fala("", "Um papel dobrado, empurrado por baixo da porta. Letra tremida, de caneta azul.")
			await m.fala("", "\"NÃO DEIXEM A CASA NO ESCURO. — Z.\"")
			await m.fala("VOCÊ", "Z... Zuleica? A velha do lado?")
			await m.fala("", "O papel está seco. Lá fora está garoando faz duas horas.")
		"celular":
			_tocando = false
			await m.fala("", "Um celular na grama, de tela rachada. Ainda vibrando.")
			await m.fala("", "Dezessete chamadas perdidas: BELLA NAPOLI. Quatro: AMOR.")
			await m.fala("", "Na tela de bloqueio, um rapaz de boné segura um bebê de touca. É o entregador.")
			await m.fala("VOCÊ", "Ele não foi embora. Ele nunca saiu daqui.")
		"janela":
			await m.fala("", "Do meio da rua dá pra ver a casa inteira. Tudo apagado.")
			await m.fala("", "Menos uma janela, lá em cima. O quarto trancado. Uma luz amarela, fraca, acesa.")
			await m.fala("VOCÊ", "O Rafa disse que ninguém tem a chave desse quarto.")
	m.lendo = false
	m.jog.controle = true
	m.terror.segurar(12.0)


var _tocando := false
var _luz_janela: OmniLight3D


func _marca(id: String, centro: Vector3, tam: Vector3, auto_pos: Vector3) -> void:
	var sb: StaticBody3D = m.casa.interagivel("pista_" + id, "OLHAR", centro, tam)
	sb.set_meta("ativo", true)
	sb.set_meta("auto_pos", auto_pos)


## Ato 2: bilhete da vizinha por baixo da porta da frente (do lado de dentro).
func bilhete() -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.004, 0.11)
	mi.mesh = bm
	mi.material_override = PS1.liso(Color(0.9, 0.88, 0.8))
	mi.position = Vector3(1.75, 0.006, 4.2)
	mi.rotation.y = 0.4
	m.casa.add_child(mi)
	_nos.append(mi)
	_marca("bilhete", Vector3(1.75, 0.12, 4.2), Vector3(0.5, 0.3, 0.5), Vector3(1.75, 0, 3.5))


## Ato 2 (22:14): o celular do entregador caido no quintal, vibrando de tempos em tempos.
func celular_edson() -> void:
	var p := Vector3(7.4, 0.0, -3.6)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.012, 0.16)
	mi.mesh = bm
	mi.material_override = PS1.liso(Color(0.05, 0.05, 0.06))
	mi.position = p + Vector3(0, 0.01, 0)
	mi.rotation.y = 1.1
	m.casa.add_child(mi)
	_nos.append(mi)
	var tela := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.065, 0.004, 0.13)
	tela.mesh = tm
	tela.material_override = PS1.liso(Color(0.55, 0.7, 1.0), 1.6)
	tela.position = Vector3(0, 0.008, 0)
	mi.add_child(tela)
	var brilho := OmniLight3D.new()
	brilho.light_color = Color(0.6, 0.75, 1.0)
	brilho.light_energy = 0.35
	brilho.omni_range = 0.9
	brilho.position = Vector3(0, 0.08, 0)
	mi.add_child(brilho)
	_marca("celular", p + Vector3(0, 0.12, 0), Vector3(0.6, 0.3, 0.6), p + Vector3(-0.7, 0, 0.3))
	_tocando = true
	while _tocando and is_inside_tree() and is_instance_valid(mi):
		m.som3d("notificacao", p, -6)
		brilho.visible = true
		await m.espera(1.4)
		if not is_inside_tree() or not is_instance_valid(mi):
			return
		brilho.visible = false
		await m.espera(randf_range(9.0, 16.0))


## Parte da vizinha: luz acesa no quarto trancado de cima. Dispara quando o jogador olha da rua.
func janela_cima() -> void:
	_luz_janela = OmniLight3D.new()
	_luz_janela.light_color = Color(1.0, 0.78, 0.45)
	_luz_janela.light_energy = 1.3
	_luz_janela.omni_range = 3.2
	_luz_janela.position = Vector3(7.3, m.casa.Y2 + 1.7, 3.6)
	m.casa.add_child(_luz_janela)
	_nos.append(_luz_janela)
	var alvo := Vector3(7.3, m.casa.Y2 + 1.5, 4.5)
	var visto := 0.0
	while is_inside_tree() and is_instance_valid(_luz_janela) and not vistas.has("janela"):
		var z: String = m._zona(m.jog.global_position)
		if (z == "rua" or z == "frente") and m.jog.controle and not m.lendo and m.jog.vendo(alvo, 16.0, false):
			visto += m.get_process_delta_time()
			if visto > 0.5:
				await _ver("janela")
				break
		if not is_inside_tree():
			return
		await get_tree().process_frame


func apagar_janela() -> void:
	if is_instance_valid(_luz_janela):
		_luz_janela.visible = false


## Ato 2: as pegadas aparecem do quintal ate o pe da escada.
func pegadas() -> void:
	var mat := PS1.liso(Color(0.16, 0.11, 0.07))
	var pontos := [Vector3(5.7, 0, -1.6), Vector3(5.3, 0, -1.25), Vector3(4.9, 0, -0.95), Vector3(4.55, 0, -0.6),
		Vector3(4.3, 0, -0.2), Vector3(4.1, 0, 0.15), Vector3(3.85, 0, 0.4), Vector3(3.6, 0, 0.55)]
	for i in pontos.size():
		var p: Vector3 = pontos[i]
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.11, 0.004, 0.3)
		mi.mesh = bm
		mi.material_override = mat
		var prox: Vector3 = pontos[mini(i + 1, pontos.size() - 1)] if i < pontos.size() - 1 else p + (p - pontos[i - 1])
		var d := prox - p
		mi.position = p + Vector3(0, 0.006, 0) + Vector3(-d.z, 0, d.x).normalized() * (0.09 if i % 2 == 0 else -0.09)
		mi.rotation.y = atan2(d.x, d.z)
		m.casa.add_child(mi)
		_nos.append(mi)
	var sb: StaticBody3D = m.casa.interagivel("pista_pegadas", "OLHAR", Vector3(4.55, 0.15, -0.6), Vector3(1.0, 0.3, 1.0))
	sb.set_meta("ativo", true)
	sb.set_meta("auto_pos", Vector3(4.5, 0, -0.2))


## Ato 2: o capacete do entregador no muro do portao.
func capacete() -> void:
	var no := Node3D.new()
	no.position = Vector3(2.55, 0, 9.75)
	m.casa.add_child(no)
	var casco := MeshInstance3D.new()
	var esf := SphereMesh.new()
	esf.radius = 0.15
	esf.height = 0.24
	casco.mesh = esf
	casco.material_override = PS1.liso(Color(0.75, 0.12, 0.1))
	casco.position.y = 0.12
	no.add_child(casco)
	var viseira := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.2, 0.08, 0.03)
	viseira.mesh = bm
	viseira.material_override = PS1.liso(Color(0.08, 0.08, 0.1))
	viseira.position = Vector3(0, 0.14, -0.14)
	no.add_child(viseira)
	_nos.append(no)
	var sb: StaticBody3D = m.casa.interagivel("pista_capacete", "OLHAR", Vector3(2.55, 0.2, 9.75), Vector3(0.5, 0.4, 0.5))
	sb.set_meta("ativo", true)
	sb.set_meta("auto_pos", Vector3(2.4, 0, 9.2))
