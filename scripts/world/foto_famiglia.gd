class_name FotoFamiglia
extends RefCounted
## La foto di famiglia: un ritratto disegnato a pixel con i Sim della famiglia
## (unica per ogni famiglia). Quando qualcuno muore, la sua faccia viene graffiata via.

const W := 160
const H := 112

static var _cache: ImageTexture
static var _cache_key := ""


static func texture() -> ImageTexture:
	var key := str(Game.family.map(func(m): return m.name)) + str(Game.departed)
	if _cache and key == _cache_key:
		return _cache
	_cache_key = key
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	# sfondo da studio fotografico, sbiadito
	for y in H:
		for x in W:
			var k := float(y) / H
			var c := Color("#6d5a48").lerp(Color("#2e241d"), k * 0.8 + absf(x - W * 0.5) / W * 0.4)
			img.set_pixel(x, y, c)
	var fam: Array = Game.family
	var n := maxi(1, fam.size())
	for i in fam.size():
		var m: Dictionary = fam[i]
		var look: Dictionary = SimLook.normalized(Sim.decode_look(m.look))
		var cx := int(W * (i + 0.5) / n)
		var tall := 0 if look.get("sex", "") == "uomo" else 6
		_person(img, cx, 44 + tall + (i % 2) * 3, look, Game.departed.has(m.name), hash(m.name))
	# grana e bordo bianco della stampa
	var rng := RandomNumberGenerator.new()
	rng.seed = 616
	for i in 900:
		var x := rng.randi_range(0, W - 1)
		var y := rng.randi_range(0, H - 1)
		img.set_pixel(x, y, img.get_pixel(x, y).darkened(rng.randf_range(0.0, 0.25)))
	for y in H:
		for x in W:
			if x < 4 or y < 4 or x >= W - 4 or y >= H - 4:
				img.set_pixel(x, y, Color("#ece6d6"))
	_cache = ImageTexture.create_from_image(img)
	return _cache


static func _person(img: Image, cx: int, top: int, look: Dictionary, dead: bool, seed_v: int) -> void:
	var skin: Color = look.skin
	var hair: Color = look.hair
	var shirt: Color = look.top_color
	# spalle e camicia
	for y in range(top + 22, H):
		var half := mini(22, 8 + (y - top - 22) * 2)
		for x in range(cx - half, cx + half):
			_px(img, x, y, shirt.darkened(0.15 if absi(x - cx) > half - 3 else 0.0))
	for y in range(top + 17, top + 23):
		for x in range(cx - 3, cx + 4):
			_px(img, x, y, skin.darkened(0.15))
	# testa
	for y in range(top, top + 20):
		for x in range(cx - 9, cx + 10):
			var dx := (x - cx) / 9.5
			var dy := (y - top - 9.5) / 10.0
			if dx * dx + dy * dy <= 1.0:
				_px(img, x, y, skin)
	# capelli
	if look.get("hair_style", "") != "calvo":
		var long: bool = look.get("hair_style", "") in ["lunghi", "coda", "caschetto"]
		for y in range(top - 2, top + (22 if long else 7)):
			for x in range(cx - 10, cx + 11):
				var dx := (x - cx) / 10.5
				var dy := (y - top - 8.0) / 10.5
				var on := dx * dx + dy * dy <= 1.0 and y < top + 6
				if long and absi(x - cx) >= 7 and y >= top + 4:
					on = true
				if on:
					_px(img, x, y, hair)
	# occhi e sorriso (in posa, un po' troppo largo)
	for ex in [-4, 4]:
		_px(img, cx + ex, top + 9, Color("#1a1a1a"))
		_px(img, cx + ex, top + 10, Color("#1a1a1a"))
	for x in range(cx - 4, cx + 5):
		_px(img, x, top + 14 + (1 if absi(x - cx) < 3 else 0), Color("#5a2a22"))
	if look.get("beard", "nessuna") in ["barba", "incolta"]:
		for y in range(top + 13, top + 19):
			for x in range(cx - 6, cx + 7):
				if (x + y) % 2 == 0:
					_px(img, x, y, hair)
	if dead:
		_scratch(img, cx, top + 10, seed_v)


## Graffi sulla faccia: qualcuno l'ha raschiata via con le unghie.
static func _scratch(img: Image, cx: int, cy: int, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for y in range(cy - 12, cy + 12):
		for x in range(cx - 12, cx + 12):
			if Vector2(x - cx, (y - cy) * 1.1).length() < 11.0 and rng.randf() < 0.55:
				_px(img, x, y, Color("#d9d2c2").darkened(rng.randf_range(0.0, 0.35)))
	for k in 14:
		var a := rng.randf_range(-0.6, 0.6) + (PI * 0.5 if k % 3 == 0 else 0.0)
		var p := Vector2(cx + rng.randf_range(-12, 12), cy + rng.randf_range(-12, 12))
		var d := Vector2(cos(a), sin(a))
		var length := rng.randf_range(8, 22)
		for t in int(length):
			var q := p + d * (t - length * 0.5)
			_px(img, int(q.x), int(q.y), Color("#f4efe4") if k % 2 == 0 else Color("#1b1512"))


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, c)
