class_name ReplayRecordingStage
extends ReplayStage
## The replay tests' stage (M12): it stands where ReplayWorldStage puts the real DungeonView and records what the
## replay asks of the world, keeping a small model of the views (cell, fogged, corpse, open, HP, auras) so a test can
## check what the events alone put on the screen. [method reconcile] is only counted, never applied: a view that sits
## on its entity's cell after a batch got there through its events, not through the safety net. It also stamps every
## call with the replay clock the test passes in [member now], for timing assertions.

## One recorded call: {"op": StringName, "id": int, "cell": Vector2i, "duration": float, "at": float, ...}.
var calls: Array[Dictionary] = []

## The views: id -> {"cell": Vector2i, "fogged": bool, "corpse": bool, "open": bool, "hp": Vector2, "auras": {tag: on},
## "conditions": Array[StringName]}.
var views: Dictionary[int, Dictionary] = {}

## Every floating text: {"style", "label", "cell", "color", "subject", "at"}.
var texts: Array[Dictionary] = []

## The number of reconcile() calls.
var reconciles: int = 0

## The number of rebuild() calls (floor changes).
var rebuilds: int = 0

## The clock the test is at (it sets it before each advance), stamped on every call as "at".
var now: float = 0.0

## Milestone 20 step 3: whether the views are held now (the hit-stop; every hold and release is recorded too).
var held: bool = false

## Milestone 20 step 4: what [method fly] answers (true: the flight is made and its callback kept in [member flights]).
var fly_result: bool = false

## Milestone 20 step 4: the landing callbacks of the flights made, in order ([method land_flights] runs them).
var flights: Array[Callable] = []


## The recorded calls named [param op], in order.
func calls_of(op: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in calls:
		if entry["op"] == op:
			out.append(entry)
	return out


## The floating texts of [param style], in order.
func texts_of(style: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in texts:
		if entry["style"] == style:
			out.append(entry)
	return out


## The cell view [param id] shows, or NO_CELL.
func view_cell(id: int) -> Vector2i:
	if not views.has(id):
		return NO_CELL
	var cell: Vector2i = views[id]["cell"]
	return cell


## Not fogged in the model (true without a view).
func is_shown(id: int) -> bool:
	if not views.has(id):
		return true
	var fogged: bool = views[id]["fogged"]
	return not fogged


func spawn(entity: Entity, cell: Vector2i) -> void:
	_record(&"spawn", entity.id, {"cell": cell})
	if not views.has(entity.id):
		views[entity.id] = {"cell": cell, "fogged": false, "corpse": false, "open": false, "hp": Vector2.ZERO,
			"auras": {}, "conditions": []}


func fade_in(id: int, duration: float, drop: float) -> void:
	_record(&"fade_in", id, {"duration": duration, "drop": drop})


func fade_out(id: int, duration: float) -> void:
	_record(&"fade_out", id, {"duration": duration})


func free_view(id: int) -> void:
	_record(&"free_view", id, {})
	views.erase(id)


func walk(id: int, cell: Vector2i, duration: float, linear: bool) -> void:
	_record(&"walk", id, {"cell": cell, "duration": duration, "linear": linear})
	_move(id, cell)


func snap(id: int, cell: Vector2i) -> void:
	_record(&"snap", id, {"cell": cell})
	_move(id, cell)


func lunge(id: int, cell: Vector2i, out_duration: float, back_duration: float, distance: float) -> void:
	_record(&"lunge", id, {"cell": cell, "duration": out_duration, "back": back_duration, "distance": distance})


func bump(id: int, cell: Vector2i, out_duration: float, back_duration: float, distance: float) -> void:
	_record(&"bump", id, {"cell": cell, "duration": out_duration, "back": back_duration, "distance": distance})


func cast_pulse(id: int, aim: Vector2i, color: Color, duration: float) -> void:
	_record(&"cast_pulse", id, {"cell": aim, "color": color, "duration": duration})


func teleport(id: int, cell: Vector2i) -> void:
	_record(&"teleport", id, {"cell": cell})
	_move(id, cell)


func corpse(id: int, duration: float) -> void:
	_record(&"corpse", id, {"duration": duration})
	if views.has(id):
		views[id]["corpse"] = true


func blood(id: int, body: StringName = &"", direction: Vector2 = Vector2.ZERO, seconds: float = 0.0,
		gush: bool = false) -> void:
	_record(&"blood", id, {"body": body, "direction": direction, "duration": seconds, "gush": gush})


## Milestone 21 step 4: a hit's matter (ReplayStage.bleed).
func bleed(id: int, body: StringName, direction: Vector2, share: float, crit: bool, tick: bool,
		droplets: bool) -> void:
	_record(&"bleed", id, {"body": body, "direction": direction, "share": share, "crit": crit, "tick": tick,
			"droplets": droplets})


func shake(id: int, strength: float, direction: Vector2, step_seconds: float) -> void:
	_record(&"shake", id, {"strength": strength, "direction": direction, "duration": step_seconds})


func flash(id: int, color: Color, duration: float) -> void:
	_record(&"flash", id, {"color": color, "duration": duration})


func set_hp(id: int, current: float, maximum: float) -> void:
	_record(&"set_hp", id, {"hp": Vector2(current, maximum)})
	if views.has(id):
		views[id]["hp"] = Vector2(current, maximum)


func set_attachment(id: int, tag: StringName, on: bool, duration: float) -> void:
	_record(&"set_attachment", id, {"tag": tag, "on": on, "duration": duration})
	if views.has(id):
		var auras: Dictionary = views[id]["auras"]
		auras[tag] = on


func set_conditions(id: int, ids: Array[StringName]) -> void:
	_record(&"set_conditions", id, {"ids": ids.duplicate()})
	if views.has(id):
		views[id]["conditions"] = ids.duplicate()


func set_open(id: int) -> void:
	_record(&"set_open", id, {})
	if views.has(id):
		views[id]["open"] = true


func refresh_look(id: int, _entity: Entity) -> void:
	_record(&"refresh_look", id, {})


func set_fogged(id: int, fogged: bool, duration: float = -1.0) -> void:
	_record(&"set_fogged", id, {"fogged": fogged, "duration": duration})
	if views.has(id):
		views[id]["fogged"] = fogged


func text(style: StringName, label: String, cell: Vector2i, color: Color, subject_id: int) -> void:
	_record(&"text", subject_id, {"style": style, "label": label, "cell": cell})
	texts.append({"style": style, "label": label, "cell": cell, "color": color, "subject": subject_id, "at": now})


func projectile(from_cell: Vector2i, to_cell: Vector2i, _sprite: Texture2D, duration: float) -> void:
	_record(&"projectile", 0, {"from": from_cell, "cell": to_cell, "duration": duration})


func blast(cells: Array[Vector2i], color: Color, duration: float) -> void:
	_record(&"blast", 0, {"cells": cells.duplicate(), "color": color, "duration": duration})


func impact(cells: Array[Vector2i], texture: Texture2D, duration: float) -> void:
	_record(&"impact", 0, {"cells": cells.duplicate(), "texture": texture, "duration": duration})


func fog_fade(duration: float) -> void:
	_record(&"fog_fade", 0, {"duration": duration})


func fade_to_void(duration: float) -> void:
	_record(&"fade_to_void", 0, {"duration": duration})


func fade_from_void(duration: float) -> void:
	_record(&"fade_from_void", 0, {"duration": duration})


func rebuild(dfloor: DungeonFloor) -> void:
	_record(&"rebuild", 0, {"floor": dfloor.index if dfloor != null else -1})
	rebuilds += 1
	views.clear()


func follow_hero(id: int) -> void:
	_record(&"follow_hero", id, {})


func camera_snap() -> void:
	_record(&"camera_snap", 0, {})


func camera_kick(direction: Vector2) -> void:
	_record(&"camera_kick", 0, {"direction": direction})



func set_held(on: bool) -> void:
	held = on
	_record(&"set_held", 0, {"on": on})


func recoil(id: int, from_cell: Vector2i, crit: bool, out_duration: float, back_duration: float) -> void:
	_record(&"recoil", id, {"cell": from_cell, "crit": crit, "duration": out_duration, "back": back_duration})


func kill_flash(id: int, duration: float) -> void:
	_record(&"kill_flash", id, {"duration": duration})


func dissolve(id: int, duration: float, delay: float) -> void:
	_record(&"dissolve", id, {"duration": duration, "delay": delay})


func sink(id: int, depth: float, duration: float) -> void:
	_record(&"sink", id, {"depth": depth, "duration": duration})


func open_motion(id: int, chest_duration: float, door_duration: float) -> void:
	_record(&"open_motion", id, {"duration": chest_duration, "door": door_duration})


func camera_trauma(amount: float, direction: Vector2) -> void:
	_record(&"camera_trauma", 0, {"amount": amount, "direction": direction})


func damage_band(toward: Vector2, duration: float) -> void:
	_record(&"damage_band", 0, {"direction": toward, "duration": duration})


func burst(burst_id: StringName, cell: Vector2i, direction: Vector2, tint: Color, amount: float) -> void:
	_record(&"burst", 0, {"burst": burst_id, "cell": cell, "direction": direction, "tint": tint, "amount": amount})


func fly(kind: StringName, burst_id: StringName, from_cell: Vector2i, count: int, texture: Texture2D,
		on_landed: Callable) -> bool:
	_record(&"fly", 0, {"kind": kind, "burst": burst_id, "cell": from_cell, "count": count, "texture": texture,
			"made": fly_result})
	if fly_result:
		flights.append(on_landed)
	return fly_result


## Milestone 20 step 4: lands every flight made so far (their callbacks run, in order).
func land_flights() -> void:
	var landing := flights.duplicate()
	flights.clear()
	for callback: Callable in landing:
		if callback.is_valid():
			callback.call()


## Milestone 20 step 4: the burst ids thrown, in order.
func burst_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for entry: Dictionary in calls_of(&"burst"):
		out.append(entry["burst"])
	return out


## Milestone 20 step 5: a dithered fade (a blink, a despawn).
func dither(id: int, out: bool, duration: float) -> void:
	_record(&"dither", id, {"out": out, "duration": duration})


## Milestone 20 step 5: a cast's light flash.
func light_flash(cell: Vector2i, element: StringName, radius_cells: float, duration: float) -> void:
	_record(&"light_flash", 0, {"cell": cell, "element": element, "radius": radius_cells, "duration": duration})


## Milestone 21 step 3: a pile's flare as it first comes into view.
func loot_flare(id: int, rarity: int) -> void:
	_record(&"loot_flare", id, {"rarity": rarity})


func reconcile() -> void:
	_record(&"reconcile", 0, {})
	reconciles += 1


func finish_motions() -> void:
	_record(&"finish_motions", 0, {})


func _move(id: int, cell: Vector2i) -> void:
	if views.has(id):
		views[id]["cell"] = cell


func _record(op: StringName, id: int, fields: Dictionary) -> void:
	var entry := fields.duplicate()
	entry["op"] = op
	entry["id"] = id
	entry["at"] = now
	calls.append(entry)
