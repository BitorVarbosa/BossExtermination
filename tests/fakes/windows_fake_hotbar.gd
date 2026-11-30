class_name WindowsFakeHotbar
extends HotbarModel
## A HotbarModel for the windows tests (M14): nine in-memory bindings with the assign rule of UI_DESIGN 4.11 (a skill
## already on the bar swaps with the target slot, else the old binding is replaced) and the changed signal; nothing is
## saved.

var _entries: Array[Dictionary] = []


func _init() -> void:
	for i in HotbarModel.SLOT_COUNT:
		_entries.append({})


func entry(index: int) -> Dictionary:
	return _entries[index].duplicate() if index >= 0 and index < _entries.size() else {}


func assign(index: int, kind: StringName, id: String) -> void:
	if index < 0 or index >= _entries.size():
		return
	var existing := index_of(kind, id)
	if existing >= 0 and existing != index:
		var other := _entries[index]
		_entries[index] = _entries[existing]
		_entries[existing] = other
	else:
		_entries[index] = {"kind": kind, "id": id}
	changed.emit()


func clear_slot(index: int) -> void:
	if index >= 0 and index < _entries.size():
		_entries[index] = {}
		changed.emit()


func swap(a: int, b: int) -> void:
	var other := _entries[a]
	_entries[a] = _entries[b]
	_entries[b] = other
	changed.emit()


func index_of(kind: StringName, id: String) -> int:
	for i in _entries.size():
		if _entries[i].get("kind", &"") == kind and str(_entries[i].get("id", "")) == id:
			return i
	return -1


func first_empty() -> int:
	for i in _entries.size():
		if _entries[i].is_empty():
			return i
	return -1
