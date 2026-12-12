class_name PS1
## Materiais e modelos no estilo PS1.

const SHADER := preload("res://shaders/ps1.gdshader")
const SHADER_COISA := preload("res://shaders/coisa.gdshader")

static var _cache: Dictionary = {}


## Material para geometria feita em codigo (textura repetida por metro).
static func mat(textura: String, tile_m: float = 1.0, cor: Color = Color.WHITE) -> ShaderMaterial:
	var chave := "%s|%s|%s" % [textura, tile_m, cor]
	if _cache.has(chave):
		return _cache[chave]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("tex", load("res://texturas/%s.png" % textura))
	m.set_shader_parameter("uv_mundo", true)
	m.set_shader_parameter("tile_m", tile_m)
	m.set_shader_parameter("cor", cor)
	_cache[chave] = m
	return m


## Material com a imagem inteira esticada na peca (espelho, etiqueta, rasgo...).
static func img(textura: String, cor: Color = Color.WHITE, emissao: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("tex", load("res://texturas/%s.png" % textura))
	m.set_shader_parameter("uv_mundo", false)
	m.set_shader_parameter("cor", cor)
	m.set_shader_parameter("emissao", emissao)
	return m


## Material liso (sem textura), ex.: vidro escuro, lampada acesa.
static func liso(cor: Color, emissao: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	m.set_shader_parameter("tex", ImageTexture.create_from_image(img))
	m.set_shader_parameter("cor", cor)
	m.set_shader_parameter("emissao", emissao)
	return m


## Modelos do Tripo cuja frente aponta para +x (os outros apontam para +z).
const FRENTE_X := ["rafa", "rafa_anim", "entregador", "coisa", "coisa2", "tv", "telefone",
	"criatura_esqueleto", "criatura_rastejante", "criatura_sorriso", "criatura_boca", "zuleica",
	"poste", "fusca", "moto", "cadeira_balanco", "oratorio", "filtro_barro", "maquina_costura", "mesinha",
	"abajur", "guarda_roupa", "cama_casal", "comoda", "fogao", "geladeira", "cama_solteiro", "balde"]   # saidas do TripoSR (ia3d)


## Os GLB da nossa IA 3D vem sem normais: a luz nao "pega" e o objeto fica preto.
## Calcula as normais (lisas) na hora de carregar.
static func _garantir_normais(mi: MeshInstance3D) -> void:
	var malha := mi.mesh as ArrayMesh
	if malha == null:
		return
	var falta := false
	for i in malha.get_surface_count():
		if not (malha.surface_get_format(i) & Mesh.ARRAY_FORMAT_NORMAL):
			falta = true
	if not falta:
		return
	var nova := ArrayMesh.new()
	for i in malha.get_surface_count():
		var st := SurfaceTool.new()
		st.create_from(malha, i)
		if not (malha.surface_get_format(i) & Mesh.ARRAY_FORMAT_NORMAL):
			st.generate_normals()
		st.commit(nova)
		nova.surface_set_material(i, malha.surface_get_material(i))
	mi.mesh = nova


## Moveis e objetos da nossa IA 3D: a textura sai escura demais para a luz do jogo.
const IA_CLARO := ["abajur", "guarda_roupa", "cama_solteiro", "balde", "fogao", "geladeira",
	"cadeira_balanco", "oratorio", "filtro_barro", "maquina_costura", "mesinha", "pia_ia",
	"poste", "fusca", "moto"]


## Carrega um modelo GLB do Tripo, troca os materiais pelo shader PS1
## e ajusta a escala para a altura pedida (em metros).
## O no devolvido sempre tem a frente do modelo virada para +z.
static func modelo(caminho: String, altura: float) -> Node3D:
	var cena: PackedScene = load(caminho)
	var interno: Node3D = cena.instantiate()
	var raiz := Node3D.new()
	raiz.add_child(interno)
	if caminho.get_file().get_basename() in FRENTE_X:
		interno.rotation_degrees.y = -90

	var nome := caminho.get_file().get_basename()
	# criaturas geradas pela nossa IA 3D (ia3d) usam o mesmo shader da Coisa
	var e_coisa := nome.begins_with("coisa") or nome.begins_with("criatura")
	for mi in _malhas(raiz):
		_garantir_normais(mi)
		var malha: Mesh = mi.mesh
		for i in malha.get_surface_count():
			var orig: Material = mi.get_active_material(i)
			var m := ShaderMaterial.new()
			m.shader = SHADER_COISA if e_coisa else SHADER
			var tex: Texture2D = null
			if orig is BaseMaterial3D:
				tex = (orig as BaseMaterial3D).albedo_texture
			if tex == null:
				var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
				img.fill(Color.WHITE)
				tex = ImageTexture.create_from_image(img)
			m.set_shader_parameter("tex", tex)
			if malha is ArrayMesh and (malha as ArrayMesh).surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
				m.set_shader_parameter("cor_vertice", true)
			if not e_coisa and nome in IA_CLARO:
				m.set_shader_parameter("ganho", 1.3)
			mi.set_surface_override_material(i, m)
	var caixa := aabb(raiz)
	if caixa.size.y > 0.0:
		var s := altura / caixa.size.y
		interno.scale = Vector3.ONE * s
		interno.position *= s
	if nome in ["coisa", "coisa2"]:   # olhos medidos na malha da Coisa
		_olhos(raiz, altura)
	return raiz


## Onde fica a frente da cabeca, em fracao da altura (medido nos vertices
## do coisa2.glb: media do topo, vertice mais a frente).
const OLHOS := Vector3(0.0, 0.905, 0.09)

## Dois pontos brancos na cabeca da Coisa.
static func _olhos(raiz: Node3D, altura: float) -> void:
	var centro := OLHOS * altura
	var olho_mat := liso(Color(1, 1, 0.92), 6.0)
	for lado in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		var q := BoxMesh.new()
		q.size = Vector3(0.014, 0.011, 0.01) * altura / 2.0
		mi.mesh = q
		mi.material_override = olho_mat
		mi.position = centro + Vector3(lado * 0.034 * altura / 2.0, 0, 0.004)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "olho"
		raiz.add_child(mi)


## Caixa envolvente de todas as malhas, no espaco do no raiz.
static func aabb(raiz: Node3D) -> AABB:
	var total := AABB()
	var primeiro := true
	for mi in _malhas(raiz):
		var t: Transform3D = raiz.global_transform.affine_inverse() * mi.global_transform if raiz.is_inside_tree() else _rel(raiz, mi)
		var b: AABB = t * mi.get_aabb()
		if primeiro:
			total = b
			primeiro = false
		else:
			total = total.merge(b)
	return total


static func _rel(raiz: Node3D, no: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = no
	while n != null and n != raiz:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


static func _malhas(no: Node) -> Array[MeshInstance3D]:
	var lista: Array[MeshInstance3D] = []
	if no is MeshInstance3D:
		lista.append(no)
	for f in no.get_children():
		lista.append_array(_malhas(f))
	return lista


## Troca a cor/emissao de todas as superficies de um modelo ja carregado.
## Muda um parametro de shader em todas as malhas do modelo.
static func parametro(raiz: Node, nome: String, valor: Variant) -> void:
	for mi in _malhas(raiz):
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.get_surface_override_material(i)
			if m is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter(nome, valor)


static func tingir(raiz: Node, cor: Color, emissao: float = 0.0) -> void:
	for mi in _malhas(raiz):
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.get_surface_override_material(i)
			if m is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter("cor", cor)
				(m as ShaderMaterial).set_shader_parameter("emissao", emissao)


## Lanterna de pilha dos anos 70 (corpo de metal vermelho, cabeca cromada, vidro).
## Aponta para -z; a origem fica no meio do corpo.
static func lanterna_modelo() -> Node3D:
	var n := Node3D.new()
	var corpo := liso(Color(0.55, 0.12, 0.08))
	var cromo := liso(Color(0.75, 0.75, 0.72))
	var vidro := liso(Color(1.0, 0.95, 0.8), 0.6)
	var pecas := [[0.0, 0.019, 0.16, corpo], [-0.095, 0.026, 0.04, cromo], [-0.118, 0.032, 0.018, cromo],
		[-0.128, 0.027, 0.004, vidro], [0.082, 0.02, 0.008, cromo], [0.02, 0.021, 0.012, liso(Color(0.1, 0.1, 0.1))]]
	for pc in pecas:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = pc[1]
		cm.bottom_radius = pc[1]
		cm.height = pc[2]
		cm.radial_segments = 10
		cm.rings = 1
		mi.mesh = cm
		mi.material_override = pc[3]
		mi.rotation_degrees.x = 90
		mi.position = Vector3(0, 0, pc[0])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	# botao
	var b := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.012, 0.008, 0.022)
	b.mesh = bm
	b.material_override = liso(Color(0.15, 0.15, 0.15))
	b.position = Vector3(0, 0.021, -0.02)
	n.add_child(b)
	return n
