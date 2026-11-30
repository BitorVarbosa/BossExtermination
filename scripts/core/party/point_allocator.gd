class_name PointAllocator
extends RefCounted
## Spends a member's attribute points by its focus (DECISIONS GU7, amended by AT20): each point goes to the attribute
## furthest below its target share, ties going to the focus's main attribute, then to STR, DEX, INT, WIL, VIT. No
## randomness, so a member's build follows from its focus and level alone. Pure functions; the attribute names are the
## PlayerProfile keys. A member gets GuildConfig.points_per_level points a level (2, AT20); a record whose points differ
## from that rate at load is re-spread ([method reset_if_off]).

## The attribute order of the last tie-break (changed by AT20: five attributes).
const ATTRIBUTES: Array[StringName] = [&"strength", &"dexterity", &"intellect", &"willpower", &"vitality"]
## Addition (AT20): the points a level when no GuildConfig is at hand (CompanionKit.new_record's default): the same as
## GuildConfig.points_per_level's default.
const DEFAULT_PER_LEVEL := 2


## The attribute the next point goes to, for a member that already spent [param points] (attribute key -> points,
## missing keys 0) under [param focus]: the largest deficit share × (spent + 1) − points × total share (the deficit
## scaled by the total share, so it stays in integers). An attribute with no share never gets a point while another
## has one; a focus without shares gives Strength.
static func next_attribute(focus: FocusBuildDef, points: Dictionary) -> StringName:
	if focus == null or focus.total_share() <= 0:
		return &"strength"
	var total := focus.total_share()
	var spent_after := 1
	for attribute: StringName in ATTRIBUTES:
		spent_after += int(points.get(attribute, 0))
	var main := focus.main_attribute()
	var best := &""
	var best_deficit := 0
	# The main attribute first, then STR, DEX, INT, WIL, VIT: only a strictly larger deficit replaces the best, so
	# ties keep the earlier one.
	for attribute: StringName in [main] + ATTRIBUTES:
		var deficit := maxi(0, focus.share_of(attribute)) * spent_after - int(points.get(attribute, 0)) * total
		if best.is_empty() or deficit > best_deficit:
			best = attribute
			best_deficit = deficit
	return best


## Spends [param count] points on [param record] one at a time by [param focus] ([method next_attribute]); returns
## the attribute of each point, in order.
static func spend(record: CompanionRecord, focus: FocusBuildDef, count: int) -> Array[StringName]:
	var spent: Array[StringName] = []
	if record == null:
		return spent
	for i: int in maxi(0, count):
		var attribute := next_attribute(focus, points_of(record))
		add_point(record, attribute)
		spent.append(attribute)
	return spent


## Refunds every point of [param record] and spends them again by [param focus] (retraining, GU17, phase 2).
static func respend(record: CompanionRecord, focus: FocusBuildDef) -> void:
	if record == null:
		return
	var points := record.points_spent()
	_clear(record)
	spend(record, focus, points)


## Addition (DECISIONS AT20; ARCHITECTURE §36.4): when [param record]'s spent points differ from (level − 1) ×
## [param per_level], refunds them and spends (level − 1) × per_level again by [param focus] (an older save's members
## at load, made under one point a level). Returns true when it changed the record.
static func reset_if_off(record: CompanionRecord, focus: FocusBuildDef, per_level: int) -> bool:
	if record == null:
		return false
	var owed := maxi(0, record.level - 1) * maxi(0, per_level)
	if record.points_spent() == owed:
		return false
	_clear(record)
	spend(record, focus, owed)
	return true


## Addition (AT20): [param record]'s spent points by attribute key.
static func points_of(record: CompanionRecord) -> Dictionary:
	return {&"strength": record.strength, &"dexterity": record.dexterity, &"intellect": record.intellect,
			&"willpower": record.willpower, &"vitality": record.vitality}


## Addition (AT20): one point on [param attribute] of [param record] (Strength for an unknown key).
static func add_point(record: CompanionRecord, attribute: StringName) -> void:
	match attribute:
		&"dexterity":
			record.dexterity += 1
		&"intellect":
			record.intellect += 1
		&"willpower":
			record.willpower += 1
		&"vitality":
			record.vitality += 1
		_:
			record.strength += 1


static func _clear(record: CompanionRecord) -> void:
	record.strength = 0
	record.dexterity = 0
	record.intellect = 0
	record.willpower = 0
	record.vitality = 0
