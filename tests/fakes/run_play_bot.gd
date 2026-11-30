class_name RunPlayBot
extends RefCounted
## A deterministic scripted player for whole runs (M10 run, review and integration; ARCHITECTURE §13): the core
## integration test plays it over many seeds, and M17's autoplay may reuse it. Where RunBot plays one cautious style for
## the golden simulation, this bot varies its choices with its own SeededRng (the "test.bot" stream of a SeedService made
## from the run seed, a stream the run never draws from, so its choices change no gameplay draw) and uses every door the
## presentation has into the core: bump attacks; Fireball and Frost Bolt; Guard and Heal; potions, food, scrolls and
## wands (aimed item casts); books and the respec potion; equipping, moving, taking off, dropping and picking up gear;
## opening chests; the stash session with its free transfers; the bag commands; attribute points; the stairs; and the
## leave dialog's request, cancellation and confirmation.
##
## It reads the run only through RunQueries and the state the presentation sees, and [method next_action] returns only
## actions whose validate() passed, so a refusal at submit time is a defect of the core. [member tally] counts what it
## did, so a test can assert that a set of runs covered every path. The caller sets its traits before the first round.

## HP fraction under which a careful bot heals.
const HEAL_BELOW := 0.45
## The blast the bot casts at range (granted by the Fire Staff).
const FIREBALL := &"skill.fireball"
## The bolt the bot casts at range once learned (the Tome of Frost).
const FROST_BOLT := &"skill.frostbolt"
## The self buff the bot raises when a foe is adjacent.
const GUARD := &"skill.guard"
## The self heal the bot learns from the Book of Heal.
const HEAL := &"skill.heal"

## True: never heals, guards, opens the stash or does chores; walks into every fight (the death runs).
var reckless: bool = false
## The floor (0-based) the bot leaves from through the exit door, -1 = never.
var leave_floor: int = -1
## The round from which the bot heads for the exit on [member leave_floor].
var leave_after: int = 0
## Rounds the bot explores a floor before it heads for the stairs (sooner once nothing is left to explore).
var descend_after: int = 80
## True: on floor 0 the bot opens the stash and moves items between the bag and the stash.
var use_stash: bool = true
## What the bot did, by kind ("melee", "cast", "stash_deposit"...), for coverage assertions.
var tally: Dictionary[StringName, int] = {}

var _rng: SeededRng
var _floor_index: int = -1
var _floor_round: int = 0
var _stash_visits: int = 0
var _equips_on_floor: int = 0
var _dropped: bool = false
var _cancelled_leave: bool = false


## A bot whose choices follow [param run_seed] (its own stream: the run's streams are never touched).
func _init(run_seed: int = 0) -> void:
	_rng = SeedService.new(run_seed).stream("test.bot")


## True when the bot wants to leave now: on [member leave_floor], from [member leave_after] on, standing on the exit
## door with a living hero (the caller then plays [method leave]).
func wants_to_leave(run: RunSession) -> bool:
	if run.ended or run.player == null or not run.player.is_alive():
		return false
	return leave_floor == run.floor_index and run.turns.round_index >= leave_after and run.is_on_exit()


## The leave dialog's flow (DECISIONS S3): request_leave(), sometimes a "Stay" (cancel_leave()) and a second request,
## then confirm_leave(). Returns the confirmation's outcome (null when the request was refused).
func leave(run: RunSession) -> LeaveResult:
	if not run.request_leave().is_empty():
		return null
	if not _cancelled_leave and _rng.chance(0.5):
		_cancelled_leave = true
		run.cancel_leave()
		_count(&"leave_cancel")
		if not run.request_leave().is_empty():
			return null
	_count(&"leave")
	return run.confirm_leave()


## Plays the free commands of this moment (DECISIONS G20: they cost no turn), through RunSession's public API only:
## spends an attribute point, moves items between the bag and an open stash, sorts, moves and splits bag stacks. Returns
## the reasons of the refused commands: a full stash or bag is a normal answer, never an error.
func free_commands(run: RunSession) -> PackedStringArray:
	var refusals := PackedStringArray()
	if run.ended or run.player == null or not run.player.is_alive():
		return refusals
	if run.profile.skill_points > 0:
		var attribute: StringName = SkillPoints.ATTRIBUTES[_rng.next_int(0, SkillPoints.ATTRIBUTES.size())]
		_free(run.allocate_points({attribute: 1}), &"allocate", refusals)
	if run.stash_open and not reckless:
		_stash_commands(run, refusals)
	if _rng.chance(0.06):
		run.bag_sort()
		_count(&"bag_sort")
	var bag := run.player.inventory
	if _rng.chance(0.06):
		var from_slot := _random_stack_slot(bag)
		if from_slot >= 0:
			_free(run.bag_move(from_slot, _rng.next_int(0, bag.capacity)), &"bag_move", refusals)
	if _rng.chance(0.06):
		for i in bag.slots.size():
			var stack := bag.stack_at(i)
			if stack != null and stack.count >= 2:
				_free(run.bag_split(i, _rng.next_int(1, stack.count)), &"bag_split", refusals)
				break
	return refusals


## The bot's turn action now: always validated (a WaitAction when nothing else applies).
func next_action(run: RunSession) -> Action:
	var hero := run.player
	if hero == null or not hero.is_alive() or run.current_floor == null:
		return WaitAction.new()
	_follow_floor(run)
	var foes := visible_hostiles(run)
	if not reckless and hero.stats.hp.fraction() < HEAL_BELOW:
		var heal := _heal(run)
		if heal != null:
			return heal
	if not reckless and _foe_adjacent(run, foes) and hero.stats.hp.fraction() < 0.75 and _rng.chance(0.3):
		var guard := _self_cast(run, GUARD)
		if guard != null:
			return _done(guard, &"guard")
	var melee := _melee(run)
	if melee != null:
		return _done(melee, &"melee")
	var target := _nearest(run, foes)
	if target != null:
		var ranged := _ranged(run, target)
		if ranged != null:
			return ranged
		var chase := _step_toward(run, target.cell)
		if chase != null:
			return _done(chase, &"chase")
	var chest := _adjacent_chest(run)
	if chest != null:
		return _done(chest, &"chest")
	if foes.is_empty() and not reckless:
		var chore := _chore(run)
		if chore != null:
			return chore
	var trip := _trip(run)
	if trip != null:
		return trip
	var frontier := RunBot.frontier_cell(run)
	if frontier != RunBot.NO_CELL:
		var explore := _step_toward(run, frontier)
		if explore != null:
			return _done(explore, &"explore")
	return _done(WaitAction.new(), &"wait")


## The living hostile combatants on visible cells, in registration order (what the HUD's in-view list shows).
static func visible_hostiles(run: RunSession) -> Array[Entity]:
	var out: Array[Entity] = []
	var hero := run.player
	for e: Entity in run.registry.live():
		if e != hero and e.is_combatant() and hero.is_hostile_to(e) and run.current_floor.is_visible(e.cell):
			out.append(e)
	return out


# --- turn choices -----------------------------------------------------------------------------------------------

# Notes a floor change: the floor's round count and its per-floor budgets restart.
func _follow_floor(run: RunSession) -> void:
	if run.floor_index != _floor_index:
		_floor_index = run.floor_index
		_floor_round = run.turns.round_index
		_equips_on_floor = 0


# A heal that would be accepted now: the Heal skill or a healing item (potion, food), in a seeded order.
func _heal(run: RunSession) -> Action:
	var by_skill := _self_cast(run, HEAL)
	var by_item := _heal_item(run)
	if by_skill != null and (by_item == null or _rng.chance(0.5)):
		return _done(by_skill, &"heal_skill")
	if by_item != null:
		return _done(by_item, &"heal_item")
	return null


# The first bag stack (slot order) whose use is a pure self heal that would be accepted now, as a UseItemAction.
func _heal_item(run: RunSession) -> Action:
	for stack: ItemStack in run.player.inventory.stacks():
		var info := run.queries.item_check(stack.uid)
		var kind: int = info["kind"]
		var reason: String = info["reason"]
		var skill: SkillDef = info["skill"]
		if (kind == Enums.ItemUseKind.CAST_SELF or kind == Enums.ItemUseKind.EAT) and reason.is_empty() \
				and ItemUse.is_pure_self_heal(skill):
			var use := UseItemAction.new(stack.uid)
			if _valid(run, use):
				return use
	return null


# A cast of the available SELF skill [param skill_id] (Guard, Heal) when it would be accepted now.
func _self_cast(run: RunSession, skill_id: StringName) -> Action:
	var skill := _available(run.player, skill_id)
	if skill == null or not run.queries.skill_ready(skill).is_empty():
		return null
	var cast := UseSkillAction.new(skill, null)
	return cast if _valid(run, cast) else null


# A bump attack on an adjacent hostile (Dir8.ALL8 order), as the bump query gives it.
func _melee(run: RunSession) -> Action:
	for d: Vector2i in Dir8.ALL8:
		var c := run.player.cell + d
		if run.queries.bump_hint(c) == RunQueries.HINT_ATTACK:
			var attack := run.queries.bump_action(c)
			if _valid(run, attack):
				return attack
	return null


# A ranged attack on [param target] two or more cells away: Fireball, Frost Bolt, or an aimed item (a wand or a
# scroll: G11, the item's own cost), tried from a seeded start so every option gets used.
func _ranged(run: RunSession, target: Entity) -> Action:
	if Dir8.chebyshev(run.player.cell, target.cell) < 2:
		return null
	var options: Array[StringName] = [&"fireball", &"frostbolt", &"item"]
	var start := _rng.next_int(0, options.size())
	for i in options.size():
		var option := options[(start + i) % options.size()]
		var action: Action = null
		match option:
			&"fireball":
				action = _skill_at(run, FIREBALL, target)
			&"frostbolt":
				action = _skill_at(run, FROST_BOLT, target)
			&"item":
				action = _item_at(run, target)
		if action != null:
			return _done(action, &"item_cast" if option == &"item" else &"cast")
	return null


# A cast of the available skill [param skill_id] at [param target] when RunQueries accepts it.
func _skill_at(run: RunSession, skill_id: StringName, target: Entity) -> Action:
	var skill := _available(run.player, skill_id)
	if skill == null or not run.queries.skill_ready(skill).is_empty():
		return null
	var plan := CastPlan.at_entity(skill, target)
	if not run.queries.validate_plan(plan, false).is_empty():
		return null
	var cast := UseSkillAction.new(skill, plan)
	return cast if _valid(run, cast) else null


# An aimed item cast (CAST_AIMED: a wand, a scroll) at [param target]; scrolls (used up) only now and then.
func _item_at(run: RunSession, target: Entity) -> Action:
	for stack: ItemStack in run.player.inventory.stacks():
		var info := run.queries.item_check(stack.uid)
		var kind: int = info["kind"]
		var reason: String = info["reason"]
		if kind != Enums.ItemUseKind.CAST_AIMED or not reason.is_empty():
			continue
		if ItemUse.consumes(stack.def) and not _rng.chance(0.35):
			continue
		var skill: SkillDef = info["skill"]
		var plan := CastPlan.at_entity(skill, target)
		if not run.queries.validate_plan(plan, true).is_empty():
			continue
		var use := UseItemAction.new(stack.uid, plan)
		if _valid(run, use):
			return use
	return null


# A bump into an adjacent chest (never the stash chest: that is a trip of its own).
func _adjacent_chest(run: RunSession) -> Action:
	for d: Vector2i in Dir8.ALL8:
		var c := run.player.cell + d
		if run.queries.bump_hint(c) != RunQueries.HINT_INTERACT:
			continue
		var bump := run.queries.bump_action(c) as InteractAction
		var chest := run.registry.get_entity(bump.target_id) if bump != null else null
		if chest != null and chest.interact == Enums.InteractKind.CHEST and _valid(run, bump):
			return bump
	return null


# The chores of a quiet moment (no hostile in view), each now and then: pick up a pile underfoot, read a book, drink
# the respec potion, equip or move or take off gear, drop an item.
func _chore(run: RunSession) -> Action:
	var hero := run.player
	if run.current_floor.occupancy.pile_at(hero.cell) != null:
		var pickup := PickupAction.new()
		if _valid(run, pickup):
			_dropped = false
			return _done(pickup, &"pickup")
	var learn := _use_of_kind(run, Enums.ItemUseKind.LEARN)
	if learn != null:
		return _done(learn, &"learn")
	if run.points.refundable() > 0 and _rng.chance(0.2):
		var respec := _use_of_kind(run, Enums.ItemUseKind.RESPEC)
		if respec != null:
			return _done(respec, &"respec")
	if _equips_on_floor < 3 and _rng.chance(0.15):
		var equip := _use_of_kind(run, Enums.ItemUseKind.EQUIP)
		if equip != null:
			_equips_on_floor += 1
			return _done(equip, &"equip")
	if _rng.chance(0.03):
		var moved := _move_worn(run)
		if moved != null:
			return _done(moved, &"equip_move")
	if _rng.chance(0.03):
		var slots := hero.equipment.equipped_slots()
		if not slots.is_empty():
			var off := UnequipAction.new(slots[_rng.next_int(0, slots.size())])
			if _valid(run, off):
				return _done(off, &"unequip")
	if not _dropped and _rng.chance(0.03):
		var from_slot := _random_stack_slot(hero.inventory)
		if from_slot >= 0:
			var drop := DropAction.new(hero.inventory.stack_at(from_slot).uid, 1)
			if _valid(run, drop):
				_dropped = true
				return _done(drop, &"drop")
	return null


# The first bag stack (slot order) whose use is [param kind] and would be accepted now, as a UseItemAction.
func _use_of_kind(run: RunSession, kind: int) -> Action:
	for stack: ItemStack in run.player.inventory.stacks():
		var info := run.queries.item_check(stack.uid)
		var found: int = info["kind"]
		var reason: String = info["reason"]
		if found == kind and reason.is_empty():
			var use := UseItemAction.new(stack.uid)
			if _valid(run, use):
				return use
	return null


# A move of a worn item to another legal slot of its category (the other hand, the other ring), when one validates.
func _move_worn(run: RunSession) -> Action:
	var equipment := run.player.equipment
	for from_slot: int in equipment.equipped_slots():
		for to_slot: int in equipment.legal_slots(equipment.item_in(from_slot)):
			if to_slot == from_slot:
				continue
			var move := EquipAction.move_equipped(from_slot, to_slot)
			if _valid(run, move):
				return move
	return null


# The trips: to the stash chest and into it on floor 0, to the exit door when leaving is due, to the stairs and down
# when the floor's time is up or nothing is left to explore.
func _trip(run: RunSession) -> Action:
	var hero := run.player
	if use_stash and not reckless and run.floor_index == 0 and _stash_visits < 2:
		var chest := _known(run, Enums.InteractKind.STASH)
		if chest != null:
			if Dir8.is_adjacent(hero.cell, chest.cell):
				var bump := InteractAction.new(chest.id)
				if _valid(run, bump):
					_stash_visits += 1
					return _done(bump, &"stash_rebump" if run.stash_open else &"stash_bump")
			else:
				var to_stash := _step_toward(run, chest.cell)
				if to_stash != null:
					return _done(to_stash, &"to_stash")
	if leave_floor == run.floor_index and run.turns.round_index >= leave_after:
		var door := _known(run, Enums.InteractKind.EXIT)
		if door != null and door.cell != hero.cell:
			var to_exit := _step_toward(run, door.cell)
			if to_exit != null:
				return _done(to_exit, &"to_exit")
	var floor_time := run.turns.round_index - _floor_round
	if run.can_descend() and leave_floor != run.floor_index \
			and (floor_time >= descend_after or RunBot.frontier_cell(run) == RunBot.NO_CELL):
		if DescendAction.on_stairs(run.current_floor, hero):
			var down := DescendAction.new()
			if _valid(run, down):
				return _done(down, &"descend")
		var stairs := _known(run, Enums.InteractKind.STAIRS_DOWN)
		if stairs != null:
			var to_stairs := _step_toward(run, stairs.cell)
			if to_stairs != null:
				return _done(to_stairs, &"to_stairs")
	return null


# A MoveAction along RunQueries.travel_path toward [param goal] (never onto a blocker: a path ending on one stops the
# step before), or null.
func _step_toward(run: RunSession, goal: Vector2i) -> Action:
	var path := run.queries.travel_path(goal)
	if path.is_empty():
		return null
	var next := path[0]
	if run.queries.bump_hint(next) != RunQueries.HINT_MOVE:
		return null
	var step := MoveAction.new(next)
	return step if _valid(run, step) else null


# --- free commands ----------------------------------------------------------------------------------------------

# Deposits, withdrawals, stash moves and now and then a deposit of everything (taken back at once) while the stash is
# open.
func _stash_commands(run: RunSession, refusals: PackedStringArray) -> void:
	var bag := run.player.inventory
	var stash := run.stash
	if _rng.chance(0.7):
		var from_slot := _random_stack_slot(bag)
		if from_slot >= 0:
			var count := _rng.next_int(1, bag.stack_at(from_slot).count + 1)
			var to_slot := -1 if _rng.chance(0.6) else _rng.next_int(0, stash.capacity)
			_free(run.stash_deposit(from_slot, count, to_slot), &"stash_deposit", refusals)
	if _rng.chance(0.6):
		var from_slot := _random_stack_slot(stash)
		if from_slot >= 0:
			var count := _rng.next_int(1, stash.stack_at(from_slot).count + 1)
			_free(run.stash_withdraw(from_slot, count), &"stash_withdraw", refusals)
	if _rng.chance(0.3):
		var from_slot := _random_stack_slot(stash)
		if from_slot >= 0:
			_free(run.stash_move(from_slot, _rng.next_int(0, stash.capacity)), &"stash_move", refusals)
	if _rng.chance(0.15):
		_free(run.stash_deposit_all(), &"stash_deposit_all", refusals)
		for i in stash.slots.size():
			var stack := stash.stack_at(i)
			if stack != null:
				_free(run.stash_withdraw(i, stack.count), &"stash_withdraw", refusals)


# Counts a free command that went through, or keeps its refusal.
func _free(reason: String, kind: StringName, refusals: PackedStringArray) -> void:
	if reason.is_empty():
		_count(kind)
	else:
		refusals.append(reason)


# --- helpers ----------------------------------------------------------------------------------------------------

func _done(action: Action, kind: StringName) -> Action:
	_count(kind)
	return action


func _count(kind: StringName) -> void:
	tally[kind] = tally.get(kind, 0) + 1


func _valid(run: RunSession, action: Action) -> bool:
	return action != null and action.validate(run, run.player).is_empty()


func _foe_adjacent(run: RunSession, foes: Array[Entity]) -> bool:
	for e: Entity in foes:
		if Dir8.is_adjacent(run.player.cell, e.cell):
			return true
	return false


# The nearest of [param foes] (Chebyshev distance, then registration order), or null.
static func _nearest(run: RunSession, foes: Array[Entity]) -> Entity:
	var best: Entity = null
	var best_distance := 1 << 30
	for e: Entity in foes:
		var distance := Dir8.chebyshev(run.player.cell, e.cell)
		if distance < best_distance:
			best = e
			best_distance = distance
	return best


# The first living entity with [param kind] the player has seen on this floor, or null.
static func _known(run: RunSession, kind: Enums.InteractKind) -> Entity:
	for e: Entity in run.registry.live():
		if e.is_alive() and e.interact == kind and e.seen:
			return e
	return null


static func _available(hero: Entity, skill_id: StringName) -> SkillDef:
	if hero.skills == null:
		return null
	for skill: SkillDef in hero.skills.available():
		if skill != null and skill.id == skill_id:
			return skill
	return null


# A seeded occupied slot of [param inventory], or -1 when it is empty.
func _random_stack_slot(inventory: Inventory) -> int:
	var used: Array[int] = []
	for i in inventory.slots.size():
		if inventory.slots[i] != null:
			used.append(i)
	if used.is_empty():
		return -1
	return used[_rng.next_int(0, used.size())]
