class_name DeathWardPassive
extends PassiveDef
## A death ward (GDD §7.12, §5.3, §12.7): the first damage that would empty the host's HP leaves it alive instead and
## spends a charge; for the rest of that round further lethal damage also leaves it at 1 HP (nothing is removed at
## 1 HP or less). It answers the victim's WILL_TAKE_LETHAL hook (HookRegistry) by setting DamageContext.survive_hp, the
## stage the damage pipeline added for it (GDD §7.2 stage 9): 1 HP, or [member revive_fraction] of Max HP (the damage
## pipeline heals the host up to it after the commit). Several wards on one host spend oldest first: the first ward
## that sets survive_hp wins and the later ones stand down. A FOUNTAIN ward is recharged by drinking (GDD §13.7:
## [method recharge_all]); a NEVER ward is spent for good. Users: the Warden's Second Wind (GDD §5.3), Morvath's Expert
## rule Undying ([member revive_fraction] 0.5, [member requires_structure], [member cleanse_on_save]) and, outside
## M3a, the Crown of Survival.
##
## The definition stays stateless content: each host's charges and its "saved this round" mark live in
## Entity.passive_state under this passive's id ([method state_of]). BE phase B0 wrote the fields and signatures; the
## bosses module (B6) implemented them. B2's data uses it (Second Wind), B5's fountain calls [method recharge_all] and
## [method spent_count].

## The popup colour of a save (GDD §15: the warning gold of a saved life).
const SAVE_COLOR := Color(1.0, 0.82, 0.35)
## The ANNOUNCE id of a boss saved by its ward (Undying's banner, "MORVATH RISES AGAIN").
const ANNOUNCE_ID := &"boss_undying"
## The key of a host's charges left in its state (Entity.passive_state[id]).
const LEFT := &"left"
## The key of the round the ward last saved the host (-1: never) in its state.
const SAVED_ROUND := &"saved_round"

## Charges while full (Second Wind 1).
@export var charges: int = 1
## When a spent charge comes back (an Enums.WardRecharge value).
@export var recharge: Enums.WardRecharge = Enums.WardRecharge.FOUNTAIN
## The share of Max HP the host is left at when the ward saves it; 0 = 1 HP (Second Wind). Morvath's Undying: 0.5.
@export var revive_fraction: float = 0.0
## True when the ward works only while one of the boss's structures stands (Undying).
@export var requires_structure: bool = false
## True when saving the host also clears its harmful conditions (Undying).
@export var cleanse_on_save: bool = false
## The popup over the host when it saves it ("SECOND WIND", "SURVIVED", "MORVATH RISES AGAIN").
@export var popup_text: String = ""
## The message-log line when it saves the host ("Second Wind! You cling to life.").
@export var save_line: String = ""


## Registers the WILL_TAKE_LETHAL handler (MODIFY band) on the host for the grant [param token] and gives a host met for
## the first time its full charges (a host that already holds this ward's state keeps it: a re-grant never refills).
func grant(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null:
		return
	state_of(host)
	var source: Object = host.passives.source_for(token) if host.passives != null else null
	host.hooks.add(HookRegistry.WILL_TAKE_LETHAL, HookRegistry.MODIFY, _on_lethal.bind(host), source)


## Removes the handler registered for [param token] (the host keeps its charges' state).
func revoke(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	if source != null:
		host.hooks.remove_source(source)


## The state of this ward on [param host] (created full on first use): {left: charges left, saved_round: the round it
## last saved the host, -1 = never}. Empty for a null host.
func state_of(host: Entity) -> Dictionary:
	if host == null:
		return {}
	var key := state_key()
	var value: Variant = host.passive_state.get(key)
	if value is Dictionary:
		return value as Dictionary
	var fresh := {LEFT: maxi(0, charges), SAVED_ROUND: -1}
	host.passive_state[key] = fresh
	return fresh


## The key of this ward's state in Entity.passive_state: its id (a ward made in code without one: its instance).
func state_key() -> StringName:
	if not id.is_empty():
		return id
	return StringName("death_ward#%d" % get_instance_id())


## The charges [param host] has left of this ward.
func charges_left(host: Entity) -> int:
	return int(state_of(host).get(LEFT, 0))


## True when the ward would save [param host] now: a charge left and, for [member requires_structure], one of its
## boss's structures standing in [param run] (any structure when the host is no boss).
func is_ready(host: Entity, run: RunSession) -> bool:
	if charges_left(host) <= 0:
		return false
	return not requires_structure or structure_stands(host, run)


## "Survives one lethal hit (1 charge)" / "Revives at 50% HP once" (UI_DESIGN 28.4).
func line() -> String:
	if revive_fraction > 0.0:
		return "Revives at %d%% HP once" % roundi(revive_fraction * 100.0)
	return "Survives a lethal hit (%d %s)" % [charges, "charge" if charges == 1 else "charges"]


## Restores every spent FOUNTAIN charge of every DeathWardPassive on [param host] and returns how many came back
## (GDD §13.7: a fountain drink; B5 calls it). NEVER wards stay spent.
static func recharge_all(host: Entity) -> int:
	var restored := 0
	for ward: DeathWardPassive in _wards_of(host):
		if ward.recharge != Enums.WardRecharge.FOUNTAIN:
			continue
		var state := ward.state_of(host)
		var left := int(state.get(LEFT, 0))
		var full := maxi(0, ward.charges)
		if left < full:
			restored += full - left
			state[LEFT] = full
	return restored


## The spent FOUNTAIN charges of every DeathWardPassive on [param host] (GDD §13.7: a drink is refused only when none
## is spent and nothing else needs restoring; B5 calls it).
static func spent_count(host: Entity) -> int:
	var spent := 0
	for ward: DeathWardPassive in _wards_of(host):
		if ward.recharge == Enums.WardRecharge.FOUNTAIN:
			spent += maxi(0, ward.charges - ward.charges_left(host))
	return spent


## True when one of [param host]'s boss structures stands in [param run]: a living structure whose StructureDef hunts
## for the host's boss (StructureDef.hunt_for), or any living structure when the host is no boss or the structure
## names no boss. False without a run or a registry.
static func structure_stands(host: Entity, run: RunSession) -> bool:
	if run == null or run.registry == null:
		return false
	var boss_id: StringName = host.boss_def.id if host != null and host.boss_def != null else &""
	for e: Entity in run.registry.live():
		if not e.is_alive() or e.structure_def == null:
			continue
		var hunts := e.structure_def.hunt_for
		if boss_id.is_empty() or hunts.is_empty() or hunts.has(boss_id):
			return true
	return false


# The WILL_TAKE_LETHAL handler: within the round of a save, the 1-HP floor; else a ready ward spends a charge.
func _on_lethal(ctx_object: Object, host: Entity) -> void:
	var ctx := ctx_object as DamageContext
	if ctx == null or ctx.cancelled or ctx.survive_hp >= 0.0 or host == null or not host.is_alive():
		return
	if host.stats == null or host.stats.hp == null:
		return
	var state := state_of(host)
	var round_index := _round_of(ctx.run)
	if round_index >= 0 and int(state.get(SAVED_ROUND, -1)) == round_index:
		ctx.survive_hp = minf(1.0, host.stats.hp.current) if host.stats.hp.current > 0.0 else 1.0
		ctx.survived_by = self
		return
	if not is_ready(host, ctx.run):
		return
	state[LEFT] = int(state.get(LEFT, 0)) - 1
	state[SAVED_ROUND] = round_index
	if revive_fraction > 0.0:
		ctx.survive_hp = maxf(1.0, roundf(host.stats.hp.maximum() * revive_fraction))
	else:
		ctx.survive_hp = minf(1.0, host.stats.hp.current) if host.stats.hp.current > 0.0 else 1.0
	ctx.survived_by = self
	if cleanse_on_save and host.conditions != null:
		host.conditions.cleanse(true)
	_record_save(host, ctx.run)


# The save's popup over the host, its banner when the host is a boss, and its log line.
func _record_save(host: Entity, run: RunSession) -> void:
	if run == null or run.recorder == null:
		return
	if not popup_text.is_empty():
		var popup := VisualEvent.popup(host.id, host.cell, popup_text, SAVE_COLOR)
		popup.tag = CombatText.POPUP_WORD
		run.recorder.emit(popup)
		if host.boss_def != null:
			var banner := VisualEvent.announce(ANNOUNCE_ID, popup_text)
			banner.entity_id = host.id
			banner.boss = true
			banner.color = host.boss_def.color
			run.recorder.emit(banner)
	if not save_line.is_empty():
		var tone := VisualEvent.TONE_DANGER if host.boss_def != null else VisualEvent.TONE_PROGRESS
		run.recorder.emit(VisualEvent.log_line(save_line, tone))


# The round being resolved in [param run], or -1 without a turn system (no rest-of-round floor then).
static func _round_of(run: RunSession) -> int:
	if run == null or run.turns == null:
		return -1
	return run.turns.round_index


# Every DeathWardPassive granted on [param host], in grant order (one entry per grant).
static func _wards_of(host: Entity) -> Array[DeathWardPassive]:
	var out: Array[DeathWardPassive] = []
	if host == null or host.passives == null:
		return out
	for def: PassiveDef in host.passives.granted():
		var ward := def as DeathWardPassive
		if ward != null and not out.has(ward):
			out.append(ward)
	return out
