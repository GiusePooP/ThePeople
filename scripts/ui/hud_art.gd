class_name HudArt
extends RefCounted
## I pezzi disegnati da codice per le tre vesti dell'interfaccia: la plancia ad arco,
## il mobile del salotto, i fogli del diario, gli indicatori (archi, termometri,
## candela, battito) e gli scarabocchi che compaiono quando la mente cede.
## Tutto è disegnato con forme curve, niente riquadri.

const FONTS := {
	"fredoka": "res://assets/fonts/fredoka_500.woff2",
	"fredoka_bold": "res://assets/fonts/fredoka_700.woff2",
	"baloo": "res://assets/fonts/baloo2_600.woff2",
	"elite": "res://assets/fonts/special_elite.woff2",
}
static var _fonts: Dictionary = {}


static func font(id: String) -> Font:
	if not _fonts.has(id):
		var f: FontFile = load(FONTS[id])
		var fb := SystemFont.new()
		fb.font_names = PackedStringArray(["Noto Sans", "Segoe UI Symbol", "DejaVu Sans", "Arial"])
		f.fallbacks = [fb]
		_fonts[id] = f
	return _fonts[id]


## Un punto su una curva di Bézier cubica.
static func bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3


static func ellipse_points(c: Vector2, r: Vector2, n: int = 48) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	return pts


## Ritratto ritagliato a cerchio o a ovale; "grigio" lo spegne quando la mente cede.
static func portrait_material(oval: float = 1.0) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float oval = 1.0;
uniform float gray = 0.0;
uniform float dark = 0.0;
uniform bool round = true;
void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.0, oval);
	if (round && length(d) > 0.5) discard;
	vec4 c = texture(TEXTURE, UV);
	float g = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	c.rgb = mix(c.rgb, vec3(g), gray);
	c.rgb *= 1.0 - dark;
	COLOR = c;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("oval", oval)
	return m


# ------------------------------------------------------------------------------
## La plancia della veste A: un'onda blu che sale verso il medaglione del ritratto.
## La parte destra si allunga in Compra e Costruisci (width).
class Deck extends Control:
	var width := 900.0
	var inset := Rect2(320, 152, 440, 160)
	var decay := 0.0
	const H := 320.0
	const CENTER := Vector2(150, 112)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(width, H)

	func set_width(w: float) -> void:
		width = w
		custom_minimum_size.x = w
		size.x = w
		_hit = PackedVector2Array()
		queue_redraw()

	var _hit := PackedVector2Array()

	## Si "tocca" solo la parte blu disegnata (e il medaglione), non il rettangolo
	## intero: sopra la curva i clic vanno al mondo.
	func _has_point(p: Vector2) -> bool:
		if _hit.is_empty():
			_hit = _outline()
		return Geometry2D.is_point_in_polygon(p, _hit) or p.distance_to(CENTER) <= 100.0

	func _outline() -> PackedVector2Array:
		var W := width
		var pts := PackedVector2Array()
		pts.append(Vector2(0, H))
		pts.append(Vector2(0, 70))
		for i in range(1, 25):
			pts.append(HudArt.bezier(Vector2(0, 70), Vector2(10, 0), Vector2(290, -6), Vector2(300, 96), i / 24.0))
		for i in range(1, 13):
			pts.append(HudArt.bezier(Vector2(300, 96), Vector2(306, 128), Vector2(330, 140), Vector2(380, 140), i / 12.0))
		pts.append(Vector2(W - 50, 140))
		for i in range(1, 9):
			pts.append(HudArt.bezier(Vector2(W - 50, 140), Vector2(W - 16, 140), Vector2(W - 4, 158), Vector2(W - 4, 184), i / 8.0))
		pts.append(Vector2(W - 4, H))
		return pts

	func _tint(c: Color) -> Color:
		# quando la mente cede il blu si spegne verso un verde acqua malato
		return c.lerp(Color(c.v * 0.55, c.v * 0.85, c.v * 0.8, c.a), decay * 0.8)

	func _draw() -> void:
		var pts := _outline()
		var cols := PackedColorArray()
		for p in pts:
			var t := clampf(p.y / H, 0.0, 1.0)
			var c := Color("#3a6ad6").lerp(Color("#1f429a"), t / 0.45) if t < 0.45 else Color("#1f429a").lerp(Color("#0f2766"), (t - 0.45) / 0.55)
			cols.append(_tint(c))
		# ombra
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(0, 7))
		draw_colored_polygon(sh, Color(0, 0, 0, 0.35))
		draw_polygon(pts, cols)
		var rim := pts.duplicate()
		rim.append(pts[0])
		draw_polyline(rim, _tint(Color("#9fc2ff")), 4.0, true)
		# riflesso interno
		var hl := PackedVector2Array()
		for i in range(1, pts.size() - 1):
			hl.append(pts[i] + (Vector2(8, 8) if pts[i].x < 300 else Vector2(0, 8)))
		draw_polyline(hl, Color(1, 1, 1, 0.12), 2.0, true)
		# medaglione
		draw_circle(CENTER + Vector2(0, 4), 100, Color(0, 0, 0, 0.3))
		draw_circle(CENTER, 98, _tint(Color("#1d45a6")))
		draw_circle(CENTER + Vector2(-22, -26), 60, Color(1, 1, 1, 0.06))
		draw_arc(CENTER, 98, 0, TAU, 96, _tint(Color("#b8d4ff")), 4.0, true)
		draw_circle(CENTER, 58, Color("#0c2358"))
		# incavo del contenuto
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.047, 0.137, 0.345, 0.55)
		sb.border_color = Color(0.36, 0.56, 0.91, 0.35)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(26)
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(inset.position, Vector2(width - inset.position.x - 140, inset.size.y)))


# ------------------------------------------------------------------------------
## Il mobile radio della veste B: legno con le venature, frontale color crema.
class Cabinet extends Control:
	var width := 1000.0
	var decay := 0.0
	const H := 226.0
	var _grain: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(width, H)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 70:
			_grain.append([rng.randf(), rng.randf_range(-0.03, 0.03), rng.randf_range(0.04, 0.12)])

	func set_width(w: float) -> void:
		width = w
		custom_minimum_size.x = w
		size.x = w
		queue_redraw()

	func _draw() -> void:
		var shadow := StyleBoxFlat.new()
		shadow.bg_color = Color(0, 0, 0, 0.45)
		shadow.set_corner_radius_all(30)
		draw_style_box(shadow, Rect2(4, 10, width, H))
		var wood := StyleBoxFlat.new()
		wood.bg_color = Color("#6b3d1f").darkened(decay * 0.35)
		wood.border_color = Color("#2e170a")
		wood.set_border_width_all(3)
		wood.corner_radius_top_left = 30
		wood.corner_radius_top_right = 30
		wood.corner_radius_bottom_left = 22
		wood.corner_radius_bottom_right = 22
		wood.anti_aliasing = true
		draw_style_box(wood, Rect2(0, 0, width, H))
		# venature
		for g in _grain:
			var y: float = 8.0 + g[0] * (H - 16.0)
			draw_line(Vector2(14, y), Vector2(width - 14, y + g[1] * width), Color(0.2, 0.09, 0.03, g[2]), 2.0)
		draw_line(Vector2(26, 3), Vector2(width - 26, 3), Color("#b07a4c"), 2.0)
		# frontale
		var face := StyleBoxFlat.new()
		face.bg_color = Color("#efe0bd").lerp(Color("#a8946a"), decay)
		face.set_corner_radius_all(20)
		face.shadow_color = Color(0, 0, 0, 0.35)
		face.shadow_size = 4
		face.anti_aliasing = true
		draw_style_box(face, Rect2(14, 14, width - 28, H - 28))
		draw_line(Vector2(34, 16), Vector2(width - 34, 16), Color(1, 1, 1, 0.5), 2.0)
		# macchie di umidità quando la mente cede
		if decay > 0.2:
			var a := (decay - 0.2) * 0.5
			for st in [[120.0, 150.0, 60.0, 40.0], [700.0, 40.0, 90.0, 30.0], [860.0, 170.0, 40.0, 60.0], [330.0, 70.0, 30.0, 50.0]]:
				if st[0] < width - 40:
					draw_colored_polygon(HudArt.ellipse_points(Vector2(st[0], st[1]), Vector2(st[2], st[3]), 28), Color(0.3, 0.18, 0.06, a))


# ------------------------------------------------------------------------------
## Un foglio di carta per la veste C: a righe (diario), biglietto, polaroid o post-it.
class Paper extends Control:
	var kind := "lined"       # lined, ticket, polaroid, postit
	var tint := Color("#f2ead2")
	var decay := 0.0

	func _init(k: String = "lined", c: Color = Color("#f2ead2")) -> void:
		kind = k
		tint = c
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sh := r
		sh.position += Vector2(3, 8)
		draw_rect(sh, Color(0, 0, 0, 0.45))
		var c := tint.lerp(Color("#b9ad8c"), decay * 0.5)
		match kind:
			"lined":
				# bordo superiore strappato
				var pts := PackedVector2Array([Vector2(0, size.y)])
				var x := 0.0
				var i := 0
				while x < size.x:
					pts.append(Vector2(x, 2.0 + float((i * 37) % 7)))
					x += 14.0
					i += 1
				pts.append(Vector2(size.x, 3))
				pts.append(Vector2(size.x, size.y))
				draw_colored_polygon(pts, c)
				var y := 30.0
				while y < size.y - 4:
					draw_line(Vector2(4, y), Vector2(size.x - 4, y), Color("#b8c8e0"), 1.0)
					y += 22.0
				draw_line(Vector2(34, 6), Vector2(34, size.y), Color("#e08a8a"), 2.0)
			"ticket":
				draw_rect(r, c)
				var d := 0.0
				while d < size.x:
					draw_line(Vector2(d, 3), Vector2(minf(d + 6, size.x), 3), Color("#7a6a4a"), 1.5)
					draw_line(Vector2(d, size.y - 3), Vector2(minf(d + 6, size.x), size.y - 3), Color("#7a6a4a"), 1.5)
					d += 11.0
				d = 0.0
				while d < size.y:
					draw_line(Vector2(3, d), Vector2(3, minf(d + 6, size.y)), Color("#7a6a4a"), 1.5)
					draw_line(Vector2(size.x - 3, d), Vector2(size.x - 3, minf(d + 6, size.y)), Color("#7a6a4a"), 1.5)
					d += 11.0
			"polaroid":
				draw_rect(r, Color("#f4f1e8").lerp(Color("#cfc6ae"), decay * 0.6))
				draw_rect(Rect2(10, 10, size.x - 20, size.x - 20), Color("#111111"))
			_:
				draw_rect(r, c)
				draw_rect(Rect2(0, 0, size.x, 10), Color(0, 0, 0, 0.06))


# ------------------------------------------------------------------------------
## Gli indicatori disegnati: archi della veste A, termometri della B, candela e
## battito della C. Si usano come le barre: hanno un valore da 0 a 100.
class Meter extends Control:
	var kind := "arc"          # arc, tube, candle, ekg
	var value := 50.0:
		set(v):
			if absf(v - value) > 0.2:
				value = v
				queue_redraw()
	var color := Color("#45d35f")
	var decay := 0.0
	# arco
	var center := Vector2.ZERO
	var radius := 80.0
	var a0 := 125.0
	var a1 := 235.0
	var thick := 9.0

	## L'arco si tocca solo vicino al ritratto (per il suggerimento), non in tutto il riquadro.
	func _has_point(p: Vector2) -> bool:
		if kind == "arc":
			return p.distance_to(center) <= radius + thick + 12.0
		return Rect2(Vector2.ZERO, size).has_point(p)
	var _t := 0.0

	func _init(k: String = "arc") -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_PASS
		set_process(k in ["candle", "ekg"])

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func set_color(c: Color) -> void:
		if c != color:
			color = c
			queue_redraw()

	func _draw() -> void:
		match kind:
			"arc":
				var r0 := deg_to_rad(a0)
				var r1 := deg_to_rad(a1)
				draw_arc(center, radius, r0, r1, 40, Color("#0c2358"), thick + 4.0, true)
				var k := clampf(value / 100.0, 0.0, 1.0)
				if k > 0.005:
					var re := lerpf(r0, r1, k)
					draw_arc(center, radius, r0, re, 40, color, thick, true)
					draw_circle(center + Vector2(cos(r0), sin(r0)) * radius, thick * 0.5, color)
					draw_circle(center + Vector2(cos(re), sin(re)) * radius, thick * 0.5, color)
					# riflesso
					draw_arc(center, radius + thick * 0.18, r0, re, 40, Color(1, 1, 1, 0.25), 2.0, true)
			"tube":
				var w := size.x
				var bulb := w * 0.62
				var gh := size.y - bulb * 0.9
				var tube := StyleBoxFlat.new()
				tube.bg_color = Color(1, 1, 1, 0.35)
				tube.border_color = Color("#7a5a2a")
				tube.set_border_width_all(2)
				tube.set_corner_radius_all(int(w * 0.25))
				tube.anti_aliasing = true
				var tx := (w - w * 0.5) * 0.5
				draw_style_box(tube, Rect2(tx, 0, w * 0.5, gh))
				var liquid := color.darkened(decay * 0.6)
				var lh := (gh - 6.0) * clampf(value / 100.0, 0.0, 1.0)
				var lq := StyleBoxFlat.new()
				lq.bg_color = liquid
				lq.set_corner_radius_all(int(w * 0.2))
				draw_style_box(lq, Rect2(tx + 3, gh - 3 - lh, w * 0.5 - 6, lh + 6))
				draw_circle(Vector2(w * 0.5, gh + bulb * 0.3), bulb * 0.5 + 2, Color("#7a5a2a"))
				draw_circle(Vector2(w * 0.5, gh + bulb * 0.3), bulb * 0.5, liquid)
				draw_line(Vector2(tx + 4, 6), Vector2(tx + 4, gh - 6), Color(1, 1, 1, 0.55), 2.0)
				if decay > 0.5:
					draw_polyline(PackedVector2Array([Vector2(tx + 3, 10), Vector2(tx + w * 0.35, 34), Vector2(tx + 6, 52), Vector2(tx + w * 0.4, 80)]), Color(1, 1, 1, 0.8), 1.0)
			"candle":
				var k := clampf(value / 100.0, 0.05, 1.0)
				var wax_h := (size.y - 40.0) * k
				var base := size.y
				var cx := size.x * 0.5
				var glow := 0.25 + 0.75 * k
				draw_circle(Vector2(cx, base - wax_h - 12), 46.0 * glow, Color(1.0, 0.7, 0.3, 0.12 * glow))
				var wax := StyleBoxFlat.new()
				wax.bg_color = Color("#f6eed8")
				wax.corner_radius_top_left = 4
				wax.corner_radius_top_right = 4
				draw_style_box(wax, Rect2(cx - 12, base - wax_h, 24, wax_h))
				draw_rect(Rect2(cx - 12, base - wax_h, 6, wax_h), Color(0, 0, 0, 0.08))
				draw_rect(Rect2(cx - 10, base - wax_h, 6, minf(18.0, wax_h)), Color("#fffaf0"))
				draw_line(Vector2(cx, base - wax_h), Vector2(cx, base - wax_h - 6), Color("#2a2218"), 2.0)
				var fl := 1.0 + sin(_t * 9.0) * 0.08 + sin(_t * 23.0) * 0.05
				var fh := 26.0 * fl * (0.5 + 0.5 * k)
				var tip := Vector2(cx + sin(_t * 5.0) * 2.0 * (1.0 + decay * 3.0), base - wax_h - 6 - fh)
				var fpts := PackedVector2Array([Vector2(cx - 6, base - wax_h - 8), tip, Vector2(cx + 6, base - wax_h - 8), Vector2(cx, base - wax_h - 2)])
				draw_colored_polygon(fpts, Color(1.0, 0.65, 0.2, 0.95))
				draw_circle(Vector2(cx, base - wax_h - 8), 4, Color(1.0, 0.95, 0.75))
				if k < 0.25:
					for i in 3:
						var sy := base - wax_h - 30 - i * 16 - fmod(_t * 18.0, 16.0)
						draw_circle(Vector2(cx + sin(_t * 2.0 + i) * 5.0, sy), 5.0 + i * 2.0, Color(1, 1, 1, 0.08))
			"ekg":
				var mid := size.y * 0.5
				var k := clampf(value / 100.0, 0.0, 1.0)
				var c := color.lerp(Color("#ff4a6a"), clampf(decay * 1.2, 0.0, 1.0))
				var pts := PackedVector2Array()
				var period := lerpf(90.0, 50.0, decay)   # col panico il cuore accelera
				var amp := lerpf(4.0, size.y * 0.45, k)
				var off := fmod(_t * 70.0, period)
				var x := 0.0
				while x <= size.x:
					var ph := fmod(x + off, period)
					var y := mid
					if ph > period * 0.55 and ph < period * 0.75:
						var q := (ph - period * 0.55) / (period * 0.2)
						y = mid - sin(q * TAU) * amp * (1.0 if q < 0.5 else 0.6)
					if decay > 0.6:
						y += randf_range(-1.5, 1.5)
					pts.append(Vector2(x, y))
					x += 2.0
				draw_polyline(pts, Color(c, 0.25), 6.0, true)
				draw_polyline(pts, c, 2.0, true)


# ------------------------------------------------------------------------------
## Il quadrante d'ottone della veste B: le lancette seguono l'ora del gioco; quando
## la mente cede i numeri sbagliano (il 3 diventa 13, il 6 si capovolge).
class Dial extends Control:
	var decay := 0.0
	var _last := -1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		set_process(true)

	func _process(_d: float) -> void:
		var m := int(Game.minutes) % 1440
		if m != _last:
			_last = m
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c + Vector2(0, 4), r, Color(0, 0, 0, 0.35))
		draw_circle(c, r, Color("#6e4f14"))
		draw_circle(c, r - 3, Color("#b8892e"))
		draw_arc(c, r - 6, PI * 1.1, PI * 1.6, 24, Color("#ffe08a"), 3.0, true)
		draw_circle(c, r - 10, Color("#fffaf0").lerp(Color("#d8c9a2"), decay * 0.6))
		var f := HudArt.font("elite")
		var nums := {12: "12", 3: "3", 6: "6", 9: "9"}
		if decay > 0.45:
			nums[3] = "13"
		for h in nums:
			var a: float = TAU * float(h) / 12.0 - PI * 0.5
			var p := c + Vector2(cos(a), sin(a)) * (r - 24)
			var s: String = nums[h]
			var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			if h == 6 and decay > 0.6:
				draw_set_transform(p, PI, Vector2.ONE)
				draw_string(f, Vector2(-w * 0.5, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#2a1a0c"))
				draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			else:
				draw_string(f, p + Vector2(-w * 0.5, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#2a1a0c"))
		for i in 60:
			var a := TAU * i / 60.0
			var l := 6.0 if i % 5 == 0 else 3.0
			draw_line(c + Vector2(cos(a), sin(a)) * (r - 12), c + Vector2(cos(a), sin(a)) * (r - 12 - l), Color("#7a5a2a"), 1.0)
		var mins := fmod(Game.minutes, 1440.0)
		var ha := TAU * fmod(mins / 60.0, 12.0) / 12.0 - PI * 0.5
		var ma := TAU * fmod(mins, 60.0) / 60.0 - PI * 0.5
		draw_line(c, c + Vector2(cos(ha), sin(ha)) * (r * 0.45), Color("#2a1a0c"), 4.0, true)
		draw_line(c, c + Vector2(cos(ma), sin(ma)) * (r * 0.68), Color("#2a1a0c"), 2.5, true)
		draw_circle(c, 6, Color("#b8892e"))


# ------------------------------------------------------------------------------
## Cornice d'ottone ovale (cammeo della veste B) o anello d'oro (medaglione della A),
## con la crepa che si allarga quando la mente cede.
class Frame extends Control:
	var oval := true
	var decay := 0.0
	var crack_from := 0.3

	func _init(is_oval: bool = true) -> void:
		oval = is_oval
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := size * 0.5
		if oval:
			var outer := HudArt.ellipse_points(c, r, 64)
			var inner := HudArt.ellipse_points(c, r - Vector2(9, 9), 64)
			outer.append(outer[0])
			inner.append(inner[0])
			draw_polyline(outer, Color("#6e4f14"), 3.0, true)
			for i in range(0, 9):
				var t := float(i) / 8.0
				var ring := HudArt.ellipse_points(c, r - Vector2(1.5 + t * 7.0, 1.5 + t * 7.0), 64)
				ring.append(ring[0])
				draw_polyline(ring, Color("#ffe08a").lerp(Color("#8a6420"), absf(t - 0.35) * 1.6), 1.4, true)
		else:
			draw_arc(c, r.x - 2, 0, TAU, 96, Color("#ffe066"), 4.0, true)
			draw_arc(c, r.x + 1, 0, TAU, 96, Color("#13306f"), 2.0, true)
		if decay > crack_from:
			var k := clampf((decay - crack_from) / (1.0 - crack_from), 0.0, 1.0)
			var pts := [Vector2(0.62, 0.02), Vector2(0.55, 0.24), Vector2(0.62, 0.36), Vector2(0.47, 0.55), Vector2(0.55, 0.7), Vector2(0.38, 0.98)]
			var n := 2 + int(k * (pts.size() - 2))
			var line := PackedVector2Array()
			for i in n:
				line.append(pts[i] * size)
			draw_polyline(line, Color(1, 1, 0.92, 0.9), 1.6, true)
			if k > 0.5:
				draw_line(pts[1] * size, Vector2(0.25, 0.28) * size, Color(1, 1, 0.92, 0.8), 1.2, true)
				draw_line(pts[2] * size, Vector2(0.86, 0.42) * size, Color(1, 1, 0.92, 0.8), 1.2, true)


# ------------------------------------------------------------------------------
## Quello che compare quando la mente cede: occhi neri sul ritratto, scritte a mano,
## macchie d'inchiostro, segni di penna. Ogni elemento ha la sua soglia.
class Scribble extends Control:
	var decay := 0.0:
		set(v):
			if absf(v - decay) > 0.01:
				decay = v
				queue_redraw()
	## [soglia, tipo, dati...]: "eyes" pos distanza; "text" pos testo dimensione colore rotazione;
	## "blot" pos raggio; "strike" da a; "lines" punti
	var items: Array = []
	var font_id := "elite"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for it in items:
			if decay < float(it[0]):
				continue
			match it[1]:
				"eyes":
					var p: Vector2 = it[2]
					var d: float = it[3]
					for side in [0.0, d]:
						draw_circle(p + Vector2(side, 0) + Vector2(4, 3), 7, Color(1, 0, 0, 0.25))
						draw_colored_polygon(HudArt.ellipse_points(p + Vector2(side, 0) + Vector2(4, 3), Vector2(6, 4), 16), Color.BLACK)
				"text":
					var f := HudArt.font(font_id)
					draw_set_transform(it[2], deg_to_rad(float(it[6])), Vector2.ONE)
					draw_string(f, Vector2.ZERO, Lang.t(str(it[3])), HORIZONTAL_ALIGNMENT_LEFT, -1, int(it[4]), it[5])
					draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
				"blot":
					var c: Vector2 = it[2]
					var r: float = it[3]
					var pts := PackedVector2Array()
					for i in 24:
						var a := TAU * i / 24.0
						var rr := r * (0.75 + 0.35 * sin(a * 3.0 + r) + 0.12 * sin(a * 7.0))
						pts.append(c + Vector2(cos(a), sin(a)) * rr)
					draw_colored_polygon(pts, Color("#14102a"))
					draw_circle(c + Vector2(r * 1.3, -r * 0.8), r * 0.12, Color("#14102a"))
					draw_circle(c + Vector2(-r * 1.1, r * 0.9), r * 0.08, Color("#14102a"))
				"strike":
					draw_line(it[2], it[3], Color("#a02020"), 2.0, true)
				"lines":
					draw_polyline(PackedVector2Array(it[2]), Color(0.1, 0.1, 0.1, 0.85), 3.0, true)
