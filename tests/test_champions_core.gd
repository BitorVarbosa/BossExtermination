extends TestCase
## The champion rooms' core (roadmap milestone 14, slice 1; DECISIONS CH3 to CH9, CH13, CH15, CH16, CH18, CH22;
## ARCHITECTURE §33.3, §33.4): the content and its validator, the floor's roll (the rate, the same room for the same
## seed), the site (rock all round, the door on a side of the ring, its outside cell walkable, reachable, unreserved and
## free), the stairs, the hoard and the exit reachable with every door closed, the stream contract (a floor without its
## door is the floor without champion rooms, terrain included), the pool and its cap, and the window's numbers.

const SEEDS := 160


func _rules() -> ChampionRules:
	return DB.config.champions


# A copy of the shipped config without the champion rules (CH16).
func _plain() -> GameConfig:
	var plain := DB.config.duplicate() as GameConfig
	plain.champions = null
	return plain


# Builds floor [param f] of [param run_seed] on [param game] (null: DB.config); returns [floor, run].
func _build(run_seed: int, f: int = 0, game: GameConfig = null) -> Array:
	var run := DungeonAiWorld.make_build_run(run_seed)
	if game != null:
		run.game = game
	return [FloorBuilder.build(run, f), run]


# The floor's terrain and every live entity but a champion door: id, template, cell and loot names.
static func _floor_text(run: RunSession, dfloor: DungeonFloor) -> String:
	var lines := PackedStringArray([dfloor.terrain.hex_encode().md5_text()])
	for e: Entity in DungeonAiWorld.spawned(run):
		# DECISIONS CU31: the decoration props come after the door and keep clear of it, so they are left out too.
		# FR6: and the traps, after the decorations.
		if e.champion != null or Dressing.is_decoration(e) or Traps.is_trap(e):
			continue
		var loot := PackedStringArray()
		for stack: ItemStack in e.loot:
			loot.append(stack.def.display_name if stack.def != null else "-")
		lines.append("%d %s %s %s" % [e.id, String(e.template.id) if e.template != null else "-", e.cell,
				",".join(loot)])
	return "\n".join(lines)


# A room of [param template_id] with [param power_ids] on floor index [param floor_index] (nothing placed).
func _room(template_id: StringName, power_ids: Array[StringName] = [], floor_index: int = 0) -> ChampionRoom:
	var room := ChampionRoom.new()
	room.floor_index = floor_index
	room.template = DB.get_def(template_id) as EntityTemplate
	for power_id: StringName in power_ids:
		room.powers.append(DB.get_def(power_id) as ChampionPowerDef)
	room.gold = _rules().gold_for(floor_index)
	return room


# --- content -------------------------------------------------------------------------------------------------------


func test_the_rules_hold_six_powers_and_the_door() -> void:
	var rules := _rules()
	assert_not_null(rules, "GameConfig.champions")
	assert_eq(rules.id, ChampionRules.ID)
	assert_eq(rules.chance, 0.33)
	assert_eq(rules.powers.size(), 6)
	var ids := PackedStringArray()
	for power: ChampionPowerDef in rules.powers:
		ids.append(String(power.id))
		assert_not_null(power.icon, "%s has its icon" % power.id)
		assert_true(power.line.ends_with("."), "%s's line is a sentence" % power.id)
	assert_eq(ids, PackedStringArray(["power.vampiric", "power.thorny", "power.mighty", "power.stoneskin",
			"power.venomous", "power.frenzied"]))
	var door := rules.door_template
	assert_eq(door.id, &"prop.champion_door")
	assert_eq(door.interact, Enums.InteractKind.CHAMPION_DOOR)
	assert_eq(door.faction, Enums.Faction.NEUTRAL)
	assert_null(door.stat_block, "a door cannot be hurt")
	assert_true(door.blocks_movement and door.blocks_sight)
	assert_false(door.can_move)
	assert_not_null(door.open_texture, "the open door")
	assert_eq(rules.room_sizes[0], Vector2i(5, 5))
	assert_eq(rules.room_sizes[-1], Vector2i(3, 3))


func test_stoneskin_never_fades_and_is_not_harmful() -> void:
	var stone := DB.get_def(&"cond.stoneskin") as ConditionDef
	assert_eq(stone.decay, Enums.DecayMode.NONE)
	assert_false(stone.is_harmful, "a cleanse never lifts it")
	var reduce := stone.effects[0] as DamageReductionConditionEffect
	assert_eq(reduce.flat_per_stack, 2.0, "every hit 2 lower (CH9)")


func test_the_counts_the_cap_and_the_gold() -> void:
	var rules := _rules()
	# Milestone 22 step 2 (DECISIONS LV14, CH9 as amended): one power on floors 1 and 2, two from floor 3, three from 6.
	assert_eq(rules.power_count(0), 1, "one power on the first floor (CH9)")
	assert_eq(rules.power_count(1), 1, "and on the second (LV14)")
	assert_eq(rules.power_count(2), 2)
	assert_eq(rules.power_count(7), 3, "the last entry repeats")
	assert_eq(rules.threat_cap(0), 3)
	assert_eq(rules.threat_cap(2), 7)
	assert_eq(rules.gold_for(0), 40, "25 + 15 on floor 1 (CH13)")
	assert_eq(rules.gold_for(2), 70)
	var vampiric := DB.get_def(&"power.vampiric") as ChampionPowerDef
	assert_eq(vampiric.amount_at(0, rules), 3)
	assert_eq(vampiric.amount_at(2, rules), 5)
	assert_eq(vampiric.amount_at(9, rules), 7, "capped at floor index 4 (CH22)")
	assert_eq(vampiric.line_at(2, rules), "heals 5 HP with each hit that draws blood.")
	var copy := vampiric.make_passive(2, rules) as VampiricPassive
	assert_eq(copy.amount, 5)
	assert_eq((vampiric.passive as VampiricPassive).amount, 0, "the content is never changed")


func test_the_validator_accepts_the_shipped_content() -> void:
	assert_eq(DB.check(_rules()), PackedStringArray(), "the rules")
	for power: ChampionPowerDef in _rules().powers:
		assert_eq(DB.check(power), PackedStringArray(), String(power.id))


func test_the_validator_refuses_a_power_twice_and_a_door_with_stats() -> void:
	var rules := _rules().duplicate() as ChampionRules
	rules.powers = [_rules().powers[0], _rules().powers[0]]
	assert_true(DB.check(rules).size() > 0, "a power twice")
	var bad_door := _rules().duplicate() as ChampionRules
	bad_door.door_template = DB.get_def(&"enemy.goblin") as EntityTemplate
	assert_true(DB.check(bad_door).size() > 0, "a door with stats")
	var empty := (_rules().powers[0] as ChampionPowerDef).duplicate() as ChampionPowerDef
	empty.passive = null
	assert_true(DB.check(empty).size() > 0, "a power that grants nothing")


# --- the roll ------------------------------------------------------------------------------------------------------


func test_about_one_floor_in_three_rolls_a_room() -> void:
	var hits := 0
	var big := 0
	for s: int in SEEDS:
		var built := _build(1000 + s)
		var dfloor: DungeonFloor = built[0]
		if dfloor.champion != null:
			hits += 1
			if dfloor.champion.interior.size.x * dfloor.champion.interior.size.y >= 16:
				big += 1
		DungeonAiWorld.teardown(built[1])
	var rate := float(hits) / SEEDS
	assert_true(rate > 0.22 and rate < 0.45, "CH3: about 33 %% of floors, got %.2f" % rate)
	assert_true(big * 2 > hits, "most rooms are 4×4 or bigger (%d of %d)" % [big, hits])


func test_the_same_seed_rolls_the_same_room() -> void:
	for s: int in 40:
		var a := _build(2000 + s, 1)
		var b := _build(2000 + s, 1)
		var ra: ChampionRoom = (a[0] as DungeonFloor).champion
		var rb: ChampionRoom = (b[0] as DungeonFloor).champion
		assert_eq(ra == null, rb == null)
		if ra != null:
			assert_eq(ra.interior, rb.interior)
			assert_eq(ra.door, rb.door)
			assert_eq(ra.template, rb.template)
			assert_eq(ra.power_names(), rb.power_names())
			assert_eq(ra.hoard.def.display_name, rb.hoard.def.display_name)
			assert_eq(ra.gold, rb.gold)
		DungeonAiWorld.teardown(a[1])
		DungeonAiWorld.teardown(b[1])


func test_a_floor_without_its_door_is_the_floor_without_champion_rooms() -> void:
	var compared := 0
	for s: int in SEEDS:
		for f: int in 2:
			var with := _build(3000 + s, f)
			var without := _build(3000 + s, f, _plain())
			var dfloor: DungeonFloor = with[0]
			assert_null((without[0] as DungeonFloor).champion, "no room without the rules (CH16)")
			if dfloor.champion != null:
				compared += 1
				assert_eq(_floor_text(with[1], dfloor), _floor_text(without[1], without[0]),
						"CH15: seed %d floor %d keeps its terrain and every other entity, id and loot" % [3000 + s, f])
			DungeonAiWorld.teardown(with[1])
			DungeonAiWorld.teardown(without[1])
	assert_true(compared > 25, "enough floors with a room were compared (%d)" % compared)


func test_the_site_is_sealed_rock_with_its_door_on_a_side() -> void:
	var placed := 0
	for s: int in SEEDS:
		for f: int in 2:
			var built := _build(4000 + s, f)
			var dfloor: DungeonFloor = built[0]
			var room := dfloor.champion
			if room == null:
				DungeonAiWorld.teardown(built[1])
				continue
			placed += 1
			var ring := room.interior.grow(1)
			for y in range(ring.position.y, ring.end.y):
				for x in range(ring.position.x, ring.end.x):
					assert_false(dfloor.is_walkable(Vector2i(x, y)), "rock until opened (CH6)")
			assert_true(room.interior.position.x >= 1 and room.interior.position.y >= 1)
			assert_true(room.interior.end.x <= dfloor.width - 1 and room.interior.end.y <= dfloor.height - 1)
			assert_true(ring.has_point(room.door) and not room.interior.has_point(room.door), "the door on the ring")
			var corner := (room.door.x == ring.position.x or room.door.x == ring.end.x - 1) \
					and (room.door.y == ring.position.y or room.door.y == ring.end.y - 1)
			assert_false(corner, "never a corner")
			assert_eq(Dir8.chebyshev(room.door, room.outside), 1)
			assert_true(room.door.x == room.outside.x or room.door.y == room.outside.y, "straight out")
			assert_false(ring.has_point(room.outside))
			assert_true(dfloor.is_walkable(room.outside))
			assert_false(Spawner.is_reserved(dfloor, room.outside))
			var blocker := dfloor.occupancy.blocker_at(room.outside)
			assert_true(blocker == null or blocker.can_move, "no fixed prop in front of the door")
			var doors := 0
			for e: Entity in dfloor.occupancy.at(room.door):
				if e.champion == room and e.id == room.door_id:
					doors += 1
			assert_eq(doors, 1, "the door stands on its wall cell")
			assert_eq(room.powers.size(), _rules().power_count(f))
			assert_not_null(room.hoard, "a hoard item")
			assert_true(int(room.hoard.def.rarity) >= Enums.Rarity.RARE, "Rare or Epic (CH4)")
			for power: ChampionPowerDef in room.powers:
				assert_eq(room.powers.count(power), 1, "never the same power twice")
			DungeonAiWorld.teardown(built[1])
	assert_true(placed > 50, "enough rooms were placed (%d)" % placed)


func test_the_stairs_the_hoard_and_the_exit_never_need_the_door() -> void:
	var checked := 0
	for s: int in 60:
		for f: int in 4:
			var built := _build(5000 + s, f)
			var run: RunSession = built[1]
			var dfloor: DungeonFloor = built[0]
			if dfloor == null:
				DungeonAiWorld.teardown(run)
				continue
			var without := _build(5000 + s, f, _plain())
			var reach := ChampionRoll.reach_of(dfloor)
			# DECISIONS FR4, FR6: the decorations come after the door and keep clear of it, so a room may hold a
			# different number of them beside a door; the terrain's reach is compared without them.
			assert_eq(_bare_reach(run, dfloor).size(), _bare_reach(without[1], without[0]).size(),
					"seed %d floor %d: the closed room changes nothing reachable" % [5000 + s, f])
			if dfloor.champion != null:
				checked += 1
				for c: Vector2i in dfloor.champion.cells():
					assert_false(reach.has(c), "the sealed room is never walked")
			assert_true(_beside(reach, dfloor.exit), "the exit")
			if dfloor.has_stairs:
				assert_true(reach.has(dfloor.stairs), "the stairs (seed %d floor %d)" % [5000 + s, f])
			if dfloor.has_hoard:
				assert_true(_beside(reach, dfloor.hoard_cell), "the hoard (seed %d floor %d)" % [5000 + s, f])
			DungeonAiWorld.teardown(run)
			DungeonAiWorld.teardown(without[1])
	assert_true(checked > 30, "enough floors with a room were walked (%d)" % checked)


# ChampionRoll.reach_of [param dfloor] with its decorations lifted off for the walk (put back after it).
static func _bare_reach(run: RunSession, dfloor: DungeonFloor) -> Dictionary:
	var lifted: Array[Entity] = []
	for e: Entity in DungeonAiWorld.spawned(run):
		if Dressing.is_decoration(e):
			dfloor.occupancy.remove(e)
			lifted.append(e)
	var reach := ChampionRoll.reach_of(dfloor)
	for e: Entity in lifted:
		dfloor.occupancy.add(e)
	return reach


# True when [param c] or one of its neighbours is in [param reach] (a chest stands on its cell).
static func _beside(reach: Dictionary, c: Vector2i) -> bool:
	if reach.has(c):
		return true
	for d: Vector2i in Dir8.ALL8:
		if reach.has(c + d):
			return true
	return false


func test_the_pool_keeps_the_floor_s_movers_under_the_cap() -> void:
	var rules := _rules()
	var table := (DB.get_def(&"biome.ruins") as BiomeDef).spawn_table
	for f: int in 4:
		var pool := ChampionRoll.pool(table, f, rules)
		assert_false(pool.is_empty(), "floor %d has a pool" % f)
		for entry: SpawnEntry in pool:
			assert_true(entry.template.threat <= rules.threat_cap(f), "%s under the cap" % entry.template.id)
			assert_true(entry.template.can_move, "%s moves" % entry.template.id)
	var heavy := table.duplicate() as SpawnTable
	var big: Array[SpawnEntry] = []
	for entry: SpawnEntry in table.enemies:
		if entry != null and entry.template != null and entry.template.threat >= 7 and entry.template.can_move:
			big.append(entry)
	heavy.enemies = big
	var fallback := ChampionRoll.pool(heavy, 0, rules)
	assert_false(fallback.is_empty(), "the lowest movers when none is under the cap (CH7)")
	var lowest := 99
	for entry: SpawnEntry in big:
		lowest = mini(lowest, entry.template.threat)
	for entry: SpawnEntry in fallback:
		assert_eq(entry.template.threat, lowest)


func test_the_window_numbers() -> void:
	var rules := _rules()
	var plain := _room(&"enemy.ogre2")
	assert_eq(Champions.hit_of(plain, rules), 11, "9 × 1.25, rounded (CH18)")
	var mighty := _room(&"enemy.ogre2", [&"power.mighty"])
	assert_eq(Champions.hit_of(mighty, rules), 17, "9 × 1.25 × 1.5 = 16.9")
	var run := DungeonAiWorld.make_build_run(77)
	# DECISIONS LV1, LV2 (milestone 22 step 1): × 2 its level's budget (the Ogre's lowest level, strong).
	var ogre := plain.template
	assert_eq(Champions.hp_of(run, plain), MonsterLevels.health_at(ogre, ogre.level_min, DB.config) * 2, "× 2")
	assert_eq(Champions.hit_of(plain, rules, run), floori(9.0 * 1.25 * MonsterLevels.damage_factor_at(ogre,
			ogre.level_min, DB.config) + 0.5), "× the level's factor")
	DungeonAiWorld.teardown(run)
	assert_eq(plain.champion_name(), "Ogre Champion")
	plain.interior = Rect2i(5, 1, 3, 3)
	plain.door = Vector2i(6, 4)
	assert_eq(plain.cells().size(), 10, "nine cells and the doorway")
	assert_eq(plain.centre(), RawMap.room_center(plain.interior))
