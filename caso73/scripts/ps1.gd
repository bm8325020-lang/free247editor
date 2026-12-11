class_name PS1
## Materiais e modelos no estilo PS1.

const SHADER := preload("res://shaders/ps1.gdshader")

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
const FRENTE_X := ["rafa", "rafa_anim", "entregador", "coisa", "coisa2", "tv", "telefone"]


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
	for mi in _malhas(raiz):
		var malha: Mesh = mi.mesh
		for i in malha.get_surface_count():
			var orig: Material = mi.get_active_material(i)
			var m := ShaderMaterial.new()
			m.shader = SHADER
			var tex: Texture2D = null
			if orig is BaseMaterial3D:
				tex = (orig as BaseMaterial3D).albedo_texture
			if tex == null:
				var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
				img.fill(Color.WHITE)
				tex = ImageTexture.create_from_image(img)
			m.set_shader_parameter("tex", tex)
			mi.set_surface_override_material(i, m)
	var caixa := aabb(raiz)
	if caixa.size.y > 0.0:
		var s := altura / caixa.size.y
		interno.scale = Vector3.ONE * s
		interno.position *= s
	return raiz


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
static func tingir(raiz: Node, cor: Color, emissao: float = 0.0) -> void:
	for mi in _malhas(raiz):
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.get_surface_override_material(i)
			if m is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter("cor", cor)
				(m as ShaderMaterial).set_shader_parameter("emissao", emissao)
