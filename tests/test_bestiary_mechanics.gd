extends TestCase
## The enemies' mechanics of the content update (DECISIONS CU4 to CU6, CU9, CU33; ARCHITECTURE §35.3, §35.4; UI_DESIGN
## 28.1, 28.4): the tiers by XP, a template's passives granted at spawn, the Supporter and the Lurker, the dungeon
## runs' threat cap and the Abyss's floor (fields only: no data sets them yet), and the tier and passive lines.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	super.after_each()


func test_tiers_follow_the_xp_bands() -> void:
	var cases := {3: 0, 4: 1, 9: 1, 10: 2, 16: 2, 17: 3, 28: 3, 29: 4, 50: 4, 51: 5, 80: 5, 81: 6, 150: 6, 151: 0}
	for xp: int in cases:
		assert_eq(EntityKindDef.tier_for_xp(xp), int(cases[xp]), "XP %d" % xp)


func test_the_port_kinds_carry_their_tier_and_family() -> void:
	var expected := {&"enemy.rat2": [1, &"vermin"], &"enemy.goblin": [1, &"goblinoids"], &"enemy.gnoll": [2,
		&"goblinoids"], &"enemy.ogre2": [3, &"giants"], &"enemy.trollzerk": [4, &"trolls"], &"enemy.lich": [5,
		&"undead"], &"enemy.icedragon": [5, &"dragons"]}
	for id: StringName in expected:
		var template := DB.get_def(id) as EntityTemplate
		assert_eq(template.kind.tier, int(expected[id][0]), String(id))
		assert_eq(template.kind.family, expected[id][1], String(id))
	for def: Definition in DB.all(&"EntityTemplate"):
		var template := def as EntityTemplate
		if template.kind == null or template.kind.kind_tag != &"enemy":
			continue
		assert_true(template.kind.tier > 0, "%s has a tier" % template.id)
		assert_eq(template.kind.tier, EntityKindDef.tier_for_xp(template.xp_reward), "%s's tier is its XP band"
				% template.id)
		assert_false(template.kind.family.is_empty(), "%s has a family" % template.id)


func test_a_templates_passives_are_granted_at_spawn() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(9, 7, Vector2i(2, 3))
	var regen := RegenPassive.new()
	regen.display_name = "Regenerating"
	regen.amount = 2
	regen.every = 1
	var guard := GuardPassive.new()
	guard.amount = 1
	var template := _goblin_with({"passives": [regen, guard]})
	var goblin := _fx.run.factory.spawn(template, Vector2i(6, 3))
	# DECISIONS LV2 (milestone 22 step 1): the kind's two, then its level's damage factor (MonsterLevels.apply).
	assert_eq(goblin.passives.granted().size(), 3)
	assert_true(goblin.passives.granted().has(regen), "the very resource, never a copy")
	assert_eq(goblin.passives.granted()[1], guard)
	assert_eq(goblin.passives.granted()[2].id, MonsterLevels.PASSIVE_ID, "the level's last")
	goblin.stats.hp.current = 5.0
	_fx.wait_rounds(1)
	assert_true(goblin.stats.hp.current > 5.0, "it regenerates at its turn's start")
	assert_eq(regen.amount, 2, "the content is never changed")
	var plain := _fx.spawn(&"enemy.goblin", Vector2i(6, 5))
	assert_eq(plain.passives.granted().size(), 1, "a kind without passives has its level's only")
	assert_eq(plain.passives.granted()[0].id, MonsterLevels.PASSIVE_ID)


func test_a_supporter_buffs_the_nearest_ally_that_lacks_its_buff() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(12, 7, Vector2i(1, 3))
	var hero := _fx.run.player
	var might := DB.get_def(&"cond.might") as ConditionDef
	var rally := _rally(might)
	var behavior := SupporterBehavior.new()
	behavior.buff_skill = rally
	behavior.fallback = ChaserBehavior.new()
	var priest := _fx.run.factory.spawn(_goblin_with({"behavior": behavior, "innate": [rally]}), Vector2i(9, 3))
	var near := _fx.spawn(&"enemy.goblin", Vector2i(8, 3))
	var far := _fx.spawn(&"enemy.goblin", Vector2i(9, 5))
	priest.brain.alert_to(hero.cell, hero)
	priest.brain.refresh()
	assert_eq(priest.brain.nearest_ally_lacking(might, 4), near)
	var action := behavior.decide(priest.brain) as UseSkillAction
	assert_not_null(action, "it casts its buff")
	if action == null:
		return
	assert_eq(action.skill, rally)
	assert_eq(action.plan.selections[0].aim, near.cell, "on the nearest ally")
	near.conditions.apply(might, 3, priest.id)
	assert_eq(priest.brain.nearest_ally_lacking(might, 4), far, "the next one lacking it")
	far.conditions.apply(might, 3, priest.id)
	assert_null(priest.brain.nearest_ally_lacking(might, 4))
	var fallback := behavior.decide(priest.brain)
	assert_true(fallback is MoveAction, "with nobody to buff it fights as its fallback")
	assert_true(CastValidator.validate(_fx.run, priest, CastPlan.single(rally, near.cell), false).is_empty()
			or near.conditions.stacks_of(might) > 0, "the buff's aim validates")
	var unaware := SupporterBehavior.new()
	unaware.buff_skill = rally
	var calm := _fx.run.factory.spawn(_goblin_with({"behavior": unaware, "innate": [rally]}), Vector2i(10, 1))
	calm.brain.refresh()
	assert_true(unaware.decide(calm.brain) is WaitAction, "out of aggro it waits")


func test_a_supporters_buff_resolves_through_a_round() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(12, 7, Vector2i(1, 3))
	var hero := _fx.run.player
	var might := DB.get_def(&"cond.might") as ConditionDef
	var rally := _rally(might)
	var behavior := SupporterBehavior.new()
	behavior.buff_skill = rally
	var priest := _fx.run.factory.spawn(_goblin_with({"behavior": behavior, "innate": [rally]}), Vector2i(9, 3))
	var ally := _fx.spawn(&"enemy.goblin", Vector2i(8, 4))
	priest.brain.alert_to(hero.cell, hero)
	_fx.wait_rounds(1)
	assert_true(ally.conditions.stacks_of(might) > 0, "the ally took the buff")
	assert_eq(priest.conditions.stacks_of(might), 0, "not itself")


func test_a_lurker_waits_unseen_until_the_party_comes_close() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(14, 7, Vector2i(1, 3))
	var hero := _fx.run.player
	var lurker := _fx.run.factory.spawn(_lurker_template(), Vector2i(8, 3))
	assert_true(lurker.lurking, "it spawns lurking")
	_fx.run.update_fov()
	assert_true(_fx.run.current_floor.is_visible(lurker.cell), "its cell is in view")
	assert_false(lurker.seen, "but the player never saw it")
	assert_true(_fx.run.queries.perceived_at(lurker.cell).is_empty(), "nothing is perceived there")
	assert_false(_fx.run.queries.visible_hostiles().has(lurker))
	_fx.wait_rounds(2)
	assert_true(lurker.lurking, "the hero 7 cells away: it waits")
	assert_eq(lurker.cell, Vector2i(8, 3), "and stands still")
	assert_false(lurker.brain.noticed, "it perceives nothing while it lurks")
	_fx.teleport_player(Vector2i(5, 3))
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_true(lurker.lurking, "3 cells away is still out of its reveal range")
	_fx.teleport_player(Vector2i(6, 3))
	var hp := hero.stats.hp.current
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_false(lurker.lurking, "2 cells away: it shows itself")
	assert_true(lurker.brain.noticed)
	assert_true(RunFixture.log_lines(_fx.last_batch()).has("The %s notices you!" % lurker.display_name()),
			str(RunFixture.log_lines(_fx.last_batch())))
	assert_eq(Dir8.chebyshev(lurker.cell, hero.cell), 1, "and closes in as a chaser")
	assert_true(_fx.run.queries.visible_hostiles().has(lurker), "now the player sees it")
	assert_true(lurker.seen)
	_fx.wait_rounds(1)
	assert_true(hero.stats.hp.current < hp, "then it strikes")


func test_hurting_a_lurker_reveals_it_and_bouts_never_hide_one() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(14, 7, Vector2i(1, 3))
	var hero := _fx.run.player
	var lurker := _fx.run.factory.spawn(_lurker_template(), Vector2i(9, 3))
	lurker.brain.alert_to(hero.cell, hero)
	assert_false(lurker.lurking, "a hit reveals it")
	var other := _fx.run.factory.spawn(_lurker_template(), Vector2i(9, 5))
	other.brain.notice_silently(hero.cell)
	assert_false(other.lurking, "an aware enemy no longer lurks (a bout's opening)")
	var party_less := _fx.run.factory.spawn(_lurker_template(), Vector2i(12, 1))
	party_less.brain.refresh()
	assert_null(party_less.brain.party_member_within(2))
	assert_eq(party_less.brain.party_member_within(11), hero)


func test_the_threat_caps_filter_the_pick() -> void:
	var config := DungeonRunConfig.new()
	assert_eq(config.threat_cap(1), -1, "no cap by default")
	config.threat_cap_base = 10
	config.threat_cap_per_floor = 30
	assert_eq(config.threat_cap(1), 40)
	assert_eq(config.threat_cap(2), 70)
	assert_eq(config.threat_cap(4), 130)
	var entries: Array[SpawnEntry] = []
	for id: StringName in [&"enemy.rat2", &"enemy.ogre2", &"enemy.trollzerk", &"enemy.lich", &"enemy.icedragon"]:
		var entry := SpawnEntry.new()
		entry.template = DB.get_def(id) as EntityTemplate
		entries.append(entry)
	assert_eq(Spawner.fitting(null, -1, entries), entries, "no cap: the table itself")
	assert_eq(_ids(Spawner.fitting(null, 40, entries)), [&"enemy.rat2", &"enemy.ogre2", &"enemy.trollzerk"])
	assert_eq(_ids(Spawner.fitting(null, 70, entries)).size(), 5)
	var rules := AbyssRules.new()
	assert_eq(rules.depth(10).min_threat, 0, "no floor by default")
	rules.threat_floor_percent = 20
	rules.threat_floor_from = 6
	assert_eq(rules.depth(5).min_threat, 0, "before its first depth")
	var deep := rules.depth(20)
	assert_eq(deep.max_threat, 130)
	assert_eq(deep.min_threat, 26, "a fifth of the cap")
	assert_eq(_ids(Spawner.fitting(deep, 40, entries)), [&"enemy.trollzerk", &"enemy.lich", &"enemy.icedragon"],
			"the depth decides on the Abyss")
	assert_eq(rules.depth(6).min_threat, 10, "46 x 20 % rounds up")


func test_a_capped_dungeon_spawns_only_what_fits() -> void:
	var game := DB.config.duplicate() as GameConfig
	var dungeon := game.default_run.duplicate() as DungeonRunConfig
	# A cap of 20: the shrine's guard (the Ogre, 18) is a structure's fixed template, never capped (AB16's way).
	dungeon.threat_cap_base = 20
	dungeon.threat_cap_per_floor = 0
	game.default_run = dungeon
	var configs: Array[DungeonRunConfig] = []
	for config: DungeonRunConfig in game.run_configs:
		configs.append(dungeon if config != null and config.id == dungeon.id else config)
	game.run_configs = configs
	for run_seed: int in [11, 12, 13, 14]:
		_fx = RunFixture.make(run_seed, null, [], Enums.DungeonKind.RANDOM, false, true, game)
		var found := 0
		for e: Entity in _fx.run.registry.live():
			if e.brain != null and e.template != null:
				found += 1
				assert_true(e.template.xp_reward <= 20, "%s fits the cap of 20" % e.template.id)
		assert_true(found > 0, "the floor still has enemies (seed %d)" % run_seed)
		_fx.dispose()
		_fx = null


func test_the_tier_and_passive_lines() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(9, 7, Vector2i(2, 3))
	var thorns := ThornsPassive.new()
	thorns.display_name = "Thorny"
	thorns.amount = 2
	var vampiric := VampiricPassive.new()
	vampiric.display_name = "Vampiric"
	vampiric.amount = 3
	var regen := RegenPassive.new()
	regen.amount = 2
	regen.every = 3
	var guard := GuardPassive.new()
	guard.amount = 2
	var goblin := _fx.run.factory.spawn(_goblin_with({"passives": [regen, thorns, vampiric, guard]}), Vector2i(5, 3))
	assert_eq(EntityTooltips.tier_text(goblin), "Tier 1")
	assert_eq(EntityTooltips.tier_text(_fx.run.player), "", "the hero has no tier")
	assert_eq(EntityTooltips.passive_lines(goblin), PackedStringArray(["Regenerates 2 every 3 turns",
		"Thorny: 2 back to melee", "Vampiric", "Hits taken -2"]))
	_fx.run.update_fov()
	var tip := EntityTooltips.build(goblin, _fx.run)
	# UI_DESIGN 34.2 (milestone 22 step 1): a leveled enemy shows its level badge, not its tier (28.4 amended).
	assert_false(tip.subtitle.contains("TIER"), tip.subtitle)
	assert_eq(tip.title_level, goblin.level)
	assert_eq(LibraryText.beast_subline(4, false, 2), "TIER 2 · KILLED 4")
	assert_eq(LibraryText.beast_subline(0, false, 3), "TIER 3 · NOT MET")
	assert_eq(LibraryText.beast_subline(12, true), "KILLED 12 · MASTERED", "no tier, no prefix")
	assert_eq(LibraryText.beast_behaviour(_lurker_template()), "Lurker: waits unseen until you come close, then strikes.")
	var supporter := _goblin_with({"behavior": SupporterBehavior.new()})
	assert_eq(LibraryText.beast_behaviour(supporter), "Supporter: strengthens its allies, then fights.")


# A copy of the Goblin's template (its kind too, so its tier stays the Goblin's) with [param overrides]: "passives",
# "behavior", "innate" (more innate skills).
func _goblin_with(overrides: Dictionary) -> EntityTemplate:
	var template := (DB.get_def(&"enemy.goblin") as EntityTemplate).duplicate() as EntityTemplate
	if overrides.has("passives"):
		var list: Array[PassiveDef] = []
		for passive: Variant in overrides["passives"]:
			list.append(passive as PassiveDef)
		template.passives = list
	if overrides.has("behavior"):
		template.behavior = overrides["behavior"] as EnemyBehavior
	if overrides.has("innate"):
		var skills: Array[SkillDef] = template.innate_skills.duplicate()
		for skill: Variant in overrides["innate"]:
			skills.append(skill as SkillDef)
		template.innate_skills = skills
	return template


func _lurker_template() -> EntityTemplate:
	return _goblin_with({"behavior": LurkerBehavior.new()})


# An ally-aimed buff giving [param condition] x3 (Mend Ally's aim: range 5, an ally).
static func _rally(condition: ConditionDef) -> SkillDef:
	var mend := DB.get_def(&"skill.e.healally") as SkillDef
	var skill := SkillDef.new()
	skill.id = &"skill.test.rally"
	skill.display_name = "Rally"
	skill.targeting = mend.targeting
	skill.aoe = mend.aoe
	skill.cooldown_turns = 3
	var apply := ApplyConditionEffect.new()
	apply.condition = condition
	apply.stacks = 3
	var effects: Array[SkillEffect] = [apply]
	skill.effects = effects
	return skill


static func _ids(entries: Array[SpawnEntry]) -> Array[StringName]:
	var out: Array[StringName] = []
	for entry: SpawnEntry in entries:
		out.append(entry.template.id)
	return out
