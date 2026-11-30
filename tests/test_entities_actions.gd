extends TestCase
## The basic turn actions of M5 entities_world (ARCHITECTURE §7.2; DECISIONS G4, G5, G6, G13, G17, G20-G22, G24, G30;
## UI_DESIGN 6.12, 8.5; entities spec §8.2 items 20-25): Wait, Move with auto-pickup, Pickup, Interact (chests and
## the stash), Drop and Descend. Every refusal text and log template is pinned, since the UI shows them verbatim;
## content names come from DB, so a renamed item or prop does not break the wording checks. Runs on EntitiesWorldRun:
## shipped content with the real Experience (M6), Inventory (M8) and RunTracker (M10), so XP, level-ups, the bag and
## the summary's found items are the real ones.

const ROOM: Array[String] = [
	"#######",
	"#.#...#",
	"#.....#",
	"#.....#",
	"#######",
]
const OPEN: Array[String] = [
	"#######",
	"#.....#",
	"#.....#",
	"#.....#",
	"#######",
]

var _run: EntitiesWorldRun


func after_each() -> void:
	if _run != null:
		_run.dispose()
		_run = null


# A fresh run on [param rows] (kept for after_each).
func _make(rows: Array[String]) -> EntitiesWorldRun:
	_run = EntitiesWorldRun.make(rows)
	return _run


static func _item(item_id: StringName) -> ItemDef:
	return DB.item(item_id)


# The display name of the item [param item_id] (content may rename items; the tests pin the wording around it).
static func _name(item_id: StringName) -> String:
	return ItemPiles.item_name(DB.item(item_id))


# Fresh stacks from [param pairs], each [code][item id, count][/code].
static func _stacks(pairs: Array) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for pair: Array in pairs:
		var item_id: StringName = pair[0]
		var amount: int = pair[1]
		out.append(ItemStack.new(DB.item(item_id), amount))
	return out


# What the run summary lists for [param pairs] ([item id, count] in first-found order): RunTracker.items_found's
# entries, "Name" or "Name ×N" (UI_DESIGN 8.5 rule 4).
static func _found(pairs: Array) -> Array[String]:
	var out: Array[String] = []
	for pair: Array in pairs:
		var item_id: StringName = pair[0]
		var amount: int = pair[1]
		out.append(ItemPiles.entry_text(DB.item(item_id), amount))
	return out


# The kinds of [param events], as names (readable failure messages).
static func _kinds(events: Array[VisualEvent]) -> String:
	var names := PackedStringArray()
	for ev: VisualEvent in events:
		names.append(ev.kind_name())
	return " ".join(names)


# The texts of the LOG events of [param events].
static func _lines(events: Array[VisualEvent]) -> Array[String]:
	var out: Array[String] = []
	for ev: VisualEvent in events:
		if ev.kind == Enums.VisualKind.LOG:
			out.append(ev.text)
	return out


# The pile spawned at [param cell] with [param pairs] ([item id, count]) as world loot (not dropped by the player).
func _world_pile(cell: Vector2i, pairs: Array) -> Entity:
	return _run.spawn_id(&"prop.pile", cell, {"pile": _stacks(pairs)})


# --- Wait ---------------------------------------------------------------------------------------------------------

func test_wait_is_always_valid_and_records_nothing() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	_run.take_events()
	var wait := WaitAction.new()
	assert_eq(wait.validate(_run, hero), "")
	assert_eq(wait.validate(_run, null), "", "valid even without an actor (the AI fallback)")
	wait.execute(_run, hero)
	assert_eq(_run.take_events().size(), 0)
	assert_false(wait.ends_round())
	assert_eq(hero.cell, Vector2i(2, 2))


# --- Move ---------------------------------------------------------------------------------------------------------

func test_move_refusals() -> void:
	_make(ROOM)
	var hero := _run.spawn_player(Vector2i(2, 2))
	_run.spawn_id(&"prop.chest", Vector2i(1, 2))
	_run.spawn_id(&"enemy.goblin", Vector2i(3, 3))
	assert_eq(MoveAction.new(Vector2i(2, 1)).validate(_run, hero), "There is a wall in the way.")
	assert_eq(MoveAction.new(Vector2i(1, 1)).validate(_run, hero), "You can't squeeze between the walls.",
			"(2,1) is a wall beside the diagonal")
	assert_eq(MoveAction.new(Vector2i(3, 1)).validate(_run, hero), "You can't squeeze between the walls.")
	assert_eq(MoveAction.new(Vector2i(1, 2)).validate(_run, hero), "Something is in the way.", "the chest")
	assert_eq(MoveAction.new(Vector2i(3, 3)).validate(_run, hero), "Something is in the way.", "the goblin")
	assert_eq(MoveAction.new(Vector2i(4, 2)).validate(_run, hero), MoveAction.FAR_REASON)
	assert_eq(MoveAction.new(Vector2i(2, 2)).validate(_run, hero), MoveAction.FAR_REASON, "staying is no step")
	var pillar := _run.spawn_id(&"prop.pillar", Vector2i(5, 3))
	assert_eq(MoveAction.new(Vector2i(5, 2)).validate(_run, pillar), MoveAction.STUCK_REASON, "props never walk")
	assert_eq(MoveAction.new(Vector2i(3, 2)).validate(_run, null), MoveAction.STUCK_REASON)


func test_move_onto_non_blocking_entities_is_allowed() -> void:
	_make(ROOM)
	var hero := _run.spawn_player(Vector2i(2, 2))
	_run.spawn_id(&"prop.chest", Vector2i(1, 2))
	var corpse := _run.spawn_id(&"enemy.goblin", Vector2i(3, 2))
	corpse.life = Enums.LifeState.CORPSE
	_world_pile(Vector2i(2, 3), [[&"item.gold", 1]])
	_run.spawn_id(&"prop.stairs", Vector2i(1, 3))
	_run.spawn_id(&"prop.exit", Vector2i(3, 1))
	assert_eq(MoveAction.new(Vector2i(3, 2)).validate(_run, hero), "", "a corpse never blocks")
	assert_eq(MoveAction.new(Vector2i(2, 3)).validate(_run, hero), "", "a pile never blocks")
	assert_eq(MoveAction.new(Vector2i(1, 3)).validate(_run, hero), "",
			"the stairs never block, and the chest beside the diagonal is no wall (G13 looks at terrain)")
	assert_eq(MoveAction.new(Vector2i(3, 1)).validate(_run, hero), "You can't squeeze between the walls.",
			"the exit is free, but (2,1) is a wall beside that diagonal")


func test_move_validation_matches_can_step() -> void:
	_make(ROOM)
	var hero := _run.spawn_player(Vector2i(2, 2))
	_run.spawn_id(&"prop.chest", Vector2i(1, 2))
	_run.spawn_id(&"enemy.goblin", Vector2i(3, 3))
	var dfloor := _run.current_floor
	for y in range(-1, dfloor.height + 1):
		for x in range(-1, dfloor.width + 1):
			var to := Vector2i(x, y)
			var valid := MoveAction.new(to).validate(_run, hero) == ""
			assert_eq(valid, dfloor.can_step(hero.cell, to, hero), "move to %s" % to)


func test_move_changes_the_cell_through_occupancy_and_records_move() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	var goblin := _run.spawn_id(&"enemy.goblin", Vector2i(4, 2))
	_run.take_events()
	MoveAction.new(Vector2i(3, 2)).execute(_run, hero)
	MoveAction.new(Vector2i(5, 3)).execute(_run, goblin)
	assert_eq(hero.cell, Vector2i(3, 2))
	assert_eq(_run.current_floor.occupancy.blocker_at(Vector2i(3, 2)), hero)
	assert_null(_run.current_floor.occupancy.blocker_at(Vector2i(2, 2)))
	var events := _run.take_events()
	assert_eq(_kinds(events), "MOVE MOVE")
	assert_eq(events[0].entity_id, hero.id)
	assert_eq(events[0].from, Vector2i(2, 2))
	assert_eq(events[0].to, Vector2i(3, 2))
	assert_eq(events[1].entity_id, goblin.id)


func test_move_picks_up_everything_that_fits() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	var pile := _world_pile(Vector2i(3, 2), [[&"item.gold", 5], [&"it.dagger", 1]])
	_run.take_events()
	MoveAction.new(Vector2i(3, 2)).execute(_run, hero)
	var events := _run.take_events()
	assert_eq(_kinds(events), "MOVE PICKUP PICKUP DESPAWN LOG")
	var gold_pickup := events[1]
	assert_eq(gold_pickup.entity_id, hero.id)
	assert_eq(gold_pickup.target_id, pile.id, "the PICKUP names the pile it came from")
	assert_eq(gold_pickup.from, Vector2i(3, 2), "and the cell the items left")
	assert_eq(gold_pickup.int_value, 5)
	assert_eq(gold_pickup.text, "+5 %s" % _name(&"item.gold"), "currency reads +N (UI_DESIGN 8.3)")
	assert_eq(gold_pickup.tag, &"item.gold")
	assert_eq(gold_pickup.texture, _item(&"item.gold").icon)
	assert_eq(events[2].text, _name(&"it.dagger"))
	assert_eq(events[2].color, DB.config.rarity.color_for(_item(&"it.dagger").rarity))
	assert_eq(events[3].entity_id, pile.id)
	assert_eq(events[4].text, "You pick up: %s ×5, %s." % [_name(&"item.gold"), _name(&"it.dagger")])
	assert_eq(events[4].tag, VisualEvent.TONE_LOOT)
	assert_eq(hero.purse, 5, "currency goes into the purse (DECISIONS GU2)")
	assert_eq(hero.inventory.count_of(_item(&"item.gold")), 0, "never into the bag")
	assert_eq(hero.inventory.count_of(_item(&"it.dagger")), 1)
	assert_eq(pile.life, Enums.LifeState.REMOVED, "an emptied pile despawns")
	assert_null(_run.current_floor.occupancy.pile_at(Vector2i(3, 2)))
	assert_eq(_run.tracker.items_found, _found([[&"item.gold", 5], [&"it.dagger", 1]]),
			"world loot counts as found in the run summary (the real RunTracker)")


func test_move_with_a_full_bag_leaves_the_rest_on_the_floor() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2), 2)
	var potion := _item(&"item.healthpotion")
	hero.inventory.add(potion, 2)
	hero.inventory.add(_item(&"it.dagger"), 1)
	var pile := _world_pile(Vector2i(3, 2), [[&"item.healthpotion", 3], [&"it.gem", 4]])
	_run.take_events()
	MoveAction.new(Vector2i(3, 2)).execute(_run, hero)
	var events := _run.take_events()
	assert_eq(_kinds(events), "MOVE PICKUP LOG LOG")
	assert_eq(potion.max_stack(), 3, "fixture: the potion stacks to 3")
	assert_eq(events[1].int_value, 1, "one potion tops up the stack")
	assert_eq(events[1].text, _name(&"item.healthpotion"))
	var expected: Array[String] = [
		"You pick up: %s." % _name(&"item.healthpotion"),
		"Your bag is full: %s ×2, %s ×4 stay on the floor." % [_name(&"item.healthpotion"), _name(&"it.gem")],
	]
	assert_eq(_lines(events), expected)
	assert_eq(events[3].tag, VisualEvent.TONE_INFO)
	assert_true(pile.is_alive(), "the pile stays with what did not fit")
	assert_eq(pile.pile.size(), 2)
	assert_eq(pile.pile[0].count, 2)
	assert_eq(pile.pile[1].count, 4)
	assert_eq(hero.inventory.count_of(potion), 3)
	assert_eq(_run.current_floor.occupancy.pile_at(Vector2i(3, 2)), pile)


func test_a_full_bag_with_nothing_fitting_only_says_so() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2), 1)
	hero.inventory.add(_item(&"it.dagger"), 1)
	_world_pile(Vector2i(3, 2), [[&"it.longsword", 1]])
	_run.take_events()
	MoveAction.new(Vector2i(3, 2)).execute(_run, hero)
	var events := _run.take_events()
	assert_eq(_kinds(events), "MOVE LOG")
	assert_eq(events[1].text, "Your bag is full: %s stays on the floor." % _name(&"it.longsword"))


func test_enemies_never_pick_up() -> void:
	_make(OPEN)
	_run.spawn_player(Vector2i(1, 1))
	var goblin := _run.spawn_id(&"enemy.goblin", Vector2i(2, 2))
	var pile := _world_pile(Vector2i(3, 2), [[&"item.gold", 2]])
	_run.take_events()
	MoveAction.new(Vector2i(3, 2)).execute(_run, goblin)
	assert_eq(_kinds(_run.take_events()), "MOVE")
	assert_true(pile.is_alive())


func test_stepping_onto_a_feature_names_it() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	_run.spawn_id(&"prop.stairs", Vector2i(3, 2))
	_run.spawn_id(&"prop.exit", Vector2i(3, 3))
	var goblin := _run.spawn_id(&"enemy.goblin", Vector2i(4, 1))
	_run.take_events()
	MoveAction.new(Vector2i(3, 2)).execute(_run, hero)
	MoveAction.new(Vector2i(3, 3)).execute(_run, hero)
	MoveAction.new(Vector2i(3, 2)).execute(_run, goblin)
	var expected: Array[String] = [
		"There are stairs down here (>).",
		"The exit is here (<): you can leave the dungeon.",
	]
	assert_eq(_lines(_run.take_events()), expected, "the hero is told, the goblin is not")


func test_walking_away_from_the_stash_closes_it() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(3, 2))
	_run.spawn_id(&"prop.stash", Vector2i(3, 1))
	_run.open_stash()
	MoveAction.new(Vector2i(4, 2)).execute(_run, hero)
	assert_true(_run.stash_open, "still beside the chest (diagonally)")
	MoveAction.new(Vector2i(5, 2)).execute(_run, hero)
	assert_false(_run.stash_open, "out of reach: the session ends (G24)")
	assert_eq(_run.fake_stash_events, [true, false] as Array[bool])
	MoveAction.new(Vector2i(5, 3)).execute(_run, hero)
	assert_eq(_run.fake_stash_closes, 1, "a closed stash is not closed again")


# --- Pickup -------------------------------------------------------------------------------------------------------

func test_pickup_action() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2), 1)
	var pickup := PickupAction.new()
	assert_eq(pickup.validate(_run, hero), "There is nothing to pick up here.")
	var pile := _world_pile(Vector2i(2, 2), [[&"it.gem", 3]])
	hero.inventory.add(_item(&"it.dagger"), 1)
	assert_eq(pickup.validate(_run, hero), "Your bag is full.", "nothing of the pile fits")
	var goblin := _run.spawn_id(&"enemy.goblin", Vector2i(4, 2))
	assert_eq(pickup.validate(_run, goblin), "You can't carry items.")
	hero.inventory.remove_from(0, 1)
	assert_eq(pickup.validate(_run, hero), "")
	_run.take_events()
	pickup.execute(_run, hero)
	var events := _run.take_events()
	assert_eq(_kinds(events), "PICKUP DESPAWN LOG")
	assert_eq(events[2].text, "You pick up: %s ×3." % _name(&"it.gem"))
	assert_eq(pile.life, Enums.LifeState.REMOVED)
	assert_eq(hero.inventory.count_of(_item(&"it.gem")), 3)


# --- Interact -----------------------------------------------------------------------------------------------------

# DECISIONS UL1 (the user's item 1, 2026-11-14): a chest's items fall on its cell as a pile, so the player sees them
# glow and chooses; its gold goes to the purse at once. Before, the items went straight to the bag.
func test_opening_a_chest_drops_its_items_on_its_cell_and_grants_xp() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	var chest := _run.spawn_id(&"prop.chest", Vector2i(3, 2),
			{"loot": _stacks([[&"it.scrollfrost", 1], [&"item.gold", 3]])})
	_run.take_events()
	var interact := InteractAction.new(chest.id)
	assert_eq(interact.validate(_run, hero), "")
	interact.execute(_run, hero)
	var events := _run.take_events()
	assert_eq(_kinds(events), "LUNGE OPEN LOG PICKUP DESPAWN SPAWN")
	var bump := events[0]
	assert_eq(bump.tag, VisualEvent.BUMP_TAG)
	assert_eq(bump.from, Vector2i(2, 2))
	assert_eq(bump.to, Vector2i(3, 2))
	assert_eq(bump.target_id, chest.id)
	assert_eq(events[1].entity_id, chest.id)
	assert_eq(chest.the_name(), "the " + chest.kind.display_name.to_lower())
	assert_eq(events[2].text, "You open %s: %s, %s ×3. (+10 XP)"
			% [chest.the_name(), _name(&"it.scrollfrost"), _name(&"item.gold")], "interact_xp 10 at x1")
	assert_eq(events[2].tag, VisualEvent.TONE_LOOT)
	assert_eq(events[1].color, DB.config.rarity.color_for(_item(&"it.scrollfrost").rarity),
			"the opening sparkles in its best item's colour")
	assert_eq(events[3].target_id, chest.id)
	assert_eq(events[3].tag, &"item.gold", "only the gold flies from the chest, to the purse")
	assert_eq(events[3].from, Vector2i(3, 2))
	assert_eq(events[4].entity_id, chest.id)
	var pile := _run.current_floor.occupancy.pile_at(Vector2i(3, 2))
	assert_not_null(pile, "the items lie where the chest stood")
	assert_eq(events[5].entity_id, pile.id)
	assert_eq(pile.pile.size(), 1)
	assert_eq(pile.pile[0].def.id, &"it.scrollfrost")
	assert_true(pile.pile_own.is_empty(), "chest loot is not the player's own drop")
	assert_eq(_run.profile.xp, 10, "the real Experience credited the profile")
	assert_eq(_run.tracker.xp_gained, 10)
	assert_eq(hero.inventory.count_of(_item(&"it.scrollfrost")), 0, "the bag takes nothing until the player chooses")
	assert_eq(hero.purse, 3, "the chest's gold went into the purse (GU2)")
	assert_eq(chest.life, Enums.LifeState.REMOVED, "an opened chest is gone")
	assert_true(_run.current_floor.is_free(Vector2i(3, 2)), "a pile does not block")
	assert_eq(interact.validate(_run, hero), InteractAction.NOTHING_REASON, "it cannot be opened twice")
	assert_eq(_run.tracker.items_found, _found([[&"item.gold", 3]]), "the scroll is not found until taken")
	MoveAction.new(Vector2i(3, 2)).execute(_run, hero)
	assert_eq(hero.inventory.count_of(_item(&"it.scrollfrost")), 1, "a step onto the pile takes it (G22)")
	assert_eq(_run.tracker.items_found, _found([[&"item.gold", 3], [&"it.scrollfrost", 1]]))


func test_a_chest_of_gold_alone_drops_no_pile() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	var chest := _run.spawn_id(&"prop.chest", Vector2i(3, 2), {"loot": _stacks([[&"item.gold", 5]])})
	_run.take_events()
	InteractAction.new(chest.id).execute(_run, hero)
	var events := _run.take_events()
	assert_eq(_kinds(events), "LUNGE OPEN LOG PICKUP DESPAWN")
	assert_eq(events[1].color, CombatText.COLOR_GOLD, "gold alone sparkles gold")
	assert_null(_run.current_floor.occupancy.pile_at(Vector2i(3, 2)))
	assert_eq(hero.purse, 5)


func test_a_level_up_from_a_chest_follows_its_loot_line() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	var chest := _run.spawn_id(&"prop.chest", Vector2i(3, 2), {"loot": _stacks([[&"item.gold", 3]])})
	var progression := DB.config.progression
	assert_eq(progression.level_curve.xp_for_next(1), 1000, "fixture: level 2 needs 1,000 XP (LV5's curve, step 2)")
	_run.experience.multiplier = 100.0
	_run.take_events()
	InteractAction.new(chest.id).execute(_run, hero)
	var events := _run.take_events()
	assert_eq(_kinds(events), "LUNGE OPEN LOG PICKUP LEVEL_UP LOG DESPAWN",
			"the loot line is recorded before the grant, so the level-up follows it")
	assert_eq(events[2].text, "You open %s: %s ×3. (+1000 XP)" % [chest.the_name(), _name(&"item.gold")],
			"the XP actually granted (x100)")
	assert_eq(events[4].int_value, 2)
	assert_eq(events[4].entity_id, hero.id)
	assert_eq(events[5].text, CombatText.level_line(2, progression.skill_points_per_level))
	assert_eq(_run.profile.level, 2)


func test_a_hoard_falls_on_its_cell_with_a_full_bag_too() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2), 1)
	hero.inventory.add(_item(&"it.dagger"), 1)
	var hoard := _run.spawn_id(&"prop.hoard", Vector2i(3, 3),
			{"loot": _stacks([[&"it.longsword", 1], [&"it.gem", 2]])})
	var hoard_name := hoard.the_name()
	_run.take_events()
	InteractAction.new(hoard.id).execute(_run, hero)
	var events := _run.take_events()
	assert_eq(_kinds(events), "LUNGE OPEN LOG DESPAWN SPAWN", "no bag-full line: the items were never offered to it")
	assert_eq(events[2].text, "You open %s: %s, %s ×2. (+%d XP)"
			% [hoard_name, _name(&"it.longsword"), _name(&"it.gem"), hoard.template.interact_xp])
	var pile := _run.current_floor.occupancy.pile_at(Vector2i(3, 3))
	assert_not_null(pile, "the hoard lies where the chest stood")
	assert_eq(events[4].entity_id, pile.id)
	assert_eq(pile.pile.size(), 2)
	assert_true(pile.pile_own.is_empty(), "chest loot is not the player's own drop")
	assert_eq(hero.inventory.count_of(_item(&"it.longsword")), 0)
	assert_true(_run.tracker.items_found.is_empty(), "nothing reached the bag yet")
	hero.inventory.remove_from(0, 1)
	MoveAction.new(Vector2i(3, 3)).execute(_run, hero)
	assert_eq(hero.inventory.count_of(_item(&"it.longsword")), 1)
	assert_eq(_run.tracker.items_found, _found([[&"it.longsword", 1]]), "picked up later, the chest's loot is found")


func test_an_empty_chest_says_so() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	var chest := _run.spawn_id(&"prop.chest", Vector2i(3, 2))
	_run.take_events()
	InteractAction.new(chest.id).execute(_run, hero)
	assert_eq(_lines(_run.take_events()), ["You open %s: it is empty. (+10 XP)" % chest.the_name()] as Array[String])


func test_a_chest_opened_by_a_bagless_actor_drops_everything() -> void:
	_make(OPEN)
	_run.spawn_player(Vector2i(1, 1))
	var goblin := _run.spawn_id(&"enemy.goblin", Vector2i(2, 2))
	var chest := _run.spawn_id(&"prop.chest", Vector2i(3, 2), {"loot": _stacks([[&"it.dagger", 1]])})
	InteractAction.new(chest.id).execute(_run, goblin)
	assert_not_null(_run.current_floor.occupancy.pile_at(Vector2i(3, 2)))
	assert_eq(_run.profile.xp, 0, "only the player gains XP")
	assert_eq(_run.tracker.xp_gained, 0)


func test_bumping_the_stash_chest_opens_the_stash() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	var stash := _run.spawn_id(&"prop.stash", Vector2i(3, 1))
	_run.take_events()
	var interact := InteractAction.new(stash.id)
	assert_eq(interact.validate(_run, hero), "")
	interact.execute(_run, hero)
	var events := _run.take_events()
	assert_eq(_kinds(events), "LUNGE")
	assert_eq(events[0].tag, VisualEvent.BUMP_TAG)
	assert_eq(events[0].target_id, stash.id)
	assert_true(_run.stash_open)
	assert_eq(_run.fake_stash_events, [true] as Array[bool])
	assert_true(stash.is_alive(), "the stash chest stays")
	assert_eq(interact.validate(_run, hero), "", "an open stash can be bumped again")
	interact.execute(_run, hero)
	assert_eq(_run.fake_stash_opens, 2, "every bump asks the run, so the window re-opens on the Stash tab (UI_DESIGN 4.12)")
	var goblin := _run.spawn_id(&"enemy.goblin", Vector2i(4, 1))
	assert_eq(interact.validate(_run, goblin), "Only you can open the stash.")


func test_interaction_refusals() -> void:
	_make(ROOM)
	var hero := _run.spawn_player(Vector2i(2, 2))
	var pillar := _run.spawn_id(&"prop.pillar", Vector2i(3, 2))
	var pile := _world_pile(Vector2i(2, 3), [[&"item.gold", 1]])
	var stairs := _run.spawn_id(&"prop.stairs", Vector2i(3, 3))
	var door := _run.spawn_id(&"prop.exit", Vector2i(1, 3))
	var far_chest := _run.spawn_id(&"prop.chest", Vector2i(5, 3))
	var corner_chest := _run.spawn_id(&"prop.chest", Vector2i(1, 1))
	var goblin := _run.spawn_id(&"enemy.goblin", Vector2i(1, 2))
	assert_eq(InteractAction.new(pillar.id).validate(_run, hero), "There is nothing here to use.")
	assert_eq(InteractAction.new(pile.id).validate(_run, hero), "There is nothing here to use.")
	assert_eq(InteractAction.new(goblin.id).validate(_run, hero), "There is nothing here to use.")
	assert_eq(InteractAction.new(stairs.id).validate(_run, hero), "Step onto the stairs to go down.")
	assert_eq(InteractAction.new(door.id).validate(_run, hero), "Step onto the exit to leave the dungeon.")
	assert_eq(InteractAction.new(999).validate(_run, hero), "There is nothing here to use.")
	assert_eq(InteractAction.new(0).validate(_run, hero), "There is nothing here to use.")
	assert_eq(InteractAction.new(far_chest.id).validate(_run, hero), "%s is out of reach." % far_chest.the_name(true))
	assert_eq(InteractAction.new(corner_chest.id).validate(_run, hero), "You can't squeeze between the walls.",
			"no diagonal bump past the wall at (2,1)")
	hero.life = Enums.LifeState.CORPSE
	assert_eq(InteractAction.new(far_chest.id).validate(_run, hero), InteractAction.UNABLE_REASON)


# --- Drop ---------------------------------------------------------------------------------------------------------

func test_drop_validation() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	hero.inventory.add(_item(&"item.healthpotion"), 2)
	var uid := hero.inventory.stack_at(0).uid
	assert_eq(DropAction.new(uid, 1).validate(_run, hero), "")
	assert_eq(DropAction.new(uid, 2).validate(_run, hero), "")
	assert_eq(DropAction.new(uid, 0).validate(_run, hero), "Choose how many to drop.")
	assert_eq(DropAction.new(uid, 3).validate(_run, hero), "You only have 2.")
	assert_eq(DropAction.new(uid + 1000, 1).validate(_run, hero), "That item is not in your bag.")
	var goblin := _run.spawn_id(&"enemy.goblin", Vector2i(4, 2))
	assert_eq(DropAction.new(uid, 1).validate(_run, goblin), "You have nothing to drop.")


func test_drops_land_in_the_pile_of_the_actor_cell() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	var potion := _item(&"item.healthpotion")
	hero.inventory.add(potion, 3)
	var uid := hero.inventory.stack_at(0).uid
	_run.take_events()
	DropAction.new(uid, 2).execute(_run, hero)
	var first := _run.current_floor.occupancy.pile_at(Vector2i(2, 2))
	assert_not_null(first)
	assert_eq(first.pile[0].count, 2)
	assert_eq(hero.inventory.count_of(potion), 1, "exactly what landed left the bag")
	var events := _run.take_events()
	assert_eq(_kinds(events), "SPAWN LOG")
	assert_eq(events[0].entity_id, first.id)
	assert_eq(events[1].text, "You drop: %s ×2." % _name(&"item.healthpotion"))
	assert_eq(events[1].tag, VisualEvent.TONE_LOOT)
	assert_eq(first.pile_own.get(&"item.healthpotion", 0), 2, "marked as the player's own drop")
	DropAction.new(uid, 1).execute(_run, hero)
	events = _run.take_events()
	assert_eq(_kinds(events), "DESPAWN SPAWN LOG", "the pile is replaced by one holding both")
	assert_eq(events[0].entity_id, first.id)
	assert_eq(first.life, Enums.LifeState.REMOVED)
	var merged := _run.current_floor.occupancy.pile_at(Vector2i(2, 2))
	assert_eq(events[1].entity_id, merged.id)
	assert_eq(merged.pile.size(), 1, "one stack per item")
	assert_eq(merged.pile[0].count, 3, "counts may exceed the max stack on the floor")
	assert_eq(merged.pile_own.get(&"item.healthpotion", 0), 3)
	assert_eq(events[2].text, "You drop: %s." % _name(&"item.healthpotion"))
	assert_eq(hero.inventory.find_uid(uid), -1, "the emptied slot gave its stack away")


func test_drops_never_hide_under_the_stairs_or_the_door() -> void:
	_make([
		"######",
		"#....#",
		"#....#",
		"######",
	])
	var hero := _run.spawn_player(Vector2i(2, 1))
	_run.spawn_id(&"prop.stairs", Vector2i(2, 1))
	_run.spawn_id(&"prop.exit", Vector2i(3, 1))
	_run.spawn_id(&"prop.pillar", Vector2i(1, 1))
	hero.inventory.add(_item(&"it.dagger"), 1)
	DropAction.new(hero.inventory.stack_at(0).uid, 1).execute(_run, hero)
	var dfloor := _run.current_floor
	assert_null(dfloor.occupancy.pile_at(Vector2i(2, 1)), "not under the stairs")
	assert_null(dfloor.occupancy.pile_at(Vector2i(3, 1)), "not under the door (east, first in ALL8 order)")
	assert_not_null(dfloor.occupancy.pile_at(Vector2i(1, 2)),
			"the first free non-feature cell in breadth-first ALL8 order (west holds a pillar)")


func test_landing_cell_search() -> void:
	_make([
		"#######",
		"#.#...#",
		"#.....#",
		"#######",
	])
	var dfloor := _run.current_floor
	assert_eq(ItemPiles.landing_cell(dfloor, Vector2i(2, 2)), Vector2i(2, 2), "no feature: the origin")
	_run.spawn_id(&"prop.stairs", Vector2i(1, 2))
	_run.spawn_id(&"prop.chest", Vector2i(2, 2))
	assert_eq(ItemPiles.landing_cell(dfloor, Vector2i(1, 2)), Vector2i(1, 1),
			"E holds a chest, NE is a wall, N is free")
	_run.spawn_id(&"prop.exit", Vector2i(3, 2))
	_run.spawn_id(&"prop.pillar", Vector2i(1, 1))
	assert_eq(ItemPiles.landing_cell(dfloor, Vector2i(1, 2)), Vector2i(4, 2),
			"items roll past the chest and the door; (3,1) is skipped from the chest's cell (the diagonal cuts the"
			+ " wall corner at (2,1)), so east of the door comes first")
	assert_eq(ItemPiles.landing_cell(null, Vector2i(4, 4)), Vector2i(4, 4))


func test_re_picking_your_own_drop_is_not_counted_as_found() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	var gem := _item(&"it.gem")
	hero.inventory.add(gem, 2)
	DropAction.new(hero.inventory.stack_at(0).uid, 2).execute(_run, hero)
	MoveAction.new(Vector2i(3, 2)).execute(_run, hero)
	ItemPiles.drop(_run, Vector2i(2, 2), _stacks([[&"it.gem", 3]]))  # world gems join the player's pile
	MoveAction.new(Vector2i(2, 2)).execute(_run, hero)
	assert_eq(hero.inventory.count_of(gem), 5)
	assert_eq(_run.tracker.items_found, _found([[&"it.gem", 3]]), "only the world's 3 gems are found")


func test_drop_without_valid_stacks_spawns_nothing() -> void:
	_make(OPEN)
	_run.take_events()
	assert_null(ItemPiles.drop(_run, Vector2i(2, 2), _stacks([[&"item.gold", 0]])))
	assert_eq(_run.take_events().size(), 0)


func test_a_drop_onto_a_pile_keeps_what_the_player_saw() -> void:
	# Review fix: the merged pile replaces the old one, and must inherit Entity.seen, or a pile the player saw would
	# stop counting as loot left behind (UI_DESIGN 4.18) once something dropped onto it out of view.
	_make(OPEN)
	_run.spawn_player(Vector2i(1, 1))
	var seen_pile := _world_pile(Vector2i(4, 3), [[&"it.dagger", 1]])
	seen_pile.seen = true
	var hidden_pile := _world_pile(Vector2i(5, 1), [[&"it.dagger", 1]])
	var merged := ItemPiles.drop(_run, Vector2i(4, 3), _stacks([[&"item.gold", 4]]))
	assert_eq(seen_pile.life, Enums.LifeState.REMOVED, "fixture: the old pile was replaced")
	assert_true(merged.seen, "the replacement is still known to the player")
	assert_eq(merged.pile.size(), 2)
	var still_hidden := ItemPiles.drop(_run, Vector2i(5, 1), _stacks([[&"item.gold", 1]]))
	assert_eq(hidden_pile.life, Enums.LifeState.REMOVED)
	assert_false(still_hidden.seen, "an unseen pile stays unseen")
	var fresh := ItemPiles.drop(_run, Vector2i(3, 2), _stacks([[&"item.gold", 1]]))
	assert_false(fresh.seen, "a new pile is seen only at the next field-of-view update")


func test_currency_pickups_are_drawn_in_gold() -> void:
	# Review fix (UI_DESIGN 8.3): "+3 Gold" flies in the gold token, other items in their rarity colour.
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	var chest := _run.spawn_id(&"prop.chest", Vector2i(3, 2),
			{"loot": _stacks([[&"item.gold", 3], [&"it.longsword", 1]])})
	_run.take_events()
	InteractAction.new(chest.id).execute(_run, hero)
	var pickups: Array[VisualEvent] = []
	for ev: VisualEvent in _run.take_events():
		if ev.kind == Enums.VisualKind.PICKUP:
			pickups.append(ev)
	# DECISIONS UL1: the chest's sword falls on its cell; the step onto it picks it up (G22).
	MoveAction.new(Vector2i(3, 2)).execute(_run, hero)
	for ev: VisualEvent in _run.take_events():
		if ev.kind == Enums.VisualKind.PICKUP:
			pickups.append(ev)
	assert_eq(pickups.size(), 2)
	assert_eq(pickups[0].text, "+3 %s" % _name(&"item.gold"))
	assert_eq(pickups[0].color, CombatText.COLOR_GOLD)
	assert_eq(pickups[1].color, DB.config.rarity.color_for(_item(&"it.longsword").rarity))


func test_a_death_drop_on_the_stairs_rolls_along_the_corridor() -> void:
	# The contract DeathService can rely on (G22): a goblin dies on the stairs at a corridor's end with the hero beside
	# it, and a sealed room lies behind the wall. The gold rolls past the hero along the corridor; a Chebyshev ring
	# scan would put it in the room behind the wall.
	_make([
		"#######",
		"#.....#",
		"#######",
		"#.....#",
		"#######",
	])
	_run.spawn_player(Vector2i(2, 3))
	_run.spawn_id(&"prop.stairs", Vector2i(1, 3))
	var on_stairs := _run.spawn_id(&"enemy.goblin", Vector2i(1, 3))
	var pile := ItemPiles.drop(_run, on_stairs.cell, _stacks([[&"item.gold", 4]]))
	assert_eq(pile.cell, Vector2i(3, 3))
	var elsewhere := _run.spawn_id(&"enemy.goblin", Vector2i(4, 3))
	var under := ItemPiles.drop(_run, elsewhere.cell, _stacks([[&"item.gold", 2]]))
	assert_eq(under.cell, Vector2i(4, 3), "off the features, a drop lands under the dying entity, which still stands there")


func test_items_sharing_an_id_share_a_stack_on_the_floor() -> void:
	var gold := _item(&"item.gold")
	var twin := gold.duplicate() as ItemDef
	assert_true(ItemPiles.same_item(gold, twin), "a duplicated definition is the same item (its id)")
	assert_false(ItemPiles.same_item(gold, _item(&"it.dagger")))
	assert_false(ItemPiles.same_item(gold, null))
	assert_false(ItemPiles.same_item(ItemDef.new(), ItemDef.new()), "two id-less definitions are different items")
	var list: Array[ItemStack] = []
	ItemPiles.merge_stack(list, ItemStack.new(gold, 2))
	ItemPiles.merge_stack(list, ItemStack.new(twin, 3))
	ItemPiles.merge_stack(list, ItemStack.new(gold, 0))
	ItemPiles.merge_stack(list, null)
	assert_eq(list.size(), 1, "one stack per item")
	assert_eq(list[0].count, 5)


# --- Descend ------------------------------------------------------------------------------------------------------

func test_descend_rules() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	var descend := DescendAction.new()
	assert_true(descend.ends_round())
	assert_eq(descend.validate(_run, hero), "There are no stairs here.")
	_run.spawn_id(&"prop.stairs", Vector2i(2, 2))
	assert_eq(descend.validate(_run, hero), "")
	_run.fake_descend_allowed = false
	assert_eq(descend.validate(_run, hero), DescendAction.CANNOT_REASON)
	_run.fake_descend_allowed = true
	assert_false(_run.pending_descend)
	_run.take_events()
	descend.execute(_run, hero)
	assert_true(_run.pending_descend, "the turn system descends after the action (§7.10)")
	assert_eq(_run.take_events().size(), 0, "a descend records nothing itself")


func test_descend_accepts_the_floor_stairs_cell() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(4, 3))
	_run.current_floor.has_stairs = true
	_run.current_floor.stairs = Vector2i(4, 3)
	assert_eq(DescendAction.new().validate(_run, hero), "")
	assert_true(DescendAction.on_stairs(_run.current_floor, hero))
	_run.current_floor.has_stairs = false
	assert_eq(DescendAction.new().validate(_run, hero), "There are no stairs here.")


# --- Every action -------------------------------------------------------------------------------------------------

func test_validation_never_changes_anything() -> void:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(2, 2))
	hero.inventory.add(_item(&"item.healthpotion"), 2)
	var chest := _run.spawn_id(&"prop.chest", Vector2i(3, 2), {"loot": _stacks([[&"item.gold", 4]])})
	var stash := _run.spawn_id(&"prop.stash", Vector2i(1, 1))
	_world_pile(Vector2i(2, 2), [[&"it.dagger", 1]])
	_run.spawn_id(&"prop.stairs", Vector2i(2, 2))
	_run.take_events()
	var uid := hero.inventory.stack_at(0).uid
	var actions: Array[Action] = [
		WaitAction.new(), MoveAction.new(Vector2i(2, 3)), InteractAction.new(chest.id), InteractAction.new(stash.id),
		PickupAction.new(), DropAction.new(uid, 1), DescendAction.new(),
	]
	for action: Action in actions:
		var action_script: Script = action.get_script()
		assert_eq(action.validate(_run, hero), "", "fixture: %s is valid" % action_script.get_global_name())
		action.validate(_run, hero)
	assert_eq(_run.recorder.event_count(), 0, "no event")
	assert_eq(hero.cell, Vector2i(2, 2))
	assert_eq(hero.inventory.count_of(_item(&"item.healthpotion")), 2)
	assert_eq(chest.loot.size(), 1)
	assert_true(chest.is_alive())
	assert_eq(_run.current_floor.occupancy.pile_at(Vector2i(2, 2)).pile.size(), 1)
	assert_false(_run.stash_open)
	assert_false(_run.pending_descend)
	assert_eq(_run.profile.xp, 0)


func test_a_scripted_sequence_is_reproducible() -> void:
	var first := _scripted_play()
	var second := _scripted_play()
	assert_true(first.length() > 200, "the script produced a transcript")
	assert_eq(second, first, "same actions, same ids, events, piles and bag")


# Plays a fixed sequence on a fresh run and returns its transcript (events, then the final world), without uids,
# which come from a process-wide counter.
func _scripted_play() -> String:
	_make(OPEN)
	var hero := _run.spawn_player(Vector2i(1, 1), 3)
	var chest := _run.spawn_id(&"prop.chest", Vector2i(3, 1),
			{"loot": _stacks([[&"item.gold", 5], [&"it.dagger", 1], [&"it.longsword", 1]])})
	_world_pile(Vector2i(2, 2), [[&"item.healthpotion", 2], [&"it.scrollfrost", 1]])
	_run.spawn_id(&"prop.stairs", Vector2i(4, 2))
	_run.spawn_id(&"enemy.goblin", Vector2i(5, 3))
	var steps: Array[Action] = [
		MoveAction.new(Vector2i(2, 2)),
		InteractAction.new(chest.id),
		MoveAction.new(Vector2i(3, 2)),
		MoveAction.new(Vector2i(4, 2)),
	]
	for action: Action in steps:
		assert_eq(action.validate(_run, hero), "")
		action.execute(_run, hero)
	var drop := DropAction.new(_potion_uid(hero), 1)
	assert_eq(drop.validate(_run, hero), "")
	drop.execute(_run, hero)
	var parts := PackedStringArray()
	for ev: VisualEvent in _run.take_events():
		parts.append(str(ev))
	for e: Entity in _run.registry.live():
		var contents := PackedStringArray()
		for stack: ItemStack in e.pile:
			contents.append("%s x%d" % [stack.def.id, stack.count])
		parts.append("#%d %s %s [%s]" % [e.id, e.template.id, e.cell, ", ".join(contents)])
	for stack: ItemStack in hero.inventory.slots:
		parts.append("bag: %s" % ("-" if stack == null else "%s x%d" % [stack.def.id, stack.count]))
	_run.dispose()
	_run = null
	return "\n".join(parts)


# The uid of the hero's potion stack.
static func _potion_uid(hero: Entity) -> int:
	for stack: ItemStack in hero.inventory.slots:
		if stack != null and stack.def.id == &"item.healthpotion":
			return stack.uid
	return 0


# --- Item text ----------------------------------------------------------------------------------------------------

func test_item_texts_follow_the_log_rules() -> void:
	var gold := _item(&"item.gold")
	var dagger := _item(&"it.dagger")
	var gold_name := _name(&"item.gold")
	var dagger_name := _name(&"it.dagger")
	assert_eq(ItemPiles.entry_text(dagger, 1), dagger_name)
	assert_eq(ItemPiles.entry_text(gold, 3), gold_name + " ×3")
	assert_true(gold.is_currency, "fixture: gold is currency")
	assert_eq(ItemPiles.pickup_label(gold, 3), "+3 " + gold_name)
	assert_eq(ItemPiles.pickup_label(dagger, 2), dagger_name + " ×2")
	var entries: Array[Dictionary] = [
		{"def": dagger, "count": 1}, {"def": gold, "count": 2}, {"def": dagger, "count": 1}, {"def": gold, "count": 0},
	]
	assert_eq(ItemPiles.list_text(entries), "%s ×2, %s ×2" % [dagger_name, gold_name],
			"same items summed, first-appearance order")
	assert_eq(ItemPiles.bag_full_line(_stacks([[&"it.dagger", 1]])),
			"Your bag is full: %s stays on the floor." % dagger_name)
	var nameless := ItemDef.new()
	nameless.id = &"it.test"
	assert_eq(ItemPiles.item_name(nameless), "it.test", "no display name: the id")
