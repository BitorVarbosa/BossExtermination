extends TestCase
## The Library's books in a run (roadmap milestone 8, slice 1; DECISIONS BC3 to BC5, BC14, BC15, BC18; ARCHITECTURE
## §27.3, §27.4): kills counted per enemy with the log lines of a page's three steps, mastery mid-run, the mastered
## bonus on the hero's hits and previews (never the enemy's), finds opening item and property pages after the pickup
## line, the run's record and news in its result, and a run without a Library counting nothing.

var _fx: RunFixture
var _hero: Entity


func before_each() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(12, 9, Vector2i(2, 4))
	_hero = _fx.run.player


func after_each() -> void:
	_hero = null
	_fx.dispose()
	_fx = null


func _kill(victim: Entity) -> PackedStringArray:
	_fx.run.recorder.take_batch()
	_fx.run.damage.apply(CombatFixture.hit(_hero, victim, 1000.0, null))
	return RunFixture.log_lines(_fx.run.recorder.take_batch())


func _goblin() -> Entity:
	return _fx.spawn(&"enemy.goblin", Vector2i(5, 4))


func test_kills_open_a_page_learn_its_stats_and_master_it() -> void:
	var lines := _kill(_goblin())
	assert_true(lines.has("New bestiary page: Goblin."), str(lines))
	assert_true(lines.find("New bestiary page: Goblin.") > 0, "after the kill line")
	assert_false(_kill(_goblin()).has("New bestiary page: Goblin."), "once")
	assert_true(_kill(_goblin()).has("Bestiary: the Goblin's stats are known."), "the third kill")
	for _i in 6:
		assert_false(_fx.run.codex.is_mastered("enemy.goblin"))
		_kill(_goblin())
	assert_true(_kill(_goblin()).has("Bestiary: Goblin mastered. +10% damage against it."), "the tenth kill")
	assert_true(_fx.run.codex.is_mastered("enemy.goblin"), "at once, mid-run (BC5)")
	assert_eq(_fx.run.codex.kills("enemy.goblin"), 10)
	assert_eq(_fx.run.tracker.kills, 10, "the same kills as the summary's")


func test_a_mastered_enemy_takes_ten_percent_more_from_the_hero_only() -> void:
	_fx.run.codex.setup({"beasts": {"enemy.goblin": {"n": 10}}}, DB.config.library, DB.config.smith)
	var goblin := _goblin()
	var rat := _fx.spawn(&"enemy.rat2", Vector2i(5, 6))
	var goblin_hp := goblin.stats.hp.current
	var rat_hp := rat.stats.hp.current
	_fx.run.damage.apply(CombatFixture.hit(_hero, goblin, 5.0, null))
	_fx.run.damage.apply(CombatFixture.hit(_hero, rat, 5.0, null))
	assert_near(goblin_hp - goblin.stats.hp.current, 5.5, 0.001, "mastered: ×1.1 (BC4)")
	assert_near(rat_hp - rat.stats.hp.current, 5.0, 0.001, "not mastered")
	var hero_hp := _hero.stats.hp.current
	_fx.run.damage.apply(CombatFixture.hit(goblin, _hero, 3.0, null))
	# DECISIONS LV2 (milestone 22 step 1): the Goblin's own level factor, and no mastery.
	assert_near(hero_hp - _hero.stats.hp.current, 3.0 * DamageFactorPassive.total_factor(goblin), 0.001,
			"enemies never gain it")
	var claw := goblin.template.basic_skill
	var mastered := _fx.run.damage.preview(_hero, claw, goblin)
	_fx.run.codex.setup({}, DB.config.library, DB.config.smith)
	var plain := _fx.run.damage.preview(_hero, claw, goblin)
	assert_true(plain.x > 0.0)
	assert_near(mastered.x, plain.x * 1.1, 0.001, "the preview includes it")


func test_finds_open_item_and_property_pages_after_the_pickup_line() -> void:
	var smith := DB.config.smith
	var mods := ItemMods.new()
	mods.add(smith.property(&"prop.vampiric"), 2)
	var sword := ItemForge.forge(DB.get_def(&"it.longsword") as ItemDef, mods, smith)
	var stacks: Array[ItemStack] = [ItemStack.new(sword, 1), ItemStack.new(DB.get_def(&"item.gold") as ItemDef, 5)]
	var pile := ItemPiles.drop(_fx.run, Vector2i(3, 4), stacks)
	_fx.run.recorder.take_batch()
	ItemPiles.pick_up(_fx.run, _hero, pile)
	var lines := RunFixture.log_lines(_fx.run.recorder.take_batch())
	var item_at := lines.find("New item in the codex: Long Sword.")
	assert_true(item_at > 0, "after the pickup line: %s" % lines)
	assert_eq(lines.find("New property in the codex: Vampiric."), item_at + 1)
	assert_eq(_fx.run.codex.record(), {"items": {"it.longsword": 1}, "props": {"prop.vampiric": [2]}},
		"the base item and the tier; gold has no page")
	var again: Array[ItemStack] = [ItemStack.new(sword, 1)]
	var lines_again := ItemPiles.take_into_bag(_fx.run, _hero, again, 0, Vector2i(2, 4))["codex"] as PackedStringArray
	assert_true(lines_again.is_empty(), "a page opens once")


func test_the_result_carries_the_record_and_the_news() -> void:
	_kill(_goblin())
	var result := _fx.run.abandon()
	assert_not_null(result)
	if result == null:
		return
	assert_eq(result.codex, {"beasts": {"enemy.goblin": 1}})
	assert_eq(result.codex_news.get("pages"), 1)
	assert_eq(result.codex_news.get("mastered"), PackedStringArray())


func test_the_saved_books_count_on_and_a_page_opens_once() -> void:
	_fx.run.codex.setup({"beasts": {"enemy.goblin": {"n": 2}}, "items": {"it.longsword": {"n": 1}}}, DB.config.library,
		DB.config.smith)
	var lines := _kill(_goblin())
	assert_false(lines.has("New bestiary page: Goblin."), "the save already has the page")
	assert_true(lines.has("Bestiary: the Goblin's stats are known."), "2 saved + 1")
	assert_eq(_fx.run.codex.news()["pages"], 0)


func test_a_run_without_a_library_counts_nothing() -> void:
	_fx.run.codex.setup({}, null, null)
	var goblin := _goblin()
	assert_false(_kill(goblin).has("New bestiary page: Goblin."))
	assert_eq(_fx.run.codex.record(), {})
	assert_eq(_fx.run.codex.damage_factor(_hero, _goblin()), 1.0)
