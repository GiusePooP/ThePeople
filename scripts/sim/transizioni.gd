class_name Transizioni
extends RefCounted
## Le scenette prima e dopo le azioni: entrare e uscire dalla doccia, aprire il
## frigo, accendere la TV col telecomando, mettersi a letto e alzarsi.
## enter() e exit() restituiscono i passi di una Sequenza (vuoto = niente scena).

const WALK := 1.25        # metri al secondo nelle scenette (passi brevi)


static func enter(s: Sim, a: SimAction, seat: int) -> Array:
	if a.kind != "use" or not is_instance_valid(a.furniture):
		return []
	var f: Furniture = a.furniture
	var id: String = a.adef.get("id", "")
	if f.def_id == "doccia" and id == "doccia":
		return _shower_in(s, f, a)
	if f.def_id == "frigorifero" and f.has_part("sportello"):
		return _fridge_in(s, f, id)
	if id == "tv_seduto" and is_instance_valid(a.extra):
		return _tv_seated_in(s, a, seat)
	if f.kind() == "tv" and id in ["guarda", "canale_notturno"]:
		return _tv_button(s, f, true)
	if f.def_id.begins_with("letto") and id == "rifai":
		return _make_bed(s, f, a, seat)
	if f.def_id.begins_with("letto") and a.pose == "lie":
		return _bed_in(s, f, a, seat)
	if f.def_id == "wc" and id == "usa":
		return _wc_in(s, f, a)
	if f.def_id == "wc" and id in ["pulisci_sanitario", "stura"]:
		return _wc_lid(s, f, a, true)
	if f.kind() == "lavandino" and id == "lava":
		return _sink(s, f, true)
	if f.def_id == "vasca" and id == "bagno":
		return _tub_in(s, f, a)
	if f.def_id == "telefono" and a.pose == "phone":
		return _phone_in(s, f)
	if f.def_id == "libreria" and a.adef.get("book", false) and not a.has_meta("book_in_hand"):
		return _shelf(s, f, str(a.adef.get("prop", "libro")), true)
	if id == "rimetti_libro":
		return _shelf(s, f, "", false)
	if f.def.get("needs_chair", false) and a.has_meta("chair"):
		return _pc_in(s, f, a)
	if _seat_kind(f) != "" and a.adef.get("use", "") == "on" and a.pose != "lie":
		return _seat_in(s, f, a, seat)
	if f.kind() == "divano" and a.pose == "lie":
		return _nap_in(s, f, a)
	return _misc_in(s, f, a, seat)


static func exit(s: Sim, a: SimAction) -> Array:
	if a.kind != "use" or not is_instance_valid(a.furniture):
		return []
	var f: Furniture = a.furniture
	var id: String = a.adef.get("id", "")
	if f.def.get("needs_chair", false) and a.has_meta("chair") and a.has_meta("seat_geo"):
		var ch: Furniture = a.get_meta("chair")
		if not is_instance_valid(ch):
			return []
		if not s.queue.is_empty() and (s.queue[0] as SimAction).furniture == f:
			return []
		return _pc_power(s, f, false) + _seat_out(s, ch, a)
	if f.def_id == "doccia" and id == "doccia":
		return _shower_out(s, f)
	if f.def_id == "frigorifero" and f.has_part("sportello") and f.part_open("sportello") > 0.5:
		return _fridge_out(s, f)
	if id == "tv_seduto" and is_instance_valid(a.extra):
		return _tv_seated_out(s, a)
	if f.kind() == "tv" and id in ["guarda", "canale_notturno"]:
		return _tv_button(s, f, false)
	if f.def_id.begins_with("letto") and a.pose == "lie" and a.has_meta("bed"):
		return _bed_out(s, f, a)
	if f.def_id == "wc" and id == "usa":
		return _wc_out(s, f, a)
	if f.def_id == "wc" and id in ["pulisci_sanitario", "stura"] and a.has_meta("wc_lid"):
		return _wc_lid(s, f, a, false)
	if f.kind() == "lavandino" and id == "lava":
		return _sink(s, f, false)
	if f.def_id == "vasca" and id == "bagno" and a.has_meta("tub"):
		return _tub_out(s, f, a)
	if f.def_id == "telefono" and a.pose == "phone":
		return _phone_out(s, f)
	if _seat_kind(f) != "" and a.adef.get("use", "") == "on" and a.pose != "lie" and a.has_meta("seat_geo"):
		# se la prossima azione è sulla stessa seduta, resta seduto
		if not s.queue.is_empty() and (s.queue[0] as SimAction).furniture == f and (s.queue[0] as SimAction).adef.get("use", "") == "on":
			return []
		return _seat_out(s, f, a)
	if f.kind() == "divano" and a.pose == "lie" and a.has_meta("nap"):
		return _nap_out(s, f, a)
	return _misc_out(s, f, a)


# --- aiuti ---------------------------------------------------------------------

## Passo a piedi dal punto in cui si trova (from) a to: la durata segue la strada.
static func _walk(from: Vector3, to: Vector3, yaw: float) -> Dictionary:
	var d := Vector2(to.x - from.x, to.z - from.z).length()
	return {"pose": "walk", "pos": to, "yaw": yaw, "dur": clampf(d / WALK, 0.25, 2.0), "blend": 0.25}


static func _yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)


static func _yaw_of(f: Furniture, extra: float = 0.0) -> float:
	return f.rotation.y + extra


## Dove va a stare il Sim per un'azione "sopra" il mobile (stessa regola di Sim._arrive).
static func placement(f: Furniture, a: SimAction, seat: int) -> Vector3:
	var up: Vector3 = a.adef.get("use_pos", Vector3.ZERO)
	if f.seat_count() > 0 and not a.adef.get("whole", false) and seat >= 0:
		up = f.seat_pos(seat)
	return f.world_point(up)


static func _cell_center(s: Sim) -> Vector3:
	var c := Lot.cell_center(s._stand_cell)
	return Vector3(c.x, s.position.y, c.z)


# --- doccia --------------------------------------------------------------------

static func _shower_in(s: Sim, f: Furniture, a: SimAction) -> Array:
	var front := f.world_point(Vector3(0.12, 0.0, 0.9))
	var inside := f.world_point(a.adef.get("use_pos", Vector3.ZERO))
	var y_in := _yaw_of(f, PI)
	var y_out := _yaw_of(f, float(a.adef.get("use_yaw", 0.0)))
	var handle := func(): return f.part_point("porta", Vector3(0.82, -0.05, 0.05))
	var mid := func(): return f.part_point("porta", Vector3(0.5, -0.05, 0.0))
	# si spoglia fuori, davanti alla doccia, poi entra
	return [_walk(s.position, front, y_in)] + change_clothes(s, str(a.adef.get("undress", "nudo"))) + [
		{"pose": "reach", "reach": {"side": 1, "at": handle}, "part": [f, "porta", 0.0, 1.0], "dur": 1.0, "blend": 0.35},
		_walk(front, inside, y_in).merged({"dur": 0.9}, true),
		{"pose": "stand", "yaw": y_out, "dur": 0.55},
		{"pose": "reach", "reach": {"side": 1, "at": mid}, "part": [f, "porta", 1.0, 0.0], "dur": 0.95, "blend": 0.3},
		{"pose": "stand", "dur": 0.2},
	]


static func _shower_out(s: Sim, f: Furniture) -> Array:
	var front := f.world_point(Vector3(0.12, 0.0, 0.9))
	var y_in := _yaw_of(f, PI)
	var y_out := _yaw_of(f)
	var handle := func(): return f.part_point("porta", Vector3(0.82, -0.05, 0.05))
	var mid := func(): return f.part_point("porta", Vector3(0.5, -0.05, 0.0))
	var back := _cell_center(s)
	return [
		{"pose": "reach", "reach": {"side": 1, "at": mid}, "part": [f, "porta", 0.0, 1.0], "dur": 1.0, "blend": 0.35},
		_walk(s.position, front, y_out).merged({"dur": 0.9}, true),
		{"pose": "stand", "yaw": y_in, "dur": 0.55},
		{"pose": "reach", "reach": {"side": 1, "at": handle}, "part": [f, "porta", 1.0, 0.0], "dur": 0.95, "blend": 0.3},
		{"pose": "dry", "dur": 0.9, "blend": 0.3}] + change_clothes(s, s.base_outfit) + [
		_walk(front, back, _yaw_to(front, back) if front.distance_to(back) > 0.05 else y_in),
	]


# --- frigo ---------------------------------------------------------------------

static func _fridge_in(s: Sim, f: Furniture, id: String) -> Array:
	var spot := f.world_point(Vector3(0.3, 0.0, 0.8))
	var y_in := _yaw_of(f, PI)
	var handle := func(): return f.part_point("sportello", Vector3(0.71, 0.28, 0.06))
	var inside := func(): return f.global_transform * Vector3(-0.05, 1.0, 0.0)
	var st: Array = [
		_walk(s.position, spot, y_in),
		{"pose": "reach", "reach": {"side": 1, "at": handle}, "part": [f, "sportello", 0.0, 1.0], "dur": 0.9, "blend": 0.3},
	]
	if id == "spuntino" or id == "colazione":
		st.append({"pose": "reach", "reach": {"side": 0, "at": inside}, "dur": 0.9, "blend": 0.3, "prop_end": "patatine" if id == "spuntino" else "ciotola"})
		st.append({"pose": "reach", "reach": {"side": 1, "at": handle}, "part": [f, "sportello", 1.0, 0.0], "dur": 0.85, "blend": 0.3})
	else:
		st.append({"pose": "reach", "reach": {"side": 2, "at": inside}, "dur": 0.7, "blend": 0.3})
	return st


static func _fridge_out(_s: Sim, f: Furniture) -> Array:
	var handle := func(): return f.part_point("sportello", Vector3(0.71, 0.28, 0.06))
	return [
		{"pose": "reach", "reach": {"side": 1, "at": handle}, "part": [f, "sportello", 1.0, 0.0], "dur": 0.85, "blend": 0.3},
		{"pose": "stand", "dur": 0.2},
	]


# --- TV ------------------------------------------------------------------------

static func _tv_point(tv: Furniture) -> Vector3:
	return tv.global_position + Vector3(0, 0.75, 0)


static func _tv_seated_in(s: Sim, a: SimAction, seat: int) -> Array:
	var f: Furniture = a.furniture
	var tv: Furniture = a.extra
	var pos := placement(f, a, seat)
	var yaw := _yaw_of(f, float(a.adef.get("use_yaw", 0.0)))
	var sh := float(a.adef.get("seat", 0.47))
	var st: Array = _seat_in(s, f, a, seat) if _seat_kind(f) != "" else [{"pose": "sit", "seat": sh, "pos": pos, "yaw": yaw, "dur": 0.9, "blend": 0.9}]
	# se la sedia guarda da un'altra parte, il Sim si gira sulla seduta verso la TV:
	# sulla sedia anche di traverso (le gambe escono di lato, mai nello schienale),
	# su divano e poltrona solo un poco
	var want := atan2(_tv_point(tv).x - pos.x, _tv_point(tv).z - pos.z)
	var delta := angle_difference(yaw, want)
	var limit := deg_to_rad(80.0) if _seat_kind(f) == "chair" else deg_to_rad(30.0)
	var turn := clampf(delta, -limit, limit)
	if absf(turn) > deg_to_rad(12.0):
		yaw += turn
		a.set_meta("tv_yaw", yaw)
		st.append({"pose": "sit", "seat": sh, "pos": pos, "yaw": yaw, "dur": 0.6, "blend": 0.5})
	var aim := func(): return _aim_within(s, _tv_point(tv))
	st.append({"dur": 0.01, "call": func(): s.body.look_point = _tv_point(tv)})
	return st + [
		{"pose": "remote", "seat": sh, "reach": {"at": aim}, "prop": "telecomando", "dur": 0.8, "blend": 0.45},
		{"dur": 0.45, "call": func(): tv.set_active(true)},
		{"pose": "sit_tv", "seat": sh, "dur": 0.5, "blend": 0.45, "prop_end": ""},
	]


## Il punto verso cui allungare il braccio, ma mai dietro le spalle: se la TV è
## troppo di lato, il telecomando punta più avanti possibile da quella parte.
static func _aim_within(s: Sim, target: Vector3) -> Vector3:
	var from := s.global_position + Vector3(0, 1.1, 0)
	var d := target - from
	var face := s.rotation.y
	var ang := atan2(d.x, d.z)
	var lim := deg_to_rad(60.0)
	var da := clampf(angle_difference(face, ang), -lim, lim)
	var a2 := face + da
	var flat := Vector2(d.x, d.z).length()
	return from + Vector3(sin(a2) * flat, d.y, cos(a2) * flat).normalized() * 0.9


static func _tv_seated_out(s: Sim, a: SimAction) -> Array:
	var tv: Furniture = a.extra
	var sh := float(a.adef.get("seat", 0.47))
	var aim := func(): return _aim_within(s, _tv_point(tv))
	var off := func():
		var others := Game.sims.filter(func(o): return o != s and o.current and o.current.extra == tv)
		if others.is_empty() and tv.user == null:
			tv.set_active(false)
	var st: Array = [
		{"pose": "remote", "seat": sh, "reach": {"at": aim}, "prop": "telecomando", "dur": 0.8, "blend": 0.45},
		{"dur": 0.45, "call": off},
		{"pose": "sit", "seat": sh, "dur": 0.45, "blend": 0.4, "prop_end": "", "call": func(): s.body.look_point = null},
	]
	var f: Furniture = a.furniture
	if a.has_meta("seat_geo") and not (not s.queue.is_empty() and (s.queue[0] as SimAction).furniture == f):
		st.append_array(_seat_out(s, f, a))
	return st


## In piedi davanti alla TV: preme il tasto sul televisore.
static func _tv_button(_s: Sim, tv: Furniture, on: bool) -> Array:
	var btn := func(): return tv.global_transform * Vector3(0.24, 0.55, 0.2)
	var sw := func():
		if on:
			tv.set_active(true)
		else:
			tv.set_active(false)
	return [
		{"pose": "reach", "reach": {"side": 1, "at": btn}, "dur": 0.7, "blend": 0.35},
		{"dur": 0.25, "call": sw},
		{"pose": "stand", "dur": 0.3},
	]


# --- letto ---------------------------------------------------------------------

## Geometria del letto per chi ci va a dormire: dove sdraiarsi, il bordo dove
## sedersi, il punto in piedi accanto, da che lato si sta.
static func _bed_geo(s: Sim, f: Furniture, a: SimAction, seat: int) -> Dictionary:
	var up: Vector3 = a.adef.get("use_pos", Vector3.ZERO)
	if f.seat_count() > 0 and not a.adef.get("whole", false) and seat >= 0:
		up = f.seat_pos(seat)
	var hw: float = float(f.def.size.x) * 0.5
	var lx := f.to_local(s.global_position).x
	var side := 1.0 if lx >= up.x else -1.0
	var edge := Vector3(side * (hw - 0.17), 0.0, up.z)
	var stand := Vector3(side * (hw + 0.32), 0.0, up.z)
	var outv := f.rotate_local(Vector2(side, 0.0))
	var y_out := atan2(outv.x, outv.y)
	var lie_h := float(a.adef.get("lie_h", 0.5))
	return {"lie": f.world_point(up), "lie_x": up.x, "lie_yaw": _yaw_of(f, float(a.adef.get("use_yaw", 0.0))),
		"edge": f.world_point(edge), "stand": f.world_point(stand), "y_out": y_out, "y_in": y_out + PI,
		"seat": lie_h + 0.06, "lie_h": lie_h, "side": side}


static func _blanket_mine(f: Furniture, s: Sim) -> bool:
	return f.has_blanket() and f.occupants().filter(func(o): return o != s).is_empty()


static func _bed_in(s: Sim, f: Furniture, a: SimAction, seat: int) -> Array:
	var g := _bed_geo(s, f, a, seat)
	a.set_meta("bed", g)
	var cover := _blanket_mine(f, s)
	var corner := func(): return f.blanket_point(Vector3(float(g.side) * 0.3, 0.06, -0.6))
	var fold := func(): return f.blanket_point(Vector3(0.0, 0.08, -0.7))
	var st: Array = [_walk(s.position, g.stand, g.y_in)]
	if a.adef.has("undress"):
		st += change_clothes(s, str(a.adef.undress))     # prima di coricarsi si mette il pigiama
		st.append({"pose": "stand", "yaw": g.y_in, "dur": 0.3})
	if cover:
		st.append({"pose": "reach", "reach": {"side": 1, "at": corner}, "blanket": [f, f.blanket_fold(), 1.0], "dur": 1.1, "blend": 0.35})
	st.append({"pose": "stand", "yaw": g.y_out, "dur": 0.55})
	st.append({"pose": "sit", "seat": g.seat, "pos": g.edge, "dur": 0.9, "blend": 0.9})
	st.append({"pose": "bed_sit", "lie": g.lie_h, "pos": g.lie, "yaw": g.lie_yaw, "dur": 1.15, "blend": 1.15})
	if cover:
		st.append({"pose": "reach", "reach": {"side": 2, "at": fold, "base": "bed_sit"}, "dur": 0.55, "blend": 0.4})
		st.append({"pose": "lie", "lie": g.lie_h, "blanket": [f, 1.0, 0.0], "dur": 1.15, "blend": 1.15,
			"call": func(): f.set_covered(true, float(g.lie_x))})
	else:
		st.append({"pose": "lie", "lie": g.lie_h, "dur": 1.15, "blend": 1.15})
	return st


static func _bed_out(s: Sim, f: Furniture, a: SimAction) -> Array:
	var g: Dictionary = a.get_meta("bed")
	var cover := _blanket_mine(f, s)
	var corner := func(): return f.blanket_point(Vector3(float(g.side) * 0.3, 0.06, -0.6))
	var back := _cell_center(s)
	var st: Array = []
	if cover:
		a.set_meta("uncovered", true)
		st.append({"pose": "lie", "blanket": [f, 0.0, 1.0], "dur": 0.9, "call_end": func(): f.set_covered(false, float(g.lie_x))})
	# si alza e basta: il letto resta disfatto ("Rifai il letto" è un'azione a sé)
	st.append({"pose": "bed_sit", "lie": g.lie_h, "dur": 0.85, "blend": 0.85})
	st.append({"pose": "sit", "seat": g.seat, "pos": g.edge, "yaw": g.y_out, "dur": 0.85, "blend": 0.85})
	st.append({"pose": "stand", "pos": g.stand, "dur": 0.7, "blend": 0.7})
	st.append({"pose": "stretch", "dur": 1.0, "blend": 0.35})
	if s.outfit != s.base_outfit:
		st += change_clothes(s, s.base_outfit)          # si toglie il pigiama e si riveste
	st.append(_walk(g.stand, back, _yaw_to(g.stand, back) if g.stand.distance_to(back) > 0.05 else g.y_out))
	return st


## Rifare il letto: si va al bordo, si prende la coperta e la si stende.
static func _make_bed(s: Sim, f: Furniture, a: SimAction, seat: int) -> Array:
	var g := _bed_geo(s, f, a, seat)
	var corner := func(): return f.blanket_point(Vector3(float(g.side) * 0.3, 0.06, -0.6))
	var mid := func(): return f.blanket_point(Vector3(0.0, 0.08, 0.1))
	return [
		_walk(s.position, g.stand, g.y_in),
		{"pose": "reach", "reach": {"side": 1, "at": corner}, "blanket": [f, f.blanket_fold(), 0.0], "dur": 1.1, "blend": 0.35},
		{"pose": "reach", "reach": {"side": 2, "at": mid}, "dur": 0.7, "blend": 0.3},
		{"pose": "stand", "dur": 0.3, "blend": 0.3},
	]


# --- sedute: sedie (si scostano), divani e poltrone ---------------------------------

static func _seat_kind(f: Furniture) -> String:
	if f.has_part("sedia"):
		return "chair"
	if f.kind() in ["divano", "poltrona"]:
		return "sofa"
	if f.def_id == "pianoforte":
		return "bench"
	return ""


static func _seat_geo(s: Sim, f: Furniture, a: SimAction, seat: int) -> Dictionary:
	var pos := placement(f, a, seat)
	var uy := float(a.adef.get("use_yaw", 0.0))
	var yaw := _yaw_of(f, uy)
	var fw := Vector3(sin(yaw), 0.0, cos(yaw))
	var rt := Vector3(cos(yaw), 0.0, -sin(yaw))
	var g := {"pos": pos, "yaw": yaw, "fw": fw, "rt": rt, "seat": float(a.adef.get("seat", 0.47)), "kind": _seat_kind(f)}
	if g.kind == "chair":
		var mv: Vector3 = f._hinges.sedia.move
		var mv2 := f.rotate_local(Vector2(mv.x, mv.z))
		var pulled := pos + Vector3(mv2.x, 0.0, mv2.y)
		var side := 1.0 if (s.position - pos).dot(rt) >= 0.0 else -1.0
		g.pulled = pulled
		g.spot = pulled + rt * side * 0.52 - fw * 0.05
		var up: Vector3 = a.adef.get("use_pos", Vector3.ZERO)
		var back_local := up - Vector3(sin(uy), 0.0, cos(uy)) * 0.24 + Vector3(0, 0.9, 0)
		g.back_local = back_local
	elif g.kind == "bench":
		# panchetta del pianoforte: davanti c'è lo strumento, ci si mette di fianco
		var side2 := 1.0 if (s.position - pos).dot(rt) >= 0.0 else -1.0
		g.front = pos + rt * side2 * 0.55
	else:
		g.front = pos + fw * 0.5
	a.set_meta("seat_geo", g)
	return g


static func _seat_in(s: Sim, f: Furniture, a: SimAction, seat: int) -> Array:
	var g := _seat_geo(s, f, a, seat)
	if g.kind == "chair":
		var back := func(): return f.part_point("sedia", g.back_local)
		return [
			_walk(s.position, g.spot, _yaw_to(g.spot, g.pulled)),
			{"pose": "reach", "reach": {"side": 1, "at": back}, "part": [f, "sedia", 0.0, 1.0], "dur": 0.8, "blend": 0.3},
			_walk(g.spot, g.pulled + g.fw * 0.14, g.yaw).merged({"dur": 0.7}, true),
			{"pose": "sit", "seat": g.seat, "pos": g.pulled, "dur": 0.8, "blend": 0.8},
			{"pose": "sit", "seat": g.seat, "pos": g.pos, "part": [f, "sedia", 1.0, 0.0], "dur": 0.6},
		]
	if g.kind == "bench":
		return [
			_walk(s.position, g.front, _yaw_to(g.front, g.pos)),
			{"pose": "stand", "yaw": g.yaw, "dur": 0.45},
			{"pose": "sit", "seat": g.seat, "pos": g.pos, "dur": 0.9, "blend": 0.9},
		]
	return [
		_walk(s.position, g.front, g.yaw + PI),
		{"pose": "stand", "yaw": g.yaw, "dur": 0.5},
		{"pose": "sit", "seat": g.seat, "pos": g.pos, "dur": 0.85, "blend": 0.85},
	]


static func _seat_out(s: Sim, f: Furniture, a: SimAction) -> Array:
	var g: Dictionary = a.get_meta("seat_geo")
	a.set_meta("exited", true)
	var cell := _cell_center(s)
	if g.kind == "chair":
		var back := func(): return f.part_point("sedia", g.back_local)
		return [
			{"pose": "sit", "seat": g.seat, "pos": g.pulled, "part": [f, "sedia", float(g.get("slide_t", 0.0)), 1.0], "dur": 0.6},
			{"pose": "stand", "pos": g.pulled + g.fw * 0.14, "dur": 0.8, "blend": 0.8},
			_walk(g.pulled + g.fw * 0.14, g.spot, _yaw_to(g.spot, g.pulled)).merged({"dur": 0.7}, true),
			{"pose": "reach", "reach": {"side": 1, "at": back}, "part": [f, "sedia", 1.0, 0.0], "dur": 0.8, "blend": 0.3},
			_walk(g.spot, cell, _yaw_to(g.spot, cell) if g.spot.distance_to(cell) > 0.05 else g.yaw),
		]
	return [
		{"pose": "stand", "pos": g.front, "dur": 0.8, "blend": 0.8},
		_walk(g.front, cell, _yaw_to(g.front, cell) if g.front.distance_to(cell) > 0.05 else g.yaw),
	]


## Al computer: ci si siede sulla sedia davanti (scostandola e riaccostandola),
## un po' in avanti per arrivare alla tastiera, e si accende col tasto del case.
static func _pc_in(s: Sim, f: Furniture, a: SimAction) -> Array:
	var ch: Furniture = a.get_meta("chair")
	var tmp := SimAction.new()
	tmp.adef = Interazioni.seat_adef(ch)
	var g := _seat_geo(s, ch, tmp, -1)
	var kb := f.world_point(Vector3(0.0, 0.0, 0.3))
	var sit: Vector3 = kb - g.fw * 0.44
	sit.y = g.pos.y
	# la sedia scorre fin sotto il Sim (accostata alla scrivania), non resta indietro
	var slide: Vector3 = g.pulled - g.pos
	g.slide_t = clampf((sit - g.pos).dot(slide) / maxf(slide.length_squared(), 0.0001), -1.0, 1.0)
	g.pos = sit
	a.set_meta("seat_geo", g)
	# il posto finale (in coordinate del computer) per quando l'azione parte
	var ad := a.adef.duplicate()
	var lp := (sit - Vector3(f.center().x, 0.0, f.center().y)).rotated(Vector3.UP, -f.rotation.y)
	ad["use_pos"] = Vector3(lp.x, 0.0, lp.z)
	ad["use_yaw"] = wrapf(g.yaw - f.rotation.y, -PI, PI)
	a.adef = ad
	var back := func(): return ch.part_point("sedia", g.back_local)
	return [
		_walk(s.position, g.spot, _yaw_to(g.spot, g.pulled)),
		{"pose": "reach", "reach": {"side": 1, "at": back}, "part": [ch, "sedia", 0.0, 1.0], "dur": 0.8, "blend": 0.3},
		_walk(g.spot, g.pulled + g.fw * 0.14, g.yaw).merged({"dur": 0.7}, true),
		{"pose": "sit", "seat": g.seat, "pos": g.pulled, "dur": 0.8, "blend": 0.8},
		{"pose": "sit", "seat": g.seat, "pos": sit, "part": [ch, "sedia", 1.0, float(g.slide_t)], "dur": 0.6},
	] + _pc_power(s, f, true)


## Il computer si accende (e si spegne) col tasto sul case.
static func _pc_power(s: Sim, f: Furniture, on: bool) -> Array:
	var btn := func(): return f.global_transform * Vector3(0.355, 0.32, 0.1)
	var sw := func():
		if on:
			f.set_active(true)
		elif f.occupants().filter(func(o): return o != s).is_empty():
			f.set_active(false)
	return [
		{"pose": "reach", "reach": {"side": 1, "at": btn, "base": "sit"}, "dur": 0.6, "blend": 0.3},
		{"dur": 0.2, "call": sw},
		{"pose": "sit", "dur": 0.35, "blend": 0.3},
	]


# --- bagno -----------------------------------------------------------------------

static func _wc_in(s: Sim, f: Furniture, a: SimAction) -> Array:
	var front := f.world_point(Vector3(0.0, 0.0, 0.72))
	var y_in := _yaw_of(f, PI)
	var pos := placement(f, a, -1)
	var lid := func(): return f.part_point("coperchio", Vector3(0.0, 0.4, -0.05))
	return [
		_walk(s.position, front, y_in),
		{"pose": "reach", "reach": {"side": 1, "at": lid}, "part": [f, "coperchio", 1.0, 0.0], "dur": 0.8, "blend": 0.3},
		{"pose": "stand", "yaw": _yaw_of(f, float(a.adef.get("use_yaw", 0.0))), "dur": 0.5},
		{"pose": "pants", "dur": 0.7, "blend": 0.3, "call_end": func(): s.set_outfit(str(a.adef.get("undress", "gambe")))},
		{"pose": "sit", "seat": float(a.adef.get("seat", 0.44)), "pos": pos, "dur": 0.8, "blend": 0.8},
	]


static func _wc_out(s: Sim, f: Furniture, a: SimAction) -> Array:
	var front := f.world_point(Vector3(0.0, 0.0, 0.72))
	var y_in := _yaw_of(f, PI)
	var lid := func(): return f.part_point("coperchio", Vector3(0.0, 0.4, -0.05))
	var btn := func(): return f.global_transform * Vector3(0.0, 0.91, -0.36)
	var cell := _cell_center(s)
	a.set_meta("exited", true)
	return [
		{"pose": "pants", "pos": front, "dur": 0.9, "blend": 0.8, "call": func(): s.set_outfit(s.base_outfit)},
		{"pose": "stand", "dur": 0.3, "blend": 0.3},
		{"pose": "stand", "yaw": y_in, "dur": 0.5},
		{"pose": "reach", "reach": {"side": 1, "at": btn}, "dur": 0.6, "blend": 0.3},
		{"pose": "reach", "reach": {"side": 1, "at": lid}, "part": [f, "coperchio", 0.0, 1.0], "dur": 0.8, "blend": 0.3},
		_walk(front, cell, _yaw_to(front, cell) if front.distance_to(cell) > 0.05 else y_in),
	]


## Pulire o sturare il WC: si alza il coperchio prima e si richiude dopo.
static func _wc_lid(s: Sim, f: Furniture, a: SimAction, open: bool) -> Array:
	var front := f.world_point(Vector3(0.0, 0.0, 0.72))
	var y_in := _yaw_of(f, PI)
	var lid := func(): return f.part_point("coperchio", Vector3(0.0, 0.4, -0.05))
	if open:
		a.set_meta("wc_lid", true)
		return [
			_walk(s.position, front, y_in),
			{"pose": "reach", "reach": {"side": 1, "at": lid}, "part": [f, "coperchio", 1.0, 0.0], "dur": 0.8, "blend": 0.3},
		]
	s.body.set_prop("")
	return [
		{"pose": "stand", "pos": front, "yaw": y_in, "dur": 0.4, "blend": 0.3},
		{"pose": "reach", "reach": {"side": 1, "at": lid}, "part": [f, "coperchio", 0.0, 1.0], "dur": 0.8, "blend": 0.3},
	]


## Lavandino: apre il rubinetto, si lava, lo chiude e si scrolla le mani.
## Quanto il Sim sta davanti al centro del lavandino: attaccato al bordo del catino.
const SINK_D := 0.4

static func walk_step(from: Vector3, to: Vector3, yaw: float) -> Dictionary:
	return _walk(from, to, yaw)


static func yaw_of(f: Furniture, extra: float = 0.0) -> float:
	return _yaw_of(f, extra)


static func _sink(s: Sim, f: Furniture, on: bool) -> Array:
	var spot := f.world_point(Vector3(0.0, 0.0, SINK_D))
	var knob := func(): return f.global_transform * Vector3(0.13, 1.0, -0.33)
	var st: Array = []
	if on:
		st.append(_walk(s.position, spot, _yaw_of(f, PI)))
	st.append({"pose": "reach", "reach": {"side": 1, "at": knob}, "dur": 0.6, "blend": 0.3})
	st.append({"dur": 0.2, "call": func(): f.set_active(on)})
	if not on:
		st.append({"pose": "dry", "dur": 0.9, "blend": 0.3})
	st.append({"pose": "stand", "dur": 0.3, "blend": 0.3})
	return st


## Vasca: si spoglia, scavalca il bordo un piede alla volta, si siede nell'acqua.
static func _tub_geo(s: Sim, f: Furniture) -> Dictionary:
	var lx := f.to_local(s.global_position).x
	var side := 1.0 if lx >= 0.0 else -1.0
	var outv := f.rotate_local(Vector2(side, 0.0))
	var y_in := atan2(-outv.x, -outv.y)
	return {"side": side, "out": f.world_point(Vector3(side * 0.82, 0.0, 0.15)), "rim": f.world_point(Vector3(side * 0.6, 0.0, 0.15)),
		"inside": f.world_point(Vector3(side * 0.05, 0.3, 0.15)), "y_in": y_in, "y_out": y_in + PI,
		"foot_out": f.global_transform * Vector3(side * 0.72, 0.06, 0.15), "foot_in": f.global_transform * Vector3(side * 0.12, 0.36, 0.15)}


static func _tub_in(s: Sim, f: Furniture, a: SimAction) -> Array:
	var g := _tub_geo(s, f)
	a.set_meta("tub", g)
	var lead := 1 if g.side < 0.0 else 0          # il piede più vicino alla vasca va per primo
	var lift := 0.62
	return [
		_walk(s.position, g.out, g.y_in),
	] + change_clothes(s, str(a.adef.get("undress", "nudo"))) + [
		{"foot": {"side": lead, "from": g.foot_out, "to": g.foot_in, "lift": lift}, "pos": g.rim, "dur": 1.0},
		{"foot": {"side": 1 - lead, "from": g.foot_out, "to": g.foot_in, "lift": lift}, "pos": g.inside, "dur": 1.0},
		{"pose": "stand", "dur": 0.35, "blend": 0.3},
		{"pose": "sit", "seat": float(a.adef.get("seat", 0.35)), "pos": placement(f, a, -1), "yaw": _yaw_of(f, float(a.adef.get("use_yaw", 0.0))), "dur": 1.1, "blend": 1.1},
	]


static func _tub_out(s: Sim, f: Furniture, a: SimAction) -> Array:
	var g: Dictionary = a.get_meta("tub")
	a.set_meta("exited", true)
	var lead := 0 if g.side < 0.0 else 1
	var cell := _cell_center(s)
	return [
		{"pose": "stand", "pos": g.inside, "yaw": g.y_out, "dur": 1.1, "blend": 1.1},
		{"foot": {"side": lead, "from": g.foot_in, "to": g.foot_out, "lift": 0.35}, "pos": g.rim, "dur": 1.0},
		{"foot": {"side": 1 - lead, "from": g.foot_in, "to": g.foot_out, "lift": 0.35}, "pos": g.out, "dur": 1.0},
		{"pose": "dry", "dur": 1.0, "blend": 0.3}] + change_clothes(s, s.base_outfit) + [
		_walk(g.out, cell, _yaw_to(g.out, cell) if g.out.distance_to(cell) > 0.05 else g.y_out),
	]


# --- telefono e libreria ------------------------------------------------------------

## Solleva la cornetta, compone il numero (poi l'azione la porta all'orecchio).
static func _phone_in(s: Sim, f: Furniture) -> Array:
	var cradle := func(): return f.global_transform * Vector3(0.0, 0.88, -0.11)
	var dial := func(): return f.global_transform * Vector3(0.0, 0.86, 0.0)
	var pc: Vector3 = f.global_position
	var y := _yaw_to(s.position, Vector3(pc.x, s.position.y, pc.z))
	var turn := absf(wrapf(y - s.rotation.y, -PI, PI))
	var st: Array = []
	if turn > 0.15:
		# prima si gira verso il telefono, poi allunga la mano
		st.append({"pose": "stand", "pos": s.position, "yaw": y, "dur": clampf(turn * 0.35, 0.25, 0.7), "blend": 0.3})
	return st + [
		{"pose": "reach", "reach": {"side": 0, "at": cradle}, "dur": 0.6, "blend": 0.3,
			"call_end": func():
				f.set_active(true)
				s.body.set_prop("cornetta")},
		{"pose": "reach", "reach": {"side": 1, "at": dial, "base": "phone"}, "dur": 1.2, "blend": 0.35},
	]


static func _phone_out(s: Sim, f: Furniture) -> Array:
	var cradle := func(): return f.global_transform * Vector3(0.0, 0.88, -0.11)
	return [
		{"pose": "reach", "reach": {"side": 0, "at": cradle}, "dur": 0.7, "blend": 0.35,
			"call_end": func():
				s.body.set_prop("")
				f.set_active(false)},
		{"pose": "stand", "dur": 0.3},
	]


## Sfila un libro dallo scaffale (o ce lo rimette).
static func _shelf(s: Sim, f: Furniture, prop: String, take: bool) -> Array:
	var h := 0.75 + 0.55 * (float(absi(hash(s.sim_name)) % 3) * 0.5)
	var spot := func(): return f.global_transform * Vector3(-0.15, h, -0.2)
	var st: Dictionary = {"pose": "reach", "reach": {"side": 0, "at": spot}, "dur": 0.9, "blend": 0.3}
	st["prop_end"] = prop if take else ""
	# prima si mette davanti agli scaffali, guardando la libreria, poi allunga la mano
	var front := f.world_point(Vector3(-0.1, 0.0, 0.68))
	front.y = s.position.y
	return [_walk(s.position, front, _yaw_of(f, PI)), st, {"pose": "stand", "dur": 0.3, "blend": 0.3}]



# --- vestirsi e svestirsi -----------------------------------------------------------

## Si sfila (o s'infila) la maglia dalla testa: i vestiti cambiano quando le
## braccia sono in alto, poi tornano giù.
static func change_clothes(s: Sim, mode: String) -> Array:
	if s.outfit == mode:
		return []
	return [
		{"pose": "undress", "dur": 0.8, "blend": 0.3, "call_end": func(): s.set_outfit(mode)},
		{"pose": "undress2", "dur": 0.65, "blend": 0.05},
		{"pose": "stand", "dur": 0.25, "blend": 0.25},
	]


# --- divano: pisolino sdraiati ---------------------------------------------------

static func _nap_in(s: Sim, f: Furniture, a: SimAction) -> Array:
	var sit_pos := f.world_point(Vector3(0.35, 0.0, 0.1))
	var yaw := _yaw_of(f)
	var front := sit_pos + Vector3(sin(yaw), 0.0, cos(yaw)) * 0.5
	var lie_h := float(a.adef.get("lie_h", 0.42))
	a.set_meta("nap", {"sit": sit_pos, "front": front, "yaw": yaw, "lie_h": lie_h})
	return [
		_walk(s.position, front, yaw + PI),
		{"pose": "stand", "yaw": yaw, "dur": 0.5},
		{"pose": "sit", "seat": 0.5, "pos": sit_pos, "dur": 0.85, "blend": 0.85},
		{"pose": "bed_sit", "lie": lie_h, "pos": placement(f, a, -1), "yaw": _yaw_of(f, float(a.adef.get("use_yaw", 0.0))), "dur": 1.1, "blend": 1.1,
			"call": func(): s.body.lie_curl = bool(a.adef.get("curl", false))},
		{"pose": "lie", "lie": lie_h, "dur": 1.0, "blend": 1.0},
	]


static func _nap_out(s: Sim, f: Furniture, a: SimAction) -> Array:
	var g: Dictionary = a.get_meta("nap")
	a.set_meta("exited", true)
	var cell := _cell_center(s)
	return [
		{"pose": "bed_sit", "lie": g.lie_h, "dur": 1.0, "blend": 1.0},
		{"pose": "sit", "seat": 0.5, "pos": g.sit, "yaw": g.yaw, "dur": 1.1, "blend": 1.1, "call": func(): s.body.lie_curl = false},
		{"pose": "stand", "pos": g.front, "dur": 0.85, "blend": 0.85},
		_walk(g.front, cell, _yaw_to(g.front, cell) if g.front.distance_to(cell) > 0.05 else g.yaw),
	]


# --- tutto il resto: si avvicina e mette mano all'oggetto ------------------------------

## Dove allungare la mano su ogni mobile (coordinate del mobile), cosa prendere
## in mano, cosa accendere. Gli oggetti non elencati: si allunga verso il centro.
const TOUCH := {
	"fornello": {"at": Vector3(-0.3, 0.75, 0.45), "power": true},
	"barbecue": {"at": Vector3(0.2, 0.85, 0.3), "power": true},
	"cestino": {"at": Vector3(0.0, 0.5, 0.0), "prop": "sacchetto"},
	"stereo": {"at": Vector3(0.17, 0.48, 0.08), "power": true},
	"cavalletto": {"at": Vector3(0.0, 1.1, 0.1), "prop": "pennello"},
	"banco_lavoro": {"at": Vector3(0.3, 0.85, -0.1), "prop": "martello"},
	"acquario": {"at": Vector3(0.0, 1.15, 0.05), "only": ["nutri"], "prop": "mangime"},
	"pendolo": {"at": Vector3(0.0, 1.35, 0.2)},
	"foto_famiglia": {"at": Vector3(0.0, 0.9, 0.1)},
	"specchio": {"at": Vector3(0.0, 1.4, 0.05), "only": ["guardati"]},
	"bambola": {"at": Vector3(0.0, 0.7, 0.0)},
	"bambolotto": {"at": Vector3(0.0, 0.7, 0.0)},
	"giocattolo": {"at": Vector3(0.0, 0.5, 0.0)},
	"cassetta_posta": {"at": Vector3(0.0, 1.12, 0.26), "prop": "lettera"},
	"medicinali": {"at": Vector3(0.0, 1.4, 0.1), "prop": "boccetta"},
}


static func _touch_def(f: Furniture, a: SimAction) -> Dictionary:
	var id: String = a.adef.get("id", "")
	if f.def_id == "telescopio":
		return {"telescope": true}
	if f.def_id == "lapide":
		return {"kneel": true}
	if f.def_id == "panca_pesi":
		return {"bench": true}
	if not TOUCH.has(f.def_id):
		return {}
	var d: Dictionary = TOUCH[f.def_id]
	if d.has("only") and not id in d.only:
		return {}
	if id in ["pulisci_sanitario", "stura", "vendi_bambola", "brucia_bambola", "smonta_piano", "brucia_piano"]:
		return {}
	if d.get("power", false) and a.adef.get("special", "") != "meal" and not (f.def_id == "stereo"):
		d = d.duplicate()
		d.erase("power")      # pulire o smontare il fornello: non lo si accende
	return d


static func _misc_in(s: Sim, f: Furniture, a: SimAction, seat: int) -> Array:
	var d := _touch_def(f, a)
	if d.is_empty():
		return []
	if d.has("telescope"):
		var eye := f.world_point(Vector3(0.0, 0.0, 0.62))
		return [_walk(s.position, eye, _yaw_of(f, PI))]
	if d.has("kneel"):
		var spot := f.world_point(Vector3(0.0, 0.0, 0.62))
		return [_walk(s.position, spot, _yaw_of(f, PI)), {"pose": "kneel", "dur": 1.1, "blend": 1.1}]
	if d.has("bench"):
		return _bench_in(s, f, a)
	var at := func(): return f.global_transform * (d.at as Vector3)
	var c := f.center()
	var face := _yaw_to(s.position, Vector3(c.x, s.position.y, c.y))
	var st: Array = [{"pose": "stand", "yaw": face, "dur": 0.3}, {"pose": "reach", "reach": {"side": (0 if not d.prop in SimBody.RIGHT_PROPS else 1) if d.has("prop") else -1, "at": at}, "dur": 0.75, "blend": 0.3}]
	if d.get("power", false):
		st.append({"dur": 0.2, "call": func(): f.set_active(true)})
	if d.has("prop"):
		st[1]["prop_end"] = d.prop
		a.set_meta("scene_prop", d.prop)
	st.append({"pose": "stand", "dur": 0.3, "blend": 0.3})
	return st


static func _misc_out(s: Sim, f: Furniture, a: SimAction) -> Array:
	var d := _touch_def(f, a)
	if d.is_empty() or a.state != "do":
		return []
	if d.has("kneel"):
		return [{"pose": "stand", "dur": 1.1, "blend": 1.1}]
	if d.has("bench"):
		return _bench_out(s, f, a)
	if d.has("telescope"):
		return []
	var at := func(): return f.global_transform * (d.at as Vector3)
	var st: Array = []
	if d.get("power", false):
		st.append({"pose": "reach", "reach": {"side": -1, "at": at, "free_hand": true}, "dur": 0.7, "blend": 0.3})
		st.append({"dur": 0.2, "call": func():
			if f.occupants().filter(func(o): return o != s).is_empty():
				f.set_active(false)})
	if d.has("prop") and not f.def_id in ["cestino", "cassetta_posta"]:
		st.append({"pose": "reach", "reach": {"side": 1, "at": at}, "dur": 0.6, "blend": 0.3, "prop_end": ""})
	if not st.is_empty():
		st.append({"pose": "stand", "dur": 0.3, "blend": 0.3})
	return st


# --- panca pesi --------------------------------------------------------------------

static func _bench_in(s: Sim, f: Furniture, a: SimAction) -> Array:
	var lx := f.to_local(s.global_position).x
	var side := 1.0 if lx >= 0.0 else -1.0
	var outv := f.rotate_local(Vector2(side, 0.0))
	var stand := f.world_point(Vector3(side * 0.45, 0.0, 0.35))
	var sit_pos := f.world_point(Vector3(0.0, 0.0, 0.35))
	var yaw := _yaw_of(f)
	var lie_h := float(a.adef.get("lie_h", 0.49))
	var bar := func(): return f.global_transform * Vector3(0.0, 1.0, -0.5)
	a.set_meta("bench", {"stand": stand, "sit": sit_pos, "yaw": yaw, "lie_h": lie_h, "side": side})
	# si mette di spalle al bilanciere, scavalca la panca e si siede a cavalcioni,
	# poi si sdraia con la testa sotto il bilanciere e lo prende in mano
	return [
		_walk(s.position, stand, atan2(-outv.x, -outv.y)),
		{"pose": "stand", "yaw": yaw, "dur": 0.45},
		{"pose": "bench_sit", "lie": lie_h, "pos": sit_pos, "yaw": yaw, "dur": 0.9, "blend": 0.9},
		{"pose": "bench", "lie": lie_h, "pos": placement(f, a, -1), "yaw": _yaw_of(f, float(a.adef.get("use_yaw", 0.0))), "dur": 1.2, "blend": 1.2},
		{"pose": "bench", "dur": 0.4, "call": func(): f.set_active(true), "prop": "bilanciere"},
	]


static func _bench_out(s: Sim, f: Furniture, a: SimAction) -> Array:
	var g: Dictionary = a.get_meta("bench")
	a.set_meta("exited", true)
	var cell := _cell_center(s)
	return [
		{"pose": "bench", "dur": 0.4, "call": func():
			s.body.set_prop("")
			f.set_active(false)},
		{"pose": "bench_sit", "lie": g.lie_h, "pos": g.sit, "yaw": g.yaw, "dur": 1.2, "blend": 1.2},
		{"pose": "stand", "pos": g.stand, "dur": 0.85, "blend": 0.85},
		_walk(g.stand, cell, _yaw_to(g.stand, cell) if g.stand.distance_to(cell) > 0.05 else g.yaw),
	]


# --- raccogliere da terra -------------------------------------------------------------

## Si china e raccoglie qualcosa (giornale, libro, piatto) da terra.
static func pickup(s: Sim, n: Node3D, prop: String) -> Array:
	var at := func(): return n.global_position + Vector3(0, 0.04, 0) if is_instance_valid(n) else Vector3.ZERO
	var p := n.global_position
	var take: Dictionary = {"pose": "reach", "reach": {"side": -1, "at": at, "free_hand": prop == ""}, "dur": 0.9, "blend": 0.4}
	if prop != "":
		take["prop_end"] = prop
	var face := _yaw_to(s.position, p)
	var d := Vector2(p.x - s.position.x, p.z - s.position.z).length()
	if d <= 0.8:
		return [{"pose": "stand", "yaw": face, "dur": 0.25}, take, {"pose": "stand", "dur": 0.5, "blend": 0.5}]
	# davanti c'è una sedia accostata al tavolo: la si scosta, si prende, la si rimette
	var chair: Furniture = null
	var cd := INF
	for f in s.lot.furniture:
		if f.def_id in ["sedia", "sedia_ufficio"] and f.has_part("sedia") and f.occupants().is_empty():
			var c := f.center()
			var dp := Vector2(c.x, c.y).distance_to(Vector2(p.x, p.z))
			var ds := Vector2(c.x, c.y).distance_to(Vector2(s.position.x, s.position.z))
			if dp < 1.0 and ds < 1.6 and ds < cd:
				cd = ds
				chair = f
	if chair != null:
		var tmp := SimAction.new()
		tmp.adef = Interazioni.seat_adef(chair)
		var g := _seat_geo(s, chair, tmp, -1)
		var stand: Vector3 = g.pulled + g.fw * 0.32
		var back := func(): return chair.part_point("sedia", g.back_local)
		return [
			_walk(s.position, g.spot, _yaw_to(g.spot, g.pulled)),
			{"pose": "reach", "reach": {"side": -1, "at": back}, "part": [chair, "sedia", 0.0, 1.0], "dur": 0.8, "blend": 0.3},
			_walk(g.spot, stand, _yaw_to(stand, p)).merged({"dur": 0.6}, true),
			take,
			_walk(stand, g.spot, _yaw_to(g.spot, g.pulled)).merged({"dur": 0.6}, true),
			{"pose": "reach", "reach": {"side": -1, "at": back}, "part": [chair, "sedia", 1.0, 0.0], "dur": 0.8, "blend": 0.3},
			{"pose": "stand", "dur": 0.3, "blend": 0.3},
		]
	# di sbieco: un passo verso il piatto, si prende, un passo indietro
	var dir := Vector3(p.x - s.position.x, 0.0, p.z - s.position.z).normalized()
	var near := s.position + dir * minf(d - 0.62, 0.45)
	return [
		_walk(s.position, near, face).merged({"dur": 0.5}, true),
		take,
		_walk(near, s.position, face).merged({"dur": 0.5}, true),
		{"pose": "stand", "dur": 0.3, "blend": 0.3},
	]
