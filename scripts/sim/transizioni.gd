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
	if f.def_id == "tv" and id in ["guarda", "canale_notturno"]:
		return _tv_button(s, f, true)
	if f.def_id.begins_with("letto") and a.pose == "lie":
		return _bed_in(s, f, a, seat)
	return []


static func exit(s: Sim, a: SimAction) -> Array:
	if a.kind != "use" or not is_instance_valid(a.furniture):
		return []
	var f: Furniture = a.furniture
	var id: String = a.adef.get("id", "")
	if f.def_id == "doccia" and id == "doccia":
		return _shower_out(s, f)
	if f.def_id == "frigorifero" and f.has_part("sportello") and f.part_open("sportello") > 0.5:
		return _fridge_out(s, f)
	if id == "tv_seduto" and is_instance_valid(a.extra):
		return _tv_seated_out(s, a)
	if f.def_id == "tv" and id in ["guarda", "canale_notturno"]:
		return _tv_button(s, f, false)
	if f.def_id.begins_with("letto") and a.pose == "lie" and a.has_meta("bed"):
		return _bed_out(s, f, a)
	return []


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
	return [
		_walk(s.position, front, y_in),
		{"pose": "reach", "reach": {"side": 1, "at": handle}, "part": [f, "porta", 0.0, 1.0], "dur": 1.0, "blend": 0.35},
		_walk(front, inside, y_in).merged({"dur": 0.9}, true),
		{"pose": "stand", "yaw": y_out, "dur": 0.55},
		{"pose": "reach", "reach": {"side": 1, "at": mid}, "part": [f, "porta", 1.0, 0.0], "dur": 0.95, "blend": 0.3},
		{"pose": "stand", "dur": 0.25},
	]


static func _shower_out(s: Sim, f: Furniture) -> Array:
	var front := f.world_point(Vector3(0.12, 0.0, 0.9))
	var y_in := _yaw_of(f, PI)
	var y_out := _yaw_of(f)
	var handle := func(): return f.part_point("porta", Vector3(0.82, -0.05, 0.05))
	var mid := func(): return f.part_point("porta", Vector3(0.5, -0.05, 0.0))
	var back := _cell_center(s)
	return [
		{"pose": "reach", "reach": {"side": 1, "at": mid}, "part": [f, "porta", 0.0, 1.0], "dur": 1.0, "blend": 0.35,
			"call": func(): s.set_outfit(s.base_outfit)},
		_walk(s.position, front, y_out).merged({"dur": 0.9}, true),
		{"pose": "stand", "yaw": y_in, "dur": 0.55},
		{"pose": "reach", "reach": {"side": 1, "at": handle}, "part": [f, "porta", 1.0, 0.0], "dur": 0.95, "blend": 0.3},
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
	if id == "spuntino":
		st.append({"pose": "reach", "reach": {"side": 0, "at": inside}, "dur": 0.9, "blend": 0.3, "prop_end": "patatine"})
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
	var aim := func(): return _tv_point(tv)
	return [
		{"pose": "sit", "seat": sh, "pos": pos, "yaw": yaw, "dur": 0.9, "blend": 0.9},
		{"pose": "remote", "seat": sh, "reach": {"at": aim}, "prop": "telecomando", "dur": 0.8, "blend": 0.45},
		{"dur": 0.45, "call": func(): tv.set_active(true)},
		{"pose": "sit_tv", "seat": sh, "dur": 0.5, "blend": 0.45, "prop_end": ""},
	]


static func _tv_seated_out(s: Sim, a: SimAction) -> Array:
	var tv: Furniture = a.extra
	var sh := float(a.adef.get("seat", 0.47))
	var aim := func(): return _tv_point(tv)
	var off := func():
		var others := Game.sims.filter(func(o): return o != s and o.current and o.current.extra == tv)
		if others.is_empty() and tv.user == null:
			tv.set_active(false)
	return [
		{"pose": "remote", "seat": sh, "reach": {"at": aim}, "prop": "telecomando", "dur": 0.8, "blend": 0.45},
		{"dur": 0.45, "call": off},
		{"pose": "sit", "seat": sh, "dur": 0.45, "blend": 0.4, "prop_end": ""},
	]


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
	st.append({"pose": "bed_sit", "lie": g.lie_h, "dur": 1.15, "blend": 1.15})
	st.append({"pose": "sit", "seat": g.seat, "pos": g.edge, "yaw": g.y_out, "dur": 1.15, "blend": 1.15})
	st.append({"pose": "stand", "pos": g.stand, "dur": 0.9, "blend": 0.9})
	st.append({"pose": "stretch", "dur": 1.9, "blend": 0.4})
	if cover:
		st.append({"pose": "stand", "yaw": g.y_in, "dur": 0.55})
		st.append({"pose": "reach", "reach": {"side": 1, "at": corner}, "blanket": [f, 1.0, 0.0], "dur": 1.1, "blend": 0.35})
	st.append(_walk(g.stand, back, _yaw_to(g.stand, back) if g.stand.distance_to(back) > 0.05 else g.y_out))
	return st
