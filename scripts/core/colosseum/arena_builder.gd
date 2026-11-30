class_name ArenaBuilder
extends RefCounted
## Builds a bout's single floor (DECISIONS CO4, CO7; ARCHITECTURE §22.4), in place of FloorBuilder: the arena's walls
## and sand from its ArenaLayout, every cell on the arena's biome with the gate's cells drawn as the closed gate, the
## columns (the dungeon's Pillar), then the roster on the cells the day's stream gave it. Like FloorBuilder it never
## touches run.current_floor or the player: RunSession places the hero on [member DungeonFloor.spawn] (the hero's
## cell) and the members around it. Nothing here draws from a stream: the board already drew everything, so a bout's
## floor is the same for every player. Never instantiated.
##
## The floor has no exit door, no stairs, no stash and no hoard: [member DungeonFloor.exit] is the south gate's middle
## cell (a wall, where no feature stands), so RunSession.is_on_exit is false everywhere. Registration (and SPAWN) order:
## the columns in row-major order, then the enemies in roster order.


## The floor of [param card] for [param run] (run.factory and run.game are required), or null after one push_error
## for a missing factory, card or arena, or a layout that is not 19 x 15.
static func build(run: RunSession, card: BoutCard) -> DungeonFloor:
	if run == null or run.factory == null:
		push_error("ArenaBuilder.build: the run has no entity factory")
		return null
	if card == null or card.arena == null:
		push_error("ArenaBuilder.build: a bout card with an arena is required")
		return null
	var layout := ArenaLayout.parse(card.arena)
	if layout.size != Vector2i(ArenaLayout.WIDTH, ArenaLayout.HEIGHT):
		push_error("ArenaBuilder.build: %s is not %d x %d" % [card.arena.id, ArenaLayout.WIDTH, ArenaLayout.HEIGHT])
		return null
	var dfloor := DungeonFloor.new(0, layout.size.x, layout.size.y)
	var terrain := PackedByteArray()
	terrain.resize(layout.walls.size())
	for i: int in layout.walls.size():
		terrain[i] = DungeonFloor.TERRAIN_WALL if layout.walls[i] != 0 else DungeonFloor.TERRAIN_FLOOR
	dfloor.terrain = terrain
	dfloor.biomes.append(card.arena.biome)
	dfloor.rooms.append(Rect2i(Vector2i(1, 1), layout.size - Vector2i(2, 2)))
	dfloor.spawn = layout.hero
	var gate := layout.south_gate()
	dfloor.exit = gate[1] if gate.size() == 3 else layout.hero + Vector2i.DOWN
	var rules := run.game.colosseum if run.game != null else null
	if rules != null and rules.gate_textures.size() >= 3:
		for c: Vector2i in layout.gate:
			var part := layout.gate_part(c)
			if part >= 0 and rules.gate_textures[part] != null:
				dfloor.tile_overrides[c] = rules.gate_textures[part]
	var no_loot := SeededRng.new(card.run_seed)
	if rules != null and rules.pillar_template != null:
		for c: Vector2i in layout.columns:
			Spawner.spawn_on(run, dfloor, rules.pillar_template, c, no_loot)
	for i: int in mini(card.enemies.size(), card.cells.size()):
		# Milestone 22 step 6 (DECISIONS LV24, LV25): each enemy at the card's level for it; a boss bout's boss first.
		if i == 0 and card.boss != null:
			Bosses.spawn_bout_boss(run, dfloor, card)
			continue
		var opts := {"level": card.level_at(i)} if card.level_at(i) > 0 else {}
		var e := Spawner.spawn_on(run, dfloor, card.enemies[i], card.cells[i], no_loot, null, 0, opts)
		if e != null and dfloor.boss != null:
			dfloor.boss.guard_ids.append(e.id)
	return dfloor
