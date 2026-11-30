class_name LevelUp
extends RefCounted
## One level gained by the hero (GDD §6.7, §8.7; lifted from DD's MemberBuilder.apply_level, GDD §18.4): its growth,
## its attribute points (spent at once by the focus while auto-assign is on, GDD §6.8), its new abilities and their
## hotbar places, and the level-up line. Experience (its BE mode) calls [method apply] once per level gained, in order.
## Never instantiated.

## The attributes' display names in a level-up line (GDD §6.1, §6.7: "Intelligence").
const ATTRIBUTE_NAMES := {&"strength": "Strength", &"dexterity": "Dexterity", &"intellect": "Intelligence",
	&"willpower": "Willpower", &"vitality": "Vitality"}


## Raises [param state] (and its hero) to [param new_level] (one level above the current; the state's level is set to
## it): Max HP and the pool grow by the character's per-level growth (their current values rise as much, the
## max-change rule, never a refill: GDD §6.4), [member HeroState.points_per_level] points are banked, and spent at
## once by the focus while auto-assign is on (each point +1 base on its attribute, its derived stats following), then
## the abilities of the new level are learned (actives placed on the first empty hotbar slot from slot 1, passives
## granted). Returns [code]{"level": int, "points": Array[StringName] (spent, in order), "learned":
## Array[AbilityUnlock], "slots": Dictionary (skill id → 0-based slot, -1 when the bar was full)}[/code].
static func apply(state: HeroState, new_level: int) -> Dictionary:
	var spent: Array[StringName] = []
	var learned: Array[AbilityUnlock] = []
	var out := {"level": new_level, "points": spent, "learned": learned, "slots": {}}
	if state == null or state.character == null or new_level <= state.level:
		return out
	var old_level := state.level
	var def := state.character
	var hero := state.hero
	state.level = new_level
	if hero != null:
		hero.level = maxi(hero.level, new_level)
	var game := state.game
	if hero != null and hero.stats != null and game != null:
		_add_base(hero, game.stat_max_health, def.hp_per_level * float(new_level - old_level))
		_add_base(hero, game.stat_max_mana, def.mp_per_level * float(new_level - old_level))
	state.unspent += maxi(0, state.points_per_level) * (new_level - old_level)
	if state.auto_allocate:
		spent.assign(spend_unspent(state))
	learned.assign(AbilityBook.learn_range(hero, def, old_level, new_level) if hero != null
			else AbilityBook.unlocked_between(def, old_level, new_level))
	var slots: Dictionary = out["slots"]
	for unlock: AbilityUnlock in learned:
		if unlock.skill != null:
			slots[unlock.skill.id] = state.place_skill(unlock.skill)
	state.notify()
	return out


## Spends every unspent point of [param state] by its focus (PointAllocator, catch-up included: GDD §6.8), each +1
## base on its attribute; returns the attributes in spending order.
static func spend_unspent(state: HeroState) -> Array[StringName]:
	var spent: Array[StringName] = []
	if state == null or state.unspent <= 0:
		return spent
	spent = PointAllocator.spend(state.allocated, state.focus, state.unspent)
	state.unspent = 0
	var hero := state.hero
	if hero != null and hero.stats != null:
		for attribute: StringName in spent:
			_add_base(hero, HeroBuilder.attribute_stat(state.game, attribute), 1.0)
	return spent


## The level-up log line (GDD §6.7): "You reach level 4. (Vitality +1, Strength +1)" with the points in spending
## order, then " You learned Charge!" per ability learned (actives and passives alike).
static func line(result: Dictionary) -> String:
	var text := "You reach level %d." % int(result.get("level", 0))
	var points: Array = result.get("points", [])
	text += points_text(points)
	for unlock: Variant in result.get("learned", []):
		text += " You learned %s!" % AbilityBook.name_of(unlock as AbilityUnlock)
	return text


## " (Strength +1, Vitality +1)": [param points] counted per attribute in first-spent order; "" for none.
static func points_text(points: Array) -> String:
	var counts := {}
	var order: Array[StringName] = []
	for value: Variant in points:
		var attribute := StringName(value)
		if not counts.has(attribute):
			counts[attribute] = 0
			order.append(attribute)
		counts[attribute] = int(counts[attribute]) + 1
	if order.is_empty():
		return ""
	var parts := PackedStringArray()
	for attribute: StringName in order:
		parts.append("%s +%d" % [ATTRIBUTE_NAMES.get(attribute, String(attribute).capitalize()), int(counts[attribute])])
	return " (%s)" % ", ".join(parts)


## The toast of a learned ability (GDD §8.7): "You learned Cleave!", actives adding " — slot 4" (1-based) or, on a full
## bar, " Drag it from Skills (S) to the hotbar."; [param slot] is the 0-based slot or -1.
static func toast(unlock: AbilityUnlock, slot: int) -> String:
	var text := "You learned %s!" % AbilityBook.name_of(unlock)
	if unlock == null or unlock.skill == null:
		return text
	if slot >= 0:
		return text + " — slot %d" % (slot + 1)
	return text + " Drag it from Skills (S) to the hotbar."


# Adds [param amount] to the base value of [param def] on [param hero] (nothing for 0 or a missing stat).
static func _add_base(hero: Entity, def: StatDef, amount: float) -> void:
	if hero == null or hero.stats == null or def == null or is_zero_approx(amount):
		return
	var target := hero.stats.stat(def)
	if target != null:
		target.base_value += amount
