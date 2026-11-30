class_name PartyOrders
extends RefCounted
## The orders and stances of a run's members (DECISIONS GU21; ARCHITECTURE §20.6), keyed by member entity id. An
## order is free (G20) and applies from the member's next decision. Attack remembers the order it replaced: the
## previous order returns when the target dies or stays lost for [constant LOST_TURNS] decisions. Regroup becomes
## Follow once the member is adjacent to the hero, Go to (phase 3) becomes Hold on its cell. Pure state: the
## CompanionBrain reads it and reports arrivals and lost targets; RunSession.order writes it.
##
## Addition (DECISIONS MS5; ARCHITECTURE §45.2): each member may also hold one cast request beside its order (a skill
## and its target, RunSession.request_cast), which the brain casts, walks toward or waits on, then drops.

## Proposed: the decisions an Attack target may stay unperceived before the previous order returns (GU21).
const LOST_TURNS := 10
## Proposed: no cell (an order without an anchor).
const NO_CELL := Vector2i(-1, -1)
## Addition (DECISIONS MS5): the decisions a cast request may wait (a cooldown, the walk into reach) before it lapses.
const REQUEST_TURNS := 10

var _order: Dictionary[int, int] = {}
var _target: Dictionary[int, int] = {}
var _anchor: Dictionary[int, Vector2i] = {}
var _previous: Dictionary[int, int] = {}
var _lost: Dictionary[int, int] = {}
var _stance: Dictionary[int, int] = {}
# Member entity id -> the enemy ids the party knew when its Scout order was given (GU21's phase-3 note).
var _scout_known: Dictionary[int, Dictionary] = {}
# Addition (DECISIONS MS5): member entity id -> its cast request ([method request_of]).
var _request: Dictionary[int, Dictionary] = {}


## The order of member [param member_id] (Enums.CompanionOrder; FOLLOW by default).
func order_of(member_id: int) -> int:
	return _order.get(member_id, Enums.CompanionOrder.FOLLOW)


## The entity id an Attack order aims at (0 = none).
func target_of(member_id: int) -> int:
	return _target.get(member_id, 0)


## The order's cell: where Hold stands, where Go to walks, the last known cell of an Attack target ([constant NO_CELL]
## = none).
func anchor_of(member_id: int) -> Vector2i:
	return _anchor.get(member_id, NO_CELL)


## The stance of member [param member_id] (Enums.Stance; DEFENSIVE by default, GU21).
func stance_of(member_id: int) -> int:
	return _stance.get(member_id, Enums.Stance.DEFENSIVE)


## Gives [param order] to member [param member_id] with its target [param target_id] (Attack) and its cell
## [param cell] (Hold, Go to). An Attack keeps the order it replaced (an Attack replacing an Attack keeps the first
## one's) so it can return; any other order forgets it.
func give(member_id: int, order: int, target_id: int = 0, cell: Vector2i = NO_CELL) -> void:
	var current := order_of(member_id)
	if order == Enums.CompanionOrder.ATTACK:
		if current != Enums.CompanionOrder.ATTACK:
			_previous[member_id] = current
	else:
		_previous.erase(member_id)
	_order[member_id] = order
	_target[member_id] = target_id
	_anchor[member_id] = cell
	_lost[member_id] = 0


## The enemy ids the party knew when [param member_id]'s Scout order was given (an enemy outside it is a sighting).
func scout_known(member_id: int) -> Dictionary:
	return _scout_known.get(member_id, {})


## Remembers [param known] (enemy id -> true) as what the party knew when [param member_id] was sent to scout.
func set_scout_known(member_id: int, known: Dictionary) -> void:
	_scout_known[member_id] = known.duplicate()


## Sets the stance of member [param member_id] (phase 3).
func set_stance(member_id: int, stance: int) -> void:
	_stance[member_id] = stance


## Moves the order's cell (an Attack target's last known cell) without changing the order.
func set_anchor(member_id: int, cell: Vector2i) -> void:
	_anchor[member_id] = cell


## The Attack target of [param member_id] was perceived this decision: the lost count starts again.
func on_target_seen(member_id: int) -> void:
	_lost[member_id] = 0


## The Attack target of [param member_id] was not perceived this decision; true when it has now been lost for
## [constant LOST_TURNS] decisions and the previous order returned.
func on_target_lost(member_id: int) -> bool:
	_lost[member_id] = int(_lost.get(member_id, 0)) + 1
	if int(_lost[member_id]) < LOST_TURNS:
		return false
	end_attack(member_id)
	return true


## Ends an Attack order (its target died or was lost): the previous order returns (Follow when there was none; a
## previous Hold keeps no cell, so it holds where it stands).
func end_attack(member_id: int) -> void:
	var previous: int = _previous.get(member_id, Enums.CompanionOrder.FOLLOW)
	_previous.erase(member_id)
	_order[member_id] = previous
	_target[member_id] = 0
	_anchor[member_id] = NO_CELL
	_lost[member_id] = 0


## Member [param member_id] reached its order's goal at [param cell]: Regroup becomes Follow, Go to becomes Hold
## there.
func on_arrived(member_id: int, cell: Vector2i) -> void:
	match order_of(member_id):
		Enums.CompanionOrder.REGROUP:
			give(member_id, Enums.CompanionOrder.FOLLOW)
		Enums.CompanionOrder.GO_TO:
			give(member_id, Enums.CompanionOrder.HOLD, 0, cell)


## Every member back to Follow (a new floor: no cell or target of the old one means anything there). Stances stay.
## Addition (DECISIONS MS5): cast requests go too.
func reset_orders() -> void:
	_order.clear()
	_target.clear()
	_anchor.clear()
	_previous.clear()
	_lost.clear()
	_scout_known.clear()
	_request.clear()


# --- cast requests (DECISIONS MS4, MS5; ARCHITECTURE §45.2) ----------------------------------------------------------

## Addition (MS5): asks member [param member_id] to cast [param skill] on the entity [param target_id] (0 for a self
## skill), last seen on [param cell]; it replaces the member's earlier request. The order stays as it is.
func request_cast(member_id: int, skill: SkillDef, target_id: int = 0, cell: Vector2i = NO_CELL) -> void:
	_request[member_id] = {"skill": skill, "target": target_id, "cell": cell, "waited": 0}


## Addition (MS5): the request of [param member_id]: [code]{"skill": SkillDef, "target": int, "cell": Vector2i,
## "waited": int}[/code], or [code]{}[/code] without one. A copy.
func request_of(member_id: int) -> Dictionary:
	var request: Dictionary = _request.get(member_id, {})
	return request.duplicate()


## Addition (MS5): true while [param member_id] has a request waiting.
func has_request(member_id: int) -> bool:
	return _request.has(member_id)


## Addition (MS5): drops the request of [param member_id] (cast, cancelled, lapsed, or the member fell).
func cancel_request(member_id: int) -> void:
	_request.erase(member_id)


## Addition (MS5): the request's target was seen on [param cell] this decision.
func set_request_cell(member_id: int, cell: Vector2i) -> void:
	if _request.has(member_id):
		_request[member_id]["cell"] = cell


## Addition (MS5): the request of [param member_id] waited one more decision; true when it has now waited
## [constant REQUEST_TURNS] decisions, and it is dropped.
func on_request_waited(member_id: int) -> bool:
	if not _request.has(member_id):
		return false
	var waited := int(_request[member_id]["waited"]) + 1
	_request[member_id]["waited"] = waited
	if waited < REQUEST_TURNS:
		return false
	_request.erase(member_id)
	return true
