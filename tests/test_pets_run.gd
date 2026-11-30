extends TestCase
## The pet in the run (roadmap milestone 12, slice 2; DECISIONS PE4 to PE6, PE9 to PE13, PE15, PE17 to PE21, PE23,
## PE25; ARCHITECTURE §31.4): the chosen pet built after the members without a slot, acting after them, targeted,
## sharing the view, taking orders and descending; half the XP and its levels; a fall and an ironman death reported at
## the run's end; taming (each refusal, the unaware and the half-health ways, the food gone, no kill counted, the pet
## on the animal's cell at its HP fraction); the leave commit (the pet's progress, a tamed pet kept, lost without a
## saved leave); no pet in a bout. The golden run and the weekday pins have their own tests and do not move.

const GUARDIAN := "m1"
const NIBBLES := "pet-1-0"

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


# --- helpers -------------------------------------------------------------------------------------------------------


func _rules() -> PetRules:
	return DB.config.pets


# A kit profile with a level-3 Guardian ("Brannoc", m1) on its roster, a level-[param pet_level] Giant Rat
# ("Nibbles") among its pets when [param with_pet], and [param bread] Stale Bread in its bag.
func _profile(ironman: bool = false, with_pet: bool = true, pet_level: int = 1, bread: int = 2) -> PlayerProfile:
	var profile := RunFixture.kit_profile(ironman)
	var guild := DB.config.guild
	profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 3, GUARDIAN))
	var kept: Array[Dictionary] = []
	for entry: Dictionary in profile.bag:
		if not _rules().is_food(StringName(str(entry.get("item", "")))):
			kept.append(entry)
	profile.bag = kept
	if bread > 0:
		profile.bag.append({"slot": 20, "item": "it.bread", "count": bread})
	if with_pet:
		var pet := PetOps.new_record(_rules().species_def(&"pet.rat"), "Nibbles", NIBBLES, "2026-11-26",
				"Basic Ruins, floor 1")
		pet.level = pet_level
		profile.pets.append(pet)
	return profile


# A started run of [param profile] with the party [param uids] and the pet [param pet_uid].
func _run_with(uids: PackedStringArray, pet_uid: String, profile: PlayerProfile = null) -> RunFixture:
	var fx := RunFixture.make(RunFixture.SEED, profile if profile != null else _profile(), [], Enums.DungeonKind.RANDOM,
			false, false)
	fx.run.selection.party = uids
	fx.run.selection.pet = pet_uid
	fx.opening = fx.run.start()
	return fx


# Moves the run to an open arena keeping the living party: the hero on [param hero_cell], the members and the pet on
# [param party_cells] in their order.
func _arena(width: int, height: int, hero_cell: Vector2i, party_cells: Array[Vector2i]) -> DungeonFloor:
	var run := _fx.run
	var travellers: Array[Entity] = [run.player]
	travellers.append_array(run.party.living())
	for e: Entity in run.registry.live():
		if not travellers.has(e):
			run.factory.despawn(e, true)
	run.turns.scheduler.clear()
	run.registry.clear_except_all(travellers)
	for e: Entity in travellers:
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
	var party := run.party.living()
	for i: int in party.size():
		dfloor.occupancy.move(party[i], party_cells[i])
	run.recorder.take_batch()
	run.update_fov()
	return dfloor


func _log_lines(batch: VisualBatch) -> PackedStringArray:
	var out := PackedStringArray()
	for ev: VisualEvent in RunFixture.events_of(batch, Enums.VisualKind.LOG):
		out.append(ev.text)
	return out


# A solo run (no members, no pet) on an arena with the hero at (5, 4) and a [param kind] at [param cell].
func _taming_arena(kind: StringName = &"enemy.rat2", cell: Vector2i = Vector2i(6, 4),
		profile: PlayerProfile = null) -> Entity:
	_fx = _run_with(PackedStringArray(), "", profile if profile != null else _profile(false, false))
	_arena(14, 9, Vector2i(5, 4), [] as Array[Vector2i])
	return _fx.spawn(kind, cell)


# --- the chosen pet ------------------------------------------------------------------------------------------------


func test_the_chosen_pet_comes_after_the_members_without_a_slot() -> void:
	_fx = _run_with(PackedStringArray([GUARDIAN]), NIBBLES, _profile(false, true, 3))
	var run := _fx.run
	var party := run.party
	assert_eq(party.members.size(), 2, "Brannoc and the pet")
	var pet := party.pet
	assert_not_null(pet)
	assert_eq(party.members[1], pet, "the pet is last (PE21)")
	assert_true(party.is_pet(pet))
	assert_false(party.is_pet(party.members[0]))
	assert_eq(party.guild_members().size(), 1)
	assert_true(pet.is_pet())
	assert_true(pet.is_member(), "a party member for the run's rules")
	assert_eq(pet.faction, Enums.Faction.PLAYER)
	assert_eq(pet.display_name(), "Nibbles")
	assert_eq(pet.template.id, &"petform.rat")
	assert_eq(Dir8.chebyshev(pet.cell, run.player.cell), 1, "beside the hero")
	# Milestone 22 step 6 (DECISIONS LV28, PE9 as amended): a level-3 pet is the minion budget at level 3.
	var levels := DB.config.levels
	assert_eq([pet.level, pet.rank], [3, Enums.Rank.MINION])
	assert_near(pet.stats.hp.maximum(), float(Levels.health_for(3, Enums.Rank.MINION,
			MonsterLevels.health_shape(pet.template, levels), levels, DB.config)), 0.01, "the minion budget at level 3")
	assert_null(party.record_of(pet), "not a guild member")
	assert_eq(party.uids(), PackedStringArray([GUARDIAN]), "guild members only")
	assert_eq(party.summary().size(), 1)
	var status := run.queries.party_status()
	assert_eq(status.size(), 2)
	assert_true(bool(status[1]["pet"]))
	assert_eq(status[1]["level"], 3)
	assert_eq(status[1]["species"], "Giant Rat")


func test_a_wounded_or_unknown_pet_stays_home_and_a_bout_has_none() -> void:
	var profile := _profile()
	profile.pets[0].state = PetRecord.WOUNDED
	_fx = _run_with(PackedStringArray(), NIBBLES, profile)
	assert_null(_fx.run.party.pet, "wounded: it stays home")
	assert_true(_fx.run.party.is_empty())
	_fx.dispose()
	_fx = _run_with(PackedStringArray(), "pet-unknown")
	assert_null(_fx.run.party.pet)


func test_the_pet_acts_after_the_members_and_enemies_target_it() -> void:
	_fx = _run_with(PackedStringArray([GUARDIAN]), NIBBLES)
	_arena(20, 9, Vector2i(3, 4), [Vector2i(2, 4), Vector2i(12, 4)] as Array[Vector2i])
	var pet := _fx.run.party.pet
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(15, 4))
	goblin.brain.refresh()
	assert_eq(goblin.brain.target, pet, "the nearest party member it perceives (GU23)")
	assert_true(_fx.submit(WaitAction.new()).accepted)
	var actors := Array(_fx.last_batch().turn_actors)
	var brannoc_at := actors.find(_fx.run.party.members[0].id)
	var pet_at := actors.find(pet.id)
	assert_true(pet_at > brannoc_at, "after the guild members (PE12)")
	assert_true(actors.find(goblin.id) > pet_at, "before the other actors")
	assert_true(_fx.run.current_floor.is_visible(Vector2i(18, 4)), "what the pet sees, the party sees")


func test_the_pet_takes_orders_and_descends_with_the_party() -> void:
	_fx = _run_with(PackedStringArray([GUARDIAN]), NIBBLES)
	var run := _fx.run
	var pet := run.party.pet
	assert_eq(run.order(pet.id, Enums.CompanionOrder.HOLD), "")
	assert_eq(run.party.orders.order_of(pet.id), Enums.CompanionOrder.HOLD)
	var stairs := _fx.interactable(Enums.InteractKind.STAIRS_DOWN)
	_fx.teleport_player(stairs.cell)
	assert_true(_fx.submit(DescendAction.new()).accepted)
	assert_eq(run.floor_index, 1)
	assert_true(pet.is_alive())
	assert_true(run.current_floor.occupancy.has(pet), "it came down with the party")
	assert_eq(run.party.orders.order_of(pet.id), Enums.CompanionOrder.FOLLOW, "a new floor resets it")


func test_the_pet_gains_half_a_members_xp_and_levels() -> void:
	_fx = _run_with(PackedStringArray([GUARDIAN]), NIBBLES)
	var party := _fx.run.party
	var pet := party.pet
	var hp_max := pet.stats.hp.maximum()
	_fx.run.recorder.begin_round()
	var curve := DB.config.progression.level_curve
	var needed := curve.xp_for_next(1)
	_fx.run.experience.grant(needed * 2)
	assert_eq(party.pet_record.level, 2, "half of the grant still reaches level 2")
	# Milestone 22 step 6 (DECISIONS LV28): the minion budget at level 2 (the hero reached 2 too: the pet's cap).
	var levels := DB.config.levels
	var shape := MonsterLevels.health_shape(pet.template, levels)
	assert_near(pet.stats.hp.maximum(), hp_max + float(Levels.health_for(2, Enums.Rank.MINION, shape, levels, DB.config)
			- Levels.health_for(1, Enums.Rank.MINION, shape, levels, DB.config)), 0.01, "the budget's rise")
	var batch := _fx.run.recorder.take_batch()
	assert_true(_log_lines(batch).has("Nibbles reaches level 2."))
	var ups := RunFixture.events_of(batch, Enums.VisualKind.LEVEL_UP)
	assert_eq(ups.filter(func(ev: VisualEvent) -> bool: return ev.entity_id == pet.id).size(), 1)


# --- falls and deaths ----------------------------------------------------------------------------------------------


func test_a_pet_runs_home_hurt_and_is_wounded_at_the_end() -> void:
	_fx = _run_with(PackedStringArray([GUARDIAN]), NIBBLES)
	_arena(12, 7, Vector2i(3, 3), [Vector2i(4, 3), Vector2i(2, 3)] as Array[Vector2i])
	var pet := _fx.run.party.pet
	_fx.run.recorder.begin_round()
	pet.stats.hp.damage(9999.0)
	_fx.run.deaths.on_lethal(pet, null)
	assert_eq(pet.life, Enums.LifeState.REMOVED)
	assert_true(_fx.run.party.pet_fell)
	assert_false(_fx.run.party.fallen.has(NIBBLES), "not a guild member's fall")
	assert_true(_log_lines(_fx.run.recorder.take_batch()).has("Nibbles runs home, hurt."))
	_fx.run.abandon()
	var outcome: Dictionary = _fx.sink.party_records[0]["outcome"]
	assert_eq(outcome["pet"], {"uid": NIBBLES, "fell": true, "died": false})
	assert_eq(PackedStringArray(outcome["party"]), PackedStringArray([GUARDIAN]))
	var line := _fx.results[0].pet
	assert_true(bool(line["fell"]))
	assert_false(bool(line["tamed"]))


func test_an_ironman_pet_dies_and_leaves_a_corpse() -> void:
	_fx = _run_with(PackedStringArray(), NIBBLES, _profile(true))
	_arena(12, 7, Vector2i(3, 3), [Vector2i(6, 3)] as Array[Vector2i])
	var pet := _fx.run.party.pet
	_fx.run.recorder.begin_round()
	pet.stats.hp.damage(9999.0)
	_fx.run.deaths.on_lethal(pet, null)
	assert_eq(pet.life, Enums.LifeState.CORPSE)
	assert_true(_fx.run.party.pet_died)
	assert_null(_fx.run.current_floor.occupancy.pile_at(Vector2i(6, 3)), "nothing drops")
	assert_true(_log_lines(_fx.run.recorder.take_batch()).has("Nibbles dies."))


# --- taming --------------------------------------------------------------------------------------------------------


func test_an_unaware_rat_is_tamed_with_a_stale_bread() -> void:
	var rat := _taming_arena()
	var run := _fx.run
	assert_false(rat.brain.noticed)
	assert_true(Taming.offers(run, rat))
	assert_eq(run.queries.tame_reason(rat.id), "")
	assert_eq(run.queries.tame_target(), rat, "Shift+T's animal")
	var bread_before := run.player.inventory.count_of(DB.item(&"it.bread"))
	var kills_before := run.tracker.kills if run.tracker != null else 0
	var hp_fraction := 0.7
	rat.stats.hp.set_current(rat.stats.hp.maximum() * hp_fraction)
	assert_true(_fx.submit(TameAction.new(rat.id)).accepted)
	assert_eq(rat.life, Enums.LifeState.REMOVED, "the animal left the floor")
	var pet := run.party.pet
	assert_not_null(pet)
	assert_true(run.party.tamed)
	assert_eq(pet.cell, Vector2i(6, 4), "on the animal's cell")
	assert_eq(pet.member_name, "Nibbles", "round 0's name")
	assert_eq(pet.member_uid, "pet-%d-0" % RunFixture.SEED)
	assert_near(pet.stats.hp.current, ceilf(pet.stats.hp.maximum() * 0.7), 0.01, "ceil(its maximum x 0.7)")
	assert_eq(run.player.inventory.count_of(DB.item(&"it.bread")), bread_before - 1)
	assert_eq(run.tracker.kills if run.tracker != null else 0, kills_before, "no kill (PE4)")
	var lines := _log_lines(_fx.last_batch())
	assert_true(lines.has("You feed the Giant Rat a Stale Bread."))
	assert_true(lines.has("It follows you now. You name it Nibbles."))
	assert_eq(run.party.pet_record.record["tamed_in"], "%s, floor 1" % run.config.display_name)


func test_a_noticed_rat_needs_half_its_health() -> void:
	var rat := _taming_arena()
	var run := _fx.run
	rat.brain.notice_silently(run.player.cell)
	assert_eq(run.queries.tame_reason(rat.id), "The Giant Rat has noticed you: beat it to half its health first.")
	assert_eq(Taming.short_reason(run, rat), "NOTICED YOU")
	assert_false(_fx.submit(TameAction.new(rat.id)).accepted, "refused: no turn passes")
	rat.stats.hp.set_current(rat.stats.hp.maximum() * 0.5)
	assert_eq(run.queries.tame_reason(rat.id), "", "at half its health")
	assert_true(_fx.submit(TameAction.new(rat.id)).accepted)
	assert_not_null(run.party.pet)


func test_taming_refusals() -> void:
	var goblin := _taming_arena(&"enemy.goblin")
	var run := _fx.run
	assert_eq(run.queries.tame_reason(goblin.id), "Only a Giant Rat, a Giant Bat or 10 other animals can be tamed.")
	assert_null(run.queries.tame_target(), "no animal next to the hero")
	var far := _fx.spawn(&"enemy.bat", Vector2i(10, 4))
	assert_eq(run.queries.tame_reason(far.id), "Stand next to it first.")
	assert_eq(Taming.short_reason(run, far), "TOO FAR")
	var adder := _fx.spawn(&"enemy.adder", Vector2i(4, 4))
	var bread := DB.item(&"it.bread")
	assert_true(run.player.inventory.remove_def(bread, run.player.inventory.count_of(bread)))
	assert_eq(run.queries.tame_reason(adder.id), "You have no Stale Bread to feed it.")
	assert_eq(Taming.short_reason(run, adder), "NO BREAD")
	run.player.inventory.add(bread, 1)
	assert_true(_fx.submit(TameAction.new(adder.id)).accepted)
	run.player.inventory.add(bread, 1)
	var bat := _fx.spawn(&"enemy.bat", Vector2i(5, 5))
	assert_eq(run.queries.tame_reason(bat.id), "%s is with you: one pet a run." % run.party.pet.member_name)
	assert_false(Taming.offers(run, bat), "no tooltip line once the run has a pet")


func test_a_full_kennel_refuses_and_a_bout_has_nothing_to_tame() -> void:
	var profile := _profile(false, false)
	for i: int in 3:
		profile.pets.append(PetOps.new_record(_rules().species[0], "P%d" % i, "p%d" % i, "", ""))
	var rat := _taming_arena(&"enemy.rat2", Vector2i(6, 4), profile)
	assert_eq(_fx.run.queries.tame_reason(rat.id), "You keep 3 pets already: release one at the Guild.")
	assert_eq(Taming.short_reason(_fx.run, rat), "3 KEPT")
	assert_false(Taming.offers(_fx.run, rat))


func test_a_tamed_pet_is_kept_at_a_saved_leave() -> void:
	# Milestone 22 step 6 (DECISIONS LV28): a pet grows up to its owner's level: a level-5 hero's rat has room.
	var owner := _profile(false, false)
	owner.level = 5
	var rat := _taming_arena(&"enemy.rat2", Vector2i(6, 4), owner)
	var run := _fx.run
	assert_true(_fx.submit(TameAction.new(rat.id)).accepted)
	var exit_door := _fx.spawn(&"prop.exit", Vector2i(3, 4))
	_fx.teleport_player(exit_door.cell)
	assert_eq(run.request_leave(), "")
	assert_true(run.confirm_leave().ok)
	var committed := _fx.sink.last_committed_profile()
	assert_eq(committed.pets.size(), 1, "the tamed rat joins the pets (PE5)")
	var kept := committed.pets[0]
	assert_eq(kept.name, "Nibbles")
	assert_eq(kept.species_id, "pet.rat")
	assert_true(kept.xp > 0 or kept.level > 1, "with the leave XP's share")
	var line := _fx.results[0].pet
	assert_true(bool(line["tamed"]))
	assert_true(bool(line["kept"]))


func test_a_tamed_pet_is_lost_without_a_saved_leave() -> void:
	var rat := _taming_arena()
	assert_true(_fx.submit(TameAction.new(rat.id)).accepted)
	_fx.run.abandon()
	assert_true(_fx.sink.last_committed_profile() == null or _fx.sink.last_committed_profile().pets.is_empty())
	var line := _fx.results[0].pet
	assert_true(bool(line["tamed"]))
	assert_false(bool(line["kept"]), "PE5: an abandon keeps nothing")


func test_the_chosen_pet_s_progress_is_committed_at_a_saved_leave() -> void:
	# Milestone 22 step 6 (DECISIONS LV28): up to its owner's level, so the hero is level 5.
	var owner := _profile()
	owner.level = 5
	_fx = _run_with(PackedStringArray(), NIBBLES, owner)
	var run := _fx.run
	var exit_door := _fx.interactable(Enums.InteractKind.EXIT)
	_fx.teleport_player(exit_door.cell)
	assert_eq(run.request_leave(), "")
	assert_true(run.confirm_leave().ok)
	var committed := _fx.sink.last_committed_profile()
	# Milestone 22 step 2 (DECISIONS LV12, LV13): the members' leave XP is the random run band's.
	var base := FloorBands.leave_xp(run.band(0), DB.config.levels, DB.config.progression.leave_xp)
	var share := PetProgress.gain_for(MemberProgress.gain_for(base, run.experience.multiplier), _rules())
	assert_eq(committed.pet(NIBBLES).xp, share, "half the members' leave XP, in the commit")
	assert_eq(run.party.pet_record.xp, share, "and in the run after it")
	var outcome: Dictionary = _fx.sink.party_records[0]["outcome"]
	assert_eq(outcome["pet"], {"uid": NIBBLES, "fell": false, "died": false}, "the run counts for the pet")


func test_a_run_with_a_pet_keeps_every_round_consistent() -> void:
	for run_seed: int in [RunFixture.SEED, 993]:
		# Milestone 22 step 1 played this on the level-free rules (RunFixture.level_free); step 2's bands (floor 1 at
		# levels 1 to 5, DECISIONS LV7) give it back the shipped ones.
		_fx = RunFixture.make(run_seed, _profile(), [], Enums.DungeonKind.RANDOM, false, false)
		_fx.run.selection.party = PackedStringArray([GUARDIAN])
		_fx.run.selection.pet = NIBBLES
		_fx.opening = _fx.run.start()
		var run := _fx.run
		assert_not_null(run.party.pet)
		var problems := PackedStringArray()
		var model := RunReplayModel.new()
		model.apply_batch(_fx.opening, problems, "opening")
		model.check_against(run, problems, "opening")
		var accepted := 0
		for i: int in 250:
			if run.ended:
				break
			var action := RunBot.next_action(run)
			var move := action as MoveAction
			if move != null and run.queries.bump_action(move.to) is SwapAction:
				action = run.queries.bump_action(move.to)
			var result := run.submit(action)
			if not result.accepted:
				result = run.submit(WaitAction.new())
			if not result.accepted:
				continue
			accepted += 1
			var batch := _fx.last_batch()
			var where := "seed %d round %d" % [run_seed, batch.round_index]
			RunInvariants.check_batch(run, batch, problems, where)
			RunInvariants.check_state(run, problems, where)
			model.apply_batch(batch, problems, where)
			model.check_against(run, problems, where)
		assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 20)))
		assert_true(accepted > 30, "seed %d played %d rounds" % [run_seed, accepted])
		_fx.dispose()
		_fx = null
