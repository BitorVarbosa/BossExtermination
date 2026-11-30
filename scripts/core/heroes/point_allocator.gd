class_name PointAllocator
extends RefCounted
## Spends attribute points by a focus (DECISIONS GU7, amended by AT20): each point goes to the attribute furthest
## below its target share, ties going to the focus's main attribute, then to STR, DEX, INT, WIL, VIT. No randomness,
## so a build follows from its focus and its points alone. Pure functions; the attribute names are the PlayerProfile
## keys.
##
## BE phase A3: kept as a lift for BE's characters (GDD §18.4: generalized to a Dictionary). DD's guild member records
## went with the guild, so the points live in a plain Dictionary (attribute key -> points, missing keys 0).

## The attribute order of the last tie-break (changed by AT20: five attributes).
const ATTRIBUTES: Array[StringName] = [&"strength", &"dexterity", &"intellect", &"willpower", &"vitality"]
## Addition (AT20): DD's points a level (two).
const DEFAULT_PER_LEVEL := 2


## The attribute the next point goes to, after [param points] (attribute key -> points, missing keys 0) were spent
## under [param focus]: the largest deficit share × (spent + 1) − points × total share (the deficit scaled by the
## total share, so it stays in integers). An attribute with no share never gets a point while another has one; a
## focus without shares gives Strength.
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


## Spends [param count] points into [param points] one at a time by [param focus] ([method next_attribute]); returns
## the attribute of each point, in order.
static func spend(points: Dictionary, focus: FocusBuildDef, count: int) -> Array[StringName]:
	var spent: Array[StringName] = []
	if points == null:
		return spent
	for i: int in maxi(0, count):
		var attribute := next_attribute(focus, points)
		add_point(points, attribute)
		spent.append(attribute)
	return spent


## Refunds every point of [param points] and spends them again by [param focus] (a retraining).
static func respend(points: Dictionary, focus: FocusBuildDef) -> void:
	if points == null:
		return
	var total := spent_of(points)
	points.clear()
	spend(points, focus, total)


## The points spent in [param points], over the five attributes.
static func spent_of(points: Dictionary) -> int:
	var total := 0
	for attribute: StringName in ATTRIBUTES:
		total += maxi(0, int(points.get(attribute, 0)))
	return total


## One point on [param attribute] of [param points] (Strength for an unknown key).
static func add_point(points: Dictionary, attribute: StringName) -> void:
	var key := attribute if ATTRIBUTES.has(attribute) else &"strength"
	points[key] = int(points.get(key, 0)) + 1
