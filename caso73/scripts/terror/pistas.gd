extends Node
## Pistas no lugar de susto (estilo "Garagem de Mistvale"): coisas que o jogador PERCEBE e liga sozinho.
## Nada pula na tela. Sao opcionais: quem olha, entende mais.
##   pegadas   (ato 2) barro, pes descalcos compridos demais: vem do quintal e sobem a escada.
##   capacete  (ato 2) o capacete do entregador encostado no muro, do lado de dentro do portao.
##             Junto com o SMS da pizzaria ("ele nao voltou"), o entregador estranho vira vitima.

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
	m.lendo = false
	m.jog.controle = true
	m.terror.segurar(12.0)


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
