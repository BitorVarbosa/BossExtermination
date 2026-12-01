class_name HudThreats
extends RefCounted
## BE phase D4 (GDD §18.8 "Budgets"): the threat answers of one HUD refresh, asked of the core once and shared by every
## part that shows them: the HP bar's threat stripe (RunQueries.incoming_if_wait), the In-view rows' threat chips and the
## edge arrows' threat numbers (RunQueries.threat_of). Before D4 a refresh asked RunQueries for the same creature's
## threat up to five times (the stripe, the row, and the edge arrows three times through the chip's re-placement); each
## answer refreshes the creature's brain and previews its attacks, so in a busy fight most of the HUD's 7-11 ms per round
## went into asking the same question again.
##
## Why it is exact: the core answers are pure reads of the simulation (the brain is only refreshed, M9's rule), and the
## memo lives only inside one refresh pass ([method begin] … [method end]), during which nothing changes the run.
## Outside a pass (a death beat dropping a row mid-replay, an arrow appearing between refreshes) every question goes to
## the core as before. incoming_if_wait's parts are threat_of's own answers for the damaging creatures (RunQueries
## documents them as [method RunQueries.threat_of]'s {kind, damage, skill}), so they seed the memo; the others are asked
## once, and only when a row or an arrow shows them.

var _run: RunSession = null
var _open: bool = false
var _memo: Dictionary[int, Dictionary] = {}
var _incoming: Dictionary = {}
var _has_incoming: bool = false
# How many core answers were asked since the last begin (tests and the D4 profile).
var _asked: int = 0


## Starts a refresh pass on [param run]: answers are kept until [method end].
func begin(run: RunSession) -> void:
	_run = run
	_open = true
	_memo.clear()
	_incoming = {}
	_has_incoming = false
	_asked = 0


## Ends the pass: the answers are forgotten and every later question goes to the core.
func end() -> void:
	_open = false
	_memo.clear()
	_incoming = {}
	_has_incoming = false


## Whether a pass is open.
func is_open() -> bool:
	return _open


## RunQueries.incoming_if_wait ({total, parts}) of [param run] (the pass's run inside a pass, asked once there).
func incoming(run: RunSession = null) -> Dictionary:
	if not _open:
		_asked += 1
		var target := run if run != null else _run
		return target.queries.incoming_if_wait() if target != null and target.queries != null else _empty()
	if _has_incoming:
		return _incoming
	_has_incoming = true
	_incoming = _empty()
	if _run == null or _run.queries == null:
		return _incoming
	_incoming = _run.queries.incoming_if_wait()
	_asked += 1
	for part: Dictionary in _incoming.get("parts", []):
		if part.get("kind", &"") == RunQueries.THREAT_TICK:
			continue
		var id := int(part.get("id", 0))
		if id != 0 and not _memo.has(id):
			_memo[id] = {"kind": part.get("kind", &""), "damage": float(part.get("damage", 0.0)),
					"skill": part.get("skill")}
	return _incoming


## RunQueries.threat_of([param entity_id]) of [param run] (the pass's run inside a pass, asked at most once there).
func of(entity_id: int, run: RunSession = null) -> Dictionary:
	if not _open:
		var target := run if run != null else _run
		if target == null or target.queries == null or entity_id == 0:
			return {}
		_asked += 1
		return target.queries.threat_of(entity_id)
	if _memo.has(entity_id):
		return _memo[entity_id]
	var answer: Dictionary = {}
	if _run != null and _run.queries != null and entity_id != 0:
		answer = _run.queries.threat_of(entity_id)
		_asked += 1
	_memo[entity_id] = answer
	return answer


## The total of [method incoming] (the HP bar's threat stripe); 0 for a dead or missing hero.
func incoming_total(run: RunSession = null) -> float:
	var target := run if run != null else _run
	if target == null or target.player == null or not target.player.is_alive():
		return 0.0
	return float(incoming(run).get("total", 0.0))


## How many core answers were asked since the last [method begin] (tests).
func asked() -> int:
	return _asked


static func _empty() -> Dictionary:
	var parts: Array[Dictionary] = []
	return {"total": 0.0, "parts": parts}
