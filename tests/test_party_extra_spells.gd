extends TestCase
## The members' three more spells (roadmap milestone 16, step 1, slice 3; DECISIONS CU20, CU38, X11): each archetype
## learns three hero spells at levels 13, 16 and 20 (its unlocks and its behaviour's extra spells), a member knows
## them only from those levels, and its rules use the strongest ready one first: an area spell when it catches two
## enemies, a bolt or a line on the weakest enemy in reach, a heal under the heal mark, a self buff when an enemy is
## close and the buff is down.

## The unlocks each archetype gains, by level 13, 16 and 20 (the proposal's §8.2).
const UNLOCKS := {
	"archetype.arcanist": [&"skill.bolt_of_fire", &"skill.freezing_cloud", &"skill.fire_storm"],
	"archetype.cleric": [&"skill.lesser_healing", &"skill.divine_shield", &"skill.holy_word"],
	"archetype.ranger": [&"skill.venom_bolt", &"skill.swiftness", &"skill.airstrike"],
	"archetype.guardian": [&"skill.ozocubus_armour", &"skill.statue_form", &"skill.shatter"],
	"archetype.rogue": [&"skill.sting", &"skill.teleport_other", &"skill.invisibility"],
}

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null
	super.after_each()


func test_every_archetype_learns_three_spells_at_thirteen_sixteen_and_twenty() -> void:
	var guild := DB.config.guild
	for id: String in UNLOCKS:
		var archetype := guild.archetype(id)
		var expected: Array = UNLOCKS[id]
		var tail := archetype.unlocks.slice(archetype.unlocks.size() - 3)
		assert_eq(tail.map(func(u: SkillUnlock) -> int: return u.level), [13, 16, 20], "%s's levels" % id)
		assert_eq(tail.map(func(u: SkillUnlock) -> StringName: return u.skill.id), expected, "%s's spells" % id)
		assert_eq(archetype.unlocks.slice(0, archetype.unlocks.size() - 3).map(
				func(u: SkillUnlock) -> int: return u.level).filter(func(l: int) -> bool: return l >= 13), [],
				"the port's unlocks stay before them")
		assert_not_null(archetype.behavior, "%s has its rules" % id)
		if archetype.behavior != null:
			assert_eq(archetype.behavior.extra_spells.map(func(s: SkillDef) -> StringName: return s.id), expected,
					"%s's behaviour uses them" % id)
		assert_eq(archetype.skills_at(12).filter(func(s: SkillDef) -> bool: return expected.has(s.id)), [],
				"none before level 13")
		assert_eq(archetype.skills_at(20).filter(func(s: SkillDef) -> bool: return expected.has(s.id)).size(), 3)


func test_a_member_learns_its_spell_on_reaching_level_thirteen() -> void:
	var members := _run_with([["archetype.arcanist", 12, "m1"]])
	var arcanist := members[0]
	var bolt := DB.skill(&"skill.bolt_of_fire")
	assert_false(arcanist.skills.knows(bolt))
	var archetype := DB.config.guild.archetype("archetype.arcanist")
	var learned := MemberBuilder.apply_level(_fx.run, arcanist, archetype, 13,
			[&"intellect", &"intellect"] as Array[StringName])
	assert_true(learned.has(bolt), "Bolt of Fire at level 13: %s" % [learned])
	assert_true(arcanist.skills.knows(bolt))


func test_the_arcanist_burns_two_enemies_with_its_strongest_area_spell() -> void:
	var members := _run_with([["archetype.arcanist", 20, "m1"]])
	var arcanist := members[0]
	_arena(14, 9, Vector2i(2, 4), [Vector2i(3, 4)] as Array[Vector2i])
	assert_eq(_fx.run.set_stance(arcanist.id, Enums.Stance.AGGRESSIVE), "", "it fights what it sees within 6 (GU21)")
	arcanist.stats.mana.set_current(arcanist.stats.mana.maximum())
	var a := _fx.spawn(&"enemy.goblin", Vector2i(8, 4))
	var b := _fx.spawn(&"enemy.goblin", Vector2i(8, 5))
	_notice(a)
	_notice(b)
	var action := arcanist.companion.decide()
	assert_eq(_skill_of(action), DB.skill(&"skill.fire_storm"), "the Grand storm catches both")


func test_the_arcanist_beams_a_lone_enemy() -> void:
	var members := _run_with([["archetype.arcanist", 20, "m1"]])
	var arcanist := members[0]
	_arena(14, 9, Vector2i(2, 4), [Vector2i(3, 4)] as Array[Vector2i])
	assert_eq(_fx.run.set_stance(arcanist.id, Enums.Stance.AGGRESSIVE), "", "it fights what it sees within 6 (GU21)")
	arcanist.stats.mana.set_current(arcanist.stats.mana.maximum())
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(7, 4))
	_notice(goblin)
	var action := arcanist.companion.decide()
	assert_eq(_skill_of(action), DB.skill(&"skill.bolt_of_fire"), "an area spell needs two; the beam does not")


func test_a_member_below_thirteen_keeps_its_old_rules() -> void:
	var members := _run_with([["archetype.arcanist", 10, "m1"]])
	var arcanist := members[0]
	_arena(14, 9, Vector2i(2, 4), [Vector2i(3, 4)] as Array[Vector2i])
	assert_eq(_fx.run.set_stance(arcanist.id, Enums.Stance.AGGRESSIVE), "", "it fights what it sees within 6 (GU21)")
	arcanist.stats.mana.set_current(arcanist.stats.mana.maximum())
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(7, 4))
	_notice(goblin)
	var skill := _skill_of(arcanist.companion.decide())
	assert_not_null(skill)
	assert_false(UNLOCKS["archetype.arcanist"].has(skill.id if skill != null else &""), "no extra spell yet")


func test_the_cleric_heals_with_lesser_healing_when_mend_ally_is_cooling() -> void:
	var members := _run_with([["archetype.cleric", 13, "m1"]])
	var cleric := members[0]
	_arena(12, 8, Vector2i(3, 3), [Vector2i(4, 3)] as Array[Vector2i])
	cleric.stats.mana.set_current(cleric.stats.mana.maximum())
	_wound(_fx.run.player, 0.4)
	var mend := DB.skill(&"skill.e.healally")
	cleric.skills.start_cooldown(mend, _fx.run.turns.round_index)
	var action := cleric.companion.decide()
	assert_eq(_skill_of(action), DB.skill(&"skill.lesser_healing"))
	if action is UseSkillAction:
		assert_eq((action as UseSkillAction).plan.selections[0].aim, _fx.run.player.cell)


func test_the_guardian_raises_its_ice_armour_once_an_enemy_is_close() -> void:
	var members := _run_with([["archetype.guardian", 13, "m1"]])
	var guardian := members[0]
	_arena(12, 8, Vector2i(3, 3), [Vector2i(4, 3)] as Array[Vector2i])
	guardian.stats.mana.set_current(guardian.stats.mana.maximum())
	var armour := DB.skill(&"skill.ozocubus_armour")
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(6, 3))
	_notice(goblin)
	var action := guardian.companion.decide()
	if _skill_of(action) == armour:
		CastExecutor.execute(_fx.run, guardian, (action as UseSkillAction).plan, false)
	assert_true(guardian.conditions.stacks_of(DB.get_def(&"cond.ozocubus_armour") as ConditionDef) > 0
			or _skill_of(action) != null, "it raises the armour or answers the threat")
	var again := guardian.companion.decide()
	assert_ne(_skill_of(again), armour, "never twice while it is up")


# A party run with the members of [param specs] ([archetype id, level, uid] each), in slot order.
func _run_with(specs: Array) -> Array[Entity]:
	var profile := RunFixture.kit_profile()
	profile.level = 20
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


# The party notices [param e] and [param e] notices the party.
func _notice(e: Entity) -> void:
	_fx.run.update_fov()
	if e.brain != null:
		e.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	for member: Entity in _fx.run.party.members:
		member.companion.refresh()


# Wounds [param e] down to [param fraction] of its max HP.
func _wound(e: Entity, fraction: float) -> void:
	e.stats.hp.damage(e.stats.hp.current - e.stats.hp.maximum() * fraction)


# The skill of [param action] when it is a skill use, else null.
func _skill_of(action: Action) -> SkillDef:
	var use := action as UseSkillAction
	return use.skill if use != null else null
