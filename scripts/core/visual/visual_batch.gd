class_name VisualBatch
extends RefCounted
## The visual events of one resolved round (or of the run's opening), handed to the presentation by
## RunSession.round_resolved and replayed in order (ARCHITECTURE §6.2; DECISIONS P1). It carries its turn boundaries
## (ARCHITECTURE §16, UI_DESIGN 8.1): turn 0 is the hero's action, then every other actor's turn in initiative order
## (each starting with its start-of-turn tick), and last the hero's start-of-turn tick, so the replay can build its
## move wave and play the hero's tick as feedback. A batch that crossed a descend says so, so the replay drops the old
## floor's views before the new floor's spawns play (ARCHITECTURE §7.10).

## The round this batch resolved (the opening batch: 0).
var round_index: int = 0
## The floor the batch ends on.
var floor_index: int = 0
## Top-level events in simulation order (motions carry their impacts).
var events: Array[VisualEvent] = []
## True when a descend happened in this round.
var floor_changed: bool = false
## Proposed: the index in [member events] of the first event recorded on the new floor (-1 when the floor did not
## change).
var floor_change_at: int = -1
## The index in [member events] where each turn starts, ascending (VisualRecorder.begin_turn); events before the
## first bound belong to no turn (the opening batch's spawns). A turn may be empty (two equal bounds).
var turn_bounds: PackedInt32Array = PackedInt32Array()
## The acting entity's id of each turn, index-aligned with [member turn_bounds].
var turn_actors: PackedInt32Array = PackedInt32Array()


## Proposed: true when the batch holds no event.
func is_empty() -> bool:
	return events.is_empty()


## Proposed: every event depth-first, each followed by its impacts (recursively); for tests and logs.
func flattened() -> Array[VisualEvent]:
	var out: Array[VisualEvent] = []
	for ev: VisualEvent in events:
		_flatten_into(ev, out)
	return out


## Proposed: the number of turns recorded (the size of [member turn_bounds]).
func turn_count() -> int:
	return turn_bounds.size()


## Proposed: the index in [member events] of the first event of [param turn] ([member events].size() for an unknown
## turn).
func turn_start(turn: int) -> int:
	if turn < 0 or turn >= turn_bounds.size():
		return events.size()
	return clampi(turn_bounds[turn], 0, events.size())


## Proposed: the index in [member events] just after the last event of [param turn] (the next turn's start, or the
## end of the batch).
func turn_end(turn: int) -> int:
	if turn < 0 or turn >= turn_bounds.size():
		return events.size()
	if turn + 1 < turn_bounds.size():
		return clampi(turn_bounds[turn + 1], 0, events.size())
	return events.size()


## Proposed: the top-level events of [param turn], in order (a new array; empty for an unknown turn).
func turn_events(turn: int) -> Array[VisualEvent]:
	var out: Array[VisualEvent] = []
	for i in range(turn_start(turn), turn_end(turn)):
		out.append(events[i])
	return out


## Proposed: the turn holding the top-level event [param event_index]: the last turn starting at or before it, or -1
## before the first turn.
func turn_of(event_index: int) -> int:
	var found := -1
	for t in turn_bounds.size():
		if turn_bounds[t] <= event_index:
			found = t
		else:
			break
	return found


static func _flatten_into(ev: VisualEvent, out: Array[VisualEvent]) -> void:
	if ev == null:
		return
	out.append(ev)
	for child: VisualEvent in ev.impacts:
		_flatten_into(child, out)
