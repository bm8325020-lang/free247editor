extends RefCounted
## Utilidades de pixel art: transforma desenhos em texto em texturas.


static func textura(linhas: Array, paleta: Dictionary) -> ImageTexture:
	var h: int = linhas.size()
	var w: int = 0
	for l in linhas:
		w = max(w, (l as String).length())
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		var linha: String = linhas[y]
		for x in linha.length():
			var c: String = linha[x]
			if paleta.has(c):
				img.set_pixel(x, y, paleta[c])
	return ImageTexture.create_from_image(img)


## Caixa com borda de 1 pixel e cantos cortados (botoes da interface).
static func caixa(w: int, h: int, fundo: Color, borda: Color) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			var canto := (x == 0 or x == w - 1) and (y == 0 or y == h - 1)
			if canto:
				continue
			var na_borda := x == 0 or y == 0 or x == w - 1 or y == h - 1
			img.set_pixel(x, y, borda if na_borda else fundo)
	return ImageTexture.create_from_image(img)
