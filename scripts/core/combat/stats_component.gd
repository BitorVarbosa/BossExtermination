class_name StatsComponent
extends RefCounted
## A combatant's stats, resistances, HP and mana (entities spec §2.19; combat_stats spec §2.14-2.18; ARCHITECTURE
## §5.3). Stats are created on demand from their definitions, so gear and conditions can modify a stat the block never
## listed, and the HP and mana maxima are ordinary stats, so max changes follow DECISIONS G10. Resistances are
## fractions: 0.4 = 40 % less damage, 1 = immune, a negative value is a vulnerability.
##
## Fixes against Unity: [method value] clamps to the StatDef's range (README E20), the pools always exist (a combatant
## without a block has HP 1 and mana 0, README D14), and a rebuild keeps the same [member hp] and [member mana]
## objects, so the run's signal connections survive it. [signal changed] is reliable: the run records the HP and MANA
## visual events from the pools' signals (ARCHITECTURE §6.2), and the HUD and the sheet refresh from this one.

## Emitted when a stat value, a resistance, the HP or the mana changes (notify-only: the HUD and the character sheet).
signal changed

## Hit points; the maximum follows the block's max-health stat (G10: never below 1 while alive when it falls).
var hp: BoundedValue
## Mana; the maximum follows the block's max-mana stat.
var mana: BoundedValue
## Proposed: the content the stats were built with (its rules and stat roles feed CombatFormulas); null before
## build_from or without one.
var game: GameConfig

# Stat id -> live Stat; the StatDef seen for an id (its default base and its clamp range).
var _stats: Dictionary[StringName, Stat] = {}
var _defs: Dictionary[StringName, StatDef] = {}
# Stat id -> the exact Callable connected to that stat's changed signal (disconnected on a rebuild).
var _handlers: Dictionary[StringName, Callable] = {}
# Element id -> resistance Stat (fractions; modifiers may move them, no content does yet).
var _resistances: Dictionary[StringName, Stat] = {}
# Addition (DECISIONS CU24): the resistance to every element at once (a ResistPassive without an element), added to
# each element's own in resistance(); null until something asks for it.
var _resist_all: Stat = null
# Ids of the stats bound to the pools: their changes reach [signal changed] through the pools, not twice.
var _hp_key: StringName = &""
var _mana_key: StringName = &""
# True while build_from runs: one [signal changed] at its end instead of one per entry.
var _building: bool = false
# Addition (DECISIONS AT4): the derivations applied at the last build, one link each.
var _derived: Array[_DerivedLink] = []


# One applied derivation (AT4): its rule, its source and target stats, the modifier it keeps on the target (its source
# object is the rule, so a breakdown can tell it apart) and the handler connected to the source's changed signal.
class _DerivedLink extends RefCounted:
	var rule: StatDerivation
	var source: Stat
	var target: Stat
	var modifier: StatModifier
	var handler: Callable


func _init() -> void:
	hp = BoundedValue.new(Stat.new(1.0), true, true)
	mana = BoundedValue.new(Stat.new(0.0), true, false)
	hp.changed.connect(_on_pool_changed)
	mana.changed.connect(_on_pool_changed)


## (Re)builds everything from [param block]: base values (the last entry of a stat wins), resistances (the first entry
## of an element wins, as in Unity), the derivations of [code]p_game.rules[/code] whose source the block lists
## (DECISIONS AT4: one modifier each on its target, kept equal to the source's final value times its rate as the source
## changes), then HP and mana bound to the block's max stats (else
## [member GameConfig.stat_max_health] and [member GameConfig.stat_max_mana] of [param p_game]), both full. A null
## block gives HP max 1 and mana max 0. Earlier stats, their modifiers and resistances are dropped.
func build_from(block: StatBlockDef, p_game: GameConfig) -> void:
	_building = true
	_release_stats()
	game = p_game
	var hp_def: StatDef = null
	var mana_def: StatDef = null
	if block != null:
		for entry: StatEntry in block.stats:
			if entry != null and entry.stat != null:
				stat(entry.stat).base_value = entry.value
		for entry: ResistanceEntry in block.resistances:
			if entry != null and entry.element != null:
				var key := _element_key(entry.element)
				if not _resistances.has(key):
					_add_resistance(key, entry.value)
		hp_def = block.max_health_stat
		mana_def = block.max_mana_stat
		if hp_def == null and game != null:
			hp_def = game.stat_max_health
		if mana_def == null and game != null:
			mana_def = game.stat_max_mana
		_apply_derivations()
	_hp_key = _key_of(hp_def) if hp_def != null else &""
	_mana_key = _key_of(mana_def) if mana_def != null else &""
	if hp_def != null:
		hp.bind_max(stat(hp_def), true, hp_def.min_value, hp_def.max_value)
	else:
		hp.bind_max(Stat.new(1.0), true)
	if mana_def != null:
		mana.bind_max(stat(mana_def), true, mana_def.min_value, mana_def.max_value)
	else:
		mana.bind_max(Stat.new(0.0), true)
	_building = false
	changed.emit()


## The stat of [param def_or_id] (a StatDef, or its id as a StringName or String), created on demand; null for a null
## or empty key. A stat the build creates (a block entry, a pool's max stat the block references without an entry)
## starts at the definition's default_base (entities spec §2.19); one created later, for a stat the block does not
## list, starts at 0: it was absent, [method value] read 0, and touching it (a modifier source, a preview) must not
## change that. So an enemy keeps no Strength, Dexterity or Intellect (DECISIONS G7) even under a modifier on one.
func stat(def_or_id: Variant) -> Stat:
	var key := _key_of(def_or_id)
	if key == &"":
		return null
	var def: StatDef = null
	if def_or_id is StatDef:
		def = def_or_id
	if _stats.has(key):
		if def != null and not _defs.has(key):
			_defs[key] = def
		return _stats[key]
	var created := Stat.new(def.default_base if def != null and _building else 0.0)
	_stats[key] = created
	if def != null:
		_defs[key] = def
	var handler := _on_stat_changed.bind(key)
	_handlers[key] = handler
	created.changed.connect(handler)
	return created


## Proposed: true when the stat of [param def_or_id] exists (listed by the block, or created by a modifier source).
func has_stat(def_or_id: Variant) -> bool:
	var key := _key_of(def_or_id)
	return key != &"" and _stats.has(key)


## The final value of [param def_or_id], clamped to the StatDef's min_value..max_value; 0 when the stat is absent (an
## enemy has no Strength, Dexterity or Intellect, so DECISIONS G7 leaves its damage as in Unity). Pure: it never
## creates the stat.
func value(def_or_id: Variant) -> float:
	var key := _key_of(def_or_id)
	if key == &"" or not _stats.has(key):
		return 0.0
	var result := _stats[key].value
	var def: StatDef = _defs.get(key)
	if def == null and def_or_id is StatDef:
		def = def_or_id
	if def != null:
		result = clampf(result, def.min_value, def.max_value)
	return result


## BE phase D1 (GDD §18.8): [method value] of the stat [param def] (a StatDef, never null), without the key's type
## checks: every actor's regeneration asks two of them every turn. The same answer as value(def).
func value_of(def: StatDef) -> float:
	var key := def.id if def.id != &"" else _key_of(def)
	var s: Stat = _stats.get(key)
	if s == null:
		return 0.0
	var known: StatDef = _defs.get(key)
	if known == null:
		known = def
	return clampf(s.value, known.min_value, known.max_value)


## The resistance fraction against [param element]; 0 for a null element or when it has none.
func resistance(element: ElementDef) -> float:
	if element == null:
		return 0.0
	var key := _element_key(element)
	# DECISIONS CU24: a resistance to every element adds to each element's own.
	var every := _resist_all.value if _resist_all != null else 0.0
	if not _resistances.has(key):
		return clampf(every, -1.0, 1.0)
	# DECISIONS CU22, CU23: conditions and passives add to the block's resistance; the sum stays within [-1, 1].
	return clampf(_resistances[key].value + every, -1.0, 1.0)


## Proposed: the resistance stat against [param element], created on demand at 0 so gear or conditions can add
## modifiers to it; null for a null element.
func resistance_stat(element: ElementDef) -> Stat:
	if element == null:
		return null
	var key := _element_key(element)
	if not _resistances.has(key):
		_add_resistance(key, 0.0)
	return _resistances[key]


## Addition (DECISIONS CU24; ARCHITECTURE §35.3): the resistance to every element at once, created on demand at 0, so
## a ResistPassive without an element ("of Resistance") adds its modifier here; [method resistance] adds it to each
## element's own (an element-less hit has no resistance, so it never applies there).
func resistance_all_stat() -> Stat:
	if _resist_all == null:
		_resist_all = Stat.new(0.0)
		_resist_all.changed.connect(_on_resistance_changed)
	return _resist_all


## Releases the stats and both resources and their signal connections (Entity.dispose()).
func dispose() -> void:
	_release_stats()
	if hp != null:
		if hp.changed.is_connected(_on_pool_changed):
			hp.changed.disconnect(_on_pool_changed)
		hp.dispose()
	if mana != null:
		if mana.changed.is_connected(_on_pool_changed):
			mana.changed.disconnect(_on_pool_changed)
		mana.dispose()
	game = null


## Addition (UI_DESIGN 29.1): the modifiers on the resistance to [param element], then those on the resistance to every
## element (the Stats tab names their sources); empty without any. Pure: it never creates a resistance.
func resistance_modifiers(element: ElementDef) -> Array[StatModifier]:
	var out: Array[StatModifier] = []
	if element == null:
		return out
	var key := _element_key(element)
	if _resistances.has(key):
		out.append_array(_resistances[key].modifiers())
	if _resist_all != null:
		out.append_array(_resist_all.modifiers())
	return out


## Addition (DECISIONS AT4): the amount the derivations add to [param def_or_id] now (0 when none targets it), for the
## Stats tab's breakdowns.
func derived_amount(def_or_id: Variant) -> float:
	var key := _key_of(def_or_id)
	if key == &"" or not _stats.has(key):
		return 0.0
	var target := _stats[key]
	var total := 0.0
	for link: _DerivedLink in _derived:
		if link.target == target and link.modifier != null:
			total += link.modifier.value
	return total


# AT4: one link per derivation of the rules whose source the block lists and whose target and rate are set. Runs inside
# build_from, after the block's entries and before the pools are bound (so they start full of the derived maxima).
func _apply_derivations() -> void:
	if game == null or game.rules == null:
		return
	for rule: StatDerivation in game.rules.derivations:
		if rule == null or rule.source == null or rule.target == null or is_zero_approx(rule.per_point):
			continue
		if not has_stat(rule.source):
			continue
		var link := _DerivedLink.new()
		link.rule = rule
		link.source = stat(rule.source)
		link.target = stat(rule.target)
		link.modifier = StatModifier.new(value(rule.source) * rule.per_point, Enums.StatModType.FLAT, rule)
		link.target.add_modifier(link.modifier)
		link.handler = _on_derivation_source_changed.bind(link)
		link.source.changed.connect(link.handler)
		_derived.append(link)


# AT4: the source of [param link] changed: its modifier on the target is replaced by one of the new amount, in one
# batch, so the target (a pool's maximum: G10's heal on a rise) sees one net change.
func _on_derivation_source_changed(link: _DerivedLink) -> void:
	var amount := value(link.rule.source) * link.rule.per_point
	if link.modifier != null and link.modifier.value == amount:
		return
	var old := link.modifier
	var fresh := StatModifier.new(amount, Enums.StatModType.FLAT, link.rule)
	link.modifier = fresh
	link.target.batch(func() -> void:
		link.target.remove_modifier(old)
		link.target.add_modifier(fresh))


func _add_resistance(key: StringName, base: float) -> void:
	var created := Stat.new(base)
	_resistances[key] = created
	created.changed.connect(_on_resistance_changed)


# Disconnects and forgets every stat and resistance (the pools stay, bound to their old stats until rebound).
func _release_stats() -> void:
	for link: _DerivedLink in _derived:
		if link.source != null and link.source.changed.is_connected(link.handler):
			link.source.changed.disconnect(link.handler)
		# The handler binds the link: dropping it breaks the cycle.
		link.handler = Callable()
	_derived.clear()
	for key: StringName in _stats:
		var s := _stats[key]
		if _handlers.has(key) and s.changed.is_connected(_handlers[key]):
			s.changed.disconnect(_handlers[key])
	for key: StringName in _resistances:
		var r := _resistances[key]
		if r.changed.is_connected(_on_resistance_changed):
			r.changed.disconnect(_on_resistance_changed)
	if _resist_all != null and _resist_all.changed.is_connected(_on_resistance_changed):
		_resist_all.changed.disconnect(_on_resistance_changed)
	_resist_all = null
	_stats.clear()
	_defs.clear()
	_handlers.clear()
	_resistances.clear()
	_hp_key = &""
	_mana_key = &""


func _on_stat_changed(key: StringName) -> void:
	# A pool's max stat reports through the pool, which emits only when the maximum really moved.
	if _building or key == _hp_key or key == _mana_key:
		return
	changed.emit()


func _on_resistance_changed() -> void:
	if not _building:
		changed.emit()


func _on_pool_changed() -> void:
	if not _building:
		changed.emit()


# The dictionary key of a StatDef (its id; an id-less definition keys by its object), a StringName or a String.
static func _key_of(def_or_id: Variant) -> StringName:
	if def_or_id is StatDef:
		var def: StatDef = def_or_id
		if def.id != &"":
			return def.id
		return StringName("#%d" % def.get_instance_id())
	if def_or_id is StringName:
		return def_or_id
	if def_or_id is String:
		return StringName(def_or_id)
	return &""


static func _element_key(element: ElementDef) -> StringName:
	if element.id != &"":
		return element.id
	return StringName("#%d" % element.get_instance_id())
