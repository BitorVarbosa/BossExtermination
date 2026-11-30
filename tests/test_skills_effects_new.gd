extends TestCase
## The content update's skill effects (DECISIONS CU19, CU26; ARCHITECTURE §35.3; UI_DESIGN 28.1, 28.4) through the real
## damage pipeline (SkillsRealWorld): draining and a share of the target's health on DealDamageEffect, restoring mana,
## revealing the floor, cures, the deterministic teleports, the pull and Sublimation of Blood, with their refusals and
## their tooltip lines.

## A room with a 3 x 3 block of rock inside: its centre (5, 4) touches no floor cell.
const ROCK_ROOM: Array[String] = [
	"###########",
	"#.........#",
	"#.........#",
	"#...###...#",
	"#...###...#",
	"#...###...#",
	"#.........#",
	"#.........#",
	"###########",
]

var _world: SkillsRealWorld


func before_each() -> void:
	_world = SkillsRealWorld.create()


func after_each() -> void:
	if _world != null:
		_world.dispose()
		_world = null
	super.after_each()


func test_a_draining_hit_heals_its_caster_a_share_of_the_damage() -> void:
	var hero := _world.spawn_player(Vector2i(2, 2))
	var goblin := _world.monster("Goblin", Vector2i(3, 2), 50.0)
	hero.stats.hp.damage(20.0)
	var drain := _hit(10.0, &"element.shadow")
	drain.heal_fraction = 0.5
	var skill := _learn(hero, _bolt("Drain", [drain]))
	var hp_before := hero.stats.hp.current
	assert_eq(_world.cast(hero, skill, goblin.cell), "")
	var lost := 50.0 - goblin.stats.hp.current
	assert_true(lost > 0.0)
	assert_near(hero.stats.hp.current - hp_before, lost * 0.5, 0.001, "half the damage dealt")
	assert_true(SkillsRealWorld.log_texts(_world.flat()).has("You heal %s." % SkillText.amount(lost * 0.5)))
	assert_eq(drain.describe(), "10 Shadow damage. Heals you for half the damage.")


func test_a_share_of_health_ignores_scaling_and_the_preview_agrees() -> void:
	var hero := _world.spawn_player(Vector2i(2, 2))
	var ogre := _world.monster("Ogre", Vector2i(3, 2), 40.0)
	var agony := _hit(0.0, &"element.shadow")
	agony.percent_of_health = 0.25
	agony.can_crit = false
	var skill := _learn(hero, _bolt("Agony", [agony]))
	assert_near(_world.run.damage.preview(hero, skill, ogre).x, 10.0, 0.001, "the preview: a quarter of 40")
	assert_eq(_world.cast(hero, skill, ogre.cell), "")
	assert_near(ogre.stats.hp.current, 30.0, 0.001, "a quarter of its health, whatever the caster's Intellect")
	assert_eq(agony.describe(), "A quarter of its health as Shadow damage.")
	var third := _hit(0.0, &"element.shadow")
	third.percent_of_health = 1.0 / 3.0
	assert_eq(third.describe(), "A third of its health as Shadow damage.")


func test_restore_mana_shows_the_gain_and_refuses_at_full_mana() -> void:
	var hero := _world.spawn_player(Vector2i(2, 2))
	var restore := RestoreManaEffect.new()
	restore.amount = 5.0
	var skill := _learn(hero, SkillsWorld.self_skill("Channel", SkillsWorld.chain([restore])))
	assert_eq(_world.cast(hero, skill, hero.cell), RestoreManaEffect.FULL_MANA, "nothing to restore")
	hero.stats.mana.damage(8.0)
	var before := hero.stats.mana.current
	assert_eq(_world.cast(hero, skill, hero.cell), "")
	assert_near(hero.stats.mana.current - before, 5.0, 0.001)
	var numbers := SkillsWorld.of_kind(_world.flat(), Enums.VisualKind.NUMBER)
	assert_eq(numbers.size(), 1)
	assert_eq(numbers[0].text, "+")
	assert_eq(numbers[0].color, RestoreManaEffect.MANA_COLOR)
	assert_eq(restore.describe(), "Restores 5 mana.")


func test_magic_mapping_explores_the_layout_once() -> void:
	_world.dispose()
	_world = SkillsRealWorld.create(ROCK_ROOM)
	var hero := _world.spawn_player(Vector2i(1, 1))
	var reveal := RevealFloorEffect.new()
	var skill := _learn(hero, SkillsWorld.self_skill("Map", SkillsWorld.chain([reveal])))
	assert_false(_world.dfloor.is_explored(Vector2i(9, 7)))
	assert_eq(_world.cast(hero, skill, hero.cell), "")
	assert_true(_world.dfloor.is_explored(Vector2i(9, 7)), "a far floor cell")
	assert_true(_world.dfloor.is_explored(Vector2i(0, 0)), "the border wall beside the floor")
	assert_true(_world.dfloor.is_explored(Vector2i(4, 3)), "the rock block's rim")
	assert_false(_world.dfloor.is_explored(Vector2i(5, 4)), "rock that touches no floor stays unknown")
	assert_true(SkillsRealWorld.log_texts(_world.flat()).has(RevealFloorEffect.LINE))
	assert_eq(_world.cast(hero, skill, hero.cell), RevealFloorEffect.ALREADY_MAPPED)
	assert_eq(reveal.describe(), "Reveals the floor.")


func test_cures_take_what_they_name() -> void:
	var hero := _world.spawn_player(Vector2i(2, 2))
	var burn := DB.get_def(&"cond.burn") as ConditionDef
	var poisoned := DB.get_def(&"cond.poisoned") as ConditionDef
	var enraged := DB.get_def(&"cond.enraged") as ConditionDef
	var cure_all := CleanseConditionsEffect.new()
	var all_skill := _learn(hero, SkillsWorld.self_skill("Cleanse", SkillsWorld.chain([cure_all])))
	assert_eq(_world.cast(hero, all_skill, hero.cell), CleanseConditionsEffect.NOTHING_TO_CURE)
	hero.conditions.apply(burn, 2)
	hero.conditions.apply(poisoned, 2)
	hero.conditions.apply(enraged, 1)
	assert_eq(_world.cast(hero, all_skill, hero.cell), "")
	assert_eq(hero.conditions.stacks_of(burn), 0)
	assert_eq(hero.conditions.stacks_of(poisoned), 0)
	assert_eq(hero.conditions.stacks_of(enraged), 1, "a buff is not harmful")
	var cure_poison := CleanseConditionsEffect.new()
	cure_poison.condition = poisoned
	var one_skill := _learn(hero, SkillsWorld.self_skill("Cure Poison", SkillsWorld.chain([cure_poison])))
	hero.conditions.apply(burn, 1)
	assert_eq(_world.cast(hero, one_skill, hero.cell), CleanseConditionsEffect.NOTHING_TO_CURE, "no poison to cure")
	hero.conditions.apply(poisoned, 1)
	assert_eq(_world.cast(hero, one_skill, hero.cell), "")
	assert_eq(hero.conditions.stacks_of(poisoned), 0)
	assert_eq(hero.conditions.stacks_of(burn), 1, "only the named condition")
	assert_eq(cure_all.describe(), "Cures every harmful condition.")
	assert_eq(cure_poison.describe(), "Cures Poisoned.")


func test_a_teleport_lands_farthest_from_the_nearest_foe_by_rule() -> void:
	var hero := _world.spawn_player(Vector2i(2, 2))
	var goblin := _world.monster("Goblin", Vector2i(3, 2))
	var away := TeleportEffect.new()
	away.radius = 4
	var skill := _learn(hero, SkillsWorld.self_skill("Blink Away", SkillsWorld.chain([away])))
	assert_eq(_world.cast(hero, skill, hero.cell), "")
	assert_eq(hero.cell, Vector2i(1, 6), "4 from the goblin; the first such cell in row order")
	var events := _world.events()
	assert_eq(SkillsWorld.of_kind(events, Enums.VisualKind.TELEPORT).size(), 1)
	assert_true(SkillsRealWorld.log_texts(events).has("You blink away."))
	var other := TeleportEffect.new()
	other.radius = 3
	other.move_target = true
	var banish := _learn(hero, _bolt("Teleport Other", [other]))
	var start := goblin.cell
	assert_eq(_world.cast(hero, banish, goblin.cell), "")
	assert_ne(goblin.cell, start)
	assert_true(Dir8.chebyshev(goblin.cell, start) <= 3)
	assert_true(SkillsRealWorld.log_texts(_world.events()).has("The Goblin vanishes."))
	assert_true(other.is_offensive())
	assert_eq(away.describe(), "Teleports you away · up to 4 cells.")
	assert_eq(other.describe(), "Teleports the target away · up to 3 cells.")


func test_a_teleport_is_the_same_on_every_run() -> void:
	var landings: Array[Vector2i] = []
	for i in 2:
		var world := SkillsRealWorld.create(SkillsWorld.OPEN_ROOM, 1000 + i)
		var hero := world.spawn_player(Vector2i(4, 4))
		world.monster("Rat", Vector2i(5, 4))
		world.monster("Bat", Vector2i(2, 6))
		landings.append(TeleportEffect.landing(world.dfloor, hero, 3))
		world.dispose()
	assert_eq(landings[0], landings[1], "no draw: the rule alone picks the cell")


func test_a_pull_draws_targets_towards_the_aim_without_entering_it() -> void:
	var hero := _world.spawn_player(Vector2i(1, 4))
	var near := _world.monster("Rat", Vector2i(6, 4))
	var far := _world.monster("Bat", Vector2i(6, 6))
	var pull := PullEffect.new()
	pull.distance = 2
	var skill := _learn(hero, SkillsWorld.make_skill("Gravitas", Enums.TargetMode.CELL, 6, true,
		SkillsWorld.radius(2), SkillsWorld.chain([pull])))
	assert_eq(_world.cast(hero, skill, Vector2i(4, 4)), "")
	assert_eq(near.cell, Vector2i(5, 4), "one step, then the aim stops it")
	assert_eq(far.cell, Vector2i(5, 5), "diagonally in")
	var moves := SkillsWorld.of_kind(_world.events(), Enums.VisualKind.MOVE)
	assert_eq(moves.size(), 2)
	for move: VisualEvent in moves:
		assert_eq(move.tag, PushEffect.PUSHED_TAG, "a forced move")
		assert_eq(move.target_id, hero.id)
	assert_eq(pull.describe(), "Pulls 2.")


func test_sublimation_trades_health_for_mana() -> void:
	var hero := _world.spawn_player(Vector2i(2, 2))
	var trade := HealthToManaEffect.new()
	trade.health = 8.0
	trade.mana = 6.0
	var skill := _learn(hero, SkillsWorld.self_skill("Sublimation", SkillsWorld.chain([trade])))
	assert_eq(_world.cast(hero, skill, hero.cell), RestoreManaEffect.FULL_MANA)
	hero.stats.mana.damage(10.0)
	var hp := hero.stats.hp.current
	var mana := hero.stats.mana.current
	assert_eq(_world.cast(hero, skill, hero.cell), "")
	assert_near(hero.stats.hp.current, hp - 8.0, 0.001)
	assert_near(hero.stats.mana.current, mana + 6.0, 0.001)
	assert_true(SkillsRealWorld.log_texts(_world.flat()).has("You turn 8 health into 6 mana."))
	hero.stats.hp.damage(hero.stats.hp.current - 8.0)
	assert_eq(_world.cast(hero, skill, hero.cell), HealthToManaEffect.TOO_HURT, "it never kills")
	assert_eq(trade.describe(), "Turns 8 health into 6 mana.")


func _learn(hero: Entity, skill: SkillDef) -> SkillDef:
	hero.skills.learn(skill)
	return skill


func _bolt(label: String, effects: Array) -> SkillDef:
	return SkillsWorld.make_skill(label, Enums.TargetMode.ENTITY, 6, true, SingleCellAoe.new(),
		SkillsWorld.chain(effects))


static func _hit(base: float, element_id: StringName) -> DealDamageEffect:
	return SkillsWorld.hit(base, DB.get_def(element_id) as ElementDef, 1, true)
