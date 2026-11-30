class_name HotbarModel
extends RefCounted
## The hotbar's bindings, a profile preference (DECISIONS U4, S8, G25; UI_DESIGN 3.5): nine entries, each a skill id or
## an item id (items bind by id and use the stack in the lowest bag slot), swaps and replacements, the seeding of a
## profile without a bar (the kit's non-basic skills in order, the first healing potion in 9) and the auto-placement of
## new skills. Every change is written into the run's profile prefs at once.
## Shared by the HUD (M13), the windows (M14) and play (M15) through WorldContext.hotbar.
##
## Saving: [method bind_profile] (the HUD calls it in its bind) makes every change write the list into the profile's
## prefs (nothing reaches a file since BE phase A2 removed the saves). Without a bound profile the model only changes in
## memory (tests, tools). Basic attacks are never bound (they are bump and click actions).

## Proposed: A binding changed (the hotbar and the Skills tab's key caps refresh).
signal changed

## Proposed: The number of slots: the digits 1-9 (InventoryLimits.hotbar_slots).
const SLOT_COUNT := 9

## Proposed: An entry that binds a skill id.
const KIND_SKILL := &"skill"

## Proposed: An entry that binds an item id.
const KIND_ITEM := &"item"

## Proposed: The key of PlayerProfile.prefs holding the list (ARCHITECTURE §12).
const PREFS_KEY := "hotbar"

## Proposed addition: The slot the first healing potion is seeded into (slot 9, UI_DESIGN 3.5).
const POTION_SLOT := 8

## Proposed addition: The refusal of an item that cannot go on the bar (UI_DESIGN 6.6).
const NOT_BINDABLE_REASON := "Only skills and usable items go on the hotbar."

var _slots: Array[Dictionary] = []
var _profile: PlayerProfile = null
# BE phase C3 (GDD §8.8): a hunt's bar is its HeroState's: the model mirrors it and writes through the session's free
# commands (hotbar_bind, hotbar_unbind).
var _session: WorldSession = null
var _pushing: bool = false


func _init() -> void:
	_slots.resize(SLOT_COUNT)
	for i in SLOT_COUNT:
		_slots[i] = {}


## Proposed: Reads profile.prefs.hotbar (JSON-normalised: ids and kinds are Strings, an empty slot is null); a profile
## without one is seeded from the run's loadout (the hero's non-basic skills in order, then the first healing potion of
## the bag in slot 9). Entries whose id no longer resolves are dropped. Emits changed; never saves.
func load_from(profile: PlayerProfile, run: RunSession) -> void:
	for i in SLOT_COUNT:
		_slots[i] = {}
	var hunt := run as WorldSession
	if hunt != null and hunt.hero_state != null:
		_bind_hunt(hunt)
		return
	var prefs: Variant = profile.prefs.get(PREFS_KEY) if profile != null else null
	if prefs is Array:
		var list: Array = prefs
		for i in mini(list.size(), SLOT_COUNT):
			var parsed := _parse(list[i], run)
			if not parsed.is_empty():
				_slots[i] = parsed
	else:
		_seed(run)
	changed.emit()


## Proposed addition: Every later change writes the list into [param profile]'s prefs (DECISIONS S8). The HUD calls
## it in its bind.
func bind_profile(profile: PlayerProfile) -> void:
	_profile = profile


## Proposed: {kind, id} of slot [param index], or {} when it is empty or out of range.
func entry(index: int) -> Dictionary:
	if index < 0 or index >= SLOT_COUNT:
		return {}
	return _slots[index].duplicate()


## Proposed addition: Whether slot [param index] holds no binding.
func is_empty(index: int) -> bool:
	return index < 0 or index >= SLOT_COUNT or _slots[index].is_empty()


## Proposed: Binds [param id] to slot [param index]; if it already sits in another slot the two slots swap, else the old
## binding is replaced (4.11, 6.6). Free (G20); emits changed and saves.
func assign(index: int, kind: StringName, id: String) -> void:
	if index < 0 or index >= SLOT_COUNT or id.is_empty() or (kind != KIND_SKILL and kind != KIND_ITEM):
		return
	var current := index_of(kind, id)
	if current == index:
		return
	if current >= 0:
		swap(current, index)
		return
	_slots[index] = {"kind": kind, "id": id}
	_commit()


## Proposed: Removes the binding of slot [param index].
func clear_slot(index: int) -> void:
	if is_empty(index):
		return
	_slots[index] = {}
	_commit()


## Proposed: Swaps two slots (a hotbar drag, O3).
func swap(a: int, b: int) -> void:
	if a == b or a < 0 or b < 0 or a >= SLOT_COUNT or b >= SLOT_COUNT:
		return
	if _slots[a].is_empty() and _slots[b].is_empty():
		return
	var held := _slots[a]
	_slots[a] = _slots[b]
	_slots[b] = held
	_commit()


## Proposed: The slot binding [param id] as [param kind], or -1.
func index_of(kind: StringName, id: String) -> int:
	for i in SLOT_COUNT:
		var slot := _slots[i]
		if not slot.is_empty() and slot["kind"] == kind and slot["id"] == id:
			return i
	return -1


## Proposed: The first empty slot, or -1.
func first_empty() -> int:
	for i in SLOT_COUNT:
		if _slots[i].is_empty():
			return i
	return -1


## Proposed: Puts a newly available skill in the first empty slot and returns it; -1 when the bar is full or the skill
## is already bound. The HUD shows the toast ("Heal added to slot 3." or "Heal learned. Drag it from Skills (S) to
## the hotbar.", [method placed_text]) and the New sparkle.
func auto_place(skill_id: String) -> int:
	if skill_id.is_empty() or index_of(KIND_SKILL, skill_id) >= 0:
		return -1
	var target := first_empty()
	if target < 0:
		return -1
	_slots[target] = {"kind": KIND_SKILL, "id": skill_id}
	_commit()
	return target


## Proposed: The skill bound to [param index] (resolved by id), or null (an empty slot, an item, an unknown id).
func skill_at(index: int, run: RunSession) -> SkillDef:
	if is_empty(index) or _slots[index]["kind"] != KIND_SKILL:
		return null
	return _resolve(run, _slots[index]["id"]) as SkillDef


## Proposed addition: The item definition bound to [param index], or null.
func item_at(index: int, run: RunSession) -> ItemDef:
	if is_empty(index) or _slots[index]["kind"] != KIND_ITEM:
		return null
	return _resolve(run, _slots[index]["id"]) as ItemDef


## Proposed: The uid of the bound item's stack in the lowest bag slot (G25), 0 when none is left (the Unavailable
## state).
func stack_uid_at(index: int, run: RunSession) -> int:
	var bag := _bag(run)
	if bag == null or is_empty(index) or _slots[index]["kind"] != KIND_ITEM:
		return 0
	var id: String = _slots[index]["id"]
	for stack: ItemStack in bag.slots:
		if stack != null and stack.def != null and String(stack.def.id) == id and stack.count > 0:
			return stack.uid
	return 0


## Proposed: The bound item's total count across the bag's stacks.
func item_count_at(index: int, run: RunSession) -> int:
	var bag := _bag(run)
	if bag == null or is_empty(index) or _slots[index]["kind"] != KIND_ITEM:
		return 0
	var id: String = _slots[index]["id"]
	var total := 0
	for stack: ItemStack in bag.slots:
		if stack != null and stack.def != null and String(stack.def.id) == id:
			total += stack.count
	return total


## Proposed: The JSON list saved under PREFS_KEY: one {kind, id} (Strings) or null per slot.
func to_prefs() -> Array:
	var list: Array = []
	for slot: Dictionary in _slots:
		if slot.is_empty():
			list.append(null)
		else:
			list.append({"kind": String(slot["kind"]), "id": String(slot["id"])})
	return list


## Proposed: Writes the list into profile.prefs.
func save(profile: PlayerProfile) -> void:
	if profile != null:
		profile.prefs[PREFS_KEY] = to_prefs()


## Proposed addition: Whether [param def] can be bound (UI_DESIGN 3.5, 6.6): a usable item (a potion, a scroll, a wand,
## food), a book or a respec potion; never equipment, currency or valuables. ItemCommands.can_put_on_hotbar (M14)
## shares this rule.
static func is_bindable_item(def: ItemDef) -> bool:
	if def == null or def.is_currency:
		return false
	var kind := ItemUse.kind_of(def)
	return kind == Enums.ItemUseKind.CAST_SELF or kind == Enums.ItemUseKind.CAST_AIMED \
			or kind == Enums.ItemUseKind.EAT or kind == Enums.ItemUseKind.LEARN or kind == Enums.ItemUseKind.RESPEC


## Proposed addition: Whether [param skill] can be bound: any skill but a basic attack.
static func is_bindable_skill(skill: SkillDef) -> bool:
	return skill != null and not skill.is_basic and not String(skill.id).is_empty()


## Proposed addition: The auto-placement toast (UI_DESIGN 3.5): "Heal added to slot 3." for [param index] >= 0, else
## "Heal learned. Drag it from Skills (S) to the hotbar." with the live key of the Skills window.
static func placed_text(skill_name: String, index: int) -> String:
	if index >= 0:
		return "%s added to slot %d." % [skill_name, index + 1]
	var key := UiFormat.action_text(&"toggle_skills")
	return "%s learned. Drag it from Skills (%s) to the hotbar." % [skill_name, key if not key.is_empty() else "S"]


## Proposed addition: Whether [param def] is a healing potion: a consumed self heal whose verb is Drink (the item the
## seed puts in slot 9).
static func is_healing_potion(def: ItemDef) -> bool:
	if def == null or ItemUse.kind_of(def) != Enums.ItemUseKind.CAST_SELF or ItemUse.verb(def) != "Drink":
		return false
	return ItemUse.is_pure_self_heal(ItemUse.use_skill_of(def))


func _commit() -> void:
	if _session != null:
		_push()
	if _profile != null:
		save(_profile)
	changed.emit()


## BE phase C3: whether the model mirrors a hunt's HeroState bar (tests).
func is_hunt_bar() -> bool:
	return _session != null


# BE phase C3: mirrors [param session]'s HeroState bar and follows its changes (a level-up's placement, the windows'
# binds through the session).
func _bind_hunt(session: WorldSession) -> void:
	if _session != null and _session.hero_state != null and _session.hero_state.changed.is_connected(_pull):
		_session.hero_state.changed.disconnect(_pull)
	_session = session
	session.hero_state.changed.connect(_pull)
	_pull()


# Reads the HeroState's bar into the slots and tells the views.
func _pull() -> void:
	if _pushing or _session == null or _session.hero_state == null:
		return
	var state := _session.hero_state
	for i in SLOT_COUNT:
		var bound := state.hotbar_entry(i)
		if bound.is_empty():
			_slots[i] = {}
		else:
			_slots[i] = {"kind": StringName(bound.get("kind", KIND_SKILL)), "id": String(bound.get("id", &""))}
	changed.emit()


# Writes the slots to the HeroState through the session's free commands, slot by slot (a bind of an id held elsewhere
# swaps, so the bar reaches the slots' state in one pass).
func _push() -> void:
	var state := _session.hero_state
	if state == null:
		return
	_pushing = true
	for i in SLOT_COUNT:
		var want := _slots[i]
		var have := state.hotbar_entry(i)
		if want.is_empty():
			if not have.is_empty():
				_session.hotbar_unbind(i)
		elif have.is_empty() or StringName(have.get("id", &"")) != StringName(want["id"]) \
				or StringName(have.get("kind", &"")) != StringName(want["kind"]):
			_session.hotbar_bind(i, StringName(want["kind"]), StringName(want["id"]))
	_pushing = false
	_pull_quietly()


# The HeroState may refuse a binding: the slots follow what it holds, without a second changed signal.
func _pull_quietly() -> void:
	var state := _session.hero_state
	for i in SLOT_COUNT:
		var bound := state.hotbar_entry(i)
		_slots[i] = {} if bound.is_empty() else {"kind": StringName(bound.get("kind", KIND_SKILL)),
				"id": String(bound.get("id", &""))}


# The kit's non-basic skills in their order (the hero's available skills: the staff's Fireball, then Guard), then the
# first healing potion of the bag in slot 9.
func _seed(run: RunSession) -> void:
	var skills: Array[SkillDef] = []
	var hero: Entity = run.player if run != null else null
	if hero != null and hero.skills != null:
		skills = hero.skills.available()
	elif run != null and run.game != null:
		skills = HeroRules.kit_skills(run.game, PlayerBuilder.class_of(run.game, run.profile))
	var next := 0
	for skill: SkillDef in skills:
		if next >= POTION_SLOT:
			break
		if is_bindable_skill(skill) and index_of(KIND_SKILL, String(skill.id)) < 0:
			_slots[next] = {"kind": KIND_SKILL, "id": String(skill.id)}
			next += 1
	var bag := _bag(run)
	if bag == null:
		return
	for stack: ItemStack in bag.slots:
		if stack != null and is_healing_potion(stack.def):
			_slots[POTION_SLOT] = {"kind": KIND_ITEM, "id": String(stack.def.id)}
			return


func _parse(value: Variant, run: RunSession) -> Dictionary:
	if not (value is Dictionary):
		return {}
	var record: Dictionary = value
	var kind := StringName(str(record.get("kind", "")))
	var id := str(record.get("id", ""))
	if id.is_empty() or (kind != KIND_SKILL and kind != KIND_ITEM):
		return {}
	if run != null and run.def_resolver.is_valid():
		var def := run.resolve_def(StringName(id))
		if kind == KIND_SKILL and not is_bindable_skill(def as SkillDef):
			return {}
		if kind == KIND_ITEM and not (def is ItemDef):
			return {}
	return {"kind": kind, "id": id}


static func _resolve(run: RunSession, id: String) -> Definition:
	if run == null or id.is_empty():
		return null
	return run.resolve_def(StringName(id))


static func _bag(run: RunSession) -> Inventory:
	if run == null or run.player == null:
		return null
	return run.player.inventory
