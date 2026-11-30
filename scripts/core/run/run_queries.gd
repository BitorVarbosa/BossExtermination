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

## Proposed: [method bump_hint] for a bump that attacks a hostile.
const HINT_ATTACK := &"attack"
## Proposed: [method bump_hint] for a bump that opens a chest or the stash chest.
const HINT_INTERACT := &"interact"
## Proposed: [method bump_hint] for a step.
const HINT_MOVE := &"move"
## Proposed addition (DECISIONS GU22): [method bump_hint] for a bump that swaps places with a guild member.
const HINT_SWAP := &"swap"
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
## Addition (DECISIONS ST6, UI_DESIGN 22.4): it has not noticed the party but glimpsed a sneaking member at its last
## decision (EnemyBrain.is_suspicious); like [constant THREAT_UNAWARE] it threatens nothing.
const THREAT_SUSPICIOUS := &"suspicious"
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
## Proposed addition: [method rest_reason] with a hostile in view.
const REST_ENEMY_REASON := "You can't rest with an enemy in view."
## Proposed addition (UI_DESIGN 13.12, phase 3): the refusals of Wait for the party.
const WAIT_PARTY_NOBODY_REASON := "Nobody in your party to wait for."
const WAIT_PARTY_HERE_REASON := "Your party is already here."
const WAIT_PARTY_ENEMY_REASON := "You can't wait with an enemy in view."
## Proposed addition: the radius Wait for the party gathers the living members in (UI_DESIGN 13.12).
const PARTY_GATHER_RADIUS := 2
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
## UseSkillAction naming it, so it is refused if it moved), an InteractAction on a chest or the stash chest, else a
## MoveAction (onto a free cell, a pile, the stairs or the exit door). A wall, a corner or a neutral blocker still
## gives the MoveAction: submitting it returns the reason the log shows ("There is a wall in the way.", "You can't
## squeeze between the walls.", "Something is in the way."; UI_DESIGN 6.12), and a diagonal attack across a wall
## corner is refused the same way ("You can't reach around the corner."). A living guild member there gives a
## SwapAction (DECISIONS GU22: moving into a member swaps the two). Null when [param cell] is not a neighbour of the
## living player or is off the floor.
func bump_action(cell: Vector2i) -> Action:
	var hero := _living_hero()
	var dfloor := _floor()
	if hero == null or dfloor == null or not dfloor.in_bounds(cell) or not Dir8.is_adjacent(hero.cell, cell):
		return null
	var foe := _hostile_at(dfloor, hero, cell)
	if foe != null and hero.skills != null and hero.skills.basic_attack() != null:
		var basic := hero.skills.basic_attack()
		return UseSkillAction.new(basic, CastPlan.at_entity(basic, foe))
	var member := _member_at(dfloor, cell)
	if member != null:
		return SwapAction.new(member.id)
	var target := _bump_interactable_at(dfloor, cell)
	if target != null:
		return InteractAction.new(target.id)
	return MoveAction.new(cell)


## The cursor hint for [param cell]: [constant HINT_ATTACK], [constant HINT_INTERACT], [constant HINT_SWAP] or
## [constant HINT_MOVE] for the kind of [method bump_action] when it would be accepted now, else
## [constant HINT_BLOCKED] (refused, or no bump there).
func bump_hint(cell: Vector2i) -> StringName:
	var action := bump_action(cell)
	if action == null or not action.validate(_run, _run.player).is_empty():
		return HINT_BLOCKED
	if action is UseSkillAction:
		return HINT_ATTACK
	if action is InteractAction:
		return HINT_INTERACT
	if action is SwapAction:
		return HINT_SWAP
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
## interactable (a chest, a pillar, the stash chest), then an item pile, then the stairs or the exit door, then a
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
## the player, -1 without one). Addition (DECISIONS FR9, UI_DESIGN 30.2): [code]trap[/code], the found Trap on the
## cell or null (a hidden trap is never told).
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
	info["trap"] = dfloor.traps.found_at(cell)
	var hero: Entity = _run.player if _run != null else null
	info["distance"] = Dir8.chebyshev(hero.cell, cell) if hero != null else -1
	return info


## Proposed (ARCHITECTURE §16, UI_DESIGN 6.11): what the visible hostile [param entity_id] can do to the player's
## current cell on its next turn if it stays where it is: [code]{"kind": StringName, "damage": float, "skill":
## SkillDef}[/code]. Kinds: [constant THREAT_UNAWARE] (not noticed, G26) or [constant THREAT_SUSPICIOUS] (not noticed
## but suspicious, DECISIONS ST6); for a noticer, [constant THREAT_MELEE]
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


## Addition (DECISIONS ST8, UI_DESIGN 22.6): true when the hero's attack on entity [param entity_id] now would be a
## sneak attack (Stealth.can_sneak_attack: the rules on, a living hostile whose brain has not noticed the party). Pure.
func sneak_attack_on(entity_id: int) -> bool:
	if _run == null or _run.stealth == null:
		return false
	return _run.stealth.can_sneak_attack(_run, _run.player, _entity(entity_id))


## Addition (DECISIONS ST5, UI_DESIGN 22.5): how far entity [param entity_id] sees a party member, in cells: x its aggro
## range (a walking member, or any member once it has noticed the party), y the range at which it would glimpse a
## sneaking member now (StealthRules.sneak_range while it is unaware, the aggro range once aware or without stealth
## rules). Vector2i.ZERO for an entity without a brain. Pure.
func sight_of(entity_id: int) -> Vector2i:
	var foe := _entity(entity_id)
	if foe == null or foe.brain == null:
		return Vector2i.ZERO
	var full := foe.brain.aggro_range
	var stealth := _run.stealth if _run != null else null
	if stealth == null or not stealth.is_active() or foe.brain.noticed:
		return Vector2i(full, full)
	return Vector2i(full, stealth.rules().sneak_range(full))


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
## (the hoard included, not the stash chest) whose Entity.seen is set, and the number of items in those piles. Never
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
## nor its Health Regen is above 0), the full refusal of what regenerates ([constant REST_FULL_REASON],
## [constant REST_FULL_HEALTH_REASON] or [constant REST_FULL_BOTH_REASON]), [constant REST_ENEMY_REASON] (a living
## hostile on a visible cell).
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
	var hp_regen := _regen_of(hero, true) > 0.0
	# DECISIONS UL6: a party that can still heal rests even with a hero that regenerates nothing.
	if not mana_regen and not hp_regen and not party_rest_wanted():
		return REST_NO_REGEN_REASON
	if not rest_wanted():
		if mana_regen and hp_regen:
			return REST_FULL_BOTH_REASON
		return REST_FULL_REASON if mana_regen else REST_FULL_HEALTH_REASON
	if not _visible_hostiles(hero).is_empty():
		return REST_ENEMY_REASON
	return ""


## Addition (DECISIONS AT11; ARCHITECTURE §36.4): true while resting goes on: the living hero's health is below its
## maximum and Health Regen is above 0, or its mana is below its maximum and Mana Regen is above 0. Amended (2026-11-14,
## DECISIONS UL6): or a member of its party can still be healed ([method party_rest_wanted]).
func rest_wanted() -> bool:
	var hero := _living_hero()
	if hero == null or hero.stats == null:
		return false
	var hp := hero.stats.hp
	var mana := hero.stats.mana
	if hp != null and hp.current < hp.maximum() and _regen_of(hero, true) > 0.0:
		return true
	if mana != null and mana.current < mana.maximum() and _regen_of(hero, false) > 0.0:
		return true
	return party_rest_wanted()


## Addition (DECISIONS UL6): true while a living member of the hero's party (its pet too) is below its Max Health and
## something heals it as the party waits: its own Health Regen, or another living member (the hero aside) that can
## heal another (a Cleric's Mend Ally: any skill of its that heals and is aimed at someone else). Then Rest goes on
## while the Cleric tops the party up (ClericBehavior.TOP_UP_AT) or the members regenerate.
func party_rest_wanted() -> bool:
	if _run == null or _run.party == null:
		return false
	var healers: Array[Entity] = []
	for member: Entity in _run.party.members:
		if member.is_alive() and _heals_others(member):
			healers.append(member)
	for member: Entity in _run.party.members:
		if not member.is_alive() or member.stats == null or member.stats.hp == null:
			continue
		if member.stats.hp.current >= member.stats.hp.maximum():
			continue
		if _regen_of(member, true) > 0.0:
			return true
		for healer: Entity in healers:
			if healer != member:
				return true
	return false


# DECISIONS UL6: whether [param e] has a ready-to-use skill that heals someone other than itself.
static func _heals_others(e: Entity) -> bool:
	if e == null or e.skills == null:
		return false
	for skill: SkillDef in e.skills.available():
		if skill == null or skill.is_basic or not skill.heals():
			continue
		var first := TargetResolver.step_of(skill, 0)
		if first != null and first.mode != Enums.TargetMode.SELF:
			return true
	return false


# AT11: [param e]'s Health Regen ([param health]) or Mana Regen, per 10 turns (0 without the stat).
static func _regen_of(e: Entity, health: bool) -> float:
	if e == null or e.stats == null or e.stats.game == null:
		return 0.0
	var def := e.stats.game.stat_hp_regen if health else e.stats.game.stat_mana_regen
	return e.stats.value(def) if def != null else 0.0


## Proposed addition (UI_DESIGN 13.12, phase 3): true when every living member stands within [param radius] cells of the
## living hero (true for a party with nobody left standing).
func party_gathered(radius: int = PARTY_GATHER_RADIUS) -> bool:
	var hero := _living_hero()
	if hero == null or _run.party == null:
		return true
	for member: Entity in _run.party.living():
		if Dir8.chebyshev(member.cell, hero.cell) > radius:
			return false
	return true


## Proposed addition (UI_DESIGN 13.12, phase 3): "" when Wait for the party may start, else the refusal: the round gate,
## nobody standing in the party, the party already gathered, or a hostile in view.
func wait_party_reason() -> String:
	if _run == null or _run.turns == null:
		return TurnSystem.UNABLE_REASON
	var gate := _run.turns.gate_reason()
	if not gate.is_empty():
		return gate
	var hero := _living_hero()
	if hero == null:
		return TurnSystem.UNABLE_REASON
	if _run.party == null or _run.party.living().is_empty():
		return WAIT_PARTY_NOBODY_REASON
	if party_gathered():
		return WAIT_PARTY_HERE_REASON
	if not _visible_hostiles(hero).is_empty():
		return WAIT_PARTY_ENEMY_REASON
	return ""


## Proposed addition (UI_DESIGN 6.9: ">" and "<" travel from afar; 4.12, 4.18): the first living entity of the current
## floor (registration order) whose interact kind is [param kind] and that the player has seen ([member Entity.seen]):
## the stairs, the exit door, the stash chest or a chest; null when none has been seen, so nothing unexplored leaks
## ([constant STAIRS_UNKNOWN_REASON]).
func known_interactable(kind: Enums.InteractKind) -> Entity:
	var dfloor := _floor()
	if dfloor == null or _run.registry == null:
		return null
	for e: Entity in _run.registry.live():
		if e.is_alive() and e.interact == kind and e.seen and dfloor.occupancy.has(e):
			return e
	return null


## Proposed addition (ARCHITECTURE §20.6, for the party frames of UI_DESIGN 13.9): one entry per member of the run in
## slot order, fallen and dead ones included: [code]{id, uid, name, level, order: StringName, stance: StringName, hp,
## hp_max, mp, mp_max, conditions: Array[ConditionInstance], adjacent: bool, alive: bool, fell: bool, died: bool}
## [/code]. Empty on a solo run. Addition (DECISIONS PE12, PE21): the run's pet last, with [code]pet[/code] true and its
## kind's name in [code]species[/code] (every other entry: false and ""). Addition (DECISIONS MS8):
## [code]request[/code], the skill its cast request names (null without one).
func party_status() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _run == null or _run.party == null:
		return out
	var party := _run.party
	var hero := _living_hero()
	for member: Entity in party.members:
		var record := party.record_of(member)
		var is_pet := party.is_pet(member)
		var level := record.level if record != null else 1
		if is_pet and party.pet_record != null:
			level = party.pet_record.level
		var alive := member.is_alive()
		var stats := member.stats if alive else null
		var conditions: Array[ConditionInstance] = []
		if alive and member.conditions != null:
			conditions = member.conditions.instances()
		out.append({"id": member.id, "uid": member.member_uid, "name": member.member_name,
				"level": level,
				"order": Enums.order_key(party.orders.order_of(member.id)),
				"stance": Enums.stance_key(party.orders.stance_of(member.id)),
				"hp": stats.hp.current if stats != null else 0.0,
				"hp_max": stats.hp.maximum() if stats != null else 0.0,
				"mp": stats.mana.current if stats != null else 0.0,
				"mp_max": stats.mana.maximum() if stats != null else 0.0, "conditions": conditions,
				"adjacent": alive and hero != null and Dir8.chebyshev(hero.cell, member.cell) <= 1,
				"distance": Dir8.chebyshev(hero.cell, member.cell) if alive and hero != null else 0,
				"alive": alive, "fell": party.pet_fell if is_pet else party.fallen.has(member.member_uid),
				"died": party.pet_died if is_pet else party.dead.has(member.member_uid), "pet": is_pet,
				"species": _pet_species_name(member) if is_pet else "",
				"request": party.orders.request_of(member.id).get("skill") if alive else null})
	return out


## Addition (DECISIONS PE4, PE20; ARCHITECTURE §31.4): why the entity [param target_id] cannot be tamed now ("" = it
## can: Taming.reason).
func tame_reason(target_id: int) -> String:
	return Taming.reason(_run, _entity(target_id))


## Addition (PE20): the animal Shift+T tames: the first tameable animal next to the hero in Dir8 order, or null.
func tame_target() -> Entity:
	return Taming.target_near(_run)


## Addition (UI_DESIGN 24.6): true when the tooltip, the Inspect window and the context menu offer taming for the
## entity [param target_id] (Taming.offers).
func tame_offered(target_id: int) -> bool:
	return Taming.offers(_run, _entity(target_id))


## Addition (DECISIONS EN7; ARCHITECTURE §32.5): the living encounter's prop on [param cell] of the current floor, or
## null.
func encounter_at(cell: Vector2i) -> Entity:
	var dfloor := _floor()
	if dfloor == null:
		return null
	for e: Entity in dfloor.occupancy.at(cell):
		if e.is_alive() and e.encounter != null:
			return e
	return null


## Addition (UI_DESIGN 25.2, 25.3): the window's and the tooltip's data for the prop [param target_id]
## (Encounters.view); empty for an entity that is no encounter's prop.
func encounter_view(target_id: int) -> Dictionary:
	return Encounters.view(_run, _entity(target_id))


## Addition (DECISIONS EN21): the prop [e] opens: the first unused encounter's prop next to the hero, or null.
func encounter_near() -> Entity:
	return Encounters.near(_run)


## Addition (DECISIONS CH10; ARCHITECTURE §33.5): the unopened champion door on [param cell] of the current floor, or
## null. A bump into it stays a refused move (bump_action), so the UI asks this first.
func champion_door_at(cell: Vector2i) -> Entity:
	var dfloor := _floor()
	if dfloor == null:
		return null
	for e: Entity in dfloor.occupancy.at(cell):
		if e.is_alive() and e.champion != null and e.champion.door_id == e.id and not e.champion.opened:
			return e
	return null


## Addition (UI_DESIGN 26.2, 26.3): the window's and the tooltip's data for the door [param target_id]
## (Champions.view); empty for an entity that is no champion room's door.
func champion_view(target_id: int) -> Dictionary:
	return Champions.view(_run, _entity(target_id))


## Addition (DECISIONS CH20): the door [e] opens: the unopened door whose outside cell the hero stands on, or null.
func champion_near() -> Entity:
	return Champions.near(_run)


# The display name of the run pet [param pet]'s kind ("Giant Rat").
func _pet_species_name(pet: Entity) -> String:
	var rules := Taming.rules_of(_run)
	return PetOps.species_name(rules, String(pet.pet_species)) if rules != null else String(pet.pet_species)


# --- private -------------------------------------------------------------------------------------------------------

func _floor() -> DungeonFloor:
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
static func _hostile_at(dfloor: DungeonFloor, hero: Entity, cell: Vector2i) -> Entity:
	for e: Entity in dfloor.occupancy.at(cell):
		if e.is_combatant() and hero.is_hostile_to(e):
			return e
	return null


# The living guild member of this run on [param cell] (a bump swaps with it, GU22), or null.
func _member_at(dfloor: DungeonFloor, cell: Vector2i) -> Entity:
	if _run.party == null or _run.party.is_empty():
		return null
	for e: Entity in dfloor.occupancy.at(cell):
		if e.is_alive() and _run.party.is_member(e):
			return e
	return null


# The first living chest or stash chest on [param cell]: what a bump opens (the stairs and the exit door are stepped
# onto instead).
static func _bump_interactable_at(dfloor: DungeonFloor, cell: Vector2i) -> Entity:
	for e: Entity in dfloor.occupancy.at(cell):
		if e.is_alive() and (e.interact == Enums.InteractKind.CHEST or e.interact == Enums.InteractKind.STASH):
			return e
	return null


# The travel blocker rule of travel_path: unexplored, or a blocker the player knows about. A guild member never blocks
# (the walk swaps places with it, DECISIONS GU22).
static func _travel_blocked(dfloor: DungeonFloor, hero: Entity, c: Vector2i) -> bool:
	if not dfloor.is_explored(c):
		return true
	var now := dfloor.is_visible(c)
	for e: Entity in dfloor.occupancy.at(c):
		if e == hero or not e.blocks_cell() or e.is_member():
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
	if e.is_alive() and (e.blocks_movement or e.interact == Enums.InteractKind.CHEST \
			or e.interact == Enums.InteractKind.STASH):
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


## Proposed addition (GU21's phase-3 note): the living hostiles standing on cells the party sees now (the union view);
## empty without a living hero. Scout remembers them when it is given.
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
		return {"kind": THREAT_SUSPICIOUS if brain.is_suspicious() else THREAT_UNAWARE, "damage": 0.0, "skill": null}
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
