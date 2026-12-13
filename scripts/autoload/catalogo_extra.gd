class_name CatalogoExtra
extends RefCounted
## Gli oggetti aggiunti perché ogni categoria ne abbia almeno dieci. Molti sono
## varianti ("like") di oggetti che esistono già: si comportano come loro.

static var C  # il Catalogo

static func P(shape: String, size: Vector3, pos: Vector3, color: String, extra: Dictionary = {}) -> Dictionary:
	return C._p(shape, size, pos, color, extra)


static func A(id: String, label: String, dur: float, fx: Dictionary, extra: Dictionary = {}) -> Dictionary:
	return C._a(id, label, dur, fx, extra)


## Una variante: stesse azioni, accessi e proprietà dell'oggetto di base.
static func variant(id: String, name: String, price: int, cat: String, base: String, parts: Array, extra: Dictionary = {}) -> void:
	var b: Dictionary = C.DEFS[base]
	var e := {"like": base}
	for k in ["seats", "seat_yaw", "decor", "light", "host", "wall", "top", "top_kind", "needs_chair"]:
		if b.has(k):
			e[k] = b[k]
	e.merge(extra, true)
	var size: Vector2i = e.get("size", b.size)
	e.erase("size")
	C._def(id, name, price, cat, size, parts, b.actions.duplicate(true), b.access.duplicate(), e)


static func legs4(w: float, d: float, h: float, col: String, r: float = 0.04) -> Array:
	var out := []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append(P("cyl", Vector3(r, h, r), Vector3(sx * w * 0.5, h * 0.5, sz * d * 0.5), col))
	return out


static func build(cat) -> void:
	C = cat
	var front := [Vector2(0, 1)]
	var around := [Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1)]

	# === SUPERFICI ================================================================
	C._def("tavolino_salotto", "Tavolino da salotto", 160, "Superfici", Vector2i(2, 1), [
		P("box", Vector3(1.4, 0.05, 0.7), Vector3(0, 0.42, 0), "#7a4f2c"),
		P("box", Vector3(1.32, 0.03, 0.62), Vector3(0, 0.445, 0), "#8a5a32"),
		P("box", Vector3(1.3, 0.03, 0.6), Vector3(0, 0.12, 0), "#6a4224"),
		P("box", Vector3(0.3, 0.04, 0.22), Vector3(-0.35, 0.155, 0.05), "#c9473f"),
		P("box", Vector3(0.26, 0.03, 0.2), Vector3(-0.35, 0.19, 0.04), "#3f7fd9"),
		P("cyl", Vector3(0.12, 0.02, 0.12), Vector3(0.4, 0.46, 0.1), "#f2efe8"),
	] + legs4(1.28, 0.58, 0.4, "#5a3a22", 0.05), [], around, {"decor": 0.8, "host": "low"})

	C._def("tavolo_tondo", "Tavolo rotondo da bistrot", 220, "Superfici", Vector2i(1, 1), [
		P("cyl", Vector3(0.84, 0.04, 0.84), Vector3(0, 0.74, 0), "#e8e2d4"),
		P("cyl", Vector3(0.86, 0.02, 0.86), Vector3(0, 0.715, 0), "#c9b89a"),
		P("cyl", Vector3(0.07, 0.66, 0.07), Vector3(0, 0.38, 0), "#2b2b30"),
		P("cyl", Vector3(0.12, 0.05, 0.12), Vector3(0, 0.7, 0), "#2b2b30"),
		P("cyl", Vector3(0.48, 0.04, 0.48), Vector3(0, 0.02, 0), "#2b2b30", {"top": 0.8}),
	], [], around, {"decor": 0.6, "host": "table", "like": "tavolo"})

	C._def("tavolo_vetro", "Tavolo in vetro e acciaio", 520, "Superfici", Vector2i(2, 1), [
		P("box", Vector3(1.8, 0.03, 0.86), Vector3(0, 0.745, 0), "#bfe6f2", {"glass": true}),
		P("box", Vector3(1.6, 0.04, 0.06), Vector3(0, 0.71, -0.36), "#c8ccd4"),
		P("box", Vector3(1.6, 0.04, 0.06), Vector3(0, 0.71, 0.36), "#c8ccd4"),
		P("box", Vector3(0.05, 0.72, 0.7), Vector3(-0.78, 0.36, 0), "#c8ccd4"),
		P("box", Vector3(0.05, 0.72, 0.7), Vector3(0.78, 0.36, 0), "#c8ccd4"),
		P("box", Vector3(0.1, 0.03, 0.78), Vector3(-0.78, 0.015, 0), "#9aa3ad"),
		P("box", Vector3(0.1, 0.03, 0.78), Vector3(0.78, 0.015, 0), "#9aa3ad"),
		P("cyl", Vector3(0.16, 0.18, 0.16), Vector3(0, 0.85, 0), "#f2efe8", {"top": 0.6}),
		P("sph", Vector3(0.2, 0.16, 0.2), Vector3(0, 0.98, 0), "#e84a5f"),
	], [], [Vector2(-0.5, 1), Vector2(0.5, 1), Vector2(-0.5, -1), Vector2(0.5, -1), Vector2(-1.5, 0), Vector2(1.5, 0)], {"decor": 1.5, "host": "table", "like": "tavolo"})

	C._def("consolle", "Consolle d'ingresso", 190, "Superfici", Vector2i(1, 1), [
		P("box", Vector3(0.9, 0.04, 0.36), Vector3(0, 0.8, -0.25), "#5a3a22"),
		P("box", Vector3(0.84, 0.12, 0.3), Vector3(0, 0.72, -0.26), "#6b4528"),
		P("box", Vector3(0.36, 0.08, 0.02), Vector3(-0.2, 0.72, -0.105), "#7a4f2c"),
		P("box", Vector3(0.36, 0.08, 0.02), Vector3(0.2, 0.72, -0.105), "#7a4f2c"),
		P("sph", Vector3(0.03, 0.03, 0.03), Vector3(-0.2, 0.72, -0.09), "#c9a441"),
		P("sph", Vector3(0.03, 0.03, 0.03), Vector3(0.2, 0.72, -0.09), "#c9a441"),
		P("box", Vector3(0.8, 0.03, 0.26), Vector3(0, 0.2, -0.27), "#6b4528"),
		P("cyl", Vector3(0.04, 0.78, 0.04), Vector3(-0.4, 0.39, -0.12), "#5a3a22", {"top": 0.7}),
		P("cyl", Vector3(0.04, 0.78, 0.04), Vector3(0.4, 0.39, -0.12), "#5a3a22", {"top": 0.7}),
		P("cyl", Vector3(0.04, 0.78, 0.04), Vector3(-0.4, 0.39, -0.38), "#5a3a22", {"top": 0.7}),
		P("cyl", Vector3(0.04, 0.78, 0.04), Vector3(0.4, 0.39, -0.38), "#5a3a22", {"top": 0.7}),
		P("box", Vector3(0.22, 0.12, 0.2), Vector3(0.25, 0.27, -0.27), "#c9a46a"),
	], [], front, {"decor": 1.0, "host": "low"})

	C._def("isola_cucina", "Isola da cucina", 640, "Superfici", Vector2i(2, 1), [
		P("box", Vector3(1.84, 0.08, 0.84), Vector3(0, 0.04, 0), "#3a3028"),
		P("box", Vector3(1.9, 0.82, 0.88), Vector3(0, 0.47, 0), "#e8e2d4"),
		P("box", Vector3(0.6, 0.6, 0.02), Vector3(-0.62, 0.41, 0.445), "#f2ede2"),
		P("box", Vector3(0.6, 0.6, 0.02), Vector3(0, 0.41, 0.445), "#f2ede2"),
		P("box", Vector3(0.6, 0.6, 0.02), Vector3(0.62, 0.41, 0.445), "#f2ede2"),
		P("box", Vector3(0.18, 0.02, 0.025), Vector3(-0.62, 0.66, 0.47), "#8a8f96"),
		P("box", Vector3(0.18, 0.02, 0.025), Vector3(0, 0.66, 0.47), "#8a8f96"),
		P("box", Vector3(0.18, 0.02, 0.025), Vector3(0.62, 0.66, 0.47), "#8a8f96"),
		P("box", Vector3(1.98, 0.05, 1.0), Vector3(0, 0.905, 0.05), "#3a3a40"),
		P("box", Vector3(1.98, 0.012, 1.0), Vector3(0, 0.932, 0.05), "#4e4e56"),
		P("cyl", Vector3(0.3, 0.12, 0.3), Vector3(0.55, 0.98, 0.05), "#f2efe8", {"top": 1.2}),
		P("sph", Vector3(0.08, 0.08, 0.08), Vector3(0.52, 1.06, 0.04), "#e84a3a"),
		P("sph", Vector3(0.08, 0.08, 0.08), Vector3(0.6, 1.06, 0.08), "#f4c542"),
		P("sph", Vector3(0.08, 0.08, 0.08), Vector3(0.56, 1.07, -0.01), "#5aa84a"),
	], [], [Vector2(-0.5, 1), Vector2(0.5, 1), Vector2(-0.5, -1), Vector2(0.5, -1)], {"decor": 1.4, "host": "counter", "like": "piano_cucina"})

	C._def("scrivania_moderna", "Scrivania moderna", 340, "Superfici", Vector2i(2, 1), [
		P("box", Vector3(1.8, 0.04, 0.76), Vector3(0, 0.74, -0.04), "#f2f0ea"),
		P("box", Vector3(0.06, 0.72, 0.7), Vector3(-0.86, 0.36, -0.04), "#2b2b30"),
		P("box", Vector3(0.44, 0.6, 0.66), Vector3(0.6, 0.38, -0.06), "#f2f0ea"),
		P("box", Vector3(0.4, 0.17, 0.02), Vector3(0.6, 0.58, 0.28), "#e2dfd6"),
		P("box", Vector3(0.4, 0.17, 0.02), Vector3(0.6, 0.39, 0.28), "#e2dfd6"),
		P("box", Vector3(0.4, 0.17, 0.02), Vector3(0.6, 0.2, 0.28), "#e2dfd6"),
		P("box", Vector3(0.14, 0.015, 0.02), Vector3(0.6, 0.63, 0.295), "#2b2b30"),
		P("box", Vector3(0.14, 0.015, 0.02), Vector3(0.6, 0.44, 0.295), "#2b2b30"),
		P("box", Vector3(0.14, 0.015, 0.02), Vector3(0.6, 0.25, 0.295), "#2b2b30"),
		P("box", Vector3(1.1, 0.3, 0.02), Vector3(-0.25, 0.55, -0.4), "#e2dfd6"),
		P("cyl", Vector3(0.08, 0.11, 0.08), Vector3(-0.72, 0.815, -0.28), "#3f7fd9"),
		P("cyl", Vector3(0.008, 0.14, 0.008), Vector3(-0.72, 0.86, -0.28), "#e8b83a", {"rot": Vector3(0, 0, 0.2)}),
	], [], [Vector2(-0.5, 1), Vector2(0.5, 1), Vector2(-1.5, 0), Vector2(1.5, 0)], {"decor": 0.8, "host": "table", "like": "scrivania"})

	C._def("tavolo_giardino", "Tavolo da giardino con ombrellone", 300, "Superfici", Vector2i(1, 1), [
		P("cyl", Vector3(0.86, 0.04, 0.86), Vector3(0, 0.72, 0), "#f4f0e6"),
		P("cyl", Vector3(0.05, 0.7, 0.05), Vector3(0, 0.35, 0), "#d8d2c0"),
		P("cyl", Vector3(0.42, 0.04, 0.42), Vector3(0, 0.02, 0), "#d8d2c0"),
		P("cyl", Vector3(0.035, 1.6, 0.035), Vector3(0, 1.5, 0), "#d8d2c0"),
		P("cyl", Vector3(2.2, 0.45, 2.2), Vector3(0, 2.25, 0), "#e84a5f", {"top": 0.03}),
		P("cyl", Vector3(2.2, 0.02, 2.2), Vector3(0, 2.03, 0), "#f4f0e6"),
		P("sph", Vector3(0.08, 0.08, 0.08), Vector3(0, 2.5, 0), "#f4f0e6"),
	], [], around, {"decor": 1.2, "host": "table", "like": "tavolo"})

	# === SEDUTE ======================================================================
	variant("sgabello", "Sgabello da bar", 70, "Sedute", "sedia", C._slide([
		P("cyl", Vector3(0.4, 0.07, 0.4), Vector3(0, 0.66, 0), "#b8322e"),
		P("cyl", Vector3(0.42, 0.02, 0.42), Vector3(0, 0.625, 0), "#8a2622"),
		P("cyl", Vector3(0.05, 0.6, 0.05), Vector3(0, 0.33, 0), "#c8ccd4"),
		P("ring", Vector3(0.36, 0.025, 0.36), Vector3(0, 0.28, 0), "#c8ccd4", {"inner": 0.85}),
		P("cyl", Vector3(0.36, 0.03, 0.36), Vector3(0, 0.015, 0), "#9aa3ad"),
	], "sedia", Vector3(0, 0, -0.3)), {"decor": 0.4})

	var mleg := []
	for sx in [-0.19, 0.19]:
		for sz in [-0.19, 0.19]:
			mleg.append(P("cyl", Vector3(0.03, 0.44, 0.03), Vector3(sx, 0.22, sz), "#2b2b30"))
	variant("sedia_moderna", "Sedia di design", 160, "Sedute", "sedia", C._slide([
		P("box", Vector3(0.46, 0.05, 0.46), Vector3(0, 0.45, 0.02), "#f4f0e6"),
		P("box", Vector3(0.44, 0.04, 0.42), Vector3(0, 0.485, 0.03), "#e8b83a"),
		P("box", Vector3(0.46, 0.36, 0.04), Vector3(0, 0.74, -0.22), "#f4f0e6", {"rot": Vector3(-0.15, 0, 0)}),
		P("box", Vector3(0.3, 0.2, 0.02), Vector3(0, 0.78, -0.19), "#e8b83a", {"rot": Vector3(-0.15, 0, 0)}),
	] + mleg, "sedia", Vector3(0, 0, -0.3)), {"decor": 0.8})

	var wleg := []
	for sx in [-0.21, 0.21]:
		for sz in [-0.21, 0.21]:
			wleg.append(P("cyl", Vector3(0.05, 0.44, 0.05), Vector3(sx, 0.22, sz), "#a8824a"))
	var weave := []
	for k in 6:
		weave.append(P("box", Vector3(0.5, 0.025, 0.02), Vector3(0, 0.56 + k * 0.08, -0.23), "#c9a46a" if k % 2 == 0 else "#b8925e"))
	variant("sedia_vimini", "Sedia in vimini", 120, "Sedute", "sedia", C._slide([
		P("box", Vector3(0.52, 0.07, 0.5), Vector3(0, 0.46, 0.02), "#c9a46a"),
		P("box", Vector3(0.42, 0.05, 0.4), Vector3(0, 0.51, 0.04), "#e8e2d0"),
		P("box", Vector3(0.05, 0.5, 0.05), Vector3(-0.24, 0.76, -0.23), "#a8824a"),
		P("box", Vector3(0.05, 0.5, 0.05), Vector3(0.24, 0.76, -0.23), "#a8824a"),
		P("cyl", Vector3(0.52, 0.05, 0.08), Vector3(0, 1.02, -0.23), "#a8824a", {"rot": Vector3(0, 0, PI * 0.5), "oval": true}),
	] + weave + wleg, "sedia", Vector3(0, 0, -0.3)), {"decor": 0.6})

	variant("sedia_dondolo", "Sedia a dondolo", 260, "Sedute", "sedia", C._slide([
		P("box", Vector3(0.5, 0.06, 0.5), Vector3(0, 0.45, 0.02), "#7a4f2c"),
		P("box", Vector3(0.44, 0.05, 0.42), Vector3(0, 0.49, 0.03), "#b8322e"),
		P("box", Vector3(0.5, 0.7, 0.05), Vector3(0, 0.86, -0.25), "#7a4f2c", {"rot": Vector3(-0.2, 0, 0)}),
		P("box", Vector3(0.04, 0.6, 0.02), Vector3(-0.12, 0.86, -0.22), "#8a5a32", {"rot": Vector3(-0.2, 0, 0)}),
		P("box", Vector3(0.04, 0.6, 0.02), Vector3(0.12, 0.86, -0.22), "#8a5a32", {"rot": Vector3(-0.2, 0, 0)}),
		P("box", Vector3(0.05, 0.42, 0.05), Vector3(-0.23, 0.24, -0.18), "#7a4f2c"),
		P("box", Vector3(0.05, 0.42, 0.05), Vector3(0.23, 0.24, -0.18), "#7a4f2c"),
		P("box", Vector3(0.05, 0.42, 0.05), Vector3(-0.23, 0.24, 0.2), "#7a4f2c"),
		P("box", Vector3(0.05, 0.42, 0.05), Vector3(0.23, 0.24, 0.2), "#7a4f2c"),
		P("ring", Vector3(0.05, 0.9, 0.9), Vector3(-0.23, 0.42, 0.0), "#6a4224", {"inner": 0.92, "rot": Vector3(0, 0, PI * 0.5)}),
		P("ring", Vector3(0.05, 0.9, 0.9), Vector3(0.23, 0.42, 0.0), "#6a4224", {"inner": 0.92, "rot": Vector3(0, 0, PI * 0.5)}),
		P("box", Vector3(0.05, 0.04, 0.4), Vector3(-0.25, 0.66, 0.0), "#7a4f2c"),
		P("box", Vector3(0.05, 0.04, 0.4), Vector3(0.25, 0.66, 0.0), "#7a4f2c"),
	], "sedia", Vector3(0, 0, -0.3)), {"decor": 1.0})

	variant("poltrona_reclinabile", "Poltrona reclinabile", 480, "Sedute", "poltrona", [
		P("box", Vector3(0.86, 0.36, 0.78), Vector3(0, 0.22, 0.02), "#5a3a2a"),
		P("box", Vector3(0.6, 0.14, 0.6), Vector3(0, 0.47, 0.08), "#6e4a36"),
		P("box", Vector3(0.86, 0.7, 0.22), Vector3(0, 0.72, -0.3), "#5a3a2a", {"rot": Vector3(-0.18, 0, 0)}),
		P("box", Vector3(0.6, 0.18, 0.12), Vector3(0, 1.0, -0.26), "#6e4a36", {"rot": Vector3(-0.18, 0, 0)}),
		P("box", Vector3(0.14, 0.3, 0.78), Vector3(-0.37, 0.5, 0.02), "#4a2e20"),
		P("box", Vector3(0.14, 0.3, 0.78), Vector3(0.37, 0.5, 0.02), "#4a2e20"),
		P("box", Vector3(0.16, 0.04, 0.8), Vector3(-0.37, 0.66, 0.02), "#6e4a36"),
		P("box", Vector3(0.16, 0.04, 0.8), Vector3(0.37, 0.66, 0.02), "#6e4a36"),
		P("box", Vector3(0.58, 0.1, 0.34), Vector3(0, 0.3, 0.52), "#6e4a36", {"active_only": true}),
		P("box", Vector3(0.04, 0.12, 0.03), Vector3(0.44, 0.5, 0.25), "#c8ccd4"),
	], {"decor": 1.2})

	variant("divano_pelle", "Divano Chesterfield in pelle", 1350, "Sedute", "divano", [
		P("box", Vector3(1.92, 0.4, 0.86), Vector3(0, 0.24, 0), "#5a2a1a"),
		P("box", Vector3(1.92, 0.52, 0.2), Vector3(0, 0.68, -0.33), "#4a2216"),
		P("box", Vector3(0.2, 0.36, 0.86), Vector3(-0.86, 0.62, 0), "#4a2216"),
		P("box", Vector3(0.2, 0.36, 0.86), Vector3(0.86, 0.62, 0), "#4a2216"),
		P("cyl", Vector3(0.24, 0.86, 0.24), Vector3(-0.86, 0.8, 0), "#4a2216", {"rot": Vector3(PI * 0.5, 0, 0)}),
		P("cyl", Vector3(0.24, 0.86, 0.24), Vector3(0.86, 0.8, 0), "#4a2216", {"rot": Vector3(PI * 0.5, 0, 0)}),
		P("box", Vector3(0.76, 0.13, 0.62), Vector3(-0.4, 0.5, 0.08), "#6b3220"),
		P("box", Vector3(0.76, 0.13, 0.62), Vector3(0.4, 0.5, 0.08), "#6b3220"),
		P("sph", Vector3(0.025, 0.025, 0.025), Vector3(-0.6, 0.72, -0.225), "#2a1208"),
		P("sph", Vector3(0.025, 0.025, 0.025), Vector3(-0.3, 0.8, -0.225), "#2a1208"),
		P("sph", Vector3(0.025, 0.025, 0.025), Vector3(0.0, 0.72, -0.225), "#2a1208"),
		P("sph", Vector3(0.025, 0.025, 0.025), Vector3(0.3, 0.8, -0.225), "#2a1208"),
		P("sph", Vector3(0.025, 0.025, 0.025), Vector3(0.6, 0.72, -0.225), "#2a1208"),
		P("cyl", Vector3(0.06, 0.06, 0.06), Vector3(-0.85, 0.03, 0.35), "#2a1208"),
		P("cyl", Vector3(0.06, 0.06, 0.06), Vector3(0.85, 0.03, 0.35), "#2a1208"),
		P("cyl", Vector3(0.06, 0.06, 0.06), Vector3(-0.85, 0.03, -0.35), "#2a1208"),
		P("cyl", Vector3(0.06, 0.06, 0.06), Vector3(0.85, 0.03, -0.35), "#2a1208"),
	], {"decor": 3.0})

	# === CAMERA =======================================================================
	C._def("armadio", "Armadio a due ante", 420, "Camera", Vector2i(2, 1), [
		P("box", Vector3(1.8, 0.08, 0.56), Vector3(0, 0.04, -0.2), "#4a2e1a"),
		P("box", Vector3(1.76, 1.96, 0.56), Vector3(0, 1.06, -0.2), "#7a4f2c"),
		P("box", Vector3(0.86, 1.7, 0.03), Vector3(-0.44, 1.12, 0.085), "#8a5a32", {"hinge": "anta_s", "pivot": Vector3(-0.87, 1.12, 0.085), "angle": -1.6}),
		P("box", Vector3(0.86, 1.7, 0.03), Vector3(0.44, 1.12, 0.085), "#8a5a32", {"hinge": "anta_d", "pivot": Vector3(0.87, 1.12, 0.085), "angle": 1.6}),
		P("box", Vector3(0.7, 1.5, 0.01), Vector3(-0.44, 1.12, 0.103), "#7a4f2c", {"hinge": "anta_s", "pivot": Vector3(-0.87, 1.12, 0.085), "angle": -1.6}),
		P("box", Vector3(0.7, 1.5, 0.01), Vector3(0.44, 1.12, 0.103), "#7a4f2c", {"hinge": "anta_d", "pivot": Vector3(0.87, 1.12, 0.085), "angle": 1.6}),
		P("box", Vector3(0.025, 0.2, 0.03), Vector3(-0.06, 1.12, 0.12), "#c9a441", {"hinge": "anta_s", "pivot": Vector3(-0.87, 1.12, 0.085), "angle": -1.6}),
		P("box", Vector3(0.025, 0.2, 0.03), Vector3(0.06, 1.12, 0.12), "#c9a441", {"hinge": "anta_d", "pivot": Vector3(0.87, 1.12, 0.085), "angle": 1.6}),
		P("box", Vector3(1.76, 0.2, 0.03), Vector3(0, 0.17, 0.085), "#8a5a32"),
		P("box", Vector3(1.9, 0.08, 0.62), Vector3(0, 2.08, -0.2), "#5a3a22"),
		P("box", Vector3(1.6, 0.02, 0.02), Vector3(0, 1.8, -0.2), "#c8ccd4", {"active_only": true}),
		P("box", Vector3(0.36, 0.7, 0.03), Vector3(-0.5, 1.42, -0.15), "#3f7fd9", {"active_only": true}),
		P("box", Vector3(0.36, 0.8, 0.03), Vector3(-0.05, 1.37, -0.15), "#e8e2d0", {"active_only": true}),
		P("box", Vector3(0.36, 0.6, 0.03), Vector3(0.45, 1.47, -0.15), "#b8322e", {"active_only": true}),
	], [
		A("vestiti", "Scegli cosa mettere", 8, {"divertimento": 0.25, "comfort": 0.2}, {"pose": "use"}),
		A("nasconditi", "Nasconditi nell'armadio", 30, {"comfort": 0.1}, {"pose": "use", "special": "hide"}),
	], [Vector2(-0.5, 1), Vector2(0.5, 1)], {"decor": 1.0})

	C._def("cassettiera", "Cassettiera a cinque cassetti", 260, "Camera", Vector2i(1, 1), [
		P("box", Vector3(0.84, 0.08, 0.44), Vector3(0, 0.04, -0.2), "#4a2e1a"),
		P("box", Vector3(0.8, 1.04, 0.42), Vector3(0, 0.6, -0.2), "#a8734a"),
		P("box", Vector3(0.86, 0.04, 0.46), Vector3(0, 1.14, -0.2), "#8a5a35"),
	] + range(5).map(func(k): return P("box", Vector3(0.74, 0.17, 0.02), Vector3(0, 0.2 + k * 0.2, 0.015), "#b88250")) \
	  + range(5).map(func(k): return P("box", Vector3(0.12, 0.02, 0.03), Vector3(0, 0.2 + k * 0.2, 0.035), "#c9a441")) + [
		P("cyl", Vector3(0.18, 0.02, 0.18), Vector3(-0.22, 1.17, -0.2), "#e8e2d0"),
		P("box", Vector3(0.18, 0.24, 0.02), Vector3(0.22, 1.28, -0.32), "#c9a441", {"rot": Vector3(-0.12, 0, 0)}),
		P("box", Vector3(0.14, 0.19, 0.01), Vector3(0.22, 1.28, -0.31), "#a8c8d8", {"rot": Vector3(-0.12, 0, 0)}),
	], [], front, {"decor": 1.0, "host": "low"})

	variant("letto_economico", "Brandina pieghevole", 90, "Camera", "letto", [
		P("box", Vector3(0.9, 0.06, 1.9), Vector3(0, 0.38, 0), "#4a6a3a"),
		P("box", Vector3(0.86, 0.1, 1.84), Vector3(0, 0.45, 0.0), "#e8e2d0"),
		P("box", Vector3(0.5, 0.08, 0.26), Vector3(0, 0.54, -0.74), "#f4f0e6"),
		P("box", Vector3(0.9, 0.06, 1.5), Vector3(0, 0.53, 0.2), "#6a7a5a", {"blanket": true}),
		P("box", Vector3(0.04, 0.4, 0.04), Vector3(-0.42, 0.18, -0.85), "#8a8f96", {"rot": Vector3(0.4, 0, 0)}),
		P("box", Vector3(0.04, 0.4, 0.04), Vector3(0.42, 0.18, -0.85), "#8a8f96", {"rot": Vector3(0.4, 0, 0)}),
		P("box", Vector3(0.04, 0.4, 0.04), Vector3(-0.42, 0.18, 0.85), "#8a8f96", {"rot": Vector3(-0.4, 0, 0)}),
		P("box", Vector3(0.04, 0.4, 0.04), Vector3(0.42, 0.18, 0.85), "#8a8f96", {"rot": Vector3(-0.4, 0, 0)}),
		P("box", Vector3(0.04, 0.04, 1.86), Vector3(-0.44, 0.38, 0), "#8a8f96"),
		P("box", Vector3(0.04, 0.04, 1.86), Vector3(0.44, 0.38, 0), "#8a8f96"),
	])

	var bunk := [
		P("box", Vector3(1.0, 0.3, 2.0), Vector3(0, 0.17, 0), "#c9a46a"),
		P("box", Vector3(0.92, 0.16, 1.88), Vector3(0, 0.4, 0.03), "#f4f1ea"),
		P("box", Vector3(0.5, 0.08, 0.26), Vector3(0, 0.52, -0.74), "#ffffff"),
		P("box", Vector3(0.96, 0.08, 1.52), Vector3(0, 0.525, 0.235), "#3fa070", {"blanket": true}),
		P("box", Vector3(1.0, 0.2, 2.0), Vector3(0, 1.4, 0), "#c9a46a"),
		P("box", Vector3(0.92, 0.14, 1.88), Vector3(0, 1.57, 0.03), "#f4f1ea"),
		P("box", Vector3(0.96, 0.06, 1.5), Vector3(0, 1.66, 0.22), "#d98c2b"),
		P("box", Vector3(0.5, 0.08, 0.26), Vector3(0, 1.68, -0.74), "#ffffff"),
	]
	for sx in [-0.48, 0.48]:
		for sz in [-0.96, 0.96]:
			bunk.append(P("box", Vector3(0.06, 2.0, 0.06), Vector3(sx, 1.0, sz), "#a8824a"))
	bunk.append(P("box", Vector3(0.04, 0.24, 1.6), Vector3(0.48, 1.86, 0.1), "#a8824a"))
	for k in 5:
		bunk.append(P("box", Vector3(0.04, 0.04, 0.36), Vector3(0.5, 0.35 + k * 0.3, 0.75), "#a8824a"))
	bunk.append(P("box", Vector3(0.04, 1.7, 0.04), Vector3(0.5, 0.85, 0.57), "#a8824a"))
	bunk.append(P("box", Vector3(0.04, 1.7, 0.04), Vector3(0.5, 0.85, 0.93), "#a8824a"))
	variant("letto_castello", "Letto a castello", 520, "Camera", "letto", bunk, {"decor": 0.8})

	variant("specchiera", "Toeletta con specchio", 380, "Camera", "specchio", [
		P("box", Vector3(0.86, 0.04, 0.42), Vector3(0, 0.74, -0.24), "#f4f0e6"),
		P("box", Vector3(0.8, 0.14, 0.38), Vector3(0, 0.65, -0.25), "#e8e2d4"),
		P("box", Vector3(0.3, 0.1, 0.02), Vector3(0, 0.65, -0.055), "#f4f0e6"),
		P("sph", Vector3(0.03, 0.03, 0.03), Vector3(0, 0.65, -0.04), "#c9a441"),
	] + legs4(0.76, 0.32, 0.6, "#e8e2d4", 0.035) + [
		P("cyl", Vector3(0.6, 0.04, 0.8), Vector3(0, 1.22, -0.42), "#c9a441", {"rot": Vector3(PI * 0.5, 0, 0), "oval": true}),
		P("box", Vector3(0.5, 0.66, 0.02), Vector3(0, 1.22, -0.4), "#cfe6ff", {"mirror": true}),
		P("cyl", Vector3(0.06, 0.1, 0.06), Vector3(-0.3, 0.81, -0.3), "#e8a0c0"),
		P("cyl", Vector3(0.04, 0.08, 0.04), Vector3(-0.22, 0.8, -0.32), "#5ab88a"),
		P("box", Vector3(0.12, 0.03, 0.08), Vector3(0.28, 0.775, -0.28), "#b8322e"),
	], {"wall": false, "decor": 1.5})

	C._def("baule", "Baule dei ricordi", 180, "Camera", Vector2i(1, 1), [
		P("box", Vector3(0.84, 0.44, 0.5), Vector3(0, 0.24, 0), "#6b4528"),
		P("cyl", Vector3(0.5, 0.84, 0.5), Vector3(0, 0.46, 0), "#7a4f2c", {"rot": Vector3(0, 0, PI * 0.5), "oval": true}),
		P("box", Vector3(0.86, 0.04, 0.52), Vector3(0, 0.12, 0), "#3a3028"),
		P("box", Vector3(0.86, 0.04, 0.52), Vector3(0, 0.4, 0), "#3a3028"),
		P("box", Vector3(0.04, 0.5, 0.52), Vector3(-0.3, 0.3, 0), "#3a3028"),
		P("box", Vector3(0.04, 0.5, 0.52), Vector3(0.3, 0.3, 0), "#3a3028"),
		P("box", Vector3(0.08, 0.1, 0.03), Vector3(0, 0.42, 0.26), "#c9a441"),
		P("cyl", Vector3(0.04, 0.02, 0.04), Vector3(0, 0.4, 0.28), "#2a1a12", {"rot": Vector3(PI * 0.5, 0, 0)}),
	], [
		A("ricordi", "Guarda i vecchi ricordi", 20, {"divertimento": 0.35, "comfort": 0.25}, {"pose": "use"}),
	], front, {"decor": 0.8})

	# === CUCINA =======================================================================
	C._def("lavastoviglie", "Lavastoviglie", 550, "Cucina", Vector2i(1, 1), [
		P("box", Vector3(0.6, 0.8, 0.6), Vector3(0, 0.44, -0.12), "#e8ecef"),
		P("box", Vector3(0.6, 0.08, 0.58), Vector3(0, 0.04, -0.12), "#4a4f55"),
		P("box", Vector3(0.58, 0.7, 0.03), Vector3(0, 0.45, 0.195), "#f4f6f8", {"hinge": "porta", "pivot": Vector3(0, 0.1, 0.195), "axis": Vector3(1, 0, 0), "angle": 1.5}),
		P("box", Vector3(0.4, 0.03, 0.04), Vector3(0, 0.72, 0.225), "#8d98a3", {"hinge": "porta", "pivot": Vector3(0, 0.1, 0.195), "axis": Vector3(1, 0, 0), "angle": 1.5}),
		P("box", Vector3(0.56, 0.08, 0.02), Vector3(0, 0.8, 0.205), "#2b2f38"),
		P("sph", Vector3(0.02, 0.02, 0.02), Vector3(0.2, 0.8, 0.22), "#5fe07a", {"glow": true}),
		P("box", Vector3(0.64, 0.05, 0.66), Vector3(0, 0.865, -0.1), "#5f5a56"),
		P("cyl", Vector3(0.16, 0.02, 0.16), Vector3(-0.1, 0.5, -0.1), "#f2efe8", {"rot": Vector3(PI * 0.5, 0, 0), "active_only": true}),
		P("cyl", Vector3(0.16, 0.02, 0.16), Vector3(0.05, 0.5, -0.1), "#f2efe8", {"rot": Vector3(PI * 0.5, 0, 0), "active_only": true}),
	], [
		A("lavastoviglie", "Carica la lavastoviglie", 10, {}, {"special": "dishwasher", "pose": "use", "skill": "pulizia", "skill_rate": 0.004}),
	], front, {"decor": 0.4, "host": "counter"})

	C._def("microonde", "Forno a microonde", 160, "Cucina", Vector2i(1, 1), [
		P("box", Vector3(0.5, 0.3, 0.36), Vector3(0, 0.15, -0.05), "#e8ecef"),
		P("box", Vector3(0.32, 0.22, 0.02), Vector3(-0.06, 0.15, 0.135), "#2b3038", {"screen": true}),
		P("box", Vector3(0.1, 0.24, 0.02), Vector3(0.18, 0.15, 0.135), "#c8ccd4"),
		P("box", Vector3(0.06, 0.03, 0.01), Vector3(0.18, 0.24, 0.146), "#5fe07a", {"glow": true}),
		P("cyl", Vector3(0.04, 0.02, 0.04), Vector3(0.18, 0.15, 0.15), "#8d98a3", {"rot": Vector3(PI * 0.5, 0, 0)}),
		P("cyl", Vector3(0.04, 0.02, 0.04), Vector3(0.18, 0.08, 0.15), "#8d98a3", {"rot": Vector3(PI * 0.5, 0, 0)}),
	], [
		A("scalda", "Scalda una cena pronta", 15, {"fame": 1.4}, {"pose": "eat", "prop": "patatine", "food_cost": 1}),
	], front, {"top": true, "decor": 0.2})

	C._def("caffettiera", "Macchina del caffè", 220, "Cucina", Vector2i(1, 1), [
		P("box", Vector3(0.24, 0.34, 0.28), Vector3(0, 0.17, -0.05), "#2b2b30"),
		P("box", Vector3(0.24, 0.06, 0.12), Vector3(0, 0.31, 0.12), "#2b2b30"),
		P("box", Vector3(0.18, 0.02, 0.12), Vector3(0, 0.02, 0.12), "#c8ccd4"),
		P("cyl", Vector3(0.06, 0.06, 0.06), Vector3(0, 0.07, 0.12), "#f2efe8"),
		P("cyl", Vector3(0.03, 0.04, 0.03), Vector3(0, 0.26, 0.12), "#c8ccd4"),
		P("cyl", Vector3(0.012, 0.1, 0.012), Vector3(0, 0.16, 0.12), "#5a3a22", {"active_only": true}),
		P("cyl", Vector3(0.08, 0.1, 0.08), Vector3(0, 0.39, -0.08), "#c9a46a", {"top": 1.2}),
		P("sph", Vector3(0.02, 0.02, 0.02), Vector3(0.08, 0.3, 0.181), "#e84a3a", {"glow": true}),
	], [
		A("caffe", "Fatti un caffè", 6, {"energia": 2.2, "vescica": -1.2, "divertimento": 0.3}, {"pose": "eat", "prop": "tazza"}),
	], front, {"top": true, "decor": 0.3})

	variant("lavello", "Lavello da cucina", 340, "Cucina", "lavandino", [
		P("box", Vector3(0.9, 0.08, 0.76), Vector3(0, 0.04, -0.1), "#3a3028"),
		P("box", Vector3(0.94, 0.6, 0.82), Vector3(0, 0.38, -0.07), "#e8e2d4"),
		P("box", Vector3(0.94, 0.18, 0.02), Vector3(0, 0.77, 0.33), "#e8e2d4"),
		P("box", Vector3(0.02, 0.18, 0.82), Vector3(-0.46, 0.77, -0.07), "#e8e2d4"),
		P("box", Vector3(0.02, 0.18, 0.82), Vector3(0.46, 0.77, -0.07), "#e8e2d4"),
		P("box", Vector3(0.94, 0.18, 0.02), Vector3(0, 0.77, -0.47), "#e8e2d4"),
		P("box", Vector3(0.45, 0.6, 0.02), Vector3(-0.235, 0.41, 0.345), "#f2ede2"),
		P("box", Vector3(0.45, 0.6, 0.02), Vector3(0.235, 0.41, 0.345), "#f2ede2"),
		P("box", Vector3(0.02, 0.16, 0.025), Vector3(-0.05, 0.6, 0.37), "#8a8f96"),
		P("box", Vector3(0.02, 0.16, 0.025), Vector3(0.05, 0.6, 0.37), "#8a8f96"),
		# piano col foro e la vasca d'acciaio incassata, cava
		P("box", Vector3(0.98, 0.05, 0.25), Vector3(0, 0.885, 0.285), "#5f5a56"),
		P("box", Vector3(0.98, 0.05, 0.25), Vector3(0, 0.885, -0.365), "#5f5a56"),
		P("box", Vector3(0.21, 0.05, 0.4), Vector3(-0.385, 0.885, -0.04), "#5f5a56"),
		P("box", Vector3(0.21, 0.05, 0.4), Vector3(0.385, 0.885, -0.04), "#5f5a56"),
		P("box", Vector3(0.56, 0.02, 0.4), Vector3(0, 0.7, -0.04), "#9aa3ad"),
		P("box", Vector3(0.56, 0.2, 0.015), Vector3(0, 0.8, 0.153), "#b4bcc6"),
		P("box", Vector3(0.56, 0.2, 0.015), Vector3(0, 0.8, -0.233), "#b4bcc6"),
		P("box", Vector3(0.015, 0.2, 0.4), Vector3(-0.273, 0.8, -0.04), "#b4bcc6"),
		P("box", Vector3(0.015, 0.2, 0.4), Vector3(0.273, 0.8, -0.04), "#b4bcc6"),
		P("cyl", Vector3(0.06, 0.008, 0.06), Vector3(0, 0.712, -0.02), "#5a5f66"),
		P("cyl", Vector3(0.07, 0.03, 0.07), Vector3(0, 0.925, -0.33), "#c8ccd4"),
		P("cyl", Vector3(0.03, 0.22, 0.03), Vector3(0, 1.04, -0.33), "#c8ccd4"),
		P("sph", Vector3(0.045, 0.045, 0.045), Vector3(0, 1.15, -0.32), "#c8ccd4"),
		P("cyl", Vector3(0.028, 0.16, 0.028), Vector3(0, 1.15, -0.25), "#c8ccd4", {"rot": Vector3(PI * 0.5, 0, 0)}),
		P("cyl", Vector3(0.018, 0.2, 0.018), Vector3(0, 1.04, -0.17), "#bfe6ff", {"glass": true, "active_only": true}),
		P("box", Vector3(0.04, 0.05, 0.1), Vector3(0.12, 0.97, -0.33), "#c8ccd4"),
		P("box", Vector3(0.98, 0.3, 0.02), Vector3(0, 1.06, -0.415), "#f2f0ea"),
		P("cyl", Vector3(0.06, 0.14, 0.06), Vector3(0.36, 0.98, -0.33), "#3fa0d0", {"top": 0.6}),
	], {"decor": 0.6})

	C._def("tostapane", "Tostapane cromato", 90, "Cucina", Vector2i(1, 1), [
		P("box", Vector3(0.28, 0.2, 0.16), Vector3(0, 0.1, 0), "#c8ccd4"),
		P("box", Vector3(0.3, 0.02, 0.18), Vector3(0, 0.01, 0), "#2b2b30"),
		P("box", Vector3(0.2, 0.01, 0.03), Vector3(0, 0.205, -0.03), "#2b2b30"),
		P("box", Vector3(0.2, 0.01, 0.03), Vector3(0, 0.205, 0.03), "#2b2b30"),
		P("box", Vector3(0.04, 0.03, 0.03), Vector3(0.16, 0.14, 0), "#2b2b30"),
		P("box", Vector3(0.16, 0.12, 0.015), Vector3(0, 0.26, -0.03), "#e0b070", {"active_only": true}),
		P("box", Vector3(0.16, 0.12, 0.015), Vector3(0, 0.26, 0.03), "#e0b070", {"active_only": true}),
	], [
		A("toast", "Fai un toast", 8, {"fame": 0.9}, {"pose": "eat", "prop": "patatine", "food_cost": 1}),
	], front, {"top": true, "decor": 0.2})

	C._def("dispensa", "Dispensa a vetri", 380, "Cucina", Vector2i(1, 1), [
		P("box", Vector3(0.84, 0.08, 0.44), Vector3(0, 0.04, -0.2), "#3e2616"),
		P("box", Vector3(0.82, 1.9, 0.42), Vector3(0, 1.03, -0.2), "#e8e2d4"),
		P("box", Vector3(0.38, 0.8, 0.02), Vector3(-0.2, 1.45, 0.015), "#d8ecf4", {"glass": true}),
		P("box", Vector3(0.38, 0.8, 0.02), Vector3(0.2, 1.45, 0.015), "#d8ecf4", {"glass": true}),
		P("box", Vector3(0.38, 0.8, 0.02), Vector3(-0.2, 0.5, 0.015), "#f2ede2"),
		P("box", Vector3(0.38, 0.8, 0.02), Vector3(0.2, 0.5, 0.015), "#f2ede2"),
		P("box", Vector3(0.86, 0.06, 0.46), Vector3(0, 2.0, -0.2), "#c9b89a"),
		P("cyl", Vector3(0.1, 0.16, 0.1), Vector3(-0.25, 1.2, -0.15), "#e8b83a"),
		P("cyl", Vector3(0.1, 0.2, 0.1), Vector3(-0.08, 1.22, -0.15), "#b8322e"),
		P("cyl", Vector3(0.1, 0.14, 0.1), Vector3(0.12, 1.19, -0.15), "#5aa84a"),
		P("box", Vector3(0.14, 0.2, 0.08), Vector3(0.28, 1.22, -0.15), "#f2efe8"),
		P("cyl", Vector3(0.14, 0.08, 0.14), Vector3(-0.2, 1.62, -0.15), "#f2efe8"),
		P("cyl", Vector3(0.14, 0.08, 0.14), Vector3(0.2, 1.62, -0.15), "#f2efe8"),
		P("box", Vector3(0.78, 0.02, 0.36), Vector3(0, 1.1, -0.2), "#c9b89a"),
		P("box", Vector3(0.78, 0.02, 0.36), Vector3(0, 1.52, -0.2), "#c9b89a"),
	], [
		A("provviste", "Controlla le provviste", 2, {}, {"special": "pantry"}),
	], front, {"decor": 1.0})

	# === BAGNO ========================================================================
	variant("lavabo_mobile", "Lavabo con mobile e specchio", 520, "Bagno", "lavandino", [
		P("box", Vector3(0.8, 0.08, 0.5), Vector3(0, 0.04, -0.2), "#3a3028"),
		P("box", Vector3(0.8, 0.62, 0.5), Vector3(0, 0.39, -0.2), "#f4f0e6"),
		P("box", Vector3(0.8, 0.12, 0.02), Vector3(0, 0.76, 0.04), "#f4f0e6"),
		P("box", Vector3(0.02, 0.12, 0.5), Vector3(-0.39, 0.76, -0.2), "#f4f0e6"),
		P("box", Vector3(0.02, 0.12, 0.5), Vector3(0.39, 0.76, -0.2), "#f4f0e6"),
		P("box", Vector3(0.38, 0.6, 0.02), Vector3(-0.2, 0.42, 0.055), "#e8e2d4"),
		P("box", Vector3(0.38, 0.6, 0.02), Vector3(0.2, 0.42, 0.055), "#e8e2d4"),
		P("box", Vector3(0.02, 0.12, 0.025), Vector3(-0.04, 0.55, 0.075), "#c8ccd4"),
		P("box", Vector3(0.02, 0.12, 0.025), Vector3(0.04, 0.55, 0.075), "#c8ccd4"),
		# piano con il catino incassato, cavo
		P("box", Vector3(0.86, 0.06, 0.13), Vector3(0, 0.85, 0.015), "#ffffff"),
		P("box", Vector3(0.86, 0.06, 0.15), Vector3(0, 0.85, -0.385), "#ffffff"),
		P("box", Vector3(0.23, 0.06, 0.26), Vector3(-0.315, 0.85, -0.18), "#ffffff"),
		P("box", Vector3(0.23, 0.06, 0.26), Vector3(0.315, 0.85, -0.18), "#ffffff"),
		P("tub", Vector3(0.44, 0.14, 0.3), Vector3(0, 0.81, -0.18), "#f6f8fa", {"oval": true, "top": 1.08, "inner": 0.02}),
		P("cyl", Vector3(0.04, 0.008, 0.04), Vector3(0, 0.765, -0.18), "#7a8088"),
		P("cyl", Vector3(0.03, 0.18, 0.03), Vector3(0, 0.96, -0.38), "#c8ccd4"),
		P("cyl", Vector3(0.026, 0.12, 0.026), Vector3(0, 1.04, -0.33), "#c8ccd4", {"rot": Vector3(PI * 0.5, 0, 0)}),
		P("cyl", Vector3(0.018, 0.14, 0.018), Vector3(0, 0.97, -0.27), "#bfe6ff", {"glass": true, "active_only": true}),
		P("box", Vector3(0.7, 0.66, 0.03), Vector3(0, 1.48, -0.43), "#c8ccd4"),
		P("box", Vector3(0.64, 0.6, 0.01), Vector3(0, 1.48, -0.414), "#cfe6ff", {"mirror": true}),
		P("box", Vector3(0.3, 0.06, 0.06), Vector3(0, 1.85, -0.4), "#f4f0e6"),
		P("cyl", Vector3(0.05, 0.12, 0.05), Vector3(0.3, 0.94, -0.35), "#5ab88a"),
	], {"decor": 1.2})

	C._def("bidet", "Bidet", 220, "Bagno", Vector2i(1, 1), [
		P("cyl", Vector3(0.24, 0.3, 0.32), Vector3(0, 0.15, 0.02), "#ffffff", {"oval": true}),
		P("cyl", Vector3(0.38, 0.12, 0.5), Vector3(0, 0.34, 0.04), "#f6f6f2", {"top": 0.92, "oval": true}),
		P("cyl", Vector3(0.28, 0.02, 0.38), Vector3(0, 0.39, 0.05), "#dbe8f0", {"oval": true}),
		P("cyl", Vector3(0.05, 0.03, 0.05), Vector3(0, 0.41, -0.18), "#c8ccd4"),
		P("cyl", Vector3(0.025, 0.07, 0.025), Vector3(0, 0.45, -0.16), "#c8ccd4", {"rot": Vector3(0.6, 0, 0)}),
		P("cyl", Vector3(0.04, 0.04, 0.04), Vector3(-0.09, 0.42, -0.18), "#d84a3a"),
		P("cyl", Vector3(0.04, 0.04, 0.04), Vector3(0.09, 0.42, -0.18), "#3a7ad8"),
	], [
		A("usa", "Usa il bidet", 8, {"igiene": 1.4}, {"use": "on", "pose": "sit", "seat": 0.4, "use_pos": Vector3(0, 0, 0.05), "undress": "gambe"}),
	], front, {"decor": 0.3})

	C._def("portasciugamani", "Portasciugamani riscaldato", 260, "Bagno", Vector2i(1, 1), [
		P("cyl", Vector3(0.03, 1.2, 0.03), Vector3(-0.25, 0.8, -0.38), "#c8ccd4"),
		P("cyl", Vector3(0.03, 1.2, 0.03), Vector3(0.25, 0.8, -0.38), "#c8ccd4"),
	] + range(6).map(func(k): return P("cyl", Vector3(0.022, 0.5, 0.022), Vector3(0, 0.3 + k * 0.19, -0.38), "#d8dce4", {"rot": Vector3(0, 0, PI * 0.5)})) + [
		P("box", Vector3(0.44, 0.5, 0.03), Vector3(0, 1.0, -0.35), "#f2d0a8"),
		P("box", Vector3(0.36, 0.3, 0.03), Vector3(0.02, 0.55, -0.35), "#9fc8de"),
	], [
		A("asciugati", "Asciugati con l'asciugamano caldo", 5, {"comfort": 0.8, "igiene": 0.4}, {"pose": "use"}),
	], front, {"decor": 0.8})

	C._def("cesto_biancheria", "Cesto della biancheria", 70, "Bagno", Vector2i(1, 1), [
		P("cyl", Vector3(0.44, 0.6, 0.44), Vector3(0, 0.3, 0), "#c9a46a", {"top": 1.12}),
		P("ring", Vector3(0.5, 0.04, 0.5), Vector3(0, 0.6, 0), "#a8824a", {"inner": 0.86}),
		P("ring", Vector3(0.46, 0.04, 0.46), Vector3(0, 0.3, 0), "#a8824a", {"inner": 0.88}),
		P("sph", Vector3(0.3, 0.14, 0.3), Vector3(0, 0.6, 0.02), "#3f7fd9"),
		P("box", Vector3(0.2, 0.04, 0.2), Vector3(0.12, 0.66, -0.06), "#e8e2d0", {"rot": Vector3(0.2, 0.4, 0)}),
	], [], around, {"decor": 0.2})

	# === ELETTRONICA ===================================================================
	variant("tv_lcd", "Televisore a schermo piatto 42\"", 1400, "Elettronica", "tv", [
		P("box", Vector3(1.2, 0.42, 0.42), Vector3(0, 0.21, -0.04), "#2b2b30"),
		P("box", Vector3(0.56, 0.3, 0.02), Vector3(-0.29, 0.22, 0.175), "#3a3a40"),
		P("box", Vector3(0.56, 0.3, 0.02), Vector3(0.29, 0.22, 0.175), "#3a3a40"),
		P("box", Vector3(0.3, 0.04, 0.2), Vector3(0, 0.44, -0.05), "#1a1a1e"),
		P("box", Vector3(0.06, 0.14, 0.04), Vector3(0, 0.52, -0.08), "#1a1a1e"),
		P("box", Vector3(1.1, 0.64, 0.05), Vector3(0, 0.92, -0.08), "#111114"),
		P("box", Vector3(1.04, 0.58, 0.01), Vector3(0, 0.92, -0.05), "#2f3a48", {"screen": true}),
		P("box", Vector3(0.04, 0.01, 0.01), Vector3(0.48, 0.615, -0.05), "#e84a3a", {"glow": true}),
		P("box", Vector3(0.12, 0.3, 0.12), Vector3(-0.5, 0.57, -0.05), "#2b2b30"),
		P("box", Vector3(0.12, 0.3, 0.12), Vector3(0.5, 0.57, -0.05), "#2b2b30"),
		P("cyl", Vector3(0.08, 0.01, 0.08), Vector3(-0.5, 0.6, 0.011), "#55555c", {"rot": Vector3(PI * 0.5, 0, 0)}),
		P("cyl", Vector3(0.08, 0.01, 0.08), Vector3(0.5, 0.6, 0.011), "#55555c", {"rot": Vector3(PI * 0.5, 0, 0)}),
	], {"decor": 1.5})

	C._def("arcade", "Cabinato da sala giochi", 900, "Elettronica", Vector2i(1, 1), [
		P("box", Vector3(0.7, 1.0, 0.66), Vector3(0, 0.5, -0.12), "#3a2a6a"),
		P("box", Vector3(0.7, 0.8, 0.4), Vector3(0, 1.4, -0.25), "#3a2a6a"),
		P("box", Vector3(0.7, 0.12, 0.34), Vector3(0, 1.0, 0.06), "#2b2b30", {"rot": Vector3(0.3, 0, 0)}),
		P("box", Vector3(0.52, 0.42, 0.02), Vector3(0, 1.38, -0.04), "#2f3a48", {"screen": true, "rot": Vector3(-0.15, 0, 0)}),
		P("box", Vector3(0.7, 0.16, 0.44), Vector3(0, 1.88, -0.23), "#e84a5f", {"glow": true}),
		P("cyl", Vector3(0.03, 0.08, 0.03), Vector3(-0.15, 1.08, 0.1), "#2b2b30"),
		P("sph", Vector3(0.06, 0.06, 0.06), Vector3(-0.15, 1.13, 0.1), "#e84a3a"),
		P("cyl", Vector3(0.05, 0.03, 0.05), Vector3(0.05, 1.05, 0.08), "#f4c542"),
		P("cyl", Vector3(0.05, 0.03, 0.05), Vector3(0.14, 1.05, 0.08), "#3fa7d6"),
		P("cyl", Vector3(0.05, 0.03, 0.05), Vector3(0.23, 1.05, 0.08), "#5fe07a"),
		P("box", Vector3(0.1, 0.06, 0.02), Vector3(0, 0.55, 0.215), "#c9a441"),
		P("box", Vector3(0.02, 1.8, 0.62), Vector3(-0.36, 0.9, -0.15), "#5a3aa0"),
		P("box", Vector3(0.02, 1.8, 0.62), Vector3(0.36, 0.9, -0.15), "#5a3aa0"),
	], [
		A("gioca_arcade", "Gioca al cabinato", 45, {"divertimento": 1.1}, {"pose": "use", "continuous": true, "skill": "logica", "skill_rate": 0.006, "voice": "chat", "voice_rate": 0.15}),
	], front, {"decor": 1.2})

	C._def("radio", "Radio d'epoca", 140, "Elettronica", Vector2i(1, 1), [
		P("box", Vector3(0.42, 0.26, 0.2), Vector3(0, 0.13, 0), "#7a4f2c"),
		P("cyl", Vector3(0.42, 0.2, 0.18), Vector3(0, 0.26, 0), "#7a4f2c", {"rot": Vector3(PI * 0.5, 0, 0), "oval": true}),
		P("box", Vector3(0.26, 0.16, 0.01), Vector3(-0.04, 0.18, 0.102), "#c9b89a"),
		P("box", Vector3(0.22, 0.003, 0.012), Vector3(-0.04, 0.22, 0.108), "#5a3a22"),
		P("box", Vector3(0.22, 0.003, 0.012), Vector3(-0.04, 0.18, 0.108), "#5a3a22"),
		P("box", Vector3(0.22, 0.003, 0.012), Vector3(-0.04, 0.14, 0.108), "#5a3a22"),
		P("cyl", Vector3(0.05, 0.02, 0.05), Vector3(0.15, 0.2, 0.11), "#c9a441", {"rot": Vector3(PI * 0.5, 0, 0)}),
		P("cyl", Vector3(0.05, 0.02, 0.05), Vector3(0.15, 0.11, 0.11), "#c9a441", {"rot": Vector3(PI * 0.5, 0, 0)}),
		P("box", Vector3(0.08, 0.02, 0.01), Vector3(-0.04, 0.3, 0.102), "#ffcf72", {"glow": true}),
	], [
		A("radio", "Ascolta la radio", 60, {"divertimento": 0.45, "comfort": 0.15}, {"pose": "stand", "continuous": true, "radio": true}),
	], front, {"top": true, "decor": 0.6})

	C._def("ventilatore", "Ventilatore a colonna", 110, "Elettronica", Vector2i(1, 1), [
		P("cyl", Vector3(0.36, 0.04, 0.36), Vector3(0, 0.02, 0), "#f4f0e6"),
		P("cyl", Vector3(0.04, 1.1, 0.04), Vector3(0, 0.57, 0), "#d8d2c0"),
		P("box", Vector3(0.12, 0.14, 0.18), Vector3(0, 1.14, -0.04), "#f4f0e6"),
		P("ring", Vector3(0.46, 0.06, 0.46), Vector3(0, 1.22, 0.08), "#c8ccd4", {"rot": Vector3(PI * 0.5, 0, 0), "inner": 0.92}),
		P("cyl", Vector3(0.1, 0.05, 0.1), Vector3(0, 1.22, 0.08), "#3fa7d6", {"rot": Vector3(PI * 0.5, 0, 0)}),
		P("box", Vector3(0.4, 0.004, 0.004), Vector3(0, 1.22, 0.1), "#c8ccd4"),
		P("box", Vector3(0.004, 0.4, 0.004), Vector3(0, 1.22, 0.1), "#c8ccd4"),
		P("box", Vector3(0.36, 0.08, 0.01), Vector3(0, 1.22, 0.07), "#9fd0f0", {"rot": Vector3(0, 0, 0.6)}),
		P("box", Vector3(0.36, 0.08, 0.01), Vector3(0, 1.22, 0.07), "#9fd0f0", {"rot": Vector3(0, 0, -0.45)}),
	], [
		A("rinfrescati", "Rinfrescati davanti al ventilatore", 15, {"comfort": 1.0}, {"pose": "stand"}),
	], front, {"decor": 0.2})

	# === HOBBY ========================================================================
	C._def("tapis_roulant", "Tapis roulant", 950, "Hobby", Vector2i(1, 2), [
		P("box", Vector3(0.8, 0.18, 1.8), Vector3(0, 0.09, 0.05), "#2b2b30"),
		P("box", Vector3(0.56, 0.02, 1.6), Vector3(0, 0.19, 0.08), "#1a1a1e"),
		P("cyl", Vector3(0.1, 0.6, 0.1), Vector3(0, 0.18, -0.75), "#55555c", {"rot": Vector3(0, 0, PI * 0.5)}),
		P("box", Vector3(0.06, 1.1, 0.08), Vector3(-0.36, 0.7, -0.78), "#8d98a3", {"rot": Vector3(-0.15, 0, 0)}),
		P("box", Vector3(0.06, 1.1, 0.08), Vector3(0.36, 0.7, -0.78), "#8d98a3", {"rot": Vector3(-0.15, 0, 0)}),
		P("box", Vector3(0.78, 0.22, 0.24), Vector3(0, 1.28, -0.86), "#3a3a40", {"rot": Vector3(-0.5, 0, 0)}),
		P("box", Vector3(0.4, 0.12, 0.01), Vector3(0, 1.3, -0.79), "#2f3a48", {"screen": true, "rot": Vector3(-0.5, 0, 0)}),
		P("box", Vector3(0.04, 0.04, 0.5), Vector3(-0.38, 1.05, -0.55), "#c8ccd4"),
		P("box", Vector3(0.04, 0.04, 0.5), Vector3(0.38, 1.05, -0.55), "#c8ccd4"),
	], [
		A("corri", "Corri sul tapis roulant", 60, {"divertimento": 0.1, "igiene": -0.3, "energia": -0.25, "fame": -0.12}, {"use": "on", "pose": "walk", "use_pos": Vector3(0, 0, 0.15), "use_yaw": PI, "skill": "fisico", "skill_rate": 0.024}),
	], [Vector2(1, 0.5), Vector2(-1, 0.5), Vector2(0, 1.5)], {"decor": 0.3})

	C._def("sacco_boxe", "Sacco da boxe", 280, "Hobby", Vector2i(1, 1), [
		P("cyl", Vector3(0.5, 0.06, 0.5), Vector3(0, 0.03, -0.25), "#2b2b30"),
		P("box", Vector3(0.06, 2.1, 0.06), Vector3(0, 1.05, -0.4), "#55555c"),
		P("box", Vector3(0.06, 0.06, 0.5), Vector3(0, 2.1, -0.18), "#55555c"),
		P("cyl", Vector3(0.012, 0.3, 0.012), Vector3(0, 1.93, 0.04), "#c8ccd4"),
		P("cyl", Vector3(0.38, 0.95, 0.38), Vector3(0, 1.25, 0.04), "#b8322e"),
		P("cyl", Vector3(0.39, 0.05, 0.39), Vector3(0, 1.7, 0.04), "#2b2b30"),
		P("cyl", Vector3(0.39, 0.05, 0.39), Vector3(0, 0.8, 0.04), "#2b2b30"),
		P("sph", Vector3(0.38, 0.14, 0.38), Vector3(0, 0.77, 0.04), "#b8322e"),
	], [
		A("boxe", "Allenati al sacco", 40, {"divertimento": 0.3, "igiene": -0.25, "energia": -0.2}, {"pose": "use", "skill": "fisico", "skill_rate": 0.02}),
	], front, {"decor": 0.2})

	C._def("microscopio", "Banco col microscopio", 600, "Hobby", Vector2i(1, 1), [
		P("box", Vector3(0.9, 0.04, 0.6), Vector3(0, 0.76, -0.15), "#e8e2d4"),
	] + legs4(0.8, 0.5, 0.74, "#8d98a3", 0.04) + [
		P("box", Vector3(0.18, 0.03, 0.22), Vector3(0, 0.795, -0.15), "#2b2b30"),
		P("box", Vector3(0.05, 0.3, 0.05), Vector3(0, 0.95, -0.22), "#2b2b30", {"rot": Vector3(-0.2, 0, 0)}),
		P("cyl", Vector3(0.05, 0.22, 0.05), Vector3(0, 1.07, -0.12), "#e8e8ec", {"rot": Vector3(0.6, 0, 0)}),
		P("cyl", Vector3(0.04, 0.06, 0.04), Vector3(0, 1.17, -0.06), "#2b2b30", {"rot": Vector3(0.6, 0, 0)}),
		P("box", Vector3(0.12, 0.012, 0.08), Vector3(0, 0.87, -0.12), "#c8ccd4"),
		P("cyl", Vector3(0.03, 0.1, 0.03), Vector3(0.3, 0.83, -0.25), "#bfe6ff", {"glass": true}),
		P("cyl", Vector3(0.03, 0.1, 0.03), Vector3(0.34, 0.83, -0.25), "#9fe8a0", {"glass": true}),
		P("box", Vector3(0.12, 0.02, 0.06), Vector3(0.32, 0.79, -0.25), "#8a5a32"),
		P("box", Vector3(0.2, 0.01, 0.26), Vector3(-0.28, 0.785, -0.12), "#f4f0e6"),
	], [
		A("studia_micro", "Osserva al microscopio", 45, {"divertimento": 0.3}, {"pose": "use", "skill": "logica", "skill_rate": 0.024}),
	], front, {"decor": 0.6})

	C._def("macchina_cucire", "Macchina da cucire", 320, "Hobby", Vector2i(1, 1), [
		P("box", Vector3(0.8, 0.04, 0.5), Vector3(0, 0.74, -0.2), "#7a4f2c"),
		P("box", Vector3(0.7, 0.6, 0.04), Vector3(0, 0.36, -0.42), "#2b2b30"),
		P("box", Vector3(0.04, 0.72, 0.4), Vector3(-0.36, 0.36, -0.2), "#2b2b30"),
		P("box", Vector3(0.04, 0.72, 0.4), Vector3(0.36, 0.36, -0.2), "#2b2b30"),
		P("ring", Vector3(0.3, 0.03, 0.3), Vector3(0.36, 0.3, -0.2), "#2b2b30", {"rot": Vector3(0, 0, PI * 0.5), "inner": 0.85}),
		P("box", Vector3(0.36, 0.04, 0.2), Vector3(0, 0.03, -0.12), "#2b2b30", {"rot": Vector3(0.2, 0, 0)}),
		P("box", Vector3(0.44, 0.1, 0.16), Vector3(0, 0.81, -0.22), "#1e1e22"),
		P("box", Vector3(0.1, 0.24, 0.14), Vector3(0.17, 0.96, -0.22), "#1e1e22"),
		P("box", Vector3(0.34, 0.08, 0.12), Vector3(0.02, 1.06, -0.22), "#1e1e22"),
		P("box", Vector3(0.05, 0.12, 0.05), Vector3(-0.14, 0.96, -0.22), "#1e1e22"),
		P("box", Vector3(0.3, 0.012, 0.02), Vector3(0.02, 1.06, -0.15), "#c9a441"),
		P("cyl", Vector3(0.09, 0.03, 0.09), Vector3(0.22, 1.02, -0.22), "#c8ccd4", {"rot": Vector3(0, 0, PI * 0.5)}),
		P("cyl", Vector3(0.03, 0.05, 0.03), Vector3(0.05, 1.13, -0.22), "#e84a5f"),
		P("box", Vector3(0.3, 0.01, 0.24), Vector3(-0.2, 0.765, -0.08), "#3f7fd9"),
	], [
		A("cuci", "Cuci un vestito", 60, {"divertimento": 0.35}, {"pose": "use", "skill": "creativita", "skill_rate": 0.02}),
	], front, {"decor": 0.6})

	# === GIARDINO =====================================================================
	C._def("fontana_giardino", "Fontana a tre vasche", 750, "Decorazioni", Vector2i(1, 1), [
		P("cyl", Vector3(0.96, 0.3, 0.96), Vector3(0, 0.15, 0), "#c9c3b4", {"top": 1.0}),
		P("cyl", Vector3(0.84, 0.04, 0.84), Vector3(0, 0.28, 0), "#5fb0d8", {"glass": true}),
		P("cyl", Vector3(0.12, 0.6, 0.12), Vector3(0, 0.6, 0), "#c9c3b4"),
		P("cyl", Vector3(0.56, 0.1, 0.56), Vector3(0, 0.9, 0), "#c9c3b4", {"top": 1.3}),
		P("cyl", Vector3(0.6, 0.03, 0.6), Vector3(0, 0.95, 0), "#5fb0d8", {"glass": true}),
		P("cyl", Vector3(0.08, 0.36, 0.08), Vector3(0, 1.12, 0), "#c9c3b4"),
		P("cyl", Vector3(0.3, 0.08, 0.3), Vector3(0, 1.3, 0), "#c9c3b4", {"top": 1.4}),
		P("sph", Vector3(0.12, 0.12, 0.12), Vector3(0, 1.4, 0), "#c9c3b4"),
		P("cyl", Vector3(0.02, 0.3, 0.02), Vector3(0, 1.5, 0), "#bfe6ff", {"glass": true}),
		P("sph", Vector3(0.05, 0.04, 0.05), Vector3(0.3, 0.32, 0.2), "#e8962a"),
		P("sph", Vector3(0.05, 0.04, 0.05), Vector3(-0.25, 0.32, -0.15), "#e84a3a"),
	], [
		A("fontana", "Ascolta lo scroscio della fontana", 20, {"comfort": 0.6, "divertimento": 0.2}, {"pose": "stand"}),
	], around, {"decor": 3.0})

	# chi fa da appoggio per lampade, computer e soprammobili
	for id in ["tavolino_salotto", "consolle", "cassettiera"]:
		C.DEFS[id]["host"] = "low"
