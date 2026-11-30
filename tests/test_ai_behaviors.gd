extends TestCase
## The nine enemy behaviours (dungeon_ai spec §2.24 with the DECISIONS G27 fixes): every rule of every decision table,
## read through DungeonAiScriptedBrain, whose state answers are scripted and whose primitives return tagged actions.

var _brain: DungeonAiScriptedBrain
var _summon: SkillDef
var _heal: SkillDef
var _blink: SkillDef
var _rage: SkillDef
var _bolt: SkillDef


func before_each() -> void:
	_brain = DungeonAiScriptedBrain.new()
	var me := Entity.new()
	me.cell = Vector2i(5, 5)
	var hero := Entity.new()
	hero.cell = Vector2i(9, 5)
	hero.faction = Enums.Faction.PLAYER
	_brain.self_entity = me
	_brain.player = hero
	_brain.distance = 4
	_summon = DungeonAiWorld.make_skill(&"summon", Enums.TargetMode.SELF, 0, false, false, false, 4)
	_heal = DungeonAiWorld.make_skill(&"heal", Enums.TargetMode.ENTITY, 5, false, false, false, 2)
	_blink = DungeonAiWorld.make_skill(&"blink", Enums.TargetMode.ENTITY, 10, false, false, false, 2)
	_rage = DungeonAiWorld.make_skill(&"rage", Enums.TargetMode.SELF, 0, false, false, false, 98)
	_bolt = DungeonAiWorld.make_skill(&"bolt", Enums.TargetMode.ENTITY, 6, true, true, false, 1)


func after_each() -> void:
	_brain = null


func test_chaser() -> void:
	var chaser := ChaserBehavior.new()
	_expect(chaser, "wait", "nothing noticed")
	_brain.script_in_aggro = true
	_expect(chaser, "chase", "in aggro")
	_brain.script_adjacent = true
	_expect(chaser, "chase", "adjacent across a corner: chase round it (G13)")
	_brain.script_can_melee = true
	_expect(chaser, "basic", "melee first")
	_brain.script_in_aggro = false
	_expect(chaser, "basic", "melee needs no aggro")


func test_ranged_caster() -> void:
	var caster := RangedCasterBehavior.new()
	_brain.script_can_melee = true
	_brain.script_ranged = _bolt
	_expect(caster, "wait", "out of aggro it waits, whatever else holds")
	_brain.script_in_aggro = true
	_expect(caster, "basic", "melee first")
	_brain.script_can_melee = false
	_expect_cast(caster, _bolt, _brain.player.cell, "a ready ranged skill at the player")
	_brain.script_ranged = null
	_expect(caster, "hold", "cooling down: hold or reposition (G27)")


func test_skirmisher() -> void:
	var skirmisher := SkirmisherBehavior.new()
	_brain.script_adjacent = true
	_brain.script_can_flee = true
	_brain.script_can_melee = true
	_brain.script_ranged = _bolt
	_expect(skirmisher, "wait", "out of aggro")
	_brain.script_in_aggro = true
	_expect(skirmisher, "flee", "adjacent: flee first")
	_brain.script_can_flee = false
	_expect_cast(skirmisher, _bolt, _brain.player.cell, "cornered with a ready ranged skill")
	_brain.script_ranged = null
	_expect(skirmisher, "basic", "cornered: it bites (G27, README I1)")
	_brain.script_can_melee = false
	_expect(skirmisher, "hold", "cornered across a corner: reposition")
	_brain.script_adjacent = false
	_brain.script_can_flee = true
	_expect(skirmisher, "hold", "at range while cooling down: keep the distance (README I4)")
	_brain.script_ranged = _bolt
	_expect_cast(skirmisher, _bolt, _brain.player.cell, "at range with a ready skill")


func test_wanderer() -> void:
	var wanderer := WandererBehavior.new()
	_expect(wanderer, "wander", "ignores aggro")
	_brain.script_in_aggro = true
	_expect(wanderer, "wander", "even once it noticed the player")
	_brain.script_adjacent = true
	_brain.script_can_melee = true
	_expect(wanderer, "basic", "melee")


func test_sentry() -> void:
	var sentry := SentryBehavior.new()
	_brain.script_can_melee = true
	_expect(sentry, "wait", "out of aggro")
	_brain.script_in_aggro = true
	_expect(sentry, "basic", "melee")
	_brain.script_can_melee = false
	_brain.script_ranged = _bolt
	_expect_cast(sentry, _bolt, _brain.player.cell, "ranged")
	_brain.script_ranged = null
	_expect(sentry, "wait", "never moves on its own")


func test_summoner() -> void:
	var summoner := SummonerBehavior.new()
	summoner.summon_skill = _summon
	_brain.script_ready.append(_summon)
	_brain.script_castable.append(_summon)
	_brain.script_can_melee = true
	_brain.script_ranged = _bolt
	_expect(summoner, "wait", "out of aggro")
	_brain.script_in_aggro = true
	_expect_cast(summoner, _summon, _brain.player.cell, "summon first")
	_brain.script_free_neighbour = false
	_expect_cast(summoner, _bolt, _brain.player.cell, "no free neighbour: no summon (G27)")
	_brain.script_free_neighbour = true
	_brain.script_castable.clear()
	_expect_cast(summoner, _bolt, _brain.player.cell, "a summon the validator refuses is not cast (G27)")
	_brain.script_castable.append(_summon)
	_brain.script_ready.clear()
	_expect_cast(summoner, _bolt, _brain.player.cell, "summon cooling down")
	_brain.script_ranged = null
	_expect(summoner, "basic", "then melee")
	_brain.script_can_melee = false
	_expect(summoner, "hold", "then hold or reposition while the bolt cools down (G27; wave 5, was a chase step)")
	var bare := SummonerBehavior.new()
	_brain.script_ready.append(_summon)
	_expect(bare, "hold", "no summon skill configured")


func test_healer() -> void:
	var healer := HealerBehavior.new()
	healer.heal_skill = _heal
	var ally := Entity.new()
	ally.cell = Vector2i(6, 7)
	_brain.script_ally = ally
	_brain.script_ready.append(_heal)
	_brain.script_castable.append(_heal)
	_brain.script_can_melee = true
	_brain.script_ranged = _bolt
	_expect(healer, "wait", "out of aggro")
	assert_eq(_brain.asked_ally_range, -1, "no ally lookup out of aggro")
	_brain.script_in_aggro = true
	_expect_cast(healer, _heal, ally.cell, "heal the most wounded ally first, even next to the player")
	assert_eq(_brain.asked_ally_range, 5, "within the heal skill's range")
	_brain.script_castable.clear()
	_expect_cast(healer, _bolt, _brain.player.cell, "a heal the validator refuses is skipped")
	_brain.script_castable.append(_heal)
	_brain.script_ally = null
	_expect_cast(healer, _bolt, _brain.player.cell, "nobody to heal")
	_brain.script_ally = ally
	_brain.script_ready.clear()
	_brain.asked_ally_range = -1
	_expect_cast(healer, _bolt, _brain.player.cell, "heal cooling down")
	assert_eq(_brain.asked_ally_range, -1, "no lookup while the heal cools down")
	_brain.script_ranged = null
	_expect(healer, "basic", "then melee")
	_brain.script_can_melee = false
	_expect(healer, "hold", "then hold or reposition while the bolt cools down (G27; wave 5, was a chase step)")


func test_teleporter() -> void:
	var imp := TeleporterBehavior.new()
	imp.blink_skill = _blink
	_brain.script_castable.append(_blink)
	_brain.perceived = true
	_brain.script_can_melee = true
	_expect(imp, "wait", "out of aggro")
	_brain.script_in_aggro = true
	_expect(imp, "basic", "melee first")
	_brain.script_can_melee = false
	_expect_cast(imp, _blink, _brain.player.cell, "blink next to the player")
	_brain.perceived = false
	_expect(imp, "chase", "it does not know where the player stands now: no blink")
	_brain.perceived = true
	_brain.script_free_neighbour = false
	_expect(imp, "chase", "nowhere to land beside the player")
	_brain.script_free_neighbour = true
	_brain.distance = 1
	_expect(imp, "chase", "already adjacent (across a corner): no blink")
	_brain.distance = 4
	_brain.script_castable.clear()
	_brain.script_ranged = _bolt
	_expect_cast(imp, _bolt, _brain.player.cell, "a blink the validator refuses: ranged instead")
	_brain.script_ranged = null
	_expect(imp, "chase", "else chase")


func test_berserker() -> void:
	var troll := BerserkerBehavior.new()
	troll.rage_skill = _rage
	assert_eq(troll.rage_below, 0.5)
	_brain.script_castable.append(_rage)
	_brain.script_health = 0.5
	_expect(troll, "wait", "not noticed: no rage out of combat (G27, README I5)")
	_brain.noticed = true
	_expect_cast(troll, _rage, _brain.player.cell, "at exactly the threshold (inclusive)")
	_brain.script_health = 0.51
	_expect(troll, "wait", "above the threshold, out of aggro")
	_brain.script_in_aggro = true
	_expect(troll, "chase", "in aggro")
	_brain.script_can_melee = true
	_expect(troll, "basic", "melee")
	_brain.script_health = 0.2
	_expect_cast(troll, _rage, _brain.player.cell, "wounded next to the player: rage first")
	_brain.script_buffs_maxed = true
	_expect(troll, "basic", "already enraged: a second rage would change nothing (Q-AI11)")
	_brain.script_buffs_maxed = false
	_brain.script_castable.clear()
	_expect(troll, "basic", "a rage the validator refuses (cooling down) is skipped")


func test_base_behaviour_waits_and_reads_skill_ranges() -> void:
	_expect(EnemyBehavior.new(), "wait", "the base strategy")
	assert_eq(EnemyBehavior.range_of(_heal), 5)
	assert_eq(EnemyBehavior.range_of(null), 0)
	var no_profile := SkillDef.new()
	assert_eq(EnemyBehavior.range_of(no_profile), 1, "a skill without a targeting profile reaches 1 cell")


func test_shipped_behaviours_are_wired_to_their_skills() -> void:
	var by_name := {
		"behavior_summoner": [&"skill.e.summon"], "behavior_healer": [&"skill.e.healally"],
		"behavior_teleporter": [&"skill.e.blink"], "behavior_berserker": [&"skill.e.enrage"],
	}
	for file: String in by_name:
		var behavior := load("res://data/behaviors/%s.tres" % file) as EnemyBehavior
		assert_not_null(behavior, file)
		assert_true(behavior.acts_each_turn, file)
		var skill: SkillDef = null
		if behavior is SummonerBehavior:
			skill = (behavior as SummonerBehavior).summon_skill
		elif behavior is HealerBehavior:
			skill = (behavior as HealerBehavior).heal_skill
		elif behavior is TeleporterBehavior:
			skill = (behavior as TeleporterBehavior).blink_skill
		elif behavior is BerserkerBehavior:
			skill = (behavior as BerserkerBehavior).rage_skill
		assert_not_null(skill, file)
		assert_eq(skill.id, by_name[file][0], file)


# --- helpers -------------------------------------------------------------------------------------------------------

func _expect(behavior: EnemyBehavior, tag: String, message: String) -> void:
	var action := behavior.decide(_brain) as DungeonAiTaggedAction
	if action == null:
		fail("%s: expected \"%s\", got no tagged action" % [message, tag])
		return
	assert_eq(action.tag, tag, message)


func _expect_cast(behavior: EnemyBehavior, skill: SkillDef, aim: Vector2i, message: String) -> void:
	var action := behavior.decide(_brain) as DungeonAiTaggedAction
	if action == null:
		fail("%s: expected a cast, got no tagged action" % message)
		return
	assert_eq(action.tag, "cast", message)
	assert_eq(action.skill, skill, message)
	assert_eq(action.aim, aim, message)
