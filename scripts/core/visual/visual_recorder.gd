class_name VisualRecorder
extends RefCounted
## Collects the visual events of a round in simulation order (ARCHITECTURE §6.2): every visible change is recorded the
## moment it happens, so the replay order is the simulation order. Cast scopes form a stack, and an impact carrier (a
## LUNGE or PROJECTILE) nests the cast's later events into its impacts. This replaces Unity's global mutable visual
## sink with explicit, always-balanced scopes (combat_stats spec §3.4, §9; skills spec §3.9). The turn system marks
## where each actor's turn starts (ARCHITECTURE §16), so the batch knows its turns. Owned by RunSession.
##
## Usage: begin_round(); per actor begin_turn(id); emit(...) as things happen; a cast wraps its effects in
## begin_cast() ... end_cast() (in every path) and calls set_carrier(motion) after emitting its motion; at the end of
## the round take_batch().

# Top-level events recorded since the last take_batch().
var _events: Array[VisualEvent] = []
# One entry per open cast scope: that scope's impact carrier, or null.
var _carriers: Array[VisualEvent] = []
# Where each turn starts in _events, and who acts in it (VisualBatch.turn_bounds / turn_actors).
var _turn_bounds: PackedInt32Array = PackedInt32Array()
var _turn_actors: PackedInt32Array = PackedInt32Array()
var _floor_changed: bool = false
var _floor_change_at: int = -1


## Starts a round. Events recorded since the last [method take_batch] are kept (nothing is lost); cast scopes left
## open by a bug are reported (push_error) and closed.
func begin_round() -> void:
	_close_open_scopes("begin_round")


## Marks the start of a turn of entity [param actor_id] (ARCHITECTURE §16): the next top-level event is its first.
## One turn per actor per round, in acting order, then the hero's start-of-turn tick. A turn cannot start inside a
## cast scope: open scopes are reported (push_error) and closed.
func begin_turn(actor_id: int) -> void:
	# D1 (GDD §18.8): the open-scope check inline (every actor's turn starts here).
	if not _carriers.is_empty():
		_close_open_scopes("begin_turn")
	_turn_bounds.append(_events.size())
	_turn_actors.append(actor_id)


## Records [param ev] into the impacts of the innermost active carrier, else at the top level of the round. A null
## event is ignored. An event is never nested into itself: emitting a motion after making it the carrier (either
## order works) puts it where the enclosing scope's events go.
func emit(ev: VisualEvent) -> void:
	if ev == null:
		return
	for i in range(_carriers.size() - 1, -1, -1):
		var carrier := _carriers[i]
		if carrier != null and carrier != ev:
			carrier.impacts.append(ev)
			return
	_events.append(ev)


## Opens a cast scope (CastExecutor) with no carrier: its events go where the enclosing scope's go. Every path must
## close it with [method end_cast].
func begin_cast() -> void:
	_carriers.append(null)


## Closes the innermost cast scope and drops its carrier; an unbalanced call is a programmer error (push_error).
func end_cast() -> void:
	if _carriers.is_empty():
		push_error("VisualRecorder.end_cast without begin_cast")
		return
	_carriers.pop_back()


## Makes [param motion_ev] the carrier of the innermost cast scope: later emits of the cast nest into its impacts
## (Unity's impact carrier). Null clears the carrier, so a second motion of the same cast can be emitted at the cast's
## top level before it becomes the carrier. Outside a cast scope: push_error.
func set_carrier(motion_ev: VisualEvent) -> void:
	if _carriers.is_empty():
		push_error("VisualRecorder.set_carrier outside a cast scope")
		return
	_carriers[_carriers.size() - 1] = motion_ev


## Returns the recorded events, turn bounds and floor-change mark as a batch and starts empty. The caller sets the
## batch's round_index and floor_index. Scopes still open are reported (push_error) and closed.
func take_batch() -> VisualBatch:
	_close_open_scopes("take_batch")
	var batch := VisualBatch.new()
	batch.events = _events
	batch.floor_changed = _floor_changed
	batch.floor_change_at = _floor_change_at
	batch.turn_bounds = _turn_bounds
	batch.turn_actors = _turn_actors
	_events = []
	_turn_bounds = PackedInt32Array()
	_turn_actors = PackedInt32Array()
	_floor_changed = false
	_floor_change_at = -1
	return batch


## BE phase B7a (GDD §18.3 "Unseen beats take no time"): stamps every event recorded since the last
## [method take_batch] with VisualEvent.seen through [param view] (the hero's view before and after the round,
## SeenStamp). WorldSession calls it at the round's close, right before [method take_batch]. Null does nothing (every
## event stays seen, as in DD's run).
func stamp_seen(view: SeenStamp) -> void:
	if view != null:
		view.stamp(_events, _turn_bounds, _turn_actors)


## Proposed: marks that the floor changes at this point (a descend, ARCHITECTURE §7.10): the next batch has
## floor_changed set and floor_change_at = the number of top-level events recorded before the mark.
func mark_floor_changed() -> void:
	_floor_changed = true
	_floor_change_at = _events.size()


## Proposed: the number of open cast scopes (0 between actions; tests assert the balance).
func cast_depth() -> int:
	return _carriers.size()


## Proposed: the number of top-level events recorded since the last [method take_batch].
func event_count() -> int:
	return _events.size()


# Reports and closes cast scopes a caller left open (a missing end_cast is a programmer error).
func _close_open_scopes(where: String) -> void:
	if _carriers.is_empty():
		return
	push_error("VisualRecorder.%s: %d cast scope(s) left open" % [where, _carriers.size()])
	_carriers.clear()
