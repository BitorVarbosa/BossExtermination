extends TestCase
## A member's skill book and the player's cast requests, the core (roadmap milestone 26; DECISIONS MS1 to MS9;
## ARCHITECTURE §45): MemberSkills' book, kinds and refusals, the behaviours' "On its own" lines, the CompanionBrain's
## request step (a heal on the hero the AI would not cast, the walk into range, the cooldown and the lapse, an area held
## off the party, the mana reserve ignored), a new floor and a fall dropping the request, and the member built outside a
## run matching the run's.

const FIRST := "m1"
const SECOND := "m2"

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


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


func _wound(e: Entity, fraction: float) -> void:
	e.stats.hp.damage(e.stats.hp.current - e.stats.hp.maximum() * fraction)


func _skill_of(action: Action) -> SkillDef:
	var use := action as UseSkillAction
	return use.skill if use != null else null


func _logged(line_part: String) -> bool:
	var batch := _fx.run.recorder.take_batch()
	for ev: VisualEvent in batch.events:
		if ev.kind == Enums.VisualKind.LOG and ev.text.contains(line_part):
			return true
	return false


func test_the_book_lists_the_archetype_s_skills_by_level_then_its_gear() -> void:
	var members := _run_with([["archetype.arcanist", 6, FIRST]])
	var arcanist := members[0]
	var archetype := _fx.run.party.archetype_of(arcanist)
	var book := MemberSkills.book(archetype, arcanist, 6)
	assert_eq(book.size(), archetype.unlocks.size(), "one row per unlock")
	var levels: Array[int] = []
	for entry: Dictionary in book:
		levels.append(int(entry["level"]))
		assert_eq(bool(entry["known"]), int(entry["level"]) <= 6, "%s known at level 6" % entry["skill"].id)
		assert_false(bool(entry["gear"]))
	var sorted := levels.duplicate()
	sorted.sort()
	assert_eq(levels, sorted, "by level (MS1)")
	assert_eq(MemberSkills.unlock_level(archetype, DB.skill(&"skill.fireball")), 3)
	arcanist.equipment.equip(DB.get_def(&"item.firestaff") as ItemDef)
	book = MemberSkills.book(archetype, arcanist, 6)
	var last: Dictionary = book[book.size() - 1]
	assert_true(bool(last["gear"]) or book.size() == archetype.unlocks.size(),
			"a skill the gear grants follows the archetype's (unless the archetype already lists it)")
	var applicant := MemberSkills.book(archetype, null, 1)
	assert_eq(applicant.size(), archetype.unlocks.size(), "an applicant's book: the archetype's rows only")


func test_every_member_skill_can_be_asked_for_and_says_when_it_is_used() -> void:
	for archetype: CompanionArchetypeDef in DB.config.guild.offered_archetypes():
		for unlock: SkillUnlock in archetype.unlocks:
			var skill := unlock.skill
			assert_ne(MemberSkills.kind_of(skill), MemberSkills.KIND_NONE, "%s can be asked for" % skill.id)
			var line := MemberSkills.usage_line(archetype, skill)
			assert_false(line.is_empty(), "%s says when %s casts it (MS3)" % [skill.id, archetype.id])
	assert_eq(MemberSkills.kind_of(DB.skill(&"skill.e.healally")), MemberSkills.KIND_ALLY)
	assert_eq(MemberSkills.kind_of(DB.skill(&"skill.guard")), MemberSkills.KIND_SELF)
	assert_eq(MemberSkills.kind_of(DB.skill(&"skill.shieldbash")), MemberSkills.KIND_ENEMY)
	assert_eq(MemberSkills.kind_of(DB.skill(&"skill.volley")), MemberSkills.KIND_ENEMY)
	assert_eq(MemberSkills.kind_of(DB.skill(&"skill.e.sting")), MemberSkills.KIND_ENEMY,
			"the Rogue's Venom Sting, though marked basic")
	assert_eq(MemberSkills.kind_of(DB.skill(&"skill.e.blink")), MemberSkills.KIND_ENEMY, "Blink takes a hostile")
	var cleric := DB.config.guild.archetype("archetype.cleric")
	var mend := MemberSkills.usage_line(cleric, DB.skill(&"skill.e.healally"))
	assert_true(mend.contains("60 %"), mend)
	assert_true(mend.contains("below full health out of one"), "DECISIONS UL6: %s" % mend)
	var arcanist := DB.config.guild.archetype("archetype.arcanist")
	var frost := MemberSkills.usage_line(arcanist, DB.skill(&"skill.frostbolt"))
	assert_true(frost.contains("one cast"), "the reserve skill's note: %s" % frost)
	assert_eq(MemberSkills.usage_line(arcanist, DB.skill(&"skill.e.blink")), "never. Ask for it.",
			"the AI never blinks")
	var guardian := DB.config.guild.archetype("archetype.guardian")
	assert_true(MemberSkills.usage_line(guardian, DB.skill(&"skill.shieldbash")).contains("shield"))


func test_a_requested_heal_goes_to_the_hero_though_the_cleric_would_not() -> void:
	var members := _run_with([["archetype.cleric", 1, FIRST]])
	var cleric := members[0]
	_arena(12, 8, Vector2i(3, 3), [Vector2i(5, 3)] as Array[Vector2i])
	var mend := DB.skill(&"skill.e.healally")
	var hero := _fx.run.player
	assert_eq(_fx.run.request_cast(cleric.id, mend, hero.id), "Already at full health.",
			"refused at once when nothing but the core's rule stands in the way")
	_wound(hero, 0.9)
	# DECISIONS UL6 (the user's item 6, 2026-11-14): out of a fight the Cleric tops the hero up to full on its own.
	var top_up := cleric.companion.decide()
	assert_eq(_skill_of(top_up), mend, "out of a fight it heals anyone below full health")
	assert_eq((top_up as UseSkillAction).plan.selections[0].aim, hero.cell)
	# In a fight (an enemy in the party's view) it keeps its 60 % mark, and a request still asks for the cast.
	_fx.spawn(&"enemy.goblin", Vector2i(10, 3))
	_fx.run.update_fov()
	assert_ne(_skill_of(cleric.companion.decide()), mend, "in a fight, above 60 % the Cleric heals nobody on its own")
	assert_eq(_fx.run.request_cast(cleric.id, mend, hero.id), "")
	assert_true(_fx.run.party.orders.has_request(cleric.id))
	var round_before := _fx.run.turns.round_index
	var action := cleric.companion.decide()
	assert_eq(_skill_of(action), mend, "the request comes before the order (MS5)")
	assert_eq((action as UseSkillAction).plan.selections[0].aim, hero.cell)
	assert_false(_fx.run.party.orders.has_request(cleric.id), "cast: the request ends")
	assert_eq(_fx.run.turns.round_index, round_before, "asking is free")


func test_requests_name_what_they_cannot_do() -> void:
	var members := _run_with([["archetype.cleric", 1, FIRST], ["archetype.guardian", 6, SECOND]])
	var cleric := members[0]
	var guardian := members[1]
	_arena(14, 8, Vector2i(3, 3), [Vector2i(5, 3), Vector2i(4, 4)] as Array[Vector2i])
	var sanctuary := DB.skill(&"skill.sanctuary")
	assert_eq(_fx.run.request_cast(cleric.id, sanctuary), "Member m1 cannot cast Sanctuary yet.", "level 10's skill")
	assert_eq(_fx.run.request_cast(cleric.id, cleric.skills.basic_attack(), guardian.id),
			MemberSkills.CANNOT_ASK_REASON, "its basic attack is the Attack order's")
	assert_eq(_fx.run.request_cast(cleric.id, DB.skill(&"skill.fists")), MemberSkills.CANNOT_ASK_REASON)
	assert_eq(_fx.run.request_cast(0, DB.skill(&"skill.e.healally"), _fx.run.player.id), RunSession.NO_MEMBER_REASON)
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(10, 3))
	_fx.run.update_fov()
	_wound(guardian, 0.5)
	assert_eq(_fx.run.request_cast(cleric.id, DB.skill(&"skill.e.healally"), goblin.id), SkillText.NEEDS_ALLY)
	assert_eq(_fx.run.request_cast(guardian.id, DB.skill(&"skill.shieldbash"), cleric.id),
			MemberSkills.NO_ENEMY_REASON)
	var challenge := DB.skill(&"skill.challenge")
	guardian.stats.mana.current = 0.0
	assert_true(_fx.run.request_cast(guardian.id, challenge).begins_with("Not enough mana"), "mana now (MS4)")
	var targets := MemberSkills.targets(_fx.run, cleric, DB.skill(&"skill.e.healally"))
	assert_eq(targets[0], guardian, "the most wounded first")
	assert_false(targets.has(cleric), "never the caster itself")


func test_a_requested_debuff_walks_into_range_then_casts() -> void:
	var members := _run_with([["archetype.ranger", 6, FIRST]])
	var ranger := members[0]
	_arena(24, 8, Vector2i(14, 3), [Vector2i(2, 3)] as Array[Vector2i])
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(16, 3))
	goblin.can_move = false
	_fx.run.update_fov()
	var poison := DB.skill(&"skill.poisonarrow")
	assert_eq(_fx.run.request_cast(ranger.id, poison, goblin.id), "", "14 cells away: the request still stands")
	var action := ranger.companion.decide()
	assert_true(action is MoveAction, "out of range: it walks toward the target (MS5)")
	assert_true(_fx.run.party.orders.has_request(ranger.id))
	_fx.run.current_floor.occupancy.move(ranger, Vector2i(11, 3))
	_fx.run.update_fov()
	action = ranger.companion.decide()
	assert_eq(_skill_of(action), poison, "in range: Poison Arrow on the goblin")
	assert_eq((action as UseSkillAction).plan.selections[0].aim, goblin.cell)


func test_a_request_waits_out_a_cooldown_and_lapses_after_ten_decisions() -> void:
	var members := _run_with([["archetype.guardian", 3, FIRST]])
	var guardian := members[0]
	_arena(12, 8, Vector2i(3, 3), [Vector2i(4, 3)] as Array[Vector2i])
	var guard := DB.skill(&"skill.guard")
	guardian.skills.start_cooldown(guard, _fx.run.turns.round_index)
	assert_eq(_fx.run.request_cast(guardian.id, guard), "", "a cooldown is no refusal (MS4)")
	_fx.run.recorder.take_batch()
	for i: int in PartyOrders.REQUEST_TURNS - 1:
		assert_ne(_skill_of(guardian.companion.decide()), guard, "cooling down")
		assert_true(_fx.run.party.orders.has_request(guardian.id))
	guardian.companion.decide()
	assert_false(_fx.run.party.orders.has_request(guardian.id), "lapsed after %d decisions" % PartyOrders.REQUEST_TURNS)
	assert_true(_logged("could not cast Guard in time"), "a lapse logs its line (MS8)")


func test_an_area_request_waits_while_it_would_catch_the_party() -> void:
	var members := _run_with([["archetype.ranger", 10, FIRST]])
	var ranger := members[0]
	_arena(16, 10, Vector2i(9, 4), [Vector2i(5, 4)] as Array[Vector2i])
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(10, 4))
	goblin.can_move = false
	_fx.run.update_fov()
	var volley := DB.skill(&"skill.volley")
	assert_eq(_fx.run.request_cast(ranger.id, volley, goblin.id), "")
	assert_ne(_skill_of(ranger.companion.decide()), volley, "the hero beside the goblin: never a volley on them (MS5)")
	assert_true(_fx.run.party.orders.has_request(ranger.id))
	_fx.run.current_floor.occupancy.move(_fx.run.player, Vector2i(5, 7))
	_fx.run.update_fov()
	assert_eq(_skill_of(ranger.companion.decide()), volley, "the hero stepped away: the volley flies")


func test_a_request_ignores_the_mana_reserve() -> void:
	var members := _run_with([["archetype.arcanist", 3, FIRST]])
	var arcanist := members[0]
	_arena(16, 10, Vector2i(2, 4), [Vector2i(3, 4)] as Array[Vector2i])
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(8, 4))
	goblin.can_move = false
	_fx.run.update_fov()
	var fireball := DB.skill(&"skill.fireball")
	var reserve := _fx.run.party.archetype_of(arcanist).reserve_skill
	arcanist.stats.mana.current = float(fireball.mana_cost + reserve.mana_cost - 1)
	arcanist.companion.refresh()
	assert_false(arcanist.companion.can_use_at(fireball, goblin.cell), "on its own it keeps its reserve (GU25)")
	assert_eq(_fx.run.request_cast(arcanist.id, fireball, goblin.id), "")
	assert_eq(_skill_of(arcanist.companion.decide()), fireball, "asked: it spends the reserve (MS5)")


func test_a_new_floor_and_a_fall_drop_the_request() -> void:
	var orders := PartyOrders.new()
	var guard := DB.skill(&"skill.guard")
	orders.request_cast(7, guard)
	orders.give(7, Enums.CompanionOrder.HOLD, 0, Vector2i(2, 2))
	assert_eq(orders.order_of(7), Enums.CompanionOrder.HOLD, "the order stays beside the request")
	assert_eq(orders.request_of(7).get("skill"), guard)
	orders.reset_orders()
	assert_false(orders.has_request(7), "a new floor")
	var members := _run_with([["archetype.guardian", 3, FIRST]])
	var guardian := members[0]
	_fx.run.party.orders.request_cast(guardian.id, guard)
	_fx.run.party.on_member_down(guardian)
	assert_false(_fx.run.party.orders.has_request(guardian.id), "a fall")


func test_the_member_built_outside_a_run_matches_the_run_s() -> void:
	var members := _run_with([["archetype.cleric", 6, FIRST]])
	var cleric := members[0]
	var record := _fx.run.profile.companion(FIRST)
	var unknown_before := record.unknown.size()
	var detached := MemberBuilder.build_detached(record, DB.config, DB.get_def)
	assert_not_null(detached)
	assert_eq(detached.stats.hp.maximum(), cleric.stats.hp.maximum(), "the same max HP")
	assert_eq(detached.stats.mana.maximum(), cleric.stats.mana.maximum(), "the same max mana")
	assert_eq(detached.stats.value(DB.config.stat_willpower), cleric.stats.value(DB.config.stat_willpower))
	assert_eq(detached.skills.available().size(), cleric.skills.available().size(), "the same skills")
	assert_null(detached.companion, "no brain outside a run")
	assert_eq(record.unknown.size(), unknown_before, "the record is untouched")
	detached.dispose()


# DECISIONS UL9 (the user's item 9, 2026-11-14): a skill a member's gear grants (the Swift Staff of Death's Bolt of
# Draining) is cast on its own by any member, a melee one too, at the enemy it fights when nothing it prefers is ready,
# and only while the cast leaves it CompanionBrain.GEAR_MANA_KEEP of its mana; its book says so.
func test_a_member_casts_its_gear_s_bolt_and_keeps_a_share_of_its_mana() -> void:
	var members := _run_with([["archetype.cleric", 6, FIRST]])
	var cleric := members[0]
	_arena(16, 8, Vector2i(3, 3), [Vector2i(4, 3)] as Array[Vector2i])
	var bolt := DB.skill(&"skill.bolt_of_draining")
	cleric.skills.add_available(bolt)
	assert_true(cleric.companion.gear_skills().has(bolt), "the staff's grant is a gear skill")
	assert_false(cleric.companion.gear_skills().has(DB.skill(&"skill.e.healally")), "its own kit is not")
	_fx.run.party.orders.set_stance(cleric.id, Enums.Stance.AGGRESSIVE)
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(8, 3))
	goblin.can_move = false
	_fx.run.update_fov()
	var mana := cleric.stats.mana
	mana.current = mana.maximum()
	var action := cleric.companion.decide()
	assert_eq(_skill_of(action), bolt, "a melee Cleric casts the bolt as it closes in")
	assert_eq((action as UseSkillAction).plan.selections[0].aim, goblin.cell)
	mana.current = float(bolt.mana_cost) + CompanionBrain.GEAR_MANA_KEEP * mana.maximum() - 1.0
	assert_false(cleric.companion.keeps_gear_share(bolt), "the cast would dip under its share")
	assert_ne(_skill_of(cleric.companion.decide()), bolt, "so it keeps its mana and walks in")
	var line := MemberSkills.usage_line(_fx.run.party.archetype_of(cleric), bolt)
	assert_true(line.begins_with("at the enemy it fights"), line)
	assert_true(line.contains("keep %d %% of its mana" % roundi(CompanionBrain.GEAR_MANA_KEEP * 100.0)), line)


# DECISIONS UL6: Rest goes on while a member below full health can be healed (a Cleric beside it), even once the hero is
# full, and stops when no one can heal it.
func test_rest_goes_on_while_the_party_can_heal() -> void:
	var members := _run_with([["archetype.cleric", 6, FIRST], ["archetype.guardian", 6, SECOND]])
	var cleric := members[0]
	var guardian := members[1]
	_arena(14, 8, Vector2i(3, 3), [Vector2i(4, 3), Vector2i(4, 4)] as Array[Vector2i])
	var queries := _fx.run.queries
	assert_false(queries.party_rest_wanted(), "everyone full")
	_wound(guardian, 0.5)
	assert_true(queries.party_rest_wanted(), "the Cleric can heal the Guardian")
	assert_true(queries.rest_wanted(), "so Rest goes on though the hero is full")
	_fx.run.party.members.erase(cleric)
	if RunQueries._regen_of(guardian, true) <= 0.0:
		assert_false(queries.party_rest_wanted(), "without a healer or its own regeneration, nothing to wait for")
	_fx.run.party.members.append(cleric)
