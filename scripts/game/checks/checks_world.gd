class_name ChecksWorld
extends ContentChecks
## The world module's content validators (GDD §18.9; BE phase B0's stub, filled by B4): every WorldConfig's per-ring
## arrays match its rings and its per-site arrays Enums.SiteKind, its bands rise and its island fits its grid; every BE
## BiomeDef has one look per terrain id, each with 128-px textures, sane obstacle numbers and ring weights (an
## exclusive biome weighs no ring); every BE set piece names known roles and terrain ids; and, across the content,
## every ring of every WorldConfig can draw a shared biome. DD's dungeon biomes and set pieces (no BE fields) are
## skipped. Owned by B4.

## The roles a set piece cell may name (SetPieceCell.ROLE_*).
const ROLES: Array[StringName] = [&"", &"campfire", &"trader", &"fountain", &"quest_giver", &"hero_start", &"chest",
		&"guardian"]
## BE's world art size (GDD §17.1).
const TILE_SIZE := Vector2(128, 128)


## The module key its content-wide problems are reported under.
func module_name() -> String:
	return "world"


## The problems of one loaded resource (ContentChecks.check).
func check(res: Resource) -> PackedStringArray:
	if res is WorldConfig:
		return check_world(res as WorldConfig)
	if res is BiomeDef and is_be_biome(res as BiomeDef):
		return check_biome(res as BiomeDef)
	if res is SetPieceDef and String((res as SetPieceDef).id).begins_with("setpiece.") \
			and res.resource_path.get_base_dir().get_file() == "world":
		return check_set_piece(res as SetPieceDef)
	return PackedStringArray()


## The problems across the loaded content (ContentChecks.check_content): each ring of each WorldConfig has a shared
## BE biome that weighs it (only when BE biomes are loaded at all).
func check_content(db: Node) -> PackedStringArray:
	var out := PackedStringArray()
	var shared: Array[BiomeDef] = []
	for def: Variant in db.call(&"all", &"BiomeDef"):
		var biome := def as BiomeDef
		if biome != null and is_be_biome(biome) and not biome.is_exclusive():
			shared.append(biome)
	if shared.is_empty():
		return out
	for def: Variant in db.call(&"all", &"WorldConfig"):
		var config := def as WorldConfig
		if config == null:
			continue
		for ring in config.ring_count():
			var weighed := false
			for biome: BiomeDef in shared:
				if ring < biome.ring_weights.size() and biome.ring_weights[ring] > 0.0:
					weighed = true
					break
			if not weighed:
				out.append("%s: no shared biome weighs ring %d" % [config.id, ring])
	return out


## True for a BE biome (it carries BE's looks, ring weights or an exclusive boss); DD's dungeon biomes carry none.
static func is_be_biome(biome: BiomeDef) -> bool:
	return not biome.looks.is_empty() or not biome.ring_weights.is_empty() or biome.is_exclusive()


## The problems of [param config].
static func check_world(config: WorldConfig) -> PackedStringArray:
	var out := PackedStringArray()
	var rings := config.ring_count()
	if rings < 2:
		out.append("a world needs at least two rings (sectors per ring)")
		return out
	for pair: Array in [["level_bands", config.level_bands.size()], ["densities", config.densities.size()],
			["champion_chances", config.champion_chances.size()], ["traders", config.traders.size()],
			["quest_givers", config.quest_givers.size()], ["fountains", config.fountains.size()],
			["chests", config.chests.size()], ["big_chests", config.big_chests.size()],
			["shrines", config.shrines.size()], ["mimics", config.mimics.size()],
			["clue_sites", config.clue_sites.size()]]:
		if int(pair[1]) != rings:
			out.append("%s holds %d values for %d rings" % [pair[0], pair[1], rings])
	if config.ring_bounds.size() != rings - 1 or config.ring_noise.size() != rings - 1:
		out.append("ring_bounds and ring_noise need one value per ring boundary (%d)" % (rings - 1))
	var sites := Enums.SiteKind.size()
	if config.spacing_same.size() != sites or config.region_caps.size() != sites:
		out.append("spacing_same and region_caps need one value per site kind (%d)" % sites)
	for k in range(1, config.ring_bounds.size()):
		if config.ring_bounds[k] <= config.ring_bounds[k - 1]:
			out.append("ring_bounds must rise")
	if not config.ring_bounds.is_empty() and config.ring_bounds[config.ring_bounds.size() - 1] >= config.coast_radius:
		out.append("the last ring boundary lies beyond the coast")
	for k in range(1, config.level_bands.size()):
		if config.level_bands[k].y < config.level_bands[k - 1].y:
			out.append("level bands must not fall outward")
	for band: Vector2i in config.level_bands:
		if band.x < 1 or band.y < band.x:
			out.append("level band %s is not a range" % band)
	for sectors: int in config.sectors:
		if sectors < 1:
			out.append("every ring needs at least one sector")
	var reach := config.coast_radius + config.coast_noise
	var half := Vector2(config.grid_size) * 0.5
	if reach >= minf(half.x, half.y):
		out.append("the coast (%.1f) leaves the %s grid" % [reach, config.grid_size])
	if config.attempts < 1:
		out.append("attempts must be at least 1")
	if config.sea_look != null:
		out.append_array(_check_look(config.sea_look, Enums.Terrain.WATER, "the sea look"))
	if not config.shore_masks.is_empty() and config.shore_masks.size() != 16:
		out.append("the shore masks are %d, not 16" % config.shore_masks.size())
	for texture: Texture2D in config.shore_masks:
		if texture == null or texture.get_size() != TILE_SIZE:
			out.append("a shore mask is missing or not 128x128")
	return out


## The problems of a BE [param biome].
static func check_biome(biome: BiomeDef) -> PackedStringArray:
	var out := PackedStringArray()
	var terrains := Enums.Terrain.size()
	if biome.looks.size() != terrains:
		out.append("the biome needs one look per terrain id (%d), has %d" % [terrains, biome.looks.size()])
	else:
		for t in terrains:
			out.append_array(_check_look(biome.looks[t], t, "look %s" % Enums.Terrain.keys()[t]))
	if biome.obstacle_mix.size() != 3:
		out.append("obstacle_mix needs the three weights TREE, ROCK, BUSH")
	for w in biome.obstacle_mix:
		if w < 0.0:
			out.append("a negative obstacle weight")
	if biome.obstacle_share < 0.0 or biome.obstacle_share >= 1.0:
		out.append("obstacle_share outside 0..1")
	if biome.clump_size.x < 1 or biome.clump_size.y < biome.clump_size.x:
		out.append("clump_size %s is not a range" % biome.clump_size)
	if biome.water_bodies < 0 or biome.water_size.x < 1 or biome.water_size.y < biome.water_size.x:
		out.append("the water bodies' count or size is not valid")
	for w in biome.ring_weights:
		if w < 0.0:
			out.append("a negative ring weight")
	if biome.is_exclusive():
		for w in biome.ring_weights:
			if w > 0.0:
				out.append("an exclusive biome weighs no ring (only its boss's region takes it)")
				break
	elif biome.name_nouns.is_empty():
		out.append("a shared biome needs the nouns its region names draw from")
	for kind: int in biome.allowed_sites:
		if kind < 0 or kind >= Enums.SiteKind.size():
			out.append("allowed site %d is not an Enums.SiteKind value" % kind)
	return out


## The problems of a BE [param piece] (the camp, the guarded shrine).
static func check_set_piece(piece: SetPieceDef) -> PackedStringArray:
	var out := PackedStringArray()
	for cell: SetPieceCell in piece.cells:
		if cell == null:
			continue
		if not ROLES.has(cell.role):
			out.append("unknown set piece role %s" % cell.role)
		if cell.terrain < -1 or cell.terrain >= Enums.Terrain.size():
			out.append("set piece terrain %d is not an Enums.Terrain value" % cell.terrain)
		if cell.tile != null and cell.tile.get_size() != TILE_SIZE:
			out.append("the tile at %s is not 128x128" % cell.offset)
	return out


static func _check_look(look: TerrainLook, terrain_id: int, what: String) -> PackedStringArray:
	var out := PackedStringArray()
	if look == null:
		out.append("%s is missing" % what)
		return out
	if look.terrain != terrain_id:
		out.append("%s draws terrain %d" % [what, look.terrain])
	if look.textures.is_empty() and look.atlas == null:
		out.append("%s has no texture" % what)
	for texture: Texture2D in look.textures:
		if texture == null or texture.get_size() != TILE_SIZE:
			out.append("%s has a texture that is missing or not 128x128" % what)
	return out
