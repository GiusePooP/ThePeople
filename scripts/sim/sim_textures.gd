class_name SimTextures
extends RefCounted
## Texture pixel-art generate al volo per i Sim: volto, busto, maniche,
## gambe, scarpe e capelli. Risoluzioni minuscole e niente filtro, come su PS1.
## Riga 0 dell'immagine = parte alta della mesh; colonna centrale = davanti.

static func _grain(c: Color, rng: RandomNumberGenerator, amt: float = 0.07) -> Color:
	var k := 1.0 - amt * 0.5 + rng.randf() * amt
	return Color(c.r * k, c.g * k, c.b * k)


static func _img(w: int, h: int, c: Color, rng: RandomNumberGenerator) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, _grain(c, rng))
	return img


static func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _rect(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color, rng: RandomNumberGenerator, chance: float = 1.0) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if chance >= 1.0 or rng.randf() < chance:
				_put(img, x, y, _grain(c, rng, 0.08))


static func _tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


static func _rng(look: Dictionary, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(str(look)) + salt
	return r


## Volto 64x32 sulla testa (circonferenza x altezza).
static func face(look: Dictionary) -> ImageTexture:
	var rng := _rng(look, 1)
	var skin: Color = look.skin
	var hair: Color = look.hair
	var female: bool = look.sex == "donna"
	var img := _img(64, 32, skin, rng)
	var shade := skin.darkened(0.14)
	# mento e mandibola più scuri in basso
	_rect(img, 0, 27, 63, 31, shade, rng, 0.6)
	# orecchie ai lati
	for ex in [16, 48]:
		_rect(img, ex - 1, 13, ex, 18, skin.darkened(0.12), rng)
	# occhi
	var eye: Color = look.eyes
	for side in [-1, 1]:
		var cx: int = 32 + side * 4
		_put(img, cx - 1, 14, Color("#f2eee6"))
		_put(img, cx, 14, eye)
		_put(img, cx, 15, eye.darkened(0.3))
		_put(img, cx - 1, 15, Color("#d9d3c8"))
		# palpebra / ciglia
		_rect(img, cx - 1, 13, cx, 13, skin.darkened(0.3) if not female else Color("#1a1210"), rng)
		# sopracciglio
		_rect(img, cx - 2, 11, cx + 1, 11, hair.darkened(0.25), rng)
	# naso
	_rect(img, 31, 17, 32, 18, skin.darkened(0.18), rng)
	_put(img, 31, 19, skin.darkened(0.3))
	_put(img, 33, 19, skin.darkened(0.3))
	# bocca
	var lip := skin.darkened(0.35).lerp(Color("#a8323a"), 0.5 if female else 0.15)
	_rect(img, 29, 22, 34, 22, lip, rng)
	_rect(img, 30, 23, 33, 23, skin.darkened(0.12), rng)
	if female:
		_put(img, 27, 18, skin.lerp(Color("#e07a7a"), 0.35))
		_put(img, 37, 18, skin.lerp(Color("#e07a7a"), 0.35))
	# barba
	match look.get("beard", "nessuna"):
		"barba":
			_rect(img, 22, 20, 42, 28, hair, rng)
			_rect(img, 18, 15, 22, 24, hair, rng)
			_rect(img, 42, 15, 46, 24, hair, rng)
			_rect(img, 29, 22, 34, 22, lip, rng)
		"baffi":
			_rect(img, 28, 20, 35, 21, hair, rng)
		"incolta":
			_rect(img, 22, 20, 42, 29, hair.lerp(skin, 0.3), rng, 0.45)
	# capelli dipinti sulla calotta
	match look.hair_style:
		"calvo":
			_rect(img, 26, 2, 38, 4, skin.lightened(0.15), rng, 0.4)
		"rasati":
			_rect(img, 0, 0, 63, 8, hair, rng, 0.55)
			_rect(img, 0, 8, 63, 15, hair, rng, 0.0)
			for x in range(0, 64):
				if x < 14 or x > 50:
					_rect(img, x, 8, x, 16, hair, rng, 0.5)
		_:
			_rect(img, 0, 0, 63, 6, hair, rng)
			_rect(img, 0, 7, 23, 12, hair, rng)
			_rect(img, 41, 7, 63, 12, hair, rng)
			_rect(img, 0, 13, 11, 17, hair, rng)
			_rect(img, 53, 13, 63, 17, hair, rng)
	return _tex(img)


## Busto 32x32: dal cavallo (basso) al collo (alto).
static func torso(look: Dictionary) -> ImageTexture:
	var rng := _rng(look, 2)
	var top: Color = look.top_color
	var skin: Color = look.skin
	var img := _img(32, 32, top, rng)
	# pantaloni / gonna in basso, cintura
	_rect(img, 0, 27, 31, 31, look.bottom_color, rng)
	if look.bottom != "gonna" and not look.get("no_belt", false):
		_rect(img, 0, 26, 31, 26, Color("#3a2618"), rng)
		_put(img, 16, 26, Color("#c9a24a"))
	# collo
	_rect(img, 0, 0, 31, 2, skin, rng)
	match look.top:
		"maglietta":
			_rect(img, 10, 3, 22, 3, top.darkened(0.3), rng)
			_rect(img, 0, 3, 31, 3, top.darkened(0.2), rng, 0.5)
		"camicia":
			_rect(img, 12, 3, 20, 4, top.lightened(0.35), rng)
			_rect(img, 15, 3, 17, 5, skin, rng)
			for y in [7, 11, 15, 19, 23]:
				_put(img, 16, y, top.lightened(0.5))
			_rect(img, 16, 6, 16, 25, top.darkened(0.12), rng, 0.5)
		"felpa":
			_rect(img, 0, 3, 7, 7, top.darkened(0.22), rng)
			_rect(img, 25, 3, 31, 7, top.darkened(0.22), rng)
			_rect(img, 11, 18, 21, 23, top.darkened(0.15), rng)
			_rect(img, 14, 4, 14, 9, Color("#e9e4d6"), rng)
			_rect(img, 18, 4, 18, 9, Color("#e9e4d6"), rng)
			_rect(img, 0, 24, 31, 25, top.darkened(0.25), rng)
		"canottiera":
			_rect(img, 4, 3, 11, 8, skin, rng)
			_rect(img, 21, 3, 28, 8, skin, rng)
			_rect(img, 13, 3, 19, 5, skin, rng)
	return _tex(img)


## Arto 8x16 con una parte coperta (dall'alto) e una a pelle.
static func limb(cover: Color, skin: Color, covered_until: float, look: Dictionary, salt: int, cuff: bool = false) -> ImageTexture:
	var rng := _rng(look, salt)
	var img := _img(8, 16, skin, rng)
	var rows := int(round(16.0 * covered_until))
	if rows > 0:
		_rect(img, 0, 0, 7, rows - 1, cover, rng)
		if cuff:
			_rect(img, 0, rows - 2, 7, rows - 1, cover.darkened(0.25), rng)
		# cucitura laterale
		_rect(img, 2, 0, 2, rows - 1, cover.lightened(0.12), rng, 0.6)
	return _tex(img)


static func shoe(c: Color, look: Dictionary) -> ImageTexture:
	var rng := _rng(look, 9)
	var img := _img(8, 8, c, rng)
	_rect(img, 0, 6, 7, 7, Color("#e8e4dc") if c.get_luminance() < 0.5 else Color("#2b2b30"), rng)
	_rect(img, 2, 1, 5, 1, c.lightened(0.3), rng, 0.6)
	return _tex(img)


static func hair(c: Color, look: Dictionary) -> ImageTexture:
	var rng := _rng(look, 10)
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for x in 16:
		var k := 0.82 + rng.randf() * 0.25
		for y in 16:
			var j := k * (0.95 + rng.randf() * 0.08)
			img.set_pixel(x, y, Color(c.r * j, c.g * j, c.b * j))
	return _tex(img)
