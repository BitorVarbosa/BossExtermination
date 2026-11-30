class_name Lair
extends RefCounted
## The boss's lair and leash (GDD §10.8, §12.2 "Leash"): the lair center the boss stands on (and walks back to after
## losing the hero), the radius-5 clearing around it, and the exclusive region that leashes the boss. Every boss's
## leash is its exclusive region (the lair's footprint joined it at generation, §10.8); its biome patches around outer
## structures do not count. Built from BuiltWorld by BossSpawn (or by hand in tests); run state, never saved. The
## bosses module (B6) owns it.

## The lair center: the boss's cell at generation, its manifest cell, its walk-home goal.
var center: Vector2i = Vector2i.ZERO
## The exclusive region's index in WorldMap.regions, the boss's leash; -1 = no leash (anywhere).
var region: int = -1
## The clearing's radius (GDD §10.8: 5; WorldConfig.lair_radius).
var radius: int = 5


## A lair at [param center_cell] leashed to region [param region_index] (-1: none), with a clearing of
## [param clearing_radius].
static func make(center_cell: Vector2i, region_index: int, clearing_radius: int = 5) -> Lair:
	var lair := Lair.new()
	lair.center = center_cell
	lair.region = region_index
	lair.radius = maxi(0, clearing_radius)
	return lair


## The lair of [param world]: its lair cell, its exclusive region and the config's clearing radius.
static func from_world(world: BuiltWorld) -> Lair:
	if world == null:
		return Lair.new()
	var clearing := world.config.lair_radius if world.config != null else 5
	return make(world.lair_cell, world.exclusive_region, clearing)


## True when [param c] lies in the clearing (Euclidean disc of [member radius] around [member center]).
func in_clearing(c: Vector2i) -> bool:
	var d := c - center
	return d.x * d.x + d.y * d.y <= radius * radius


## True when [param c] lies inside the leash on [param map]: in the exclusive region, or anywhere without one.
func in_leash(map: WorldMap, c: Vector2i) -> bool:
	if region < 0:
		return true
	return map != null and map.region_index_at(c) == region
