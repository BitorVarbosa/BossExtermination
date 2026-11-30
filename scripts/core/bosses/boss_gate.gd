class_name BossGate
extends RefCounted
## The boss's gate state (GDD §12.3 "Gates"): NONE (Morvath, Pyraxis) is always open; INVULNERABLE_UNTIL (Glacius)
## wards the boss with a BossWardPassive until its last structure falls, then revokes it with the "{boss} is
## vulnerable!" banner; ABSENT_UNTIL (The Gleaming One) keeps the boss off the map until its last structure falls,
## then asks for the manifest at the end of that round ([method wants_manifest]; the session spawns it through
## BossSpawn.spawn). Structures tells the gate when a structure falls. Morvath has no gate, so M3a only exercises
## NONE; the other two are kept minimal but correct for M3b. Run state, never saved; the bosses module (B6) owns it.

## The grant token of the ward (GDD §7.12: boss powers from −16000).
const WARD_TOKEN := -16600
## The ANNOUNCE id of the gate opening (Glacius vulnerable, the manifest).
const ANNOUNCE_ID := &"boss_gate_open"

## The gate (an Enums.Gate value).
var gate: int = Enums.Gate.NONE
## The boss's entity id (0 while an ABSENT_UNTIL boss is not spawned).
var boss_id: int = 0
## The boss's definition.
var def: BossDef
## The structures that hold the gate.
var structures: Structures

var _ward: BossWardPassive
var _open: bool = false
var _manifest_due: bool = false


## The gate of [param boss_def] over [param gate_structures], for the boss entity [param boss_entity_id] (0 when it
## is absent). Open at once without a gate or without a standing structure.
static func make(boss_def: BossDef, gate_structures: Structures, boss_entity_id: int) -> BossGate:
	var bg := BossGate.new()
	bg.def = boss_def
	bg.gate = boss_def.gate if boss_def != null else Enums.Gate.NONE
	bg.structures = gate_structures
	bg.boss_id = boss_entity_id
	bg._open = bg.gate == Enums.Gate.NONE or bg._standing() == 0
	return bg


## True when the gate no longer holds the boss back (always for NONE).
func is_open() -> bool:
	return _open


## True once an ABSENT_UNTIL gate opened and the boss has not manifested yet; [method note_manifested] clears it.
func wants_manifest() -> bool:
	return _manifest_due


## The manifest happened (the session spawned the boss as [param entity_id]).
func note_manifested(entity_id: int) -> void:
	_manifest_due = false
	boss_id = entity_id


## Wards the boss of an INVULNERABLE_UNTIL gate that is still closed (a no-op otherwise): grants a BossWardPassive
## under [constant WARD_TOKEN] that reads the standing count for its log line.
func apply(run: RunSession) -> void:
	if gate != Enums.Gate.INVULNERABLE_UNTIL or _open or run == null or run.registry == null:
		return
	var boss := run.registry.get_entity(boss_id)
	if boss == null or boss.passives == null or _ward != null:
		return
	_ward = BossWardPassive.new()
	_ward.id = &"passive.boss_ward"
	_ward.display_name = "Warded"
	if def != null and def.structure != null:
		_ward.structures_name = def.structure.display_name + "s"
	_ward.standing = _standing
	boss.passives.grant(_ward, WARD_TOKEN)


## A gate structure fell (Structures calls it): when it was the last one, the gate opens: an INVULNERABLE_UNTIL boss
## loses its ward and the opening is announced; an ABSENT_UNTIL boss is due to manifest. Returns true when this fall
## opened the gate.
func on_structure_destroyed(run: RunSession) -> bool:
	if _open or _standing() > 0:
		return false
	_open = true
	if gate == Enums.Gate.INVULNERABLE_UNTIL:
		var boss := run.registry.get_entity(boss_id) if run != null and run.registry != null else null
		if boss != null and boss.passives != null and _ward != null:
			boss.passives.revoke(WARD_TOKEN)
		_ward = null
		if run != null and run.recorder != null and def != null:
			var text := "%s is vulnerable!" % def.display_name
			var banner := VisualEvent.announce(ANNOUNCE_ID, text)
			banner.boss = true
			banner.color = def.color
			run.recorder.emit(banner)
			run.recorder.emit(VisualEvent.log_line(text, VisualEvent.TONE_PROGRESS))
	elif gate == Enums.Gate.ABSENT_UNTIL:
		_manifest_due = true
	return true


# How many gate structures stand.
func _standing() -> int:
	return structures.standing_count() if structures != null else 0
