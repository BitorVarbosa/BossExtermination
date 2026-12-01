class_name RunQueries
extends RefCounted
## Pure questions the presentation asks the simulation (ARCHITECTURE §7.12, §16): what a bump or click does, travel
## paths, skill and item readiness, targeting previews, damage and heal predictions, tooltip facts, threat estimates,
## the equip preview and the loot left behind. Nothing here changes state or draws from an RNG, so the UI may call it
## at any time, even during the replay (DECISIONS G18, U2, U3, U5), and every rule comes from the module that owns it
## (MoveAction, InteractAction, CastValidator, TargetResolver, DamageService.preview, ItemUse, Equipment.preview), so a
## preview never disagrees with what the action does.
##
## What the player knows: a query never reveals what the player cannot see. Enemies count only on visible cells;
## props, piles, corpses and features also on explored cells once seen (they stay drawn as remembered, §7.11).
##
## BE phase B7a (GDD §18.4 "run/"): a hunt (WorldSession) uses what §18.4 keeps: the bumps ([method bump_action],
## [method bump_hint], with BE's POI bumps: [method poi_at], [method poi_bump]), travel ([method travel_path]),
## targeting and predictions, threats and the cell descriptions. BE phase B7b retired DD's encounter queries with DD's
## run; the stairs and loot-left queries ([method known_interactable], [method loot_left]) find nothing on the island.

## Proposed: [method bump_hint] for a bump that attacks a hostile.
const HINT_ATTACK := &"attack"
## Proposed: [method bump_hint] for a bump that opens a chest.
const HINT_INTERACT := &"interact"
## Proposed: [method bump_hint] for a step.
const HINT_MOVE := &"move"
## Proposed: [method bump_hint] when the bump would be refused (a wall, a corner, a neutral blocker, too far).
const HINT_BLOCKED := &"blocked"
## Proposed: threat kinds of [method threat_of] (UI_DESIGN 6.11): adjacent with a legal basic attack.
const THREAT_MELEE := &"melee"
## Proposed: a ready single-target attack reaches the hero.
const THREAT_RANGED := &"ranged"
## Proposed: a ready blast aimed at the hero covers it.
const THREAT_AREA := &"area"
## Proposed: it noticed the hero but must move first.
const THREAT_MOVE := &"move"
## Proposed: it noticed the hero and can neither move nor reach it (a sentry out of range).
const THREAT_NONE := &"none"
## Proposed: it has not noticed the hero (DECISIONS G26).
const THREAT_UNAWARE := &"unaware"
## Proposed: it noticed the hero but lost sight of it.
const THREAT_SEARCH := &"search"
## Proposed: a part of [method incoming_if_wait]: one of the hero's own damage-over-time conditions.
const THREAT_TICK := &"tick"
## Proposed: the "no aim" of the prediction helpers.
const NO_CELL := Vector2i(-1, -1)
## Proposed addition: [method rest_reason] when neither health nor mana regenerates (changed by DECISIONS AT11: the
## hero's Mana Regen and Health Regen are both 0; UI_DESIGN 6.12).
const REST_NO_REGEN_REASON := "Nothing regenerates."
## Proposed addition: [method rest_reason] at full mana (when only mana regenerates).
const REST_FULL_REASON := "Mana is already full."
## Addition (DECISIONS AT11): [method rest_reason] at full health when only health regenerates.
const REST_FULL_HEALTH_REASON := "Health is already full."
## Addition (AT11): [method rest_reason] at full health and mana when both regenerate.
const REST_FULL_BOTH_REASON := "Health and mana are already full."
## Gate D (GDD §4.6: "the line names the character's resource"): [constant REST_FULL_REASON] and
## [constant REST_FULL_BOTH_REASON] for a hunt's hero who spends Energy (the Warden).
const REST_FULL_ENERGY_REASON := "Energy is already full."
const REST_FULL_BOTH_ENERGY_REASON := "Health and Energy are already full."
## Proposed addition: [method rest_reason] with a hostile in view.
const REST_ENEMY_REASON := "You can't rest with an enemy in view."
## Proposed addition: the travel refusal when [method travel_path] finds no way (UI_DESIGN 6.12, core-owned wording).
const NO_PATH_REASON := "No known path."
## Proposed addition: the refusal of travelling to the stairs (the ">" key) before they were seen (UI_DESIGN 6.12;
## [method known_interactable] tells).
const STAIRS_UNKNOWN_REASON := "You haven't found the stairs down yet."

var _run: RunSession


## Proposed: creates the queries of [param run].
func _init(run: RunSession = null) -> void:
	_run = run


## Proposed addition: drops the run (the queries and the run reference each other; RunSession.dispose() calls it).
## A disposed RunQueries answers like one without a player.
func dispose() -> void:
	_run = null


## What moving or clicking toward the adjacent [param cell] does: a basic attack on a hostile combatant (an
## UseSkillAction naming it, so it is refused if it moved), an InteractAction on a chest, else a
## MoveAction (onto a free cell, a pile, the stairs or the exit door). A wall, a corner or a neutral blocker still
## gives the MoveAction: submitting it returns the reason the log shows ("There is a wall in the way.", "You can't
## squeeze between the walls.", "Something is in the way."; UI_DESIGN 6.12), and a diagonal attack across a wall
## corner is refused the same way ("You can't reach around the corner."). Null when [param cell] is not a neighbour of
## the living player or is off the floor.
##
## BE phase B7a (GDD §4.4): a hunt's POI prop on [param cell] gives what its bump costs a turn for (the PoiAction that
## opens a trader's stall and starts the trade session), else null: a free dialog (a quest giver, a fountain, a clue
## site, the campfire, a trader whose session is open) or a landmark's refusal line, which [method poi_bump] tells.
func bump_action(cell: Vector2i) -> Action:
	var hero := _living_hero()
	var dfloor := _floor()
	if hero == null or dfloor == null or not dfloor.in_bounds(cell) or not Dir8.is_adjacent(hero.cell, cell):
		return null
	var foe := _hostile_at(dfloor, hero, cell)
	if foe != null and hero.skills != null and hero.skills.basic_attack() != null:
		var basic := hero.skills.basic_attack()
		return UseSkillAction.new(basic, CastPlan.at_entity(basic, foe))
	var prop := poi_at(cell)
	if prop != null:
		var how := poi_bump(cell)
		var act: Variant = how.get("action")
		return act as Action if act is Action and not bool(how.get("free", true)) else null
	var target := _bump_interactable_at(dfloor, cell)
	if target != null:
		return InteractAction.new(target.id)
	return MoveAction.new(cell)


## The cursor hint for [param cell]: [constant HINT_ATTACK], [constant HINT_INTERACT] or [constant HINT_MOVE] for the kind of [method bump_action] when it would be accepted now, else
## [constant HINT_BLOCKED] (refused, or no bump there).
## BE phase B7a: a hunt's POI prop gives [constant HINT_INTERACT] when its bump opens a window (free or a turn), else
## [constant HINT_BLOCKED] (a landmark's line).
func bump_hint(cell: Vector2i) -> StringName:
	var hero := _living_hero()
	if hero != null and _floor() != null and Dir8.is_adjacent(hero.cell, cell) and poi_at(cell) != null \
			and _hostile_at(_floor(), hero, cell) == null:
		var how := poi_bump(cell)
		return HINT_INTERACT if StringName(how.get("window", &"")) != &"" else HINT_BLOCKED
	var action := bump_action(cell)
	if action == null or not action.validate(_run, _run.player).is_empty():
		return HINT_BLOCKED
	if action is UseSkillAction:
		return HINT_ATTACK
	if action is InteractAction:
		return HINT_INTERACT
	return HINT_MOVE


## The click-to-travel path from the player to [param to] through explored cells, avoiding visible enemies (start
## excluded; empty when unreachable, DECISIONS U2). Pathfinder rules (8-way, no corner cutting, G13); a cell is
## avoided when it is unexplored or holds a blocker the player knows of: any blocker on a visible cell, and a seen
## prop that never moves (a chest, a pillar) on an explored one. [param to] itself must be explored walkable terrain;
## when it holds a blocker (an enemy, a chest), the path still ends on it, so the caller walks to the step before and
## then bumps (UI_DESIGN 6.9).
func travel_path(to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var hero := _living_hero()
	var dfloor := _floor()
	if hero == null or dfloor == null or not dfloor.in_bounds(to) or to == hero.cell:
		return path
	if not dfloor.is_explored(to) or not dfloor.is_walkable(to):
		return path
	var blocked := func(c: Vector2i) -> bool: return _travel_blocked(dfloor, hero, c)
	if not Pathfinder.find_path(dfloor, hero.cell, to, blocked, true, path):
		path.clear()
	return path


## "" when the player may start casting [param skill] now (CastValidator.check_ready), else the reason.
func skill_ready(skill: SkillDef) -> String:
	if _run == null or _run.player == null:
		return TurnSystem.UNABLE_REASON
	return CastValidator.check_ready(_run, _run.player, skill)


## What using the bag stack whose uid is [param stack_uid] would do (ItemUse.classify; "That item is gone." for an
## unknown uid).
func item_check(stack_uid: int) -> Dictionary:
	var hero: Entity = _run.player if _run != null else null
	var stack: ItemStack = null
	if hero != null and hero.inventory != null:
		stack = hero.inventory.stack_at(hero.inventory.find_uid(stack_uid))
	return ItemUse.classify(_run, hero, stack)


## The range, aimable cells and valid targets of step [param step_index] of [param skill] for the player
## (UI_DESIGN 7.3, 7.4), never revealing what the player has not seen:
## - [member TargetingInfo.range_cells]: every explored walkable cell within the step's Chebyshev range, row-major (the
##   player's own cell for a SELF step): what the range overlay draws at all ("unexplored cells and walls get
##   nothing");
## - [member TargetingInfo.visible_cells]: those the player may aim the step at now: in the field of view and passing
##   CastValidator.check_aim (range, line of sight for a line-of-sight step, walkable, the melee corner rule), so the
##   range tint never shows a cell the validator refuses for the cell itself; the others are drawn "out of range";
## - [member TargetingInfo.valid_target_ids]: the entities on visible cells of the field of view that the step accepts
##   (TargetResolver.accepts) and whose cell is a valid aim with them as the picked target (CastValidator.check_step),
##   in registration order.
## [param _from_item] changes nothing here: an item cast differs only in its cost and cooldown, which targeting never
## checks.
func targeting(skill: SkillDef, step_index: int, _from_item: bool) -> TargetingInfo:
	var info := TargetingInfo.new()
	var hero := _living_hero()
	var dfloor := _floor()
	var target_step := TargetResolver.step_of(skill, step_index)
	if hero == null or dfloor == null or target_step == null:
		return info
	if target_step.mode == Enums.TargetMode.SELF:
		info.range_cells.append(hero.cell)
		info.visible_cells.append(hero.cell)
		return info
	var reach := maxi(target_step.max_range, 0)
	# Addition (DECISIONS CU58): an area aimed at an entity (a line, a cone, an entity-aimed blast) takes an empty cell
	# only where its area holds more than that one cell, and a cell step with a predicate (a corpse) only the cells the
	# predicate accepts, as CastValidator.check_step judges them; the bracketed targets show the rest.
	var entity_area := target_step.mode == Enums.TargetMode.ENTITY and target_step.aoe != null \
			and (not target_step.aoe.shape_line().is_empty()
				or TargetResolver.cells(skill, step_index, hero.cell, dfloor, hero.cell).size() > 1)
	var cell_predicate: TargetPredicate = target_step.predicate if target_step.mode != Enums.TargetMode.ENTITY \
			else null
	for y in range(hero.cell.y - reach, hero.cell.y + reach + 1):
		for x in range(hero.cell.x - reach, hero.cell.x + reach + 1):
			var c := Vector2i(x, y)
			if not dfloor.in_bounds(c) or not dfloor.is_explored(c) or not dfloor.is_walkable(c):
				continue
			info.range_cells.append(c)
			if not dfloor.is_visible(c) or not CastValidator.check_aim(_run, hero, skill, step_index, c).is_empty():
				continue
			if entity_area and TargetResolver.cells(skill, step_index, c, dfloor, hero.cell).size() <= 1:
				continue
			if cell_predicate != null and not cell_predicate.accepts_cell(c, hero, _run):
				continue
			info.visible_cells.append(c)
	for e: Entity in _run.registry.live():
		if e == hero or not dfloor.occupancy.has(e) or not dfloor.is_visible(e.cell) or e.lurking:
			continue
		if Dir8.chebyshev(hero.cell, e.cell) > reach:
			continue
		if not TargetResolver.accepts(_run, hero, skill, step_index, e):
			continue
		var selection := TargetSelection.make(e.cell, PackedInt32Array([e.id]))
		if CastValidator.check_step(_run, hero, skill, step_index, selection).is_empty():
			info.valid_target_ids.append(e.id)
	return info


## The cells step [param step_index] of [param skill] would affect aimed at [param aim] (TargetResolver.cells; a SELF
## step is centred on the player whatever the aim).
func aoe_cells(skill: SkillDef, step_index: int, aim: Vector2i) -> Array[Vector2i]:
	var at := aim
	var target_step := TargetResolver.step_of(skill, step_index)
	var hero: Entity = _run.player if _run != null else null
	if target_step != null and target_step.mode == Enums.TargetMode.SELF and hero != null:
		at = hero.cell
	return TargetResolver.cells(skill, step_index, at, _floor(), hero.cell if hero != null else TargetResolver.NO_CASTER)


## "" when the player may cast [param plan] now (CastValidator.validate), else the reason.
func validate_plan(plan: CastPlan, from_item: bool) -> String:
	if _run == null or _run.player == null:
		return TurnSystem.UNABLE_REASON
	return CastValidator.validate(_run, _run.player, plan, from_item)


## The (min, max) damage the player's [param skill] would deal to entity [param target_id] (DamageService.preview:
## after its resistance and Guard; max includes a crit). Zero for an unknown target.
func predict(skill: SkillDef, target_id: int) -> Vector2:
	var hero: Entity = _run.player if _run != null else null
	var target := _entity(target_id)
	if hero == null or target == null or _run.damage == null:
		return Vector2.ZERO
	return _run.damage.preview(hero, skill, target)


## Proposed (ARCHITECTURE §16): the HP the player's [param skill] would actually restore to entity [param target_id]
## now (DECISIONS G12: never more than it lacks), rounded half to even. Each HealEffect counts when it reaches the
## target: a caster heal (heal_caster, or a SELF step) only the player, a target heal the entities its step accepts.
## 0 for no heal, a full target or an unknown one.
func predict_heal(skill: SkillDef, target_id: int) -> int:
	var hero: Entity = _run.player if _run != null else null
	var target := _entity(target_id)
	if hero == null or target == null or skill == null or not target.is_combatant():
		return 0
	var first := TargetResolver.step_of(skill, 0)
	var self_step := first != null and first.mode == Enums.TargetMode.SELF
	var missing := HealEffect.missing_hp(target)
	var total := 0.0
	for effect: SkillEffect in skill.effects:
		var heal := effect as HealEffect
		if heal == null or not heal.restores():
			continue
		var on_caster := heal.heal_caster or self_step
		var reaches := target == hero if on_caster else TargetResolver.accepts(_run, hero, skill, 0, target)
		if not reaches:
			continue
		var gain := minf(heal.amount_for(target), missing)
		total += gain
		missing -= gain
	return Num.round_to_int(total)


## The topmost entity of [param cell] the player perceives, or null: a living combatant, then a living blocker or
## interactable (a chest, a pillar), then an item pile, then the stairs or the exit door, then a
## corpse, then anything else; within a rank the latest arrival. On a visible cell everything counts; on an explored
## one only what the player has seen and remembers (everything but living movers and living combatants, G15).
func entity_at(cell: Vector2i) -> Entity:
	var shown := perceived_at(cell)
	return shown[0] if not shown.is_empty() else null


## Proposed addition: every entity of [param cell] the player perceives, in [method entity_at]'s order. A lurker
## waiting unseen (Entity.lurking, DECISIONS CU9) never counts.
func perceived_at(cell: Vector2i) -> Array[Entity]:
	var shown: Array[Entity] = []
	var dfloor := _floor()
	if dfloor == null or not dfloor.in_bounds(cell) or not dfloor.is_explored(cell):
		return shown
	var now := dfloor.is_visible(cell)
	var here := dfloor.occupancy.at(cell)
	for i in range(here.size() - 1, -1, -1):
		var e := here[i]
		if e.life == Enums.LifeState.REMOVED or e.lurking:
			continue
		if now or (e.seen and not _hidden_out_of_view(e)):
			shown.append(e)
	var rank: Dictionary[Entity, int] = {}
	var arrival: Dictionary[Entity, int] = {}
	for i in shown.size():
		rank[shown[i]] = _display_rank(shown[i])
		arrival[shown[i]] = i
	# Lower rank first, then the latest arrival (shown lists the latest first).
	shown.sort_custom(func(a: Entity, b: Entity) -> bool:
		if rank[a] != rank[b]:
			return rank[a] < rank[b]
		return arrival[a] < arrival[b]
	)
	return shown


## Tooltip facts about [param cell] (terrain, biome, entities, pile), for the world tooltip. Always
## [code]cell[/code], [code]in_bounds[/code], [code]explored[/code] and [code]visible[/code]; for an explored cell
## also [code]walkable[/code] (bool), [code]terrain[/code] (the TerrainDef's display name), [code]biome[/code]
## (BiomeDef or null), [code]biome_name[/code], [code]room[/code] (the room index, -1 outside rooms),
## [code]corridor[/code] (bool), [code]entities[/code] ([method perceived_at]), [code]top[/code] ([method entity_at]),
## [code]pile[/code] (the perceived pile's [code]{"def", "count"}[/code] entries), [code]feature[/code]
## ([code]&"stairs"[/code], [code]&"exit"[/code] or [code]&""[/code]) and [code]distance[/code] (Chebyshev cells from
## the player, -1 without one).
func describe_cell(cell: Vector2i) -> Dictionary:
	var info := {"cell": cell, "in_bounds": false, "explored": false, "visible": false}
	var dfloor := _floor()
	if dfloor == null or not dfloor.in_bounds(cell):
		return info
	info["in_bounds"] = true
	info["explored"] = dfloor.is_explored(cell)
	info["visible"] = dfloor.is_visible(cell)
	if not dfloor.is_explored(cell):
		return info
	var walkable := dfloor.is_walkable(cell)
	info["walkable"] = walkable
	info["terrain"] = _terrain_name(walkable)
	var biome := dfloor.biome_at(cell)
	info["biome"] = biome
	info["biome_name"] = biome.display_name if biome != null else ""
	info["room"] = dfloor.room_at(cell)
	info["corridor"] = dfloor.is_corridor(cell)
	var shown := perceived_at(cell)
	info["entities"] = shown
	info["top"] = shown[0] if not shown.is_empty() else null
	var pile_items: Array[Dictionary] = []
	var feature := &""
	for e: Entity in shown:
		if e.is_pile():
			pile_items.append_array(ItemPiles.stack_entries(e.pile))
		elif e.is_feature():
			feature = &"stairs" if e.interact == Enums.InteractKind.STAIRS_DOWN else &"exit"
	info["pile"] = pile_items
	info["feature"] = feature
	var hero: Entity = _run.player if _run != null else null
	info["distance"] = Dir8.chebyshev(hero.cell, cell) if hero != null else -1
	return info


## Proposed (ARCHITECTURE §16, UI_DESIGN 6.11): what the visible hostile [param entity_id] can do to the player's
## current cell on its next turn if it stays where it is: [code]{"kind": StringName, "damage": float, "skill":
## SkillDef}[/code]. Kinds: [constant THREAT_UNAWARE] (not noticed, G26); for a noticer,
## [constant THREAT_MELEE]
## (adjacent with a legal basic attack, G13), [constant THREAT_RANGED] (a ready single-target attack validates on the
## player) and [constant THREAT_AREA] (a ready blast aimed at the player validates), the highest damage winning (ties:
## melee, then skill order); otherwise [constant THREAT_SEARCH] (it does not perceive the player now: the brain's own
## rule, EnemyBrain.refresh then [member EnemyBrain.perceived]), [constant THREAT_NONE] (it cannot move: a sentry) or
## [constant THREAT_MOVE]. A noticer whose behaviour never takes a turn (EnemyBrain.wants_turn) is
## [constant THREAT_NONE]. Damage is DamageService.preview's non-crit value on the player (resistances and Guard
## included); 0 for the other kinds. An empty Dictionary when the id is not a living hostile on a visible cell. The
## brain is only refreshed (its memory and the recorder stay untouched, M9's rule), never asked to decide.
func threat_of(entity_id: int) -> Dictionary:
	var hero := _living_hero()
	var foe := _entity(entity_id)
	if hero == null or foe == null or not _is_visible_hostile(foe, hero):
		return {}
	return _threat(foe, hero)


## Proposed (ARCHITECTURE §16, UI_DESIGN 6.11): the damage the player would take on its cell if it waited a round:
## [code]{"total": float, "parts": Array[Dictionary]}[/code], one part per visible hostile with a melee, ranged or area
## threat ([code]{"id", "kind", "damage", "skill"}[/code], [method threat_of]) and one per damage-over-time condition
## of the player's own start-of-turn tick ([code]{"id", "kind": THREAT_TICK, "damage", "condition"}[/code]; its
## amount after the player's resistance and Guard). Estimates, not a forecast: no enemy moves.
func incoming_if_wait() -> Dictionary:
	var parts: Array[Dictionary] = []
	var total := 0.0
	var hero := _living_hero()
	if hero == null or _floor() == null:
		return {"total": total, "parts": parts}
	for foe: Entity in _visible_hostiles(hero):
		var threat := _threat(foe, hero)
		var kind: StringName = threat["kind"]
		var amount: float = threat["damage"]
		if amount > 0.0 and (kind == THREAT_MELEE or kind == THREAT_RANGED or kind == THREAT_AREA):
			parts.append({"id": foe.id, "kind": kind, "damage": amount, "skill": threat["skill"]})
			total += amount
	if hero.conditions != null and hero.stats != null:
		var guard := DamageService.guard_reduction(hero)
		for inst: ConditionInstance in hero.conditions.instances():
			if inst.def == null:
				continue
			for effect: ConditionEffect in inst.def.effects:
				var tick := effect as TickDamageConditionEffect
				if tick == null:
					continue
				var amount := tick.amount_for(inst.stacks, hero.stats.hp.maximum())
				amount = maxf(0.0, amount - guard) * (1.0 - hero.stats.resistance(tick.element))
				if amount > 0.0:
					parts.append({"id": hero.id, "kind": THREAT_TICK, "damage": amount, "condition": inst.def})
					total += amount
	return {"total": total, "parts": parts}


## Optional (UI_DESIGN 6.11): the walkable cells the visible hostiles that noticed the player (and take turns) could
## hit on their next turn, each with the damage they could deal to the player standing there ([code]Dictionary[Vector2i,
## float][/code]; several enemies add up, one enemy counts its best attack per cell): melee threatens the neighbour
## cells its basic attack reaches without cutting a corner (G13); a ready ranged or area skill threatens every cell of
## the areas it can aim at (range and line of sight from where it stands). Feeds the danger map and travel tints.
func threat_cells() -> Dictionary:
	var cells: Dictionary[Vector2i, float] = {}
	var hero := _living_hero()
	if hero == null or _floor() == null or _run.damage == null:
		return cells
	for foe: Entity in _visible_hostiles(hero):
		var mine := threat_cells_of(foe.id)
		for c: Vector2i in mine:
			cells[c] = cells.get(c, 0.0) + float(mine[c])
	return cells


## Addition (UI_DESIGN 3.7 "threat zone", 6.11): the part of [method threat_cells] one enemy adds: the walkable cells
## the visible hostile [param entity_id] could hit on its next turn, each with its best damage on the player standing
## there ([code]Dictionary[Vector2i, float][/code], the same rules). Empty when it is not a living hostile on a visible
## cell, has not noticed the player or takes no turns. The brain is only refreshed, never asked to decide.
func threat_cells_of(entity_id: int) -> Dictionary:
	var mine: Dictionary[Vector2i, float] = {}
	var hero := _living_hero()
	var dfloor := _floor()
	var foe := _entity(entity_id)
	if hero == null or dfloor == null or _run.damage == null or foe == null or foe == hero \
			or not _is_visible_hostile(foe, hero):
		return mine
	if foe.brain == null or foe.skills == null or not foe.brain.wants_turn():
		return mine
	foe.brain.refresh()
	if not foe.brain.noticed:
		return mine
	var basic := foe.skills.basic_attack()
	if basic != null and CastValidator.check_ready(_run, foe, basic).is_empty():
		var melee := _run.damage.preview(foe, basic, hero).x
		for d: Vector2i in Dir8.ALL8:
			var c := foe.cell + d
			if dfloor.is_walkable(c) and dfloor.corner_ok(foe.cell, c):
				_keep_max(mine, c, melee)
	for skill: SkillDef in foe.skills.available():
		if not _is_ranged_attack(skill) or not CastValidator.check_ready(_run, foe, skill).is_empty():
			continue
		var first := TargetResolver.step_of(skill, 0)
		var amount := _run.damage.preview(foe, skill, hero).x
		var reach := maxi(first.max_range, 0)
		for y in range(foe.cell.y - reach, foe.cell.y + reach + 1):
			for x in range(foe.cell.x - reach, foe.cell.x + reach + 1):
				var aim := Vector2i(x, y)
				if not dfloor.in_bounds(aim):
					continue
				if first.requires_los and not LineOfSight.visible(dfloor, foe.cell, aim):
					continue
				if reach <= 1 and Dir8.is_adjacent(foe.cell, aim) and not dfloor.corner_ok(foe.cell, aim):
					continue
				for c: Vector2i in TargetResolver.cells(skill, 0, aim, dfloor, foe.cell):
					if dfloor.is_walkable(c):
						_keep_max(mine, c, amount)
	return mine


## Proposed (ARCHITECTURE §16, UI_DESIGN 5.6.1 "IF EQUIPPED"): what equipping the bag stack [param stack_uid] in
## [param slot] (-1 = its default slot) would change, from Equipment.preview, one row per change:
## [code]{"label": String, "before": String, "after": String, "kind": StringName, "delta": float}[/code] plus:
## - kind [code]&"stat"[/code]: a stat whose value changes ("Attack", "4", "8"); also [code]"stat"[/code] (StatDef),
##   [code]"before_value"[/code], [code]"after_value"[/code] and [code]"heal"[/code], the change of the current HP or
##   mana when the stat is a pool's maximum (DECISIONS G10: +12 max HP heals 12, a lower maximum clamps), else 0;
## - kinds [code]&"skill_gained"[/code] / [code]&"skill_lost"[/code] ("Fireball", "", "gained" / "lost") with
##   [code]"skill"[/code], and [code]&"passive_gained"[/code] / [code]&"passive_lost"[/code] with
##   [code]"passive"[/code] (delta +1 / -1);
## - kind [code]&"basic"[/code]: the basic attack changes ("Basic attack", "Sword Strike", "Stab"; delta 0), which is
##   why basic skills never appear as gained or lost.
## Empty when the stack is not in the bag, cannot be equipped there, or changes nothing.
func equip_preview(stack_uid: int, slot: int = -1) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var hero: Entity = _run.player if _run != null else null
	if hero == null or hero.inventory == null or hero.equipment == null:
		return rows
	var stack := hero.inventory.stack_at(hero.inventory.find_uid(stack_uid))
	if stack == null or stack.def == null or stack.def.equippable() == null:
		return rows
	var preview := hero.equipment.preview(stack.def, slot)
	if preview.is_empty():
		return rows
	var stat_rows: Array = preview.get("stats", [])
	for value: Variant in stat_rows:
		var entry: Dictionary = value
		var stat_def: StatDef = entry["stat"]
		var before: float = entry["before"]
		var after: float = entry["after"]
		# UI_DESIGN 29.3: percents and regeneration in their own units (EquippableFacet.stat_value_text).
		rows.append({"label": CombatText.def_name(stat_def), "before": EquippableFacet.stat_value_text(stat_def, before),
			"after": EquippableFacet.stat_value_text(stat_def, after),
			"kind": &"stat", "delta": after - before, "stat": stat_def, "before_value": before, "after_value": after,
			"heal": _pool_change(hero, stat_def, before, after)})
	var skills_gained: Array = preview.get("skills_gained", [])
	var skills_lost: Array = preview.get("skills_lost", [])
	var passives_gained: Array = preview.get("passives_gained", [])
	var passives_lost: Array = preview.get("passives_lost", [])
	_append_named(rows, skills_gained, &"skill_gained", "gained", 1.0)
	_append_named(rows, skills_lost, &"skill_lost", "lost", -1.0)
	_append_named(rows, passives_gained, &"passive_gained", "gained", 1.0)
	_append_named(rows, passives_lost, &"passive_lost", "lost", -1.0)
	var basic_before: SkillDef = preview.get("basic_before")
	var basic_after: SkillDef = preview.get("basic_after")
	var fallback: SkillDef = hero.skills.default_basic if hero.skills != null else null
	var shown_before: SkillDef = basic_before if basic_before != null else fallback
	var shown_after: SkillDef = basic_after if basic_after != null else fallback
	if shown_before != shown_after:
		rows.append({"label": "Basic attack", "before": CombatText.def_name(shown_before),
			"after": CombatText.def_name(shown_after), "kind": &"basic", "delta": 0.0})
	return rows


## Proposed (ARCHITECTURE §16, UI_DESIGN 4.18): the loot the player has seen on the current floor and would leave by
## going down: [code]{"piles": int, "chests": int, "items": int}[/code], the living item piles and unopened chests
## (the hoard included) whose Entity.seen is set, and the number of items in those piles. Never
## counts what the player has not seen.
func loot_left() -> Dictionary:
	var piles := 0
	var chests := 0
	var items := 0
	var dfloor := _floor()
	if dfloor != null:
		for e: Entity in dfloor.occupancy.entities():
			if not e.seen or not e.is_alive():
				continue
			if e.is_pile():
				piles += 1
				for stack: ItemStack in e.pile:
					if stack != null:
						items += stack.count
			elif e.interact == Enums.InteractKind.CHEST:
				chests += 1
	return {"piles": piles, "chests": chests, "items": items}


## Proposed addition (UI_DESIGN 6.9, 6.12): "" when the player may start resting now (one WaitAction per round while
## [method rest_wanted]), else the core-owned refusal, in this order: the gate's reason when no turn can be taken
## (TurnSystem.gate_reason), [constant REST_NO_REGEN_REASON] (changed by DECISIONS AT11: neither the hero's Mana Regen
## nor its HP regenerates here), the full refusal of what regenerates ([constant REST_FULL_REASON],
## [constant REST_FULL_HEALTH_REASON] or [constant REST_FULL_BOTH_REASON]), [constant REST_ENEMY_REASON] (a living
## hostile on a visible cell).
## BE gate D (GDD §4.6 "Rest rules"): HP regenerates here with Health Regen, while Nourished heals, or beside the
## Hunter's Camp campfire ([method hp_regenerates]), so a hero beside the campfire below its Max HP is never refused
## for a full pool; unprovoked non-hostiles and a sleeping boss in view do not refuse a rest ([method rest_threats]);
## a hero who spends Energy hears "Energy" ([constant REST_FULL_ENERGY_REASON]).
func rest_reason() -> String:
	if _run == null or _run.turns == null:
		return TurnSystem.UNABLE_REASON
	var gate := _run.turns.gate_reason()
	if not gate.is_empty():
		return gate
	var hero := _living_hero()
	if hero == null or hero.stats == null or hero.stats.mana == null:
		return TurnSystem.UNABLE_REASON
	var mana_regen := _regen_of(hero, false) > 0.0
	var hp_regen := hp_regenerates()
	if not mana_regen and not hp_regen:
		return REST_NO_REGEN_REASON
	if not rest_wanted():
		var session := _run as WorldSession
		var energy := session != null and session.character != null \
				and session.character.resource == Enums.HeroResource.ENERGY
		if mana_regen and hp_regen:
			return REST_FULL_BOTH_ENERGY_REASON if energy else REST_FULL_BOTH_REASON
		if mana_regen:
			return REST_FULL_ENERGY_REASON if energy else REST_FULL_REASON
		return REST_FULL_HEALTH_REASON
	if not rest_threats().is_empty():
		return REST_ENEMY_REASON
	return ""


## Addition (DECISIONS AT11; ARCHITECTURE §36.4): true while resting goes on: the living hero's health is below its
## maximum and its HP regenerates here ([method hp_regenerates]), or its mana is below its maximum and Mana Regen is
## above 0. (BE phase A3 removed DECISIONS UL6's rest for the party's healing.)
func rest_wanted() -> bool:
	var hero := _living_hero()
	if hero == null or hero.stats == null:
		return false
	var hp := hero.stats.hp
	var mana := hero.stats.mana
	if hp != null and hp.current < hp.maximum() and hp_regenerates():
		return true
	if mana != null and mana.current < mana.maximum() and _regen_of(hero, false) > 0.0:
		return true
	return false


## BE gate D (GDD §4.6 "Rest rules"): true when the living hero's HP regenerates where it stands: Health Regen above 0,
## a Nourished heal left (a condition holding a heal pool), or a hunt's campfire within its rest radius
## (Pois.rest_heal_fraction above 0 on the hero's cell; WorldSession.rest_heal_rate heals the resting waits there).
func hp_regenerates() -> bool:
	var hero := _living_hero()
	if hero == null:
		return false
	if _regen_of(hero, true) > 0.0:
		return true
	if hero.conditions != null and not hero.conditions.is_empty():
		for inst: ConditionInstance in hero.conditions.instances():
			if inst != null and inst.pool > 0.0 and inst.stacks > 0:
				return true
	var session := _run as WorldSession
	return session != null and session.hunt != null and session.hunt.pois != null \
			and session.hunt.pois.rest_heal_fraction(hero.cell) > 0.0


## BE gate D (GDD §4.6 "Refusals"): the visible hostiles that refuse a rest: every one of [method visible_hostiles]
## but an unprovoked Passive, Timid or Skittish creature and a boss that has not woken (BossSpawn.is_awake).
func rest_threats() -> Array[Entity]:
	var out: Array[Entity] = []
	var hero := _living_hero()
	if hero == null:
		return out
	var session := _run as WorldSession
	for e: Entity in _visible_hostiles(hero):
		if e.disposition != Enums.Disposition.HOSTILE and not e.provoked:
			continue
		if session != null and session.boss_spawn != null and e == session.boss_spawn.boss() \
				and not session.boss_spawn.is_awake():
			continue
		out.append(e)
	return out


# AT11: [param e]'s Health Regen ([param health]) or Mana Regen, per 10 turns (0 without the stat).
static func _regen_of(e: Entity, health: bool) -> float:
	if e == null or e.stats == null or e.stats.game == null:
		return 0.0
	var def := e.stats.game.stat_hp_regen if health else e.stats.game.stat_mana_regen
	return e.stats.value(def) if def != null else 0.0


## Proposed addition (UI_DESIGN 6.9: ">" and "<" travel from afar; 4.12, 4.18): the first living entity of the current
## floor (registration order) whose interact kind is [param kind] and that the player has seen ([member Entity.seen]):
## the stairs, the exit door or a chest; null when none has been seen, so nothing unexplored leaks
## ([constant STAIRS_UNKNOWN_REASON]).
func known_interactable(kind: Enums.InteractKind) -> Entity:
	var dfloor := _floor()
	if dfloor == null or _run.registry == null:
		return null
	for e: Entity in _run.registry.live():
		if e.is_alive() and e.interact == kind and e.seen and dfloor.occupancy.has(e):
			return e
	return null


## BE phase B7a (GDD §4.4, §13.1): the living POI prop (Entity.poi_def) on [param cell] of a hunt's map, or null.
func poi_at(cell: Vector2i) -> Entity:
	var dfloor := _floor()
	if dfloor == null or not dfloor.in_bounds(cell):
		return null
	for e: Entity in dfloor.occupancy.at(cell):
		if e.is_alive() and e.poi_def != null:
			return e
	return null


## BE phase B7a (GDD §4.4): what a bump, [E] or a click on the POI prop on [param cell] does (PoiWorld.interact):
## [code]{window, free, action, reason, kind}[/code]; window &"trade", &"quest", &"fountain", &"clue", &"camp" or &""
## (a landmark refuses with its line in reason); free is true when opening costs no turn; action is the 1-turn
## PoiAction to submit otherwise. Empty without a hunt or a POI there. Pure.
func poi_bump(cell: Vector2i) -> Dictionary:
	var prop := poi_at(cell)
	var session := _run as WorldSession
	if prop == null or session == null or session.hunt == null:
		return {}
	return session.hunt.interact(session, prop)


# --- private -------------------------------------------------------------------------------------------------------

func _floor() -> WorldMap:
	return _run.current_floor if _run != null else null


func _living_hero() -> Entity:
	if _run == null or _run.player == null or not _run.player.is_alive():
		return null
	return _run.player


func _entity(entity_id: int) -> Entity:
	if _run == null or _run.registry == null:
		return null
	return _run.registry.get_entity(entity_id)


# The first living combatant on [param cell] hostile to [param hero] (G16: a bump attacks only hostiles).
static func _hostile_at(dfloor: WorldMap, hero: Entity, cell: Vector2i) -> Entity:
	for e: Entity in dfloor.occupancy.at(cell):
		if e.is_combatant() and hero.is_hostile_to(e):
			return e
	return null


# The first living chest on [param cell]: what a bump opens (the stairs and the exit door are stepped
# onto instead).
static func _bump_interactable_at(dfloor: WorldMap, cell: Vector2i) -> Entity:
	for e: Entity in dfloor.occupancy.at(cell):
		if e.is_alive() and e.interact == Enums.InteractKind.CHEST:
			return e
	return null


# The travel blocker rule of travel_path: unexplored, or a blocker the player knows about.
static func _travel_blocked(dfloor: WorldMap, hero: Entity, c: Vector2i) -> bool:
	if not dfloor.is_explored(c):
		return true
	var now := dfloor.is_visible(c)
	for e: Entity in dfloor.occupancy.at(c):
		if e == hero or not e.blocks_cell():
			continue
		if now or (e.seen and not e.can_move):
			return true
	return false


# True when [param e] is never shown on an explored cell out of view (DECISIONS G15: enemies outside the field of view
# are hidden): a living mover, and a living combatant even when it cannot walk (it may still act, die or be pushed),
# so only what the player remembers as it was stays drawn (props, piles, features, corpses; ARCHITECTURE §7.11).
static func _hidden_out_of_view(e: Entity) -> bool:
	return e.is_alive() and (e.can_move or e.is_combatant())


# The display rank of entity_at: combatant 0, blocker or interactable 1, pile 2, feature 3, corpse 4, other 5.
static func _display_rank(e: Entity) -> int:
	if e.is_combatant():
		return 0
	if e.is_alive() and (e.blocks_movement or e.interact == Enums.InteractKind.CHEST):
		return 1
	if e.is_pile():
		return 2
	if e.is_feature():
		return 3
	if e.is_corpse():
		return 4
	return 5


func _terrain_name(walkable: bool) -> String:
	var terrain: TerrainDef = null
	if _run != null and _run.config != null:
		terrain = _run.config.floor_terrain if walkable else _run.config.wall_terrain
	if terrain != null and not terrain.display_name.is_empty():
		return terrain.display_name
	return "Floor" if walkable else "Wall"


func _is_visible_hostile(e: Entity, hero: Entity) -> bool:
	var dfloor := _floor()
	return dfloor != null and e.is_combatant() and hero.is_hostile_to(e) and dfloor.occupancy.has(e) \
			and dfloor.is_visible(e.cell) and not e.lurking


## Proposed addition (GU21's phase-3 note): the living hostiles standing on cells the hero sees now; empty without a
## living hero.
func visible_hostiles() -> Array[Entity]:
	var hero := _living_hero()
	return _visible_hostiles(hero) if hero != null else [] as Array[Entity]


func _visible_hostiles(hero: Entity) -> Array[Entity]:
	var out: Array[Entity] = []
	if _run.registry == null:
		return out
	for e: Entity in _run.registry.live():
		if e != hero and _is_visible_hostile(e, hero):
			out.append(e)
	return out


# threat_of for a visible hostile [param foe] and the living [param hero]. The brain is refreshed first (M9: a pure
# re-read of the player, the floor and the perception; memory and recorder untouched), so "searching" follows the
# brain's own perception rule rather than a copy of it.
func _threat(foe: Entity, hero: Entity) -> Dictionary:
	var brain := foe.brain
	if brain == null:
		return {"kind": THREAT_NONE, "damage": 0.0, "skill": null}
	brain.refresh()
	if not brain.noticed:
		return {"kind": THREAT_UNAWARE, "damage": 0.0, "skill": null}
	if not brain.wants_turn():
		# A behaviour that never takes a turn (EnemyBehavior.acts_each_turn off): it will not act at all.
		return {"kind": THREAT_NONE, "damage": 0.0, "skill": null}
	var best_kind := &""
	var best_damage := -1.0
	var best_skill: SkillDef = null
	if foe.skills != null and _run.damage != null:
		var basic := foe.skills.basic_attack()
		if basic != null and Dir8.is_adjacent(foe.cell, hero.cell) and _can_cast_on(foe, basic, hero):
			best_kind = THREAT_MELEE
			best_damage = _run.damage.preview(foe, basic, hero).x
			best_skill = basic
		for skill: SkillDef in foe.skills.available():
			if not _is_ranged_attack(skill) or not _can_cast_on(foe, skill, hero):
				continue
			var amount := _run.damage.preview(foe, skill, hero).x
			if amount > best_damage:
				var area := TargetResolver.cells(skill, 0, hero.cell, _floor(), foe.cell).size() > 1
				best_kind = THREAT_AREA if area else THREAT_RANGED
				best_damage = amount
				best_skill = skill
	if best_kind != &"":
		return {"kind": best_kind, "damage": maxf(best_damage, 0.0), "skill": best_skill}
	if not brain.perceived:
		return {"kind": THREAT_SEARCH, "damage": 0.0, "skill": null}
	if not _can_reposition(foe):
		return {"kind": THREAT_NONE, "damage": 0.0, "skill": null}
	return {"kind": THREAT_MOVE, "damage": 0.0, "skill": null}


# True when CastValidator accepts [param skill] cast by [param foe] at [param hero] now, with the plan the AI builds
# (aimed at the hero's cell, naming it for an ENTITY step).
func _can_cast_on(foe: Entity, skill: SkillDef, hero: Entity) -> bool:
	var first := TargetResolver.step_of(skill, 0)
	if first == null:
		return false
	var plan := CastPlan.single(skill, hero.cell)
	if first.mode == Enums.TargetMode.ENTITY:
		plan.selections[0].entity_ids = PackedInt32Array([hero.id])
	return CastValidator.validate(_run, foe, plan, false).is_empty()


# A skill that attacks from afar: not basic, aimed (not SELF) and offensive (the AI's ranged pick).
static func _is_ranged_attack(skill: SkillDef) -> bool:
	if skill == null or skill.is_basic or not skill.is_offensive():
		return false
	var first := TargetResolver.step_of(skill, 0)
	return first != null and first.mode != Enums.TargetMode.SELF


# False for an enemy that never changes cell by itself: a template that cannot move, or a sentry behaviour.
static func _can_reposition(foe: Entity) -> bool:
	if not foe.can_move:
		return false
	return not (foe.template != null and foe.template.behavior is SentryBehavior)


static func _keep_max(cells: Dictionary[Vector2i, float], c: Vector2i, amount: float) -> void:
	if amount > cells.get(c, -1.0):
		cells[c] = amount


# G10: how the current value of the pool whose maximum is [param stat_def] would change when the maximum goes from
# [param before] to [param after] (a rise adds its delta, except to a health pool at 0; a fall clamps); 0 for any
# other stat.
func _pool_change(hero: Entity, stat_def: StatDef, before: float, after: float) -> float:
	if hero.stats == null or stat_def == null:
		return 0.0
	var pool: BoundedValue = null
	var game: GameConfig = _run.game
	if game != null and game.stat_max_health != null and stat_def.id == game.stat_max_health.id:
		pool = hero.stats.hp
	elif game != null and game.stat_max_mana != null and stat_def.id == game.stat_max_mana.id:
		pool = hero.stats.mana
	if pool == null:
		return 0.0
	var current := pool.current
	if after > before:
		if pool.is_health and current <= 0.0:
			return 0.0
		return minf(current + (after - before), maxf(after, 0.0)) - current
	return minf(current, maxf(after, 0.0)) - current


# Appends one row per definition of [param defs] (skills or passives) for an equip preview.
static func _append_named(rows: Array[Dictionary], defs: Array, kind: StringName, after_text: String,
		delta: float) -> void:
	var is_skill := kind == &"skill_gained" or kind == &"skill_lost"
	for value: Variant in defs:
		if not (value is Definition):
			continue
		var def: Definition = value
		if def is SkillDef and (def as SkillDef).is_basic:
			continue
		var row := {"label": CombatText.def_name(def), "before": "", "after": after_text, "kind": kind, "delta": delta}
		row["skill" if is_skill else "passive"] = def
		rows.append(row)
