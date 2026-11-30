extends TestCase
## Targeting of the play module (M15; UI_DESIGN 7.1-7.11, Appendix B 6): on generated floors every cell the overlay
## marks valid is accepted by RunQueries.validate_plan and every other one refused, for every shipped player skill and
## aimed item; no initial aim without a valid target; the initial aim rules of 7.2; the keyboard aim stays in range, the
## mouse never clamps and an out-of-range confirm is refused at no cost; Tab follows the In-view order; switching keeps
## a valid aim; opening blocks tooltips and drags and hides nothing that it does not restore.

var _stage: PlayStage


func before_each() -> void:
	_stage = PlayStage.make(tree)


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


func _skill(id: StringName) -> SkillDef:
	return DB.get_def(id) as SkillDef


func _targeting() -> Targeting:
	return _stage.ctx.targeting


# Every aimed skill the player can cast (kit, books, granted by gear) and every aimed item with its use skill.
# Milestone 22 step 5: one skill and one item of each targeting signature ([method _signature]), so the check keeps
# every distinct targeting while staying inside the runner's 120-s watchdog on a slow computer (it took about 146 s
# with every skill and item, before this step's manuals and techniques added their own).
func _player_skills() -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	var seen := {}
	var game := DB.config
	var classes: Array[HeroClassDef] = [game.default_class]
	classes.append_array(game.classes)
	for hero_class: HeroClassDef in classes:
		for s: SkillDef in hero_class.starting_skills:
			if s != null and s.needs_aim():
				_add_once(out, seen, s)
	for value: Variant in DB.all(&"ItemDef"):
		var def := value as ItemDef
		if def == null:
			continue
		var teaches := def.facet(TeachesSkillFacet) as TeachesSkillFacet
		if teaches != null and teaches.skill != null and teaches.skill.needs_aim():
			_add_once(out, seen, teaches.skill)
		var equip := def.equippable()
		if equip != null:
			for s: SkillDef in equip.granted_skills:
				if s != null and s.needs_aim() and not s.is_basic:
					_add_once(out, seen, s)
	return out


func _aimed_items() -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	var seen := {}
	for value: Variant in DB.all(&"ItemDef"):
		var def := value as ItemDef
		if def != null and ItemUse.kind_of(def) == Enums.ItemUseKind.CAST_AIMED:
			var key := "%s|%s|%s" % [_signature(ItemUse.use_skill_of(def)), ItemUse.consumes(def),
				ItemUse.mana_cost_of(def) > 0]
			if not seen.has(key):
				seen[key] = true
				out.append(def)
	return out


## The effect scripts with a check of their own (SkillEffect.check overridden), part of a targeting signature.
const CHECKED_EFFECTS: Array[String] = ["blink_effect.gd", "cleanse_conditions_effect.gd",
	"consume_corpse_heal_effect.gd", "explode_corpse_effect.gd", "heal_effect.gd", "health_to_mana_effect.gd",
	"restore_mana_effect.gd", "reveal_floor_effect.gd", "spawn_minion_effect.gd", "swap_positions_effect.gd",
	"teleport_effect.gd", "cleanse_effect.gd"]


# Adds [param skill] to [param out] unless a skill of its signature is there already.
static func _add_once(out: Array[SkillDef], seen: Dictionary, skill: SkillDef) -> void:
	var key := _signature(skill)
	if out.has(skill) or seen.has(key):
		return
	seen[key] = true
	out.append(skill)


# What decides where a skill may be aimed and what its overlay marks: each step's mode, range, line of sight,
# predicate and area (its script and its words), and the kinds of its effects (their own checks: a blink's landing, a
# heal's wounded target).
static func _signature(skill: SkillDef) -> String:
	if skill == null:
		return ""
	var parts := PackedStringArray()
	for step: TargetStep in skill.all_steps():
		var shape := ""
		if step.aoe != null:
			shape = "%s:%s:%s" % [step.aoe.get_script().resource_path, step.aoe.describe(), step.aoe.shape_line()]
		var predicate := ""
		if step.predicate != null:
			predicate = "%s:%s" % [step.predicate.get_script().resource_path, step.predicate.refusal()]
		parts.append("%d/%d/%s/%s/%s" % [step.mode, step.max_range, step.requires_los, predicate, shape])
	for effect: SkillEffect in skill.effects:
		# Only an effect with a check of its own changes what the validator refuses (damage, conditions and missiles
		# have none).
		if effect != null and CHECKED_EFFECTS.has(effect.get_script().resource_path.get_file()):
			parts.append(effect.get_script().resource_path.get_file())
	return ";".join(parts)


# The cells the overlay marks as valid aims for the current step: the in-sight range of a blast, the targets' cells of
# a single-target step. An area aimed at an entity (DECISIONS CU34's lines and cones, an entity-aimed blast: Bolt of
# Fire, Sandblast, Orb of Destruction) marks both: its range, and its bracketed targets where its area would be one
# cell (CU58).
func _marked_valid(p: TargetPreview) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if p.is_area:
		out.assign(p.info.visible_cells)
		var target_step := TargetResolver.step_of(p.skill, p.step_index)
		if target_step == null or target_step.mode != Enums.TargetMode.ENTITY:
			return out
	for id: int in p.info.valid_target_ids:
		var e := _stage.run.registry.get_entity(id)
		if e != null and not out.has(e.cell):
			out.append(e.cell)
	return out


# Checks every cell of the range square of the open targeting against validate_plan; returns how many it checked.
func _check_agreement(label: String) -> int:
	var t := _targeting()
	var p := t.preview()
	var marked := _marked_valid(p)
	var hero := _stage.hero()
	var dfloor := _stage.run.current_floor
	var reach := p.max_range
	var checked := 0
	# 7.2: an initial aim is always a valid one, and there is none without a valid target (a single-target step
	# without targets; a blast with no visible hostile).
	if p.has_aim:
		assert_true(p.valid, "%s: the initial aim is a valid one" % label)
	if p.info.valid_target_ids.is_empty() and (not p.is_area or LookMode.visible_hostiles(_stage.run).is_empty()):
		assert_false(p.has_aim, "%s: no initial aim without a valid target" % label)
	if not p.is_area and not p.info.valid_target_ids.is_empty():
		assert_true(p.has_aim, "%s: a single-target step aims at its nearest target" % label)
	for y in range(hero.cell.y - reach - 1, hero.cell.y + reach + 2):
		for x in range(hero.cell.x - reach - 1, hero.cell.x + reach + 2):
			var c := Vector2i(x, y)
			if not dfloor.in_bounds(c):
				continue
			t.set_aim(c, true)
			var plan := CastPlan.new()
			plan.skill = p.skill
			plan.selections.append(t.selection_for(c))
			var core := _stage.ctx.queries.validate_plan(plan, p.stack_uid != 0)
			var now := t.preview()
			assert_eq(now.valid, core.is_empty(), "%s %s: the preview follows validate_plan" % [label, c])
			# A blink's own refusal (BlinkEffect.check: no free cell around the aim) shows when the cell is aimed (the
			# preview above follows validate_plan), not in an area step's marks, which are its visible cells; milestone 22
			# step 2's floors met such a nook (seed 777).
			var effect_refusal := core == "No room to land there."
			if marked.has(c) != core.is_empty() and not (effect_refusal and marked.has(c)):
				fail("%s %s: overlay marks %s, core says '%s'" % [label, c, marked.has(c), core])
			checked += 1
	return checked


func test_targeting_agrees_with_the_core_on_generated_floors() -> void:
	var skills := _player_skills()
	var items := _aimed_items()
	assert_true(skills.size() >= 2, "Fireball and Frost Bolt at least")
	assert_true(items.size() >= 3, "the scrolls and the wand")
	var checked := 0
	for run_seed: int in [12345, 777]:
		_stage.dispose()
		_stage = PlayStage.make(tree, run_seed)
		var hero := _stage.hero()
		# Milestone 22 step 5 (DECISIONS LV21): every wand and curio needs its spell's circle (Intellect up to 40).
		hero.stats.stat(DB.config.stat_intellect).base_value = 40.0
		hero.stats.stat(DB.config.stat_willpower).base_value = 40.0
		hero.stats.mana.current = hero.stats.mana.maximum()
		for s: SkillDef in skills:
			if not hero.skills.is_available(s):
				hero.skills.add_available(s)
		var uids: Dictionary = {}
		for def: ItemDef in items:
			hero.inventory.add(def, 1)
			var stack := _stage.fx.bag_stack(def.id)
			if stack != null:
				uids[def] = stack.uid
		# Stand where enemies can be seen: the cells next to the living enemies' rooms, a few of them.
		var spots: Array[Vector2i] = [hero.cell]
		for e: Entity in _stage.run.registry.live():
			if e.is_combatant() and e != hero and spots.size() < 4:
				var near := _free_cell_near(e.cell, 3)
				if near != DungeonView.NO_CELL:
					spots.append(near)
		for spot: Vector2i in spots:
			_stage.teleport(spot)
			for s: SkillDef in skills:
				_stage.ctx.input.request_skill(s)
				if not _targeting().is_active():
					fail("seed %d: %s did not open targeting" % [run_seed, s.id])
					continue
				checked += _check_agreement("seed %d %s at %s" % [run_seed, s.id, spot])
				_targeting().cancel()
			for def: ItemDef in uids:
				_stage.ctx.input.request_item(int(uids[def]))
				if not _targeting().is_active():
					fail("seed %d: %s did not open targeting" % [run_seed, def.id])
					continue
				checked += _check_agreement("seed %d %s at %s" % [run_seed, def.id, spot])
				_targeting().cancel()
	assert_true(checked > 1000, "checked %d aims" % checked)


func _free_cell_near(cell: Vector2i, distance: int) -> Vector2i:
	var dfloor := _stage.run.current_floor
	for d: Vector2i in Dir8.ALL8:
		var c := cell + d * distance
		if dfloor.in_bounds(c) and dfloor.is_free(c):
			return c
	return DungeonView.NO_CELL


func test_no_initial_aim_without_a_valid_target() -> void:
	_stage.open_arena(11, 7, Vector2i(2, 3))
	var refused: Array[String] = []
	_targeting().confirm_refused.connect(func(reason: String) -> void: refused.append(reason))
	var rounds := _stage.round_index()
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	var p := _targeting().preview()
	assert_true(_targeting().is_active())
	assert_false(p.has_aim, "never self-centred (G18)")
	assert_eq(p.outcome_line(), TargetPreview.NO_TARGET_TEXT)
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	_targeting().confirm()
	assert_eq(_stage.round_index(), rounds, "quick cast and Enter only flash the line")
	assert_eq(refused.size(), 2)
	assert_true(_targeting().is_active())
	_targeting().move_aim(Vector2i(1, 0))
	assert_eq(_targeting().preview().aim, Vector2i(3, 3), "the first key aims at the hero's neighbour")


func test_initial_aim_of_a_single_target_step() -> void:
	_stage.open_arena(13, 9, Vector2i(2, 4))
	var hero := _stage.hero()
	hero.skills.add_available(_skill(&"skill.frostbolt"))
	var far := _stage.spawn(&"enemy.goblin", Vector2i(6, 4))
	var near := _stage.spawn(&"enemy.goblin", Vector2i(4, 2))
	# The far goblin outlives any Frost Bolt, a critical one included, so the 7.2 step 1 check always runs.
	far.stats.hp.max_stat.add_modifier(StatModifier.new(500.0))
	far.stats.hp.current = far.stats.hp.maximum()
	var bolt := _skill(&"skill.frostbolt")
	_stage.ctx.input.request_skill(bolt)
	assert_eq(_targeting().preview().aim, near.cell, "the nearest valid hostile")
	assert_eq(_targeting().preview().aimed_id, near.id)
	_targeting().set_aim(far.cell)
	_targeting().confirm()
	_stage.finish_replay()
	assert_false(_targeting().is_active())
	assert_true(far.is_alive(), "the far goblin survived the bolt")
	hero.stats.mana.current = hero.stats.mana.maximum()
	_stage.run.turns.round_index += 5
	_stage.ctx.input.request_skill(bolt)
	assert_eq(_targeting().preview().aimed_id, far.id, "the previous cast's target first (7.2 step 1)")
	_targeting().cancel()


func test_initial_aim_of_a_blast_holds_the_most_hostiles() -> void:
	_stage.open_arena(15, 9, Vector2i(2, 4))
	_stage.spawn(&"enemy.goblin", Vector2i(4, 4))
	var a := _stage.spawn(&"enemy.goblin", Vector2i(7, 2))
	var b := _stage.spawn(&"enemy.goblin", Vector2i(7, 4))
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	var p := _targeting().preview()
	assert_true(p.area_cells.has(a.cell) and p.area_cells.has(b.cell), "the cell whose area holds two hostiles")
	assert_eq(p.hits.size(), 2)
	assert_true(p.valid)
	assert_true(p.outcome_line().begins_with("Hits 2: "))
	_targeting().cancel()


func test_the_initial_blast_aim_stands_on_a_lone_hostile() -> void:
	# Wave 5 (appendix_play P3, 7.2 rule 3): among the cells whose blast holds the most hostiles, one holding a hostile
	# comes first, so the cursor marks what the spell is aimed at. The goblin's whole 3×3 neighbourhood hits it once,
	# and the old tie-break (nearest, then reading order) opened on the empty corner (7, 3).
	_stage.open_arena(15, 9, Vector2i(3, 4))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(8, 4))
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	var t := _targeting()
	var p := t.preview()
	assert_true(p.is_area)
	assert_eq(p.aim, goblin.cell, "the aim is on the goblin")
	assert_eq(p.aimed_id, goblin.id, "the aimed hostile")
	assert_true(p.valid)
	assert_eq(_stage.ctx.world.view_of(goblin.id).highlight(), EntityView.HIGHLIGHT_AIM)
	t.cycle_target()
	assert_eq(t.preview().aim, goblin.cell, "Tab stays on the only hostile")
	t.cancel()
	# Three in a row, the middle one weak: the three-hit cells form a column through the middle goblin; the aim stands
	# on it (the run_target_blast capture opened on the empty floor below it).
	_stage.open_arena(15, 9, Vector2i(3, 4))
	var row: Array[Entity] = []
	for x: int in [7, 8, 9]:
		row.append(_stage.spawn(&"enemy.goblin", Vector2i(x, 4)))
	row[1].stats.hp.current = 1.0
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	p = t.preview()
	assert_eq(p.hits.size(), 3, "every goblin is in the blast")
	assert_eq(p.aim, row[1].cell, "on the middle goblin")
	# Among cells with as many hostiles and a hostile each, the first in In-view order (nearest) wins.
	t.cancel()
	_stage.open_arena(17, 9, Vector2i(2, 4))
	var near := _stage.spawn(&"enemy.goblin", Vector2i(5, 4))
	var weak := _stage.spawn(&"enemy.goblin", Vector2i(8, 2))
	weak.stats.hp.current = 1.0
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	assert_eq(t.preview().aim, near.cell, "the nearest of two lone goblins, as Tab's first")
	t.cycle_target()
	assert_eq(t.preview().aim, weak.cell, "Tab goes on to the next one")
	t.cancel()


func test_keyboard_aim_stays_in_range_and_the_mouse_is_never_clamped() -> void:
	_stage.open_arena(21, 9, Vector2i(2, 4))
	_stage.spawn(&"enemy.goblin", Vector2i(4, 4))
	var rounds := _stage.round_index()
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	var t := _targeting()
	for _i in 6:
		t.move_aim(Vector2i(1, 0), 4)
	var hero := _stage.hero()
	assert_eq(Dir8.chebyshev(hero.cell, t.preview().aim), t.preview().max_range, "stopped at the range edge")
	t.set_aim(Vector2i(16, 4), true)
	var p := t.preview()
	assert_eq(p.aim, Vector2i(16, 4), "the mouse aim is not clamped")
	assert_false(p.valid)
	assert_true(p.reason.begins_with("Out of range"))
	assert_eq(Targeting.hint_text(p), "OUT OF RANGE")
	t.confirm()
	assert_eq(_stage.round_index(), rounds, "refused at no cost")
	assert_true(t.is_active(), "targeting stays")
	assert_true(_stage.ui_log.has_fragment("Out of range"))
	t.cancel()


func test_tab_cycles_the_valid_targets_in_in_view_order() -> void:
	_stage.open_arena(13, 9, Vector2i(2, 4))
	_stage.hero().skills.add_available(_skill(&"skill.frostbolt"))
	var first := _stage.spawn(&"enemy.goblin", Vector2i(4, 4))
	var second := _stage.spawn(&"enemy.goblin", Vector2i(5, 6))
	var third := _stage.spawn(&"enemy.goblin", Vector2i(7, 4))
	_stage.ctx.input.request_skill(_skill(&"skill.frostbolt"))
	var t := _targeting()
	assert_eq(t.preview().aimed_id, first.id)
	t.cycle_target()
	assert_eq(t.preview().aimed_id, second.id)
	t.cycle_target()
	assert_eq(t.preview().aimed_id, third.id)
	t.cycle_target()
	assert_eq(t.preview().aimed_id, first.id, "it wraps")
	t.cycle_target(true)
	assert_eq(t.preview().aimed_id, third.id, "Shift+Tab goes back")
	_stage.tap(KEY_TAB)
	assert_eq(t.preview().aimed_id, first.id, "the Tab key cycles through the router")
	t.cancel()


func test_tab_cycles_a_blast_through_the_hostiles() -> void:
	# Review fix (7.6): Tab, Shift+Tab and the wheel move a blast's aim from hostile to hostile, wrapping.
	_stage.open_arena(15, 9, Vector2i(2, 4))
	var first := _stage.spawn(&"enemy.goblin", Vector2i(5, 3))
	var second := _stage.spawn(&"enemy.goblin", Vector2i(6, 6))
	var third := _stage.spawn(&"enemy.goblin", Vector2i(7, 3))
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	var t := _targeting()
	assert_true(t.preview().is_area, "Fireball is a blast")
	t.cycle_target()
	assert_eq(t.preview().aim, first.cell, "Tab jumps to the nearest hostile's cell")
	assert_eq(t.preview().aimed_id, first.id, "the hostile on a blast's aim cell is the aimed one")
	assert_eq(_stage.ctx.world.view_of(first.id).highlight(), EntityView.HIGHLIGHT_AIM)
	t.cycle_target()
	assert_eq(t.preview().aim, second.cell)
	assert_eq(_stage.ctx.world.view_of(first.id).highlight(), EntityView.HIGHLIGHT_NONE, "the old highlight goes")
	_stage.tap(KEY_TAB)
	assert_eq(t.preview().aim, third.cell, "the Tab key through the router")
	t.cycle_target()
	assert_eq(t.preview().aim, first.cell, "it wraps")
	_stage.key(KEY_TAB, true)
	assert_eq(t.preview().aim, third.cell, "Shift+Tab goes back")
	t.cycle_target(true)
	assert_eq(t.preview().aim, second.cell)
	t.move_aim(Vector2i(0, -1))
	assert_eq(t.preview().aimed_id, 0, "an empty cell names no hostile")
	t.cycle_target()
	assert_eq(t.preview().aim, first.cell, "from a free cell Tab starts at the first hostile")
	t.cancel()


func test_the_keyboard_returns_to_the_world_while_aiming_and_comes_back_after_the_cast() -> void:
	# Review fix (6.1, 7.10): a window that had the keyboard is hidden while aiming and must not keep it; it comes back
	# with the keyboard only after the cast's replay, and a key pressed during that replay is buffered for the world.
	_stage.open_arena(13, 9, Vector2i(2, 4))
	_stage.spawn(&"enemy.goblin", Vector2i(5, 4))
	var windows := _stage.ctx.windows
	var character := windows.character()
	_stage.tap(KEY_I)
	assert_eq(_stage.ctx.router.keyboard_owner(), character, "I gives the Bag the keyboard")
	var cursor := character.bag_tab().cursor()
	var slot := _stage.ctx.hotbar.index_of(HotbarModel.KIND_SKILL, "skill.fireball")
	assert_true(slot >= 0)
	if slot < 0:
		return
	_stage.tap((KEY_1 + slot) as Key)
	assert_true(_targeting().is_active(), "a digit casts while a window has the keyboard")
	assert_true(windows.is_hidden_for_targeting(), "the windows hide while aiming (7.1 step 4)")
	assert_false(character.visible)
	assert_null(_stage.ctx.router.keyboard_owner(), "the keyboard returns to the world while aiming")
	_stage.tap(KEY_ENTER)
	assert_false(_targeting().is_active())
	assert_true(_stage.ctx.replay.is_busy(), "the cast's replay plays")
	assert_false(character.visible, "the windows stay hidden until the replay ends (7.10)")
	assert_false(_stage.ctx.router.current_state()["window"], "a hidden window has no keyboard")
	_stage.tap(KEY_DOWN)
	assert_true(_stage.ctx.input.buffered_action() is MoveAction, "Down during the replay is a buffered step")
	assert_eq(character.bag_tab().cursor(), cursor, "the hidden Bag's cursor did not move")
	_stage.ctx.input.clear_buffer()
	_stage.finish_replay()
	assert_true(character.visible, "the Bag is back after the replay")
	assert_eq(_stage.ctx.router.keyboard_owner(), character, "with the keyboard")
	assert_eq(character.bag_tab().cursor(), cursor, "and its cursor")
	assert_false(windows.is_hidden_for_targeting())


func test_a_cancel_brings_the_windows_back_at_once() -> void:
	# 7.10: a cancel is free and the windows come back at once with the keyboard owner.
	_stage.open_arena(13, 9, Vector2i(2, 4))
	_stage.spawn(&"enemy.goblin", Vector2i(5, 4))
	var character := _stage.ctx.windows.character()
	_stage.tap(KEY_I)
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	assert_false(character.visible)
	_stage.tap(KEY_ESCAPE)
	assert_false(_targeting().is_active())
	assert_true(character.visible, "back at once")
	assert_eq(_stage.ctx.router.keyboard_owner(), character)
	assert_true(character.is_open(), "Esc cancelled the aim and closed nothing")


func test_the_hover_preview_draws_the_range_at_60_percent_and_clears() -> void:
	# 7.11: the range tint and the predicted labels at 60 %, no aim, no targeting; never during a replay.
	_stage.open_arena(13, 9, Vector2i(2, 4))
	_stage.spawn(&"enemy.goblin", Vector2i(5, 4))
	var t := _targeting()
	var fireball := _skill(&"skill.fireball")
	t.show_hover_preview(fireball)
	assert_true(t.is_hover_previewing())
	assert_false(t.is_active(), "no targeting")
	var shown := _stage.ctx.world.overlays().shown()
	assert_true(int(shown["range_in"]) > 0, "the range tint")
	assert_eq(int(shown["labels"]), 1, "the goblin's predicted damage")
	assert_eq(shown["aim"], CellOverlays.NO_CELL, "no aim cursor")
	# Wave-4 integration: the label's opacity (CellOverlays.set_labels) dims every part to 60 %, once (not 36 %).
	var alphas := _stage.ctx.world.overlays().label_alphas()
	assert_false(alphas.is_empty())
	if not alphas.is_empty():
		assert_near(alphas[0], Targeting.HOVER_OPACITY, 0.001, "the number at 60 %")
	for alpha: float in alphas:
		assert_true(alpha <= Targeting.HOVER_OPACITY + 0.001, "no part above 60 %% (%s)" % alpha)
	t.clear_hover_preview()
	assert_false(t.is_hover_previewing())
	assert_eq(int(_stage.ctx.world.overlays().shown()["range_in"]), 0, "cleared")
	assert_eq(int(_stage.ctx.world.overlays().shown()["labels"]), 0)
	_stage.ctx.input.request_action(WaitAction.new())
	assert_true(_stage.ctx.replay.is_busy())
	t.show_hover_preview(fireball)
	assert_false(t.is_hover_previewing(), "never during a replay")


func test_switching_skills_keeps_a_valid_aim_and_opening_blocks_tooltips_and_drags() -> void:
	_stage.open_arena(13, 9, Vector2i(2, 4))
	_stage.hero().skills.add_available(_skill(&"skill.frostbolt"))
	_stage.spawn(&"enemy.goblin", Vector2i(4, 4))
	var target := _stage.spawn(&"enemy.goblin", Vector2i(6, 6))
	var started: Array = []
	var ended: Array = []
	_targeting().targeting_started.connect(func(s: SkillDef, _uid: int) -> void: started.append(s))
	_targeting().targeting_ended.connect(func(confirmed: bool) -> void: ended.append(confirmed))
	_stage.ctx.input.request_skill(_skill(&"skill.frostbolt"))
	assert_false(Overlay.drags_allowed(), "drags are blocked while aiming")
	_targeting().set_aim(target.cell)
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	assert_eq(_targeting().current_skill(), _skill(&"skill.fireball"), "switched")
	assert_eq(_targeting().preview().aim, target.cell, "the aim is kept when it is valid for the new step")
	assert_eq(started.size(), 2)
	_stage.tap(KEY_ESCAPE)
	assert_false(_targeting().is_active(), "Esc cancels")
	assert_false(Overlay.has_modal(), "and nothing else: no escape menu")
	assert_eq(ended, [false])
	assert_true(Overlay.drags_allowed())
	var overlays := _stage.ctx.world.overlays().shown()
	assert_eq(int(overlays["range_in"]), 0, "the overlays are cleared")
	assert_eq(overlays["aim"], CellOverlays.NO_CELL)


# Moves the pointer to [param pos] on the canvas through Input, as the OS would (headless: Input's mouse position).
func _pointer_to(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


# A press and a release of [param button] at [param pos] through Input.
func _click(pos: Vector2, button: MouseButton) -> void:
	for pressed: bool in [true, false]:
		Input.parse_input_event(PlayStage.button_event(button, pos, pressed))
		Input.flush_buffered_events()


func test_the_wheel_then_a_click_confirms_an_aim_off_the_canvas() -> void:
	# Wave-4 integration fix (U1, Appendix B 11): with the Character window docked the free rect is narrow and the
	# targeting hide keeps it (3.8, 3.9), so a target a few cells to the hero's left lies off the canvas, where no click
	# reaches it, and a wand cast from the Bag has no hotbar slot to quick-cast with. The wheel aims at it; a left click
	# on the map before the pointer moved 4 px confirms the wheel's aim, and the hint chip says so meanwhile.
	_stage.open_arena(30, 15, Vector2i(15, 7))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(9, 7))
	var hero := _stage.hero()
	var wand := DB.get_def(&"item.wandfireball") as ItemDef
	assert_not_null(wand)
	hero.inventory.add(wand, 1)
	var stack := _stage.fx.bag_stack(wand.id)
	assert_not_null(stack)
	# Milestone 22 step 5 (DECISIONS LV21): the wand casts Fireball, circle 2: its user needs Intellect 15.
	hero.stats.stat(DB.config.stat_intellect).base_value = 15.0
	hero.stats.mana.current = hero.stats.mana.maximum()
	_stage.ctx.windows.toggle_character(WindowManager.TAB_BAG, false)
	await wait_seconds(0.6)
	var canvas := Rect2(Vector2.ZERO, Vector2(PlayStage.CANVAS))
	assert_false(canvas.intersects(_stage.ctx.world.cell_canvas_rect(goblin.cell)), "the goblin is off the canvas")
	var spot := _stage.ctx.world.cell_canvas_rect(hero.cell + Vector2i(2, 2)).get_center()
	_pointer_to(spot)
	await wait_frames(1)
	_stage.ctx.input.request_item(stack.uid)
	var t := _targeting()
	assert_true(t.is_active(), "the wand opened targeting")
	if not t.is_active():
		return
	# Wave 5 (7.2 rule 3): the initial blast aim already stands on the lone goblin; one notch of the wheel re-aims at
	# it (the only valid target) and arms the click.
	assert_eq(t.preview().aim, goblin.cell, "the initial blast aim is on the lone goblin")
	assert_false(t.is_wheel_armed(), "only the wheel arms the click")
	_click(spot, MOUSE_BUTTON_WHEEL_DOWN)
	await wait_frames(1)
	assert_eq(t.preview().aim, goblin.cell, "the wheel aims at the goblin")
	assert_false(t.is_mouse_aiming(), "the resting pointer does not take the aim")
	assert_eq(Overlay.hint_chip().hint_text(), Targeting.hint_text(t.preview()), "the chip shows what a click does")
	assert_true(Overlay.hint_chip().hint_text().begins_with("CAST") or Overlay.hint_chip().hint_text() == "KILL")
	var rounds := _stage.round_index()
	var hp := goblin.stats.hp.current
	_click(spot, MOUSE_BUTTON_LEFT)
	await wait_frames(1)
	assert_false(t.is_active(), "the click confirmed")
	assert_eq(_stage.round_index(), rounds + 1, "one cast")
	assert_true(goblin.stats.hp.current < hp or not goblin.is_alive(), "at the wheel's aim, not at the pointer's cell")
	_stage.finish_replay()
	await wait_frames(2)
	# Once the pointer moves 4 px over the map it takes the aim again (7.2), and a click aims where it points.
	hero.stats.mana.current = hero.stats.mana.maximum()
	_stage.ctx.input.request_item(stack.uid)
	assert_true(t.is_active())
	if not t.is_active():
		return
	_click(spot, MOUSE_BUTTON_WHEEL_DOWN)
	await wait_frames(1)
	assert_true(goblin.is_alive() == false or t.preview().aim == goblin.cell)
	_pointer_to(spot + Vector2(10, 0))
	await wait_frames(1)
	assert_true(t.is_mouse_aiming(), "the moved pointer took the aim")
	assert_eq(t.preview().aim, _stage.ctx.world.mouse_cell(), "the aim follows the pointer")
	_click(spot + Vector2(10, 0), MOUSE_BUTTON_RIGHT)
	assert_false(t.is_active(), "a right click cancels")


func test_a_confirmed_cast_draws_and_submits_one_plan() -> void:
	_stage.open_arena(13, 9, Vector2i(2, 4))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(5, 4))
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	var shown := _stage.ctx.world.overlays().shown()
	assert_true(int(shown["range_in"]) > 0, "the range tint")
	assert_eq(int(shown["area"]), 9, "the 3×3 blast")
	assert_true(int(shown["labels"]) >= 1, "the predicted damage label")
	assert_true(int(shown["lof"]) > 0, "the line of fire")
	var p := _targeting().preview()
	assert_true(p.title_line().begins_with("Fireball · 5 MP ("), p.title_line())
	assert_eq(p.range_line(), "Range 6 · 3×3 blast · needs sight")
	var hit := p.hit_for(goblin.id)
	assert_false(hit.is_empty())
	assert_true(float(hit["damage_min"]) > 0.0)
	var rounds := _stage.round_index()
	var hp := goblin.stats.hp.current
	_stage.tap(KEY_ENTER)
	assert_false(_targeting().is_active())
	assert_eq(_stage.round_index(), rounds + 1, "one cast")
	assert_true(goblin.stats.hp.current < hp or not goblin.is_alive())
	assert_eq(int(_stage.ctx.world.overlays().shown()["range_in"]), 0, "the overlays cleared at once")


# A two-step test skill (README quirk N9: no shipped skill has two steps): "Swap", an ENTITY step of range 4 on a
# living creature, then a second ENTITY step with its own prompt, and SwapPositionsEffect.
func _swap_skill() -> SkillDef:
	var swap := SkillDef.new()
	swap.id = &"skill.test.swap"
	swap.display_name = "Swap"
	var profile := TargetingProfile.new()
	profile.mode = Enums.TargetMode.ENTITY
	profile.max_range = 4
	profile.predicate = LivingPredicate.new()
	swap.targeting = profile
	swap.aoe = SingleCellAoe.new()
	var effects: Array[SkillEffect] = [SwapPositionsEffect.new()]
	swap.effects = effects
	var second := TargetStep.new()
	second.mode = Enums.TargetMode.ENTITY
	second.max_range = 4
	second.aoe = SingleCellAoe.new()
	second.predicate = LivingPredicate.new()
	second.prompt = "the second creature"
	swap.extra_steps.append(second)
	return swap


# Taps Tab until the aim names [param entity_id] (at most 4 times).
func _tab_to(entity_id: int) -> void:
	for _i in 4:
		if _targeting().preview().aimed_id == entity_id:
			return
		_stage.tap(KEY_TAB)


func test_a_two_step_skill_walks_its_steps_and_steps_back() -> void:
	# Wave 5 (7.8, port_spec ui_play 2.3-2.4 and 8.2 test 5): "Step i/N: " and each step's prompt on the cast panel's
	# line 2, numbered markers on the confirmed steps, Backspace back to the previous step with its selection as the aim
	# (and "BACKSPACE BACK" on line 4 from step 2), and one CastPlan holding every step's selection: by keys, then by
	# mouse clicks. The second step never opens on the creature the first one chose (7.2: a valid initial aim).
	_stage.open_arena(12, 9, Vector2i(2, 4))
	var a := _stage.spawn(&"enemy.oklob", Vector2i(4, 4))
	var b := _stage.spawn(&"enemy.oklob", Vector2i(4, 6))
	var hero := _stage.hero()
	var swap := _swap_skill()
	hero.skills.add_available(swap)
	var submitted: Array[Action] = []
	_stage.ctx.input.action_submitted.connect(func(action: Action, _result: SubmitResult) -> void:
		submitted.append(action))
	var t := _targeting()
	var panel := _stage.ctx.hud.sidebar().cast_panel()
	var overlays := _stage.ctx.world.overlays()
	_stage.ctx.input.request_skill(swap)
	assert_true(t.is_active(), "Swap opened targeting")
	if not t.is_active():
		return
	var p := t.preview()
	assert_eq(p.step_index, 0)
	assert_eq(p.step_count, 2)
	assert_eq(p.range_line(), "Step 1/2: Swap")
	assert_eq(panel.lines()[1], "Step 1/2: Swap", "the cast panel's line 2")
	assert_false(panel.lines()[3].contains("BACK"), "no step to go back to")
	_tab_to(a.id)
	assert_eq(t.preview().aimed_id, a.id, "the keys aim at the first creature")
	var rounds := _stage.round_index()
	_stage.tap(KEY_ENTER)
	assert_true(t.is_active(), "Enter on step 1 goes on to step 2")
	assert_eq(_stage.round_index(), rounds, "no round yet")
	p = t.preview()
	assert_eq(p.step_index, 1)
	assert_eq(p.range_line(), "Step 2/2: the second creature")
	assert_eq(panel.lines()[1], "Step 2/2: the second creature")
	assert_true(panel.lines()[3].contains("BACKSPACE BACK"), panel.lines()[3])
	assert_eq(int(overlays.shown()["markers"]), 1, "the confirmed step's numbered marker")
	assert_eq(p.selections.size(), 1)
	assert_eq(p.aimed_id, b.id, "step 2 opens on the other creature, not on the first one's")
	assert_true(p.valid, "a valid initial aim (7.2): %s" % p.reason)
	_stage.tap(KEY_BACKSPACE)
	p = t.preview()
	assert_eq(p.step_index, 0, "Backspace: back to step 1")
	assert_eq(p.aim, a.cell, "its selection is the aim again")
	assert_eq(p.aimed_id, a.id)
	assert_eq(int(overlays.shown()["markers"]), 0, "no marker left")
	assert_eq(panel.lines()[1], "Step 1/2: Swap")
	_stage.tap(KEY_ENTER)
	_tab_to(b.id)
	assert_eq(t.preview().aimed_id, b.id)
	_stage.tap(KEY_ENTER)
	assert_false(t.is_active(), "the last confirm casts")
	assert_eq(_stage.round_index(), rounds + 1, "one round")
	assert_eq(a.cell, Vector2i(4, 6), "the two creatures swapped")
	assert_eq(b.cell, Vector2i(4, 4))
	_assert_one_swap_plan(submitted, swap, a, b)
	_stage.finish_replay()
	await wait_seconds(0.3)
	if not is_instance_valid(_stage.scene):
		return
	# The mouse: a click on each creature in turn (each click aims and confirms its step).
	submitted.clear()
	rounds = _stage.round_index()
	_stage.ctx.input.request_skill(swap)
	assert_true(t.is_active())
	if not t.is_active():
		return
	for target: Entity in [a, b]:
		var spot := _stage.ctx.world.cell_canvas_rect(target.cell).get_center()
		_pointer_to(spot)
		await wait_frames(1)
		_click(spot, MOUSE_BUTTON_LEFT)
		await wait_frames(1)
		if target == a:
			assert_true(t.is_active(), "the first click confirms step 1")
			assert_eq(t.preview().step_index, 1)
			assert_eq(int(overlays.shown()["markers"]), 1)
	assert_false(t.is_active(), "the second click casts")
	assert_eq(_stage.round_index(), rounds + 1)
	assert_eq(a.cell, Vector2i(4, 4), "swapped back")
	assert_eq(b.cell, Vector2i(4, 6))
	_assert_one_swap_plan(submitted, swap, a, b)
	_pointer_to(Vector2(1, 1))


func _assert_one_swap_plan(submitted: Array[Action], swap: SkillDef, first: Entity, second: Entity) -> void:
	assert_eq(submitted.size(), 1, "one action")
	if submitted.size() != 1:
		return
	var action := submitted[0] as UseSkillAction
	assert_not_null(action, "a UseSkillAction")
	if action == null:
		return
	assert_eq(action.skill, swap)
	assert_eq(action.plan.selections.size(), 2, "one CastPlan with both steps' selections")
	if action.plan.selections.size() == 2:
		assert_eq(action.plan.selections[0].entity_ids, PackedInt32Array([first.id]))
		assert_eq(action.plan.selections[1].entity_ids, PackedInt32Array([second.id]))
