extends TestCase
## The Rogue and the Cleric (roadmap milestone 1, phase 3, slice 4; DECISIONS GU7, GU8 with its phase-3 note, GU25):
## the board offering five archetypes, their kits and skills by level, Backstab doubled beside another party member,
## Vanish hiding the Rogue from the enemies, and the Cleric's Mend Ally, Sanctuary, Purify and Bless.

const ROGUE := "m1"
const CLERIC := "m2"

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


# A party run with the members of [param specs] ([archetype id, level, uid] each), in slot order.
func _run_with(specs: Array) -> Array[Entity]:
	var profile := RunFixture.kit_profile()
	profile.level = 10
	var uids := PackedStringArray()
	for spec: Array in specs:
		var archetype := DB.config.guild.archetype(str(spec[0]))
		profile.companions.append(CompanionKit.new_record(archetype, null, null, "body.human_m", "Member %s" % spec[2],
				int(spec[1]), str(spec[2])))
		uids.append(str(spec[2]))
	_fx = RunFixture.make(RunFixture.SEED, profile, [], Enums.DungeonKind.RANDOM, false, false)
	_fx.run.selection.party = uids
	_fx.opening = _fx.run.start()
	return _fx.run.party.members.duplicate()


# An open arena keeping the party: the hero on [param hero_cell], the members on [param member_cells] (slot order).
func _arena(width: int, height: int, hero_cell: Vector2i, member_cells: Array[Vector2i]) -> DungeonFloor:
	var run := _fx.run
	var keep: Array[Entity] = [run.player]
	keep.append_array(run.party.members)
	for e: Entity in run.registry.live():
		if not keep.has(e):
			run.factory.despawn(e, true)
	run.turns.scheduler.clear()
	run.registry.clear_except_all(keep)
	for e: Entity in keep:
		run.current_floor.occupancy.remove(e)
	run.close_stash()
	var rows: Array[String] = []
	for y in height:
		var row := ""
		for x in width:
			row += "#" if x == 0 or y == 0 or x == width - 1 or y == height - 1 else "."
		rows.append(row)
	var dfloor := DungeonFloor.from_text(rows)
	dfloor.spawn = hero_cell
	run.current_floor = dfloor
	dfloor.occupancy.move(run.player, hero_cell)
	for i: int in member_cells.size():
		dfloor.occupancy.move(run.party.members[i], member_cells[i])
	run.recorder.take_batch()
	run.update_fov()
	return dfloor


# Wounds [param e] down to [param fraction] of its max HP.
func _wound(e: Entity, fraction: float) -> void:
	e.stats.hp.damage(e.stats.hp.current - e.stats.hp.maximum() * fraction)


# The skill of [param action] when it is a skill use, else null.
func _skill_of(action: Action) -> SkillDef:
	var use := action as UseSkillAction
	return use.skill if use != null else null


func test_the_board_offers_five_archetypes_with_their_kits_and_skills() -> void:
	var guild := DB.config.guild
	var ids := PackedStringArray()
	for def: CompanionArchetypeDef in guild.offered_archetypes():
		ids.append(String(def.id))
	assert_eq(ids, PackedStringArray(["archetype.guardian", "archetype.ranger", "archetype.arcanist", "archetype.rogue",
			"archetype.cleric"]), "phase 3 adds the Rogue and the Cleric (GU1)")
	var rogue := guild.archetype("archetype.rogue")
	var cleric := guild.archetype("archetype.cleric")
	assert_eq(rogue.focus_builds.map(func(f: FocusBuildDef) -> String: return String(f.id)),
			["focus.cutthroat", "focus.poisoner"])
	assert_eq(cleric.focus_builds.map(func(f: FocusBuildDef) -> String: return String(f.id)),
			["focus.healer", "focus.warpriest"])
	var rogue_skills := rogue.skills_at(10).map(func(s: SkillDef) -> String: return String(s.id))
	assert_eq(rogue_skills, ["skill.backstab", "skill.e.sting", "skill.vanish"], "GU8: L3, L6, L10")
	var cleric_skills := cleric.skills_at(10).map(func(s: SkillDef) -> String: return String(s.id))
	assert_eq(cleric_skills, ["skill.e.healally", "skill.bless", "skill.purify", "skill.sanctuary"], "GU8: L1-L10")
	var members := _run_with([["archetype.rogue", 1, ROGUE], ["archetype.cleric", 1, CLERIC]])
	assert_eq(members[0].skills.basic_attack().id, &"skill.daggerbasic", "the Rogue's Stab is its dagger's")
	assert_true(members[1].skills.is_available(DB.skill(&"skill.e.healally")), "the Cleric mends from level 1")
	assert_near(members[0].stats.hp.maximum(), 30.0, 0.01, "GU5's 26 + a Human's STR 1 and VIT 1 x 3 (AT17)")
	assert_near(members[1].stats.mana.maximum(), 27.0, 0.01, "GU5's 26 + a Human's INT 1 x 1 (AT2 as tuned)")


func test_backstab_is_doubled_beside_another_party_member() -> void:
	var members := _run_with([["archetype.rogue", 3, ROGUE]])
	var rogue := members[0]
	_arena(12, 8, Vector2i(2, 2), [Vector2i(5, 4)] as Array[Vector2i])
	var ogre := _fx.spawn(&"enemy.ogre2", Vector2i(6, 4))
	# Aware of the party, so neither hit is a sneak attack (DECISIONS ST8) and the two compare the flank alone.
	ogre.brain.notice_silently(rogue.cell)
	assert_false(FlankDamageEffect.flanked(_fx.run, rogue, ogre), "only the Rogue beside it")
	# A copy that cannot crit, so the two hits compare exactly.
	var backstab := DB.skill(&"skill.backstab").duplicate(true) as SkillDef
	for effect: SkillEffect in backstab.effects:
		if effect is FlankDamageEffect:
			(effect as FlankDamageEffect).can_crit = false
	var before := ogre.stats.hp.current
	CastExecutor.execute(_fx.run, rogue, CastPlan.at_entity(backstab, ogre), true)
	var alone := before - ogre.stats.hp.current
	assert_true(alone > 0.0, "the Backstab hit")
	_fx.teleport_player(Vector2i(7, 4))
	assert_true(FlankDamageEffect.flanked(_fx.run, rogue, ogre), "the hero stands beside it too")
	before = ogre.stats.hp.current
	CastExecutor.execute(_fx.run, rogue, CastPlan.at_entity(backstab, ogre), true)
	assert_near(before - ogre.stats.hp.current, alone * 2.0, 1.0, "×2 when flanked (GU8)")
	assert_true(DB.skill(&"skill.backstab").effects[1].describe().ends_with("doubled beside another party member."))


func test_the_rogue_backstabs_the_flanked_enemy_first() -> void:
	var members := _run_with([["archetype.rogue", 6, ROGUE]])
	var rogue := members[0]
	_arena(12, 8, Vector2i(2, 3), [Vector2i(4, 3)] as Array[Vector2i])
	var flanked := _fx.spawn(&"enemy.goblin", Vector2i(3, 3))
	var lone := _fx.spawn(&"enemy.goblin", Vector2i(5, 4))
	_fx.run.update_fov()
	rogue.companion.refresh()
	var behavior := rogue.companion.archetype.behavior as RogueBehavior
	var targets: Array[Entity] = [lone, flanked]
	var action := behavior.fight(rogue.companion, targets)
	assert_eq(_skill_of(action), DB.skill(&"skill.backstab"), "Backstab first on the flanked enemy")
	assert_eq((action as UseSkillAction).plan.selections[0].aim, flanked.cell)
	var order := behavior.preferred_attacks(rogue.companion, lone)
	assert_eq(order[0], DB.skill(&"skill.e.sting"), "Venom Sting first on an enemy nobody else fights")


func test_vanish_hides_the_rogue_from_the_enemies() -> void:
	var members := _run_with([["archetype.rogue", 10, ROGUE]])
	var rogue := members[0]
	_arena(16, 8, Vector2i(2, 3), [Vector2i(10, 3)] as Array[Vector2i])
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(11, 3))
	_fx.run.update_fov()
	assert_eq(goblin.brain.choose_target(), rogue, "the nearest party member")
	_wound(rogue, 0.45)
	var action := rogue.companion.decide()
	assert_eq(_skill_of(action), DB.skill(&"skill.vanish"), "hurt with an enemy adjacent: Vanish (GU8)")
	CastExecutor.execute(_fx.run, rogue, (action as UseSkillAction).plan, false)
	var hidden := DB.config.guild.hidden_condition
	assert_eq(rogue.conditions.stacks_of(hidden), 3, "Hidden for 3 turns")
	assert_true(_fx.run.party.is_hidden(rogue))
	assert_eq(goblin.brain.choose_target(), _fx.run.player, "it no longer perceives the Rogue")
	rogue.conditions.remove(hidden)
	assert_eq(goblin.brain.choose_target(), rogue, "seen again once Hidden ends")


func test_the_cleric_mends_the_lowest_ally_the_hero_first() -> void:
	var members := _run_with([["archetype.cleric", 1, CLERIC], ["archetype.guardian", 1, "m3"]])
	var cleric := members[0]
	_arena(12, 8, Vector2i(3, 3), [Vector2i(4, 3), Vector2i(3, 4)] as Array[Vector2i])
	_wound(_fx.run.player, 0.5)
	_wound(members[1], 0.5)
	var action := cleric.companion.decide()
	assert_eq(_skill_of(action), DB.skill(&"skill.e.healally"))
	assert_eq((action as UseSkillAction).plan.selections[0].aim, _fx.run.player.cell, "a tie goes to the hero")
	var before := _fx.run.player.stats.hp.current
	CastExecutor.execute(_fx.run, cleric, (action as UseSkillAction).plan, false)
	var willpower := cleric.stats.value(_fx.run.game.stat_willpower)
	var expected := 8.0 * (1.0 + willpower * _fx.run.game.rules.wil_heal_pct)
	assert_near(_fx.run.player.stats.hp.current - before, expected, 0.01, "scaled by Willpower (GU29, AT6)")


func test_sanctuary_heals_everyone_close_and_purify_and_bless_help_allies() -> void:
	var members := _run_with([["archetype.cleric", 10, CLERIC]])
	var cleric := members[0]
	_arena(14, 9, Vector2i(3, 3), [Vector2i(4, 3)] as Array[Vector2i])
	var hero := _fx.run.player
	_wound(hero, 0.3)
	_wound(cleric, 0.5)
	var action := cleric.companion.decide()
	assert_eq(_skill_of(action), DB.skill(&"skill.sanctuary"), "two low within 3 cells (GU8)")
	var hero_before := hero.stats.hp.current
	var cleric_before := cleric.stats.hp.current
	CastExecutor.execute(_fx.run, cleric, (action as UseSkillAction).plan, false)
	var willpower := cleric.stats.value(_fx.run.game.stat_willpower)
	var expected := 10.0 * (1.0 + willpower * _fx.run.game.rules.wil_heal_pct)
	assert_near(hero.stats.hp.current - hero_before, expected, 0.01, "the hero")
	assert_near(cleric.stats.hp.current - cleric_before, expected, 0.01, "the Cleric itself")
	hero.stats.hp.refill()
	cleric.stats.hp.refill()
	var purify := DB.skill(&"skill.purify")
	assert_eq(CastValidator.validate(_fx.run, cleric, CastPlan.at_entity(purify, hero), false),
			CleanseEffect.NOTHING_TO_CLEANSE, "never wasted")
	hero.conditions.apply(DB.get_def(&"cond.poisoned") as ConditionDef, 2)
	action = cleric.companion.decide()
	assert_eq(_skill_of(action), purify)
	CastExecutor.execute(_fx.run, cleric, (action as UseSkillAction).plan, false)
	assert_eq(hero.conditions.stacks_of(DB.get_def(&"cond.poisoned") as ConditionDef), 0, "Purify (GU8)")
	_fx.spawn(&"enemy.goblin", Vector2i(2, 2))
	_fx.spawn(&"enemy.goblin", Vector2i(2, 4))
	_fx.run.update_fov()
	action = cleric.companion.decide()
	assert_eq(_skill_of(action), DB.skill(&"skill.bless"), "the hero is pressed by two")
	CastExecutor.execute(_fx.run, cleric, (action as UseSkillAction).plan, false)
	assert_eq(hero.conditions.stacks_of(DB.get_def(&"cond.shield") as ConditionDef), 3, "Guarded ×3")
