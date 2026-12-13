extends Node
## Eventos encadeados: um acontecimento puxa o outro, e o seguinte depende do que o
## jogador faz. Cada passo tem condicao (onde ele esta, para onde olha) e tempo limite:
## quem ignora, ve a cadeia terminar de outro jeito. Passos opcionais sao sorteados,
## entao a mesma cadeia nunca sai igual duas vezes.
##   cadeia_cozinha  a luz pisca -> barulho na cozinha -> la, a cadeira esta puxada da mesa
##                   -> quando ele olha para ela, algo cai atras -> na volta, uma porta aberta
##   cadeia_tv       a TV liga sozinha (chiado) -> na tela, a cozinha com a cadeira puxada e
##                   alguem em pe -> a TV apaga -> na cozinha, a cadeira esta exatamente assim
##   cadeia_cima     passos no andar de cima -> sussurro na escada -> a porta trancada bate
##                   -> a luz de cima apaga (se estava acesa)
## Roda pelo diretor (eventos_terror.gd: tipo "cadeia"). Aborta se o roteiro tomar a cena.

var m: Node
var feitas: Array[String] = []


func _init(main: Node) -> void:
	m = main


func trata(id: String) -> bool:
	return id.begins_with("cadeia_")


func pode(id: String) -> bool:
	if m.caca_ativa or m.dupla.ativa:
		return false
	var z: String = m._zona(m.jog.global_position)
	match id:
		"cadeia_cozinha":
			return z != "cozinha" and z in ["sala", "corredor", "quarto", "banheiro"] and not m.perturb._cadeira_longe
		"cadeia_tv":
			return m.ato_atual >= 2 and z != "sala" and z in ["cozinha", "corredor", "quarto", "banheiro"] \
				and not m.casa.tv_ligada and not m.perturb._cadeira_longe
		"cadeia_cima":
			return m.ato_atual >= 2 and z in ["sala", "corredor", "cozinha"]
	return false


func executar(id: String) -> void:
	feitas.append(id)
	print("CADEIA inicio ", id)
	match id:
		"cadeia_cozinha":
			await _cozinha()
		"cadeia_tv":
			await _tv()
		"cadeia_cima":
			await _cima()
	print("CADEIA fim ", id)


func _livre() -> bool:
	return is_inside_tree() and m.terror.ativo() and not m.caca_ativa


## Espera o jogador entrar numa zona (ou o tempo acabar). true = entrou.
func _ate_zona(zonas: Array, limite: float) -> bool:
	var t := 0.0
	while t < limite:
		if not _livre():
			return false
		if m._zona(m.jog.global_position) in zonas:
			return true
		t += 0.25
		await m.espera(0.25)
	return false


## Espera o jogador olhar para um ponto (ou o tempo acabar).
func _ate_olhar(p: Vector3, limite: float) -> bool:
	var t := 0.0
	var visto := 0.0
	while t < limite:
		if not _livre():
			return false
		if m.jog.vendo(p, 22.0, false):
			visto += 0.1
			if visto > 0.5:
				return true
		t += 0.1
		await m.espera(0.1)
	return false


func _cozinha() -> void:
	var z: String = m._zona(m.jog.global_position)
	# 1. a luz do comodo onde ele esta pisca
	if m.luz_acesa.get(z, false) or randf() < 0.5:
		m.som("pisca", -8)
		m._piscar(m._luz_comodo(z), 0.8)
	await m.espera(randf_range(3.0, 6.0))
	if not _livre():
		return
	# 2. barulho na cozinha: a cadeira arrastando (ou, as vezes, so um baque)
	var cad: Node3D = m.perturb.cadeira
	m.perturb.cadeira_puxada()
	if randf() < 0.7:
		m.som3d("cadeira", cad.global_position + Vector3(0, 0.4, 0), 0)
	else:
		m.som3d("batida_parede", Vector3(7.5, 1.2, 2.0), -4)
	print("CADEIA cozinha: barulho")
	# 3. ele vai ver?
	if not await _ate_zona(["cozinha"], 45.0):
		# nao foi: a cozinha "responde" de longe e a cadeia acaba
		if _livre():
			m.som3d("porta_fecha", Vector3(5.0, 1.0, 1.5), -6)
		return
	# 4. a cadeira puxada da mesa, virada pro lugar onde ele estava. Quando ele olha, algo cai atras.
	if await _ate_olhar(cad.global_position + Vector3(0, 0.5, 0), 12.0):
		await m.espera(randf_range(1.2, 2.2))
		if _livre():
			var atras: Vector3 = m.jog.global_position + m.jog.cabeca.global_transform.basis.z * 1.6
			m.som3d("prato_quebra" if randf() < 0.5 else "pedra", atras + Vector3(0, 0.3, 0), -2)
			m.medo.forcar(0.55, 1.5)
			print("CADEIA cozinha: caiu atras")
	# 5. quando ele sai da cozinha: uma porta que estava fechada agora esta aberta
	if await _ate_zona(["sala", "corredor", "quarto", "banheiro"], 60.0) and _livre():
		await m.espera(randf_range(4.0, 9.0))
		print("CADEIA cozinha: saiu")
		if _livre() and m.perturb.pode("porta_abre"):
			await m.perturb.executar("porta_abre")


func _tv() -> void:
	# 1. a TV da sala liga sozinha: chiado vindo de la
	m.casa.tv_ligada = true
	var tela: MeshInstance3D = m.casa.tela_tv
	var mat_antigo: Material = tela.material_override
	m.som3d("estatica", tela.global_position, -4)
	tela.visible = true
	# 2. a imagem: a cozinha, com a cadeira puxada e alguem em pe atras da mesa
	var cad: Node3D = m.perturb.cadeira
	var p0 := cad.position
	var r0 := cad.rotation_degrees
	m.perturb.cadeira_puxada()
	var vulto: Node3D = m.casa.modelo("coisa_tv2", m.casa.COISA, 2.1, Vector3(7.9, 0, 2.2), -90)
	PS1.tingir(vulto, Color(0.25, 0.24, 0.24))
	vulto.visible = false
	var tex: Texture2D = await m.memoria.capturar(Vector3(5.4, 1.9, 3.9), Vector3(7.6, 0.8, 2.4), Vector2i(200, 150), vulto)
	vulto.queue_free()
	# a cadeira volta (por enquanto): o que a TV mostrou ainda nao aconteceu
	cad.position = p0
	cad.rotation_degrees = r0
	m.perturb._cadeira_longe = false
	if tex != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.albedo_color = Color(0.85, 0.9, 1.0)
		tela.material_override = mat
	print("CADEIA tv mostrou a cozinha")
	# 3. ele vem ver? (a TV fica ligada ate ele olhar ou o tempo acabar)
	var viu := false
	if await _ate_zona(["sala"], 50.0):
		viu = await _ate_olhar(tela.global_position, 15.0)
		if viu:
			await m.espera(3.0)
	# 4. a TV apaga
	m.som3d("clique", tela.global_position, -6)
	tela.material_override = mat_antigo
	tela.visible = false
	m.casa.tv_ligada = false
	if not _livre():
		return
	# 5. agora acontece de verdade, sem som: quem for na cozinha acha a cadeira como na TV
	m.perturb.cadeira_puxada()
	if viu and await _ate_zona(["cozinha"], 90.0) and _livre():
		await m.espera(0.8)
		await m.fala("", "A cadeira. Exatamente como na TV.")


func _cima() -> void:
	# 1. passos la em cima, atravessando o corredor
	for i in randi_range(3, 5):
		if not _livre():
			return
		m.som3d("passos_forro", Vector3(2.0 + i * 1.1, m.casa.Y2 + 0.2, 1.4), -6)
		await m.espera(randf_range(0.6, 0.9))
	await m.espera(randf_range(4.0, 8.0))
	if not _livre():
		return
	# 2. ele chega perto da escada? sussurro vindo de cima
	if await _ate_zona(["sala", "corredor"], 40.0):
		var escada := Vector3(1.6, m.casa.Y2 + 0.8, 0.5)
		if m.jog.global_position.distance_to(escada) < 7.0:
			m.som3d("sussurro", escada, -6)
			await m.espera(randf_range(3.0, 5.0))
	if not _livre():
		return
	# 3. a porta trancada de cima bate (alguem quer sair... ou entrar)
	m.som3d("batida_porta", Vector3(6.6, m.casa.Y2 + 1.0, 1.95), -2)
	await m.espera(2.0)
	# 4. variacao: a luz de cima apaga, se estava acesa (senao a casa fica em silencio)
	if _livre() and m.luz_acesa.get("cima", false) and randf() < 0.7:
		await m.apagar("cima", true)
	elif _livre():
		m.audio_terror.silencio(5.0)
