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
