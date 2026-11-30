class_name Weighted
extends RefCounted
## The one weighted-pick helper (DECISIONS G29, README H4: Unity had three copies with a non-strict comparison). Biome
## rolls, spawn tables and structure picks all go through it, with exactly one draw whenever there is something to
## pick, so the alignment of a stream never depends on the caller (dungeon_ai spec §3.7). Never instantiated.


## The index [param rng] picks from [param weights] (SeededRng.pick_weighted: one draw, strict cumulative comparison,
## uniform when the total is <= 0), or -1 without drawing when [param weights] is empty. A null [param rng] is a
## programmer error: -1.
static func pick(rng: SeededRng, weights: PackedFloat64Array) -> int:
	if rng == null:
		push_error("Weighted.pick: no random stream")
		return -1
	return rng.pick_weighted(weights)


## Proposed: the [code]weight[/code] of every entry of [param entries] (SpawnEntry, BiomeEntry, StructureEntry), in
## order; a null entry weighs 0. An entry without a numeric [code]weight[/code] property is a programmer error and
## weighs 0.
static func weights_of(entries: Array) -> PackedFloat64Array:
	var weights := PackedFloat64Array()
	weights.resize(entries.size())
	for i in entries.size():
		weights[i] = _weight_of(entries[i])
	return weights


## Proposed: the entry of [param entries] picked by weight ([method pick] over [method weights_of]), or null without
## drawing when [param entries] is empty. The caller reads the entry's payload (template, biome, structure). When every
## weight is 0 the pick is uniform, so it may return a null entry of the list.
static func pick_entry(rng: SeededRng, entries: Array) -> Resource:
	if entries.is_empty():
		return null
	var index := pick(rng, weights_of(entries))
	if index < 0:
		return null
	return entries[index] as Resource


# The weight of one entry: 0 for null, the entry's numeric `weight` property otherwise.
static func _weight_of(entry: Variant) -> float:
	if entry == null:
		return 0.0
	if entry is Object:
		var w: Variant = (entry as Object).get(&"weight")
		if w is float or w is int:
			return float(w)
	push_error("Weighted.weights_of: %s has no numeric weight" % [entry])
	return 0.0
