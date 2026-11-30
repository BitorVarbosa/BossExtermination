class_name SkillsFakeStats
extends StatsComponent
## A StatsComponent for the skill tests: [SkillsFakePool] HP and mana and plain stat values by id, so the tests do not
## depend on M6's block building. [member StatsComponent.game] stays null, so CombatFormulas (whatever state it is
## in) sees an attacker without attributes; the tests compute their expected amounts through CombatFormulas itself.

# Stat id -> live Stat (created on demand at the value given to set_stat, else 0).
var _fake_stats: Dictionary[StringName, Stat] = {}


## Proposed (test helper): a fake with [param max_hp] HP and [param max_mana] mana, both full.
static func make(max_hp: float, max_mana: float = 0.0) -> SkillsFakeStats:
	var stats := SkillsFakeStats.new()
	stats.hp = SkillsFakePool.new(max_hp)
	stats.mana = SkillsFakePool.new(max_mana)
	return stats


## Sets the base value of the stat [param id].
func set_stat(id: StringName, base: float) -> void:
	stat(id).base_value = base


func build_from(_block: StatBlockDef, _game: GameConfig) -> void:
	pass


func stat(def_or_id: Variant) -> Stat:
	var key := _key(def_or_id)
	if key.is_empty():
		return null
	if not _fake_stats.has(key):
		_fake_stats[key] = Stat.new(0.0)
	return _fake_stats[key]


func value(def_or_id: Variant) -> float:
	var s := stat(def_or_id)
	return s.value if s != null else 0.0


func resistance(_element: ElementDef) -> float:
	return 0.0


func dispose() -> void:
	_fake_stats.clear()


static func _key(def_or_id: Variant) -> StringName:
	if def_or_id is StatDef:
		return (def_or_id as StatDef).id
	if def_or_id is StringName or def_or_id is String:
		return StringName(def_or_id)
	return &""
