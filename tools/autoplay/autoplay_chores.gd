class_name AutoplayChores
extends RefCounted
## The moments of an autoplay run that are not the bot's turn action (M17 integration; UI_DESIGN 6.2, Appendix B 11):
## in the keys and mouse modes, the free commands (attribute points, bag sort, split and move, stash transfers and
## Deposit all), chosen here and played through the driver's keys or clicks (in the api mode RunPlayBot.free_commands
## plays them through RunSession's command methods); and in every mode, now and then in a quiet moment, the other
## actions of 6.2 a whole play-through should use once: wait, rest, look, inspect, look at the nearest enemy, the map,
## the messages, help, the danger map, the escape menu and travel to the nearest unexplored edge.
##
## An extra with several ways in a door (AutoplayDriver.ways: the three wait keys; the Wait slot, its menu and the own
## cell's menu; the map overlay, a distant cell and the minimap) rotates through them: the n-th time it is played in a
## run takes way n, and it may be played once per way. A tour (AutoplaySpec.tour, the quick gate's coverage runs) plays
## each of [constant TOUR]'s duties through each of its ways at the first quiet moment it can, the gear, drop and
## pick-up rounds included, and each free command of [constant TOUR_FREE] at its first chance, so the gate plays every
## row of 6.2 through both doors (AutoplayCoverage).
##
## Its choices come from its own SeededRng (the "autoplay.chores" stream of a SeedService made from the run seed), never
## from the run's streams, so the same seed and mode always make the same choices.

## The most times one extra is played in a run (an extra with more ways than this may be played once per way).
const EXTRA_LIMIT := 2
## The chance per quiet round of trying one extra.
const EXTRA_CHANCE := 0.06
## The chance per fighting round of inspecting a hostile, and of looking at the nearest one (6.2: Tab, a click on its
## In-view row).
const INSPECT_CHANCE := 0.08
const LOOK_NEAREST_CHANCE := 0.08
## The extras, in the order they are offered.
const EXTRAS: Array[StringName] = [&"rest", &"look", &"inspect", &"map", &"messages", &"help", &"danger", &"menu",
	&"travel", &"run", &"walk", &"hotbar", &"wait"]
## A tour's duties, in the order it plays them in quiet moments: each through every way of the door, once. The gear
## duty takes a worn item off and puts it back on; the drop duty drops one item and picks it up again (6.2's Unequip,
## Equip, Drop and Pick up rows, which the bot alone chooses rarely).
const TOUR: Array[StringName] = [&"wait", &"travel", &"look", &"map", &"messages", &"help", &"danger", &"menu",
	&"hotbar", &"walk", &"run", &"gear", &"drop", &"rest"]
## The free commands a tour plays at its first chance (keys and mouse modes).
const TOUR_FREE: Array[StringName] = [&"bag_sort", &"bag_split", &"bag_move", &"stash_deposit", &"stash_withdraw",
	&"stash_deposit_all"]
## How many times a tour retries a duty that played but failed (a hostile came into view mid-travel...).
const DUTY_RETRIES := 2

var _rng: SeededRng
var _spec: AutoplaySpec
var _extras_done: Dictionary[StringName, int] = {}
var _duty_failures: Dictionary[StringName, int] = {}
var _free_done: Dictionary[StringName, bool] = {}
var _deposit_all_done: bool = false


## Chores whose choices follow [param spec]'s seed.
func _init(spec: AutoplaySpec) -> void:
	_spec = spec
	_rng = SeedService.new(spec.run_seed).stream("autoplay.chores")


## The free commands of this moment through [param driver] (keys or mouse): spends an attribute point, moves items in
## and out of an open stash, sorts, splits and moves bag stacks now and then (a tour: each at its first chance).
## Refusals of free commands are normal (a full stash, nothing to split): only a command the driver could not play is a
## gap (the driver records it).
func free_commands(driver: AutoplayDriver, bot: RunPlayBot) -> void:
	var run := driver.run
	if driver.run_over() or run.player == null or not run.player.is_alive():
		return
	var report := driver.report
	if run.profile.skill_points > 0:
		var attribute: StringName = SkillPoints.ATTRIBUTES[_rng.next_int(0, SkillPoints.ATTRIBUTES.size())]
		driver.trace("free: allocate %s" % attribute)
		if await driver.allocate(attribute):
			report.count(&"allocate")
	if driver.run_over():
		return
	if run.stash_open and not bot.reckless:
		var bag := run.player.inventory
		if _free_roll(&"stash_deposit", 0.6):
			var slot := _random_slot(bag)
			driver.trace("free: stash_deposit %d" % slot)
			_free_done[&"stash_deposit"] = slot >= 0 or _free_done.get(&"stash_deposit", false)
			if slot >= 0 and await driver.stash_deposit(slot):
				report.count(&"stash_deposit")
		if _free_roll(&"stash_withdraw", 0.5) and run.stash_open:
			var slot := _random_slot(run.stash)
			driver.trace("free: stash_withdraw %d" % slot)
			_free_done[&"stash_withdraw"] = slot >= 0 or _free_done.get(&"stash_withdraw", false)
			if slot >= 0 and await driver.stash_withdraw(slot):
				report.count(&"stash_withdraw")
		if not _deposit_all_done and _free_roll(&"stash_deposit_all", 0.25) and run.stash_open:
			_deposit_all_done = true
			_free_done[&"stash_deposit_all"] = true
			driver.trace("free: stash_deposit_all")
			if await driver.stash_deposit_all():
				report.count(&"stash_deposit_all")
	if driver.run_over():
		return
	var inventory := run.player.inventory
	if _free_roll(&"bag_sort", 0.04):
		_free_done[&"bag_sort"] = true
		driver.trace("free: bag_sort")
		if await driver.bag_sort():
			report.count(&"bag_sort")
	if driver.run_over():
		return
	if _free_roll(&"bag_split", 0.04):
		for i in inventory.slots.size():
			var stack := inventory.stack_at(i)
			if stack != null and stack.count >= 2:
				_free_done[&"bag_split"] = true
				driver.trace("free: bag_split %d" % i)
				if await driver.bag_split(i):
					report.count(&"bag_split")
				break
	if driver.run_over():
		return
	if _free_roll(&"bag_move", 0.04):
		var from_slot := _random_slot(inventory)
		var to_slot := _empty_slot(inventory)
		driver.trace("free: bag_move %d -> %d" % [from_slot, to_slot])
		_free_done[&"bag_move"] = (from_slot >= 0 and to_slot >= 0) or _free_done.get(&"bag_move", false)
		if from_slot >= 0 and to_slot >= 0 and await driver.bag_move(from_slot, to_slot):
			report.count(&"bag_move")


## Now and then, with no hostile in view and the run at rest, one of [constant EXTRAS] through [param driver] (a tour:
## its next duty first); returns the extra played (&"" for none). Wait, rest, travel, walk, run, gear and drop play
## rounds; the others are free.
func extra(driver: AutoplayDriver) -> StringName:
	var run := driver.run
	if driver.run_over():
		return &""
	if _spec.tour:
		var duty := next_duty(driver)
		if duty != &"":
			var ok := await _play_counted(duty, driver)
			if not ok and _duty_failures.get(duty, 0) < DUTY_RETRIES:
				# A duty that failed (the travel stopped as a hostile came into view) is tried again later.
				_duty_failures[duty] = _duty_failures.get(duty, 0) + 1
				_extras_done[duty] = _extras_done.get(duty, 0) - 1
			return duty
	if not _rng.chance(EXTRA_CHANCE):
		return &""
	if not RunPlayBot.visible_hostiles(run).is_empty():
		return &""
	var start := _rng.next_int(0, EXTRAS.size())
	for i in EXTRAS.size():
		var kind := EXTRAS[(start + i) % EXTRAS.size()]
		if _extras_done.get(kind, 0) >= limit(kind, driver) or not _possible(kind, run, driver):
			continue
		await _play_counted(kind, driver)
		return kind
	return &""


## The tour's next duty through [param driver] (the first of [constant TOUR] with a way not played yet that can be
## played now), or &"" (none left, or a hostile in view).
func next_duty(driver: AutoplayDriver) -> StringName:
	var run := driver.run
	if driver.run_over() or not RunPlayBot.visible_hostiles(run).is_empty():
		return &""
	for kind: StringName in TOUR:
		if _extras_done.get(kind, 0) < driver.ways(kind) and _possible(kind, run, driver):
			return kind
	return &""


## How many times the extra [param kind] may be played in a run through [param driver]: [constant EXTRA_LIMIT], or
## once per way when the door has more.
static func limit(kind: StringName, driver: AutoplayDriver) -> int:
	return maxi(EXTRA_LIMIT, driver.ways(kind))


## The way the next play of the extra [param kind] takes through [param driver] (the rotation: the n-th play takes way
## n, modulo the door's ways).
func next_way(kind: StringName, driver: AutoplayDriver) -> int:
	return _extras_done.get(kind, 0) % maxi(1, driver.ways(kind))


# Plays [param kind] through the way its rotation is at, counts it; true when it worked.
func _play_counted(kind: StringName, driver: AutoplayDriver) -> bool:
	var way := next_way(kind, driver)
	_extras_done[kind] = _extras_done.get(kind, 0) + 1
	driver.trace("extra: %s (way %d)" % [kind, way])
	var ok := await _play_extra(kind, driver, way)
	driver.report.count(StringName("extra_%s%s" % [kind, "" if ok else "_failed"]))
	return ok


func _possible(kind: StringName, run: RunSession, driver: AutoplayDriver) -> bool:
	match kind:
		&"walk":
			return driver.mode_name() == AutoplaySpec.MODE_KEYS and not _run_directions(run).is_empty()
		&"hotbar":
			return not driver.hotbar_pick().is_empty()
		&"rest":
			return run.queries.rest_reason().is_empty()
		&"inspect":
			return false
		&"travel":
			return travel_goal(run) != RunBot.NO_CELL
		&"run":
			return not _run_directions(run).is_empty()
		&"gear":
			return gear_slot(run) >= 0
		&"drop":
			return drop_stack(run) != null
	return true


func _play_extra(kind: StringName, driver: AutoplayDriver, way: int) -> bool:
	match kind:
		&"wait":
			return await driver.act(driver.wait_intent(way)) == AutoplayDriver.DONE
		&"rest":
			return await driver.rest() == AutoplayDriver.DONE
		&"look":
			return await driver.look()
		&"map":
			return await driver.toggle_map()
		&"messages":
			return await driver.messages()
		&"help":
			return await driver.help()
		&"danger":
			return await driver.danger_map()
		&"menu":
			return await driver.escape_menu()
		&"travel":
			var goal := travel_goal(driver.run)
			return await driver.travel(goal, 0, false, way) == AutoplayDriver.DONE
		&"hotbar":
			return await driver.hotbar_binding()
		&"walk":
			var ways := _run_directions(driver.run)
			if ways.is_empty():
				return false
			return await driver.hold_walk(ways[_rng.next_int(0, ways.size())], 0.6) == AutoplayDriver.DONE
		&"run":
			var directions := _run_directions(driver.run)
			if directions.is_empty():
				return false
			var direction := directions[_rng.next_int(0, directions.size())]
			return await driver.run_toward(direction) == AutoplayDriver.DONE
		&"gear":
			return await _gear(driver)
		&"drop":
			return await _drop_and_pick_up(driver)
	return false


## Plays the Inspect extra on a visible hostile (the caller offers it while fighting: inspecting needs a hostile; a
## tour inspects at its first chance).
func maybe_inspect(driver: AutoplayDriver) -> void:
	if driver.run_over() or _extras_done.get(&"inspect", 0) >= EXTRA_LIMIT:
		return
	var first: bool = _spec.tour and _extras_done.get(&"inspect", 0) == 0
	if not _rng.chance(INSPECT_CHANCE) and not first:
		return
	if LookMode.hostile_order(driver.run).is_empty():
		return
	_extras_done[&"inspect"] = _extras_done.get(&"inspect", 0) + 1
	driver.trace("extra: inspect")
	var ok := await driver.inspect()
	driver.report.count(&"extra_inspect" if ok else &"extra_inspect_failed")


## Plays the look-at-the-nearest-enemy extra (6.2: Tab in the world, a click on the In-view row) while a hostile is in
## view (the caller offers it while fighting; a tour looks at its first chance). A moment the door cannot leave look
## mode without acting (AutoplayDriver.can_look_nearest: the mouse on a pile, the stairs or the exit door) is skipped
## without using up the extra.
func maybe_look_nearest(driver: AutoplayDriver) -> void:
	if driver.run_over() or _extras_done.get(&"look_nearest", 0) >= EXTRA_LIMIT:
		return
	var first: bool = _spec.tour and _extras_done.get(&"look_nearest", 0) == 0
	if not _rng.chance(LOOK_NEAREST_CHANCE) and not first:
		return
	if LookMode.hostile_order(driver.run).is_empty():
		return
	if not driver.can_look_nearest():
		driver.trace("extra: look_nearest waits (leaving look mode would act here)")
		return
	_extras_done[&"look_nearest"] = _extras_done.get(&"look_nearest", 0) + 1
	driver.trace("extra: look_nearest")
	var ok := await driver.look_nearest()
	driver.report.count(&"extra_look_nearest" if ok else &"extra_look_nearest_failed")


## Where the travel extra goes: the nearest open frontier (AutoplayPlayer.open_frontier), else (the floor explored) the
## first explored, empty, walkable cell 3 to 8 cells away in breadth-first order that has a travel path; NO_CELL when
## there is none.
static func travel_goal(run: RunSession) -> Vector2i:
	var frontier := AutoplayPlayer.open_frontier(run)
	if frontier != RunBot.NO_CELL:
		return frontier
	var dfloor := run.current_floor
	var start := run.player.cell
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var distance := Dir8.chebyshev(start, c)
		if distance >= 3 and run.current_floor.occupancy.at(c).is_empty() and not run.queries.travel_path(c).is_empty():
			return c
		if distance >= 8:
			continue
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if seen.has(n) or not dfloor.in_bounds(n) or not dfloor.is_explored(n) or not dfloor.is_walkable(n) \
					or not dfloor.corner_ok(c, n):
				continue
			seen[n] = true
			queue.append(n)
	return RunBot.NO_CELL


## The equipment slot the gear duty takes off and puts back on: the first worn item that grants no skill (taking a
## skill's item off would leave its hotbar binding Unavailable meanwhile) and whose take-off validates (a free bag
## slot); -1 when none. Milestone 22 step 4: and one its wearer still meets (LV17), so it can go back on.
static func gear_slot(run: RunSession) -> int:
	var hero := run.player
	if hero == null or hero.equipment == null:
		return -1
	for slot: int in hero.equipment.equipped_slots():
		var skills: Array = hero.equipment.granted_by(slot).get("skills", [])
		if not skills.is_empty():
			continue
		# Milestone 22 step 4 (DECISIONS LV17): a worn piece its wearer no longer meets could not go back on.
		if not Requirements.of_entity(hero, hero.equipment.item_in(slot)).is_empty():
			continue
		if UnequipAction.new(slot).validate(run, hero).is_empty():
			return slot
	return -1


## The bag stack the drop duty drops one of and picks up again: the last stack (slot order) that is not currency and
## whose drop validates, with nothing on the hero's cell (no pile, no feature: the pick-up must take exactly it back);
## null when none.
static func drop_stack(run: RunSession) -> ItemStack:
	var hero := run.player
	if hero == null or hero.inventory == null:
		return null
	var occupancy := run.current_floor.occupancy
	if occupancy.pile_at(hero.cell) != null or occupancy.feature_at(hero.cell) != null:
		return null
	var stacks := hero.inventory.stacks()
	for i in range(stacks.size() - 1, -1, -1):
		var stack := stacks[i]
		if stack.def == null or stack.def.is_currency:
			continue
		if DropAction.new(stack.uid, 1).validate(run, hero).is_empty():
			return stack
	return null


# The gear duty: the worn item of gear_slot taken off through the door (6.2 Unequip), then put back on (Equip).
func _gear(driver: AutoplayDriver) -> bool:
	var run := driver.run
	var slot := gear_slot(run)
	if slot < 0:
		return false
	var def := run.player.equipment.item_in(slot)
	if await driver.act(driver.intent_of(UnequipAction.new(slot))) != AutoplayDriver.DONE or driver.run_over():
		return false
	await driver.settle(10.0)
	if driver.run_over() or not RunPlayBot.visible_hostiles(run).is_empty():
		return false
	for stack: ItemStack in run.player.inventory.stacks():
		if stack.def == def:
			var wear := UseItemAction.new(stack.uid)
			if wear.validate(run, run.player).is_empty():
				return await driver.act(driver.intent_of(wear)) == AutoplayDriver.DONE
	return false


# The drop duty: one item of drop_stack dropped through the door (6.2 Drop), then picked up from the hero's cell
# (Pick up: `g`, a click on the own cell).
func _drop_and_pick_up(driver: AutoplayDriver) -> bool:
	var run := driver.run
	var stack := drop_stack(run)
	if stack == null:
		return false
	if await driver.act(driver.intent_of(DropAction.new(stack.uid, 1))) != AutoplayDriver.DONE or driver.run_over():
		return false
	await driver.settle(10.0)
	if driver.run_over() or run.current_floor.occupancy.pile_at(run.player.cell) == null:
		return false
	var pickup := PickupAction.new()
	if not pickup.validate(run, run.player).is_empty():
		return false
	return await driver.act(driver.intent_of(pickup)) == AutoplayDriver.DONE


# Whether the free command [param kind] is played now: a seeded roll of [param chance], or always for a tour that has
# not played it yet.
func _free_roll(kind: StringName, chance: float) -> bool:
	var roll := _rng.chance(chance)
	return roll or (_spec.tour and not _free_done.get(kind, false))


# The directions a run can start in (the first step is a plain move: Travel.run_toward).
static func _run_directions(run: RunSession) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in Dir8.ALL8:
		var first := run.queries.bump_action(run.player.cell + d)
		if first is MoveAction and first.validate(run, run.player).is_empty():
			out.append(d)
	return out


# A seeded occupied slot of [param inventory], or -1.
func _random_slot(inventory: Inventory) -> int:
	var used: Array[int] = []
	for i in inventory.slots.size():
		if inventory.slots[i] != null:
			used.append(i)
	if used.is_empty():
		return -1
	return used[_rng.next_int(0, used.size())]


# A seeded empty slot of [param inventory], or -1.
func _empty_slot(inventory: Inventory) -> int:
	var free: Array[int] = []
	for i in inventory.slots.size():
		if inventory.slots[i] == null:
			free.append(i)
	if free.is_empty():
		return -1
	return free[_rng.next_int(0, free.size())]
