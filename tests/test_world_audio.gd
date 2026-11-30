extends TestCase
## Milestone 20, step 2 (DECISIONS JU5, JU6, JU9, JU18; ARCHITECTURE §39.3; UI_DESIGN 32.2, 32.3): the replay's world
## cues. The core's additive VisualEvent facts (weapon class, body, element, the definition of a popup), the cue table
## (ReplayCues), the replay playing each cue as its visual lands (a scripted fight: swing, hit, crit, death, pickup),
## the fog (hidden events are silent), the speeds (Fast plays every cue, Instant the round's loudest), the same rounds
## playing the same cues twice, the heartbeat, the use cues and the run's end. The replay is driven frame by frame
## (manual_clock) against a recording stage; cues are read from ReplayPlayer.sound_played and Audio.cue_played.

const FRAME := 1.0 / 60.0


## A recording stage with a canvas: a cell's centre is 32 canvas pixels a column (the replay pans from it).
class CanvasStage:
	extends ReplayRecordingStage

	func canvas_x(cell: Vector2i) -> float:
		return cell.x * 32.0 + 16.0


var _fx: RunFixture
var _player: ReplayPlayer
var _stage: ReplayRecordingStage
var _sounds: Array[StringName] = []
var _xs: Array[float] = []


func before_each() -> void:
	_fx = null
	_player = null
	_stage = null
	_sounds = []
	_xs = []


func after_each() -> void:
	Settings.set_value(Settings.ANIMATION_SPEED, 1.0)
	if _player != null:
		_player.free()
		_player = null
	if _fx != null:
		_fx.dispose()
		_fx = null


# --- the core's facts (VisualFacts) ----------------------------------------------------------------------------------


func test_the_core_sets_each_attack_s_weapon_class_from_its_skill() -> void:
	var cases := {
		&"skill.swordbasic": &"blade", &"skill.axebasic": &"blade", &"skill.spearbasic": &"blade",
		&"skill.macebasic": &"blunt", &"skill.fists": &"light", &"skill.daggerbasic": &"light",
		&"skill.whipbasic": &"light", &"skill.e.bite": &"light", &"skill.e.claw": &"light", &"skill.e.smash": &"blunt",
		&"skill.e.slash": &"blade", &"skill.e.thunder_fist": &"blunt", &"skill.shieldbash": &"blunt",
		&"skill.backstab": &"light",
	}
	for id: StringName in cases:
		var skill := DB.get_def(id) as SkillDef
		assert_not_null(skill, "%s exists" % id)
		assert_eq(VisualFacts.weapon_class_of(skill), cases[id], "%s swings %s" % [id, cases[id]])
	var shoot := DB.get_def(&"skill.shoot") as SkillDef
	assert_eq(VisualFacts.weapon_class_of(shoot, &"arrow", true), &"bow", "a bow's arrow")
	var rock := DB.get_def(&"skill.throw_rock") as SkillDef
	assert_eq(VisualFacts.weapon_class_of(rock, &"arrow", true), &"throw", "a thrown supply")
	var fireball := DB.get_def(&"skill.fireball") as SkillDef
	assert_eq(VisualFacts.weapon_class_of(fireball, &"fireball", true), &"", "a spell's missile has no weapon")


func test_the_core_sets_bodies_and_elements_from_existing_content() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(9, 7, Vector2i(4, 3))
	var cases := {&"enemy.goblin": &"humanoid", &"enemy.skeleton": &"bone", &"enemy.jelly": &"soft",
			&"enemy.bat": &"flesh"}
	var x := 1
	for id: StringName in cases:
		var e := _fx.spawn(id, Vector2i(x, 1))
		x += 2
		assert_eq(VisualFacts.body_of(e), cases[id], "%s's body" % id)
	assert_eq(VisualFacts.body_of(_fx.run.player), &"humanoid", "the hero walks upright")
	assert_eq(VisualFacts.body_of(null), &"")
	assert_eq(VisualFacts.element_of(DB.get_def(&"skill.fireball") as SkillDef), &"fire")
	assert_eq(VisualFacts.element_of(DB.get_def(&"skill.swordbasic") as SkillDef), &"slashing")
	assert_eq(VisualFacts.element_of(null), &"")
	assert_eq(VisualFacts.element_key(null), &"")


func test_a_real_fight_records_its_facts_and_plays_its_cues_in_order() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(9, 7, Vector2i(4, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(5, 3))
	_play_opening_of_arena()
	var hero := _fx.run.player
	hero.stats.stat(_fx.run.game.stat_crit).add_modifier(StatModifier.new(1.0))
	goblin.stats.hp.set_current(1.0)
	var basic := hero.skills.basic_attack()
	var result := _fx.submit(UseSkillAction.new(basic, CastPlan.at_entity(basic, goblin)))
	assert_true(result.accepted, "the hero attacks the goblin: %s" % result.reason)
	var batch := _fx.last_batch()
	var lunges := RunFixture.events_of(batch, Enums.VisualKind.LUNGE)
	assert_eq(lunges.size(), 1, "one attack")
	if lunges.is_empty():
		return
	assert_eq(lunges[0].weapon_class, VisualFacts.weapon_class_of(basic), "the lunge carries its weapon class")
	var shakes := RunFixture.events_of(batch, Enums.VisualKind.SHAKE)
	assert_eq(shakes.size(), 1)
	assert_eq(shakes[0].body, &"humanoid", "the hit carries the goblin's body")
	assert_eq(shakes[0].element, VisualFacts.element_of(basic), "and its element")
	assert_eq(shakes[0].int_value, 1, "a crit")
	assert_eq(RunFixture.events_of(batch, Enums.VisualKind.FLASH)[0].body, &"humanoid")
	var deaths := RunFixture.events_of(batch, Enums.VisualKind.DEATH)
	assert_eq(deaths.size(), 1, "the goblin died")
	assert_eq(deaths[0].body, &"humanoid", "the death carries its body")
	_player.play(batch)
	_settle()
	var swing: StringName = ReplayCues.SWINGS[lunges[0].weapon_class]
	var heard := _sounds.filter(func(cue: StringName) -> bool: return not ReplayCues.is_jingle(cue))
	assert_eq(heard, [swing, &"hit_flesh", &"hit_crit", &"die_humanoid"],
			"swing at the lunge's start, the hit and the crit at the apex, the death after: %s" % [_sounds])


# --- the table (ReplayCues) ------------------------------------------------------------------------------------------


func test_the_table_maps_swings_hits_deaths_and_spells() -> void:
	var facts := ReplayCues.Facts.new()
	var lunge := VisualEvent.lunge(1, Vector2i.ZERO, Vector2i.RIGHT)
	for weapon: StringName in [&"blade", &"blunt", &"light", &""]:
		lunge.weapon_class = weapon
		assert_eq(ReplayCues.cues_for(lunge, facts), [ReplayCues.SWINGS[weapon]] as Array[StringName], str(weapon))
	var bow := VisualEvent.projectile(1, Vector2i.ZERO, Vector2i(3, 0))
	bow.weapon_class = &"bow"
	assert_eq(ReplayCues.cues_for(bow, facts), [&"bow_release", &"arrow_fly"] as Array[StringName])
	bow.weapon_class = &"throw"
	assert_eq(ReplayCues.cues_for(bow, facts), [&"throw", &"arrow_fly"] as Array[StringName])
	bow.weapon_class = &""
	assert_eq(ReplayCues.cues_for(bow, facts), [&"bolt_fly"] as Array[StringName], "a spell's missile")
	var hit := VisualEvent.shake(2, Vector2i.ZERO, Vector2i.RIGHT)
	hit.target_id = 1
	for body: StringName in [&"flesh", &"humanoid", &"armour", &"bone", &"soft", &"insect", &"big"]:
		hit.body = body
		assert_eq(ReplayCues.cue_for(hit, facts), ReplayCues.HITS[body], "a hit on %s" % body)
	hit.int_value = 1
	hit.body = &"bone"
	assert_eq(ReplayCues.cues_for(hit, facts), [&"hit_bone", &"hit_crit"] as Array[StringName], "a crit layers")
	hit.int_value = 0
	hit.element = &"cold"
	assert_eq(ReplayCues.cue_for(hit, facts), &"impact_frost", "a magic hit sounds as the spell")
	var tick := VisualEvent.shake(2)
	tick.element = &"poison"
	assert_true(ReplayCues.is_tick(tick))
	assert_eq(ReplayCues.cue_for(tick, facts), &"tick_poison")
	tick.element = &"fire"
	assert_eq(ReplayCues.cue_for(tick, facts), &"tick_burn")
	tick.element = &"slashing"
	assert_eq(ReplayCues.cue_for(tick, facts), &"tick_bleed")
	tick.element = &"holy"
	assert_eq(ReplayCues.cues_for(tick, facts).size(), 0, "other ticks are silent")
	var death := VisualEvent.death(2, true)
	for body: StringName in ReplayCues.DEATHS:
		death.body = body
		assert_eq(ReplayCues.cue_for(death, facts), ReplayCues.DEATHS[body])
	var cast := VisualEvent.cast(1, Vector2i.ZERO, Vector2i(3, 0), &"skill.x")
	var impact := VisualEvent.impact(1, &"skill.x", [Vector2i(3, 0)] as Array[Vector2i])
	var words := {&"fire": &"fire", &"cold": &"frost", &"lightning": &"lightning", &"poison": &"poison",
			&"holy": &"holy", &"shadow": &"dark", &"slashing": &"arcane", &"": &"arcane"}
	for element: StringName in words:
		cast.element = element
		impact.element = element
		assert_eq(ReplayCues.cue_for(cast, facts), StringName("cast_" + str(words[element])))
		assert_eq(ReplayCues.cue_for(impact, facts), StringName("impact_" + str(words[element])))
	var self_cast := VisualEvent.cast(1, Vector2i.ZERO, Vector2i.ZERO, &"skill.x")
	assert_eq(ReplayCues.cues_for(self_cast, facts).size(), 0, "a self cast without an element waits for its aura")


func test_the_table_maps_popups_pickups_and_the_party() -> void:
	var facts := ReplayCues.Facts.new()
	var dodge := VisualEvent.popup(2, Vector2i.ZERO, "Dodged")
	dodge.tag = DamageService.DODGE_TAG
	assert_eq(ReplayCues.cue_for(dodge, facts), &"miss_whoosh")
	var blocked := VisualEvent.popup(2, Vector2i.ZERO, "Blocked")
	blocked.tag = CombatText.POPUP_WORD
	assert_eq(ReplayCues.cue_for(blocked, facts), &"block")
	var alert := VisualEvent.popup(2, Vector2i.ZERO, "!")
	alert.tag = EnemyBrain.ALERT_TAG
	assert_eq(ReplayCues.cue_for(alert, facts), &"alert")
	alert.text = "?"
	assert_eq(ReplayCues.cue_for(alert, facts), &"query")
	var trap := VisualEvent.popup(2, Vector2i.ZERO, "Blade trap")
	trap.tag = Traps.FIRED_TAG
	for id: StringName in ReplayCues.TRAPS:
		trap.def_id = id
		assert_eq(ReplayCues.cue_for(trap, facts), ReplayCues.TRAPS[id])
	trap.def_id = &"trap.teleport"
	assert_eq(ReplayCues.cues_for(trap, facts).size(), 0, "the teleport trap's blink plays its own cues")
	var condition := VisualEvent.popup(2, Vector2i.ZERO, "Burn ×2")
	condition.tag = CombatText.POPUP_CONDITION
	assert_eq(ReplayCues.condition_kind_of(DB.get_def(&"cond.burn") as ConditionDef), ReplayCues.CONDITION_DEBUFF)
	assert_eq(ReplayCues.condition_kind_of(DB.get_def(&"cond.shield") as ConditionDef), ReplayCues.CONDITION_SHIELD)
	assert_eq(ReplayCues.condition_kind_of(DB.get_def(&"cond.might") as ConditionDef), ReplayCues.CONDITION_BUFF)
	for kind: StringName in ReplayCues.CONDITIONS:
		facts.condition = kind
		assert_eq(ReplayCues.cue_for(condition, facts), ReplayCues.CONDITIONS[kind])
	var pickup := VisualEvent.pickup(1, null, 3, "+3 Gold", 0, &"item.gold")
	facts.item_kind = ReplayCues.item_kind_of(DB.item(&"item.gold"))
	facts.gold = 3
	assert_eq(ReplayCues.cue_for(pickup, facts), &"pickup_gold_small")
	facts.gold = ReplayCues.BIG_GOLD
	assert_eq(ReplayCues.cue_for(pickup, facts), &"pickup_gold_big", "a pile of 50 or more")
	assert_eq(ReplayCues.item_kind_of(DB.item(&"item.healthpotion")), ReplayCues.ITEM_POTION)
	assert_eq(ReplayCues.item_kind_of(DB.item(&"item.scrollfireball")), ReplayCues.ITEM_SCROLL)
	assert_eq(ReplayCues.item_kind_of(DB.item(&"it.longsword")), ReplayCues.ITEM_OTHER)
	assert_eq(ReplayCues.item_kind_of(DB.item(&"it.shield")), ReplayCues.ITEM_ARMOUR)
	var hp := VisualEvent.hp(1, 40.0, 100.0)
	var party := ReplayCues.Facts.new()
	party.party = true
	party.hero = true
	party.hp_loss = 0.09
	assert_eq(ReplayCues.cues_for(hp, party).size(), 0, "a loss under 10 % is silent")
	party.hp_loss = ReplayCues.HURT_FRACTION
	assert_eq(ReplayCues.cue_for(hp, party), &"hurt_hero")
	party.hero = false
	assert_eq(ReplayCues.cue_for(hp, party), &"hurt_ally", "a member or the pet")
	party.party = false
	assert_eq(ReplayCues.cues_for(hp, party).size(), 0, "an enemy's loss is silent")
	var level := VisualEvent.level_up(4, 1)
	assert_eq(ReplayCues.cues_for(level, ReplayCues.Facts.new()).size(), 0, "a member's level-up is silent")
	var hero_facts := ReplayCues.Facts.new()
	hero_facts.hero = true
	assert_eq(ReplayCues.cue_for(level, hero_facts), &"jingle_level_up", "the hero's plays the jingle")
	var move := VisualEvent.move(1, Vector2i.ZERO, Vector2i.RIGHT)
	assert_eq(ReplayCues.cues_for(move, ReplayCues.Facts.new()).size(), 0, "other walkers are silent (J4)")
	hero_facts.floor_family = ReplayCues.FLOOR_SOFT
	assert_eq(ReplayCues.cue_for(move, hero_facts), &"step_soft")
	var bout := ReplayCues.Facts.new()
	bout.bout = true
	assert_eq(ReplayCues.cues_for(VisualEvent.death(2, true), bout), [&"die_beast", &"crowd_cheer"] as Array[StringName],
			"a bout's kill cheers")


func test_the_footsteps_follow_the_biome_s_floor_family() -> void:
	var cases := {
		"res://assets/dcss/dungeon/floor/grey_dirt_0_new.png": &"soft",
		"res://assets/dcss/dungeon/floor/lair_0_new.png": &"soft",
		"res://assets/dcss/dungeon/floor/grass/grass_flowers_blue_1_new.png": &"soft",
		"res://assets/dcss/dungeon/floor/floor_sand_rock_0.png": &"soft",
		"res://assets/dcss/dungeon/floor/bog_green_0_new.png": &"soft",
		"res://assets/dcss/dungeon/floor/sandstone_floor_0.png": &"stone",
		"res://assets/dcss/dungeon/floor/crypt_domino_1a.png": &"stone",
		"res://assets/dcss/dungeon/floor/limestone_0.png": &"stone",
		"res://assets/dcss/dungeon/floor/wood_plank_1.png": &"wood",
		"": &"stone",
	}
	for path: String in cases:
		assert_eq(ReplayCues.floor_family_of(path), cases[path], path)
	var families := {}
	for found: Variant in DB.all(&"BiomeDef"):
		var biome := found as BiomeDef
		if biome == null or biome.tiles == null or biome.tiles.floor_textures.is_empty():
			continue
		var main := biome.tiles.floor_textures[clampi(biome.tiles.floor_main, 0, biome.tiles.floor_textures.size() - 1)]
		families[ReplayCues.floor_family_of(main.resource_path)] = true
	assert_true(families.has(ReplayCues.FLOOR_STONE) and families.has(ReplayCues.FLOOR_SOFT),
			"the biomes walk on stone and on soft ground: %s" % [families.keys()])


func test_every_cue_the_table_names_exists() -> void:
	var names: Array[StringName] = [ReplayCues.BLINK_IN, ReplayCues.ARROW_HIT, ReplayCues.STAIRS_DOWN,
			ReplayCues.ABYSS_WHISPER, ReplayCues.FLOOR_CLEAR, ReplayCues.LEVEL_UP, HeartbeatLoop.CUE,
			GraveyardScreen.TOLL_CUE, &"crowd_gasp", &"crowd_cheer", &"heal", &"blink_out", &"champion_roar",
			&"chest_open", &"stash_open", &"door_open", &"miss_whoosh", &"block", &"alert", &"query", &"trap_found",
			&"hurt_hero", &"hurt_ally", &"bow_release", &"throw", &"arrow_fly", &"bolt_fly", &"hit_crit"]
	for table: Dictionary in [ReplayCues.STEPS, ReplayCues.SWINGS, ReplayCues.HITS, ReplayCues.DEATHS,
			ReplayCues.TICKS, ReplayCues.TRAPS, ReplayCues.PICKUPS, ReplayCues.CONDITIONS, ReplayCues.ALIASES]:
		for value: Variant in table.values():
			names.append(value)
	for alias: StringName in ReplayCues.ALIASES:
		names.append(alias)
	for word: Variant in ReplayCues.ELEMENT_WORDS.values():
		names.append(StringName("cast_" + str(word)))
		names.append(StringName("impact_" + str(word)))
	names.append_array([&"pickup_gold_small", &"pickup_gold_big", &"jingle_death", &"jingle_victory",
			&"jingle_daily", &"jingle_record", &"exit_door", &"drink", &"read_scroll", &"equip_weapon",
			&"equip_armour", &"encounter_chime"])
	for cue: StringName in names:
		assert_true(Audio.has_cue(cue), "%s has a cue" % cue)
	for cue: StringName in [&"jingle_level_up", &"jingle_floor_clear", &"jingle_victory", &"jingle_death",
			&"jingle_daily", &"jingle_record"]:
		assert_eq(Audio.cue_def(cue).bus, Audio.BUS_MUSIC, "%s is on the Music bus (JU6)" % cue)


# --- the replay ------------------------------------------------------------------------------------------------------


func test_a_scripted_fight_plays_swing_hit_crit_death_and_pickup() -> void:
	_setup(RunFixture.make(), true)
	_fx.open_arena(9, 7, Vector2i(4, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(5, 3))
	_play_opening_of_arena()
	var batch := _fight_batch(goblin)
	var asked: Array[StringName] = []
	var listener := func(cue: StringName) -> void: asked.append(cue)
	Audio.cue_played.connect(listener)
	_player.play(batch)
	_step(0.02)
	assert_eq(_sounds, [&"swing_blade"] as Array[StringName], "the swing at the lunge's start")
	_settle()
	_player.play(_loot_batch())
	_settle()
	Audio.cue_played.disconnect(listener)
	var expected: Array[StringName] = [&"swing_blade", &"hit_flesh", &"hit_crit", &"die_humanoid",
			_heard(&"pickup_gold_small")]
	assert_eq(_sounds, expected, "in the order their visuals land")
	assert_eq(asked, expected, "and through Audio (cue_played)")
	assert_eq(_xs[0], 4 * 32.0 + 16.0, "the swing pans from the attacker's cell")
	assert_eq(_xs[1], 5 * 32.0 + 16.0, "the hit from the victim's")


func test_hidden_events_are_silent() -> void:
	_setup(RunFixture.make())
	var rows: Array[String] = ["#########", "#...#...#", "#...#...#", "#########"]
	_fx.arena(rows, Vector2i(1, 1))
	var hidden := _fx.spawn(&"enemy.goblin", Vector2i(6, 1))
	var other := _fx.spawn(&"enemy.goblin", Vector2i(7, 1))
	var seen := _fx.spawn(&"enemy.goblin", Vector2i(2, 2))
	_play_opening_of_arena()
	assert_false(_fx.run.current_floor.is_visible(hidden.cell), "behind the wall")
	_player.play(_fight_batch(hidden, other))
	_settle()
	assert_eq(_sounds, [] as Array[StringName], "a fight in the fog is silent: %s" % [_sounds])
	_sounds.clear()
	_player.play(_fight_batch(seen))
	_settle()
	assert_eq(_sounds, [&"swing_blade", &"hit_flesh", &"hit_crit", &"die_humanoid"] as Array[StringName],
			"the same fight in view sounds")


func test_fast_plays_every_cue_and_instant_the_round_s_loudest() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(11, 7, Vector2i(4, 3))
	var goblins: Array[Entity] = [_fx.spawn(&"enemy.goblin", Vector2i(5, 3)), _fx.spawn(&"enemy.goblin", Vector2i(3, 3)),
			_fx.spawn(&"enemy.goblin", Vector2i(4, 4))]
	_play_opening_of_arena()
	_player.set_animation_speed(1.5)
	_player.play(_fight_batch(goblins[0]))
	_player.play(_loot_batch())
	_settle()
	assert_eq(_sounds.size(), 5, "Fast plays every cue: %s" % [_sounds])
	_sounds.clear()
	_player.set_animation_speed(0.0)
	var batch := _fight_batch(goblins[1])
	batch.events.append(VisualEvent.level_up(2, _fx.run.player.id))
	_player.play(batch)
	_player.advance(FRAME)
	assert_eq(_sounds, [&"jingle_level_up", &"die_humanoid"] as Array[StringName],
			"Instant: the jingle, then one cue, the kill over the hit over the swing")
	_sounds.clear()
	var step := VisualBatch.new()
	step.events.append(VisualEvent.move(_fx.run.player.id, Vector2i(4, 3), Vector2i(4, 2)))
	_player.play(step)
	_player.advance(FRAME)
	assert_eq(_sounds, [&"step_stone"] as Array[StringName], "a round of one step plays the step")


func test_the_same_rounds_play_the_same_cues_twice() -> void:
	# DECISIONS JU18: the same round plays the same cue sequence (two runs of one seed, one at Normal, one at Fast).
	var first := _bot_cues(1.0)
	var second := _bot_cues(1.5)
	assert_true(first.size() >= 20, "the bot's rounds made sounds: %d" % first.size())
	assert_eq(second, first, "the same cues in the same order")
	var third := _bot_cues(1.0)
	assert_eq(third, first, "and again")


func test_arrows_land_with_their_own_sound_without_a_hit() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(11, 7, Vector2i(2, 3))
	_play_opening_of_arena()
	var hero := _fx.run.player
	var shot := VisualEvent.projectile(hero.id, hero.cell, Vector2i(7, 3))
	shot.weapon_class = &"bow"
	var batch := VisualBatch.new()
	batch.turn_bounds = PackedInt32Array([0])
	batch.turn_actors = PackedInt32Array([hero.id])
	batch.events.append(shot)
	_player.play(batch)
	_settle()
	assert_eq(_sounds, [&"bow_release", &"arrow_fly", &"arrow_hit"] as Array[StringName])


func test_the_stairs_first_sight_plays_the_floor_clear_jingle_once() -> void:
	_setup(RunFixture.make())
	var rows: Array[String] = ["#########", "#...#...#", "#...#...#", "#########"]
	_fx.arena(rows, Vector2i(1, 1))
	var stairs := _fx.spawn(&"prop.stairs", Vector2i(6, 2))
	_play_opening_of_arena()
	assert_false(_fx.run.current_floor.is_visible(stairs.cell), "the stairs start out of sight")
	_fx.teleport_player(Vector2i(5, 1))
	var hero := _fx.run.player
	for i in 2:
		var batch := VisualBatch.new()
		batch.events.append(VisualEvent.popup(hero.id, hero.cell, "Hm"))
		_player.play(batch)
		_settle()
	assert_true(_fx.run.current_floor.is_visible(stairs.cell), "now in view")
	assert_eq(_sounds, [&"jingle_floor_clear"] as Array[StringName], "the first sight only: %s" % [_sounds])


func test_a_condition_and_a_trap_play_their_cues() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(11, 7, Vector2i(4, 3))
	_play_opening_of_arena()
	var hero := _fx.run.player
	var burn := VisualEvent.popup(hero.id, hero.cell, "Burn ×2")
	burn.tag = CombatText.POPUP_CONDITION
	burn.def_id = &"cond.burn"
	var fired := VisualEvent.popup(hero.id, hero.cell, "Blade trap")
	fired.tag = Traps.FIRED_TAG
	fired.def_id = &"trap.blade"
	var batch := VisualBatch.new()
	batch.events.append_array([burn, fired])
	_player.play(batch)
	_settle()
	assert_eq(_sounds, [&"debuff", &"trap_spikes"] as Array[StringName])


func test_the_heartbeat_follows_low_health() -> void:
	var heart := HeartbeatLoop.new()
	var beats: Array[StringName] = []
	var listener := func(cue: StringName) -> void:
		if cue == HeartbeatLoop.CUE:
			beats.append(cue)
	Audio.cue_played.connect(listener)
	heart.set_health(50.0, 100.0)
	assert_false(heart.is_beating(), "half health is calm")
	heart.set_health(20.0, 100.0)
	assert_true(heart.is_beating(), "under a quarter")
	assert_near(heart.interval(), HeartbeatLoop.SLOW_INTERVAL)
	heart._process(0.0)
	assert_eq(beats.size(), 1, "a beat at once")
	heart._process(HeartbeatLoop.SLOW_INTERVAL + 0.01)
	assert_eq(beats.size(), 2, "and one a beat")
	heart.set_health(5.0, 100.0)
	assert_near(heart.interval(), HeartbeatLoop.FAST_INTERVAL, 0.0001, "faster under a tenth")
	heart.set_health(30.0, 100.0)
	assert_false(heart.is_beating(), "back over a quarter: it stops")
	heart.set_health(20.0, 100.0)
	heart.set_health(0.0, 100.0)
	assert_false(heart.is_beating(), "a dead hero has no heartbeat")
	Audio.cue_played.disconnect(listener)
	heart.free()


func test_the_run_s_end_plays_its_jingles() -> void:
	var asked: Array[StringName] = []
	var listener := func(cue: StringName) -> void: asked.append(cue)
	Audio.cue_played.connect(listener)
	var result := RunResult.new()
	result.end = Enums.RunEnd.DIED
	DungeonScene.play_end_cues(result)
	result.end = Enums.RunEnd.LEFT_SAVED
	result.kind = Enums.DungeonKind.DAILY
	DungeonScene.play_end_cues(result)
	result.kind = Enums.DungeonKind.RANDOM
	DungeonScene.play_end_cues(result)
	result.end = Enums.RunEnd.LEFT_UNSAVED
	DungeonScene.play_end_cues(result)
	result.end = Enums.RunEnd.ABANDONED
	DungeonScene.play_end_cues(result)
	Audio.cue_played.disconnect(listener)
	assert_eq(asked, [&"jingle_death", &"exit_door", &"jingle_daily", &"exit_door", &"jingle_victory", &"exit_door"]
			as Array[StringName])


func test_using_and_equipping_items_pick_their_cues() -> void:
	_fx = RunFixture.make()
	var bag := _fx.run.player.inventory
	bag.add(DB.item(&"item.healthpotion"), 1)
	bag.add(DB.item(&"item.scrollfireball"), 1)
	bag.add(DB.item(&"it.longsword"), 1)
	var drink := UseItemAction.new(_fx.bag_stack(&"item.healthpotion").uid)
	assert_eq(WindowManager.use_cue(_fx.run, drink), _if_bound(&"drink"))
	var read := UseItemAction.new(_fx.bag_stack(&"item.scrollfireball").uid)
	assert_eq(WindowManager.use_cue(_fx.run, read), _if_bound(&"read_scroll"))
	var equip := EquipAction.new(_fx.bag_stack(&"it.longsword").uid)
	assert_eq(WindowManager.use_cue(_fx.run, equip), _if_bound(&"equip_weapon"))
	assert_eq(WindowManager.use_cue(_fx.run, WaitAction.new()), &"", "other actions have none")
	assert_eq(WindowManager.use_cue(null, drink), &"")


# --- helpers ---------------------------------------------------------------------------------------------------------


# The cue the replay plays for [param cue]: its alias when it is silent (ReplayCues.ALIASES).
func _heard(cue: StringName) -> StringName:
	var def := Audio.cue_def(cue)
	if (def == null or def.is_silent()) and ReplayCues.ALIASES.has(cue):
		return ReplayCues.ALIASES[cue]
	return cue


# [param cue] when it has a sound, else empty (WindowManager.use_cue keeps ui_equip for a silent one).
func _if_bound(cue: StringName) -> StringName:
	var def := Audio.cue_def(cue)
	return cue if def != null and not def.is_silent() else &""


# A hand-built round: [param attacker] (the hero by default) lunges at [param victim] with a blade (its apex: a crit's
# number, shake and flash, then the death).
func _fight_batch(victim: Entity, attacker: Entity = null) -> VisualBatch:
	var hero := attacker if attacker != null else _fx.run.player
	var lunge := VisualEvent.lunge(hero.id, hero.cell, victim.cell)
	lunge.weapon_class = &"blade"
	var number := VisualEvent.number(victim.id, victim.cell, 12.0, Color.WHITE, &"element.slashing", true)
	var shake := VisualEvent.shake(victim.id, hero.cell, victim.cell, true)
	shake.target_id = hero.id
	shake.body = &"humanoid"
	shake.element = &"slashing"
	var flash := VisualEvent.flash(victim.id)
	flash.body = &"humanoid"
	var death := VisualEvent.death(victim.id, true)
	death.body = &"humanoid"
	lunge.impacts.append_array([number, shake, flash, death] as Array[VisualEvent])
	var batch := VisualBatch.new()
	batch.turn_bounds = PackedInt32Array([0])
	batch.turn_actors = PackedInt32Array([hero.id])
	batch.events.append(lunge)
	return batch


# A hand-built round: the hero picks up 3 gold.
func _loot_batch() -> VisualBatch:
	var hero := _fx.run.player
	var batch := VisualBatch.new()
	batch.events.append(VisualEvent.pickup(hero.id, null, 3, "+3 Gold", 0, &"item.gold", CombatText.COLOR_GOLD))
	return batch


# The world cues of 30 bot rounds of the fixture's seed, replayed at [param speed].
func _bot_cues(speed: float) -> Array[StringName]:
	if _player != null:
		_player.free()
	if _fx != null:
		_fx.dispose()
	_sounds = []
	_xs = []
	_setup(RunFixture.make(RunFixture.SEED, null, [], Enums.DungeonKind.RANDOM, false, true, RunFixture.port_game()))
	_fx.run.player.stats.hp.max_stat.add_modifier(StatModifier.new(1000.0))
	_fx.run.player.stats.hp.refill()
	_player.set_animation_speed(speed)
	_player.play(_fx.opening)
	_settle()
	var rounds := 0
	var attempts := 0
	while rounds < 30 and not _fx.run.ended and attempts < 200:
		attempts += 1
		if not _fx.submit(RunBot.next_action(_fx.run)).accepted:
			continue
		rounds += 1
		_player.play(_fx.last_batch())
		_settle()
	var out: Array[StringName] = _sounds.duplicate()
	return out


func _setup(fixture: RunFixture, canvas: bool = false) -> void:
	_fx = fixture
	_stage = CanvasStage.new() if canvas else ReplayRecordingStage.new()
	_player = ReplayPlayer.new()
	_player.manual_clock = true
	_player.bind_stage(_stage, _fx.run)
	_player.sound_played.connect(func(cue: StringName, x: float) -> void:
		_sounds.append(cue)
		_xs.append(x))


# Plays what the arena set-up recorded (the spawns) at once, then starts the logs afresh.
func _play_opening_of_arena() -> void:
	_fx.run.update_fov()
	var setup := _fx.run.recorder.take_batch()
	var opening := VisualBatch.new()
	var hero := _fx.run.player
	opening.events.append(VisualEvent.spawn(hero.id, hero.cell))
	opening.events.append_array(setup.events)
	_player.play(opening)
	_settle()
	_sounds.clear()
	_xs.clear()


func _step(seconds: float) -> void:
	var frames := maxi(1, ceili(seconds / FRAME - 0.0001))
	for _i in frames:
		_player.advance(FRAME)


func _settle(limit: float = 10.0) -> void:
	var waited := 0.0
	while (_player.is_busy() or _player.pending_batches() > 0) and waited < limit:
		_step(FRAME)
		waited += FRAME
	# The trailing feedback (a death after its hit) plays on after the last blocking beat.
	for _i in 60:
		_player.advance(FRAME)
	if waited >= limit:
		fail("the replay never settled")
