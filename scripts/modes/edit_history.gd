class_name EditHistory
extends RefCounted
## Cronologia annullabile (Ctrl+Z) delle modalità Compra e Costruisci.
## Ogni voce è una fotografia del lotto e dei soldi prima della modifica.

const MAX := 40

var lot: Lot
var _stack: Array = []


func _init(l: Lot) -> void:
	lot = l


func snapshot() -> Dictionary:
	return {"lot": lot.serialize(), "money": Game.money, "target": lot}


func push(snap: Dictionary) -> void:
	_stack.append(snap)
	if _stack.size() > MAX:
		_stack.pop_front()


func can_undo() -> bool:
	return not _stack.is_empty()


func undo() -> bool:
	if _stack.is_empty():
		Game.notify("Niente da annullare.")
		return false
	var snap: Dictionary = _stack.pop_back()
	var target: Lot = snap.get("target", lot)
	if not is_instance_valid(target):
		target = lot
	target.deserialize(snap.lot)
	Game.money = int(snap.money)
	Game.money_changed.emit(Game.money)
	# i Sim che stavano usando oggetti ricreati smettono di farlo
	for s in Game.sims:
		if s.current and s.current.furniture != null and (not is_instance_valid(s.current.furniture) or s.current.furniture.is_queued_for_deletion()):
			s.interrupt()
	return true


func clear() -> void:
	_stack.clear()
