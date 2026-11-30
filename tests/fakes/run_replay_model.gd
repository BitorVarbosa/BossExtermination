class_name RunReplayModel
extends RefCounted
## A model of the replay's set of entity views, fed with every batch of a run in order (M10 run, review and
## integration; ARCHITECTURE §6.2, §7.10; DECISIONS T6, P1; UI_DESIGN 8.1 rule 6). The replay creates and frees views
## only through SPAWN, DESPAWN and DEATH, and drops every view of the old floor at a batch's floor change; the model
## applies the same rules and checks that the core never asks the replay for a view it cannot have:
## - a SPAWN names an id without a view (no double spawn);
## - a motion or a structural beat (MOVE, LUNGE, PROJECTILE, TELEPORT, CAST, OPEN, ATTACH, PICKUP, LEVEL_UP, DESPAWN,
##   DEATH) names an entity whose view exists at that moment, and an interaction bump or a PICKUP names a source that
##   has (or just had) one;
## - feedback (NUMBER, POPUP, SHAKE, FLASH, HP, MANA, CONDITIONS, DETACH, an alert's LOG line) names an entity whose
##   view exists or was freed earlier in the same batch (a vanishing victim's "+N XP" and its auras' DETACH follow its
##   DEATH), never one of an old floor after the floor change, nor one from an earlier batch;
## and after every batch (the replay's reconciliation) the views are exactly the entities standing on the run's
## current floor. Pure: it reads the batches and the run, never changes them.

## The ids that have a view now, in creation order.
var views: Dictionary[int, bool] = {}

# The ids whose view was freed in the batch being applied (DESPAWN, DEATH with int_value 0).
var _freed: Dictionary[int, bool] = {}


## Applies [param batch] (a round's, or the opening batch) event by event, appending to [param problems] (each prefixed
## with [param where]) every event that names a view the replay cannot have at that point.
func apply_batch(batch: VisualBatch, problems: PackedStringArray, where: String) -> void:
	if batch == null:
		return
	_freed.clear()
	for i in batch.events.size():
		if batch.floor_changed and i == batch.floor_change_at:
			_drop_floor()
		for ev: VisualEvent in _flatten(batch.events[i]):
			_apply(ev, problems, where)
	if batch.floor_changed and batch.floor_change_at >= batch.events.size():
		_drop_floor()
	_freed.clear()


## Appends to [param problems] the difference between the views and the entities standing on [param run]'s current
## floor (every entity the replay must show, corpses, piles and props included): what reconciliation would have to
## create or free because no event did.
func check_against(run: RunSession, problems: PackedStringArray, where: String) -> void:
	if run.current_floor == null:
		return
	var standing: Dictionary[int, bool] = {}
	for e: Entity in run.current_floor.occupancy.entities():
		if e.life == Enums.LifeState.REMOVED:
			continue
		standing[e.id] = true
		if not views.has(e.id):
			problems.append("%s: #%d %s stands on the floor without a view (no SPAWN)" % [where, e.id, _name_of(run, e.id)])
	for id: int in views:
		if not standing.has(id):
			problems.append("%s: #%d %s has a view but is not on the floor (no DESPAWN or DEATH)" % [where, id,
				_name_of(run, id)])


func _apply(ev: VisualEvent, problems: PackedStringArray, where: String) -> void:
	var id := ev.entity_id
	match ev.kind:
		Enums.VisualKind.SPAWN:
			if views.has(id):
				problems.append("%s: %s spawns a view that already exists" % [where, ev])
			views[id] = true
			_freed.erase(id)
		Enums.VisualKind.DESPAWN:
			_need_view(ev, id, problems, where)
			_free(id)
		Enums.VisualKind.DEATH:
			_need_view(ev, id, problems, where)
			if ev.int_value == 0:
				_free(id)
		Enums.VisualKind.MOVE, Enums.VisualKind.PROJECTILE, Enums.VisualKind.TELEPORT, Enums.VisualKind.OPEN, \
				Enums.VisualKind.ATTACH, Enums.VisualKind.LEVEL_UP, Enums.VisualKind.CAST:
			_need_view(ev, id, problems, where)
		Enums.VisualKind.LUNGE:
			_need_view(ev, id, problems, where)
			if ev.tag == VisualEvent.BUMP_TAG and ev.target_id != 0 and not views.has(ev.target_id):
				problems.append("%s: %s bumps #%d, which has no view" % [where, ev, ev.target_id])
		Enums.VisualKind.PICKUP:
			_need_view(ev, id, problems, where)
			if ev.target_id != 0 and not views.has(ev.target_id) and not _freed.has(ev.target_id):
				problems.append("%s: %s takes from #%d, which has no view" % [where, ev, ev.target_id])
		Enums.VisualKind.NUMBER, Enums.VisualKind.POPUP, Enums.VisualKind.SHAKE, Enums.VisualKind.FLASH, \
				Enums.VisualKind.HP, Enums.VisualKind.MANA, Enums.VisualKind.CONDITIONS, Enums.VisualKind.DETACH, \
				Enums.VisualKind.LOG:
			if id != 0 and not views.has(id) and not _freed.has(id):
				problems.append("%s: %s names #%d, which has no view" % [where, ev, id])


func _need_view(ev: VisualEvent, id: int, problems: PackedStringArray, where: String) -> void:
	if not views.has(id):
		problems.append("%s: %s needs the view of #%d, which does not exist" % [where, ev, id])


func _free(id: int) -> void:
	views.erase(id)
	_freed[id] = true


# A floor change drops every view of the old floor (and forgets what was freed there).
func _drop_floor() -> void:
	views.clear()
	_freed.clear()


static func _flatten(ev: VisualEvent) -> Array[VisualEvent]:
	var out: Array[VisualEvent] = []
	if ev == null:
		return out
	out.append(ev)
	for child: VisualEvent in ev.impacts:
		out.append_array(_flatten(child))
	return out


static func _name_of(run: RunSession, id: int) -> String:
	var e := run.registry.find_any(id) if run.registry != null else null
	return e.display_name() if e != null else "?"
