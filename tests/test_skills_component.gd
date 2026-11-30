extends TestCase
## SkillsComponent (ARCHITECTURE §5.3; skills spec §2.20-2.23, §3.10-3.11, §8.2 items 1-3 and 29-32): refcounted
## availability in acquisition order, the basic attack and its override, learned skills, and cooldowns as ready
## rounds (DECISIONS G3: a cast with cooldown C on round r is ready again on round r + C + 1), with their signals.

var _counts: Dictionary = {}


func before_each() -> void:
	_counts = {}


func _skill(label: String, cooldown: int = 0) -> SkillDef:
	return SkillsWorld.self_skill(label, SkillsWorld.chain([SkillsWorld.heal(1.0)]), 0, cooldown)


func _listen(component: SkillsComponent) -> void:
	for signal_name: StringName in [&"available_changed", &"basic_changed", &"cooldowns_changed", &"learned_changed"]:
		_counts[signal_name] = 0
		component.connect(signal_name, _count.bind(signal_name))


func _count(signal_name: StringName) -> void:
	_counts[signal_name] = int(_counts[signal_name]) + 1


func test_the_default_basic_leads_and_is_the_basic_attack() -> void:
	var fists := _skill("Fists")
	var skills := SkillsComponent.new(fists)
	assert_true(skills.default_basic == fists)
	assert_true(skills.basic_attack() == fists)
	assert_eq(skills.available().size(), 1)
	assert_true(skills.available()[0] == fists, "the default basic is available first")
	assert_true(skills.is_available(fists))
	var empty := SkillsComponent.new()
	assert_null(empty.basic_attack())
	assert_true(empty.available().is_empty())


func test_availability_is_refcounted_and_signals_only_on_transitions() -> void:
	var skills := SkillsComponent.new()
	_listen(skills)
	var fireball := _skill("Fireball")
	skills.add_available(fireball)
	skills.add_available(fireball)
	assert_eq(_counts[&"available_changed"], 1, "0 -> 1 only")
	skills.remove_available(fireball)
	assert_true(skills.is_available(fireball), "one source left")
	assert_eq(_counts[&"available_changed"], 1)
	skills.remove_available(fireball)
	assert_false(skills.is_available(fireball))
	assert_eq(_counts[&"available_changed"], 2, "1 -> 0")
	skills.remove_available(fireball)
	skills.add_available(null)
	skills.remove_available(null)
	assert_eq(_counts[&"available_changed"], 2, "a removal without sources and nulls are ignored")


func test_available_keeps_acquisition_order_and_a_re_add_goes_last() -> void:
	var fists := _skill("Fists")
	var a := _skill("A")
	var b := _skill("B")
	var c := _skill("C")
	var skills := SkillsComponent.new(fists)
	skills.add_available(a)
	skills.add_available(b)
	skills.add_available(c)
	assert_eq(_names(skills.available()), ["Fists", "A", "B", "C"])
	skills.remove_available(a)
	skills.add_available(a)
	assert_eq(_names(skills.available()), ["Fists", "B", "C", "A"])
	var copy := skills.available()
	copy.clear()
	assert_eq(skills.available().size(), 4, "available() returns a copy")


func test_the_basic_override_wins_and_signals_changes_only() -> void:
	var fists := _skill("Fists")
	var sword := _skill("Sword Strike")
	var skills := SkillsComponent.new(fists)
	_listen(skills)
	skills.set_basic_override(sword)
	assert_true(skills.basic_attack() == sword)
	assert_eq(_counts[&"basic_changed"], 1)
	skills.set_basic_override(sword)
	assert_eq(_counts[&"basic_changed"], 1, "the same override changes nothing")
	assert_true(skills.is_available(sword), "the basic attack is always available, even without a source")
	assert_false(sword in skills.available(), "the override does not touch the available list")
	skills.set_basic_override(null)
	assert_true(skills.basic_attack() == fists, "clearing the override falls back to the default")
	assert_eq(_counts[&"basic_changed"], 2)
	assert_false(skills.is_available(sword))


func test_replacing_the_default_basic_moves_its_source() -> void:
	var fists := _skill("Fists")
	var claws := _skill("Claws")
	var skills := SkillsComponent.new(fists)
	_listen(skills)
	skills.default_basic = claws
	assert_true(skills.basic_attack() == claws)
	assert_false(skills.is_available(fists))
	assert_eq(_names(skills.available()), ["Claws"])
	assert_eq(_counts[&"basic_changed"], 1)


func test_learn_and_knows() -> void:
	var skills := SkillsComponent.new()
	_listen(skills)
	var heal := _skill("Heal")
	assert_true(skills.learn(heal))
	assert_true(skills.knows(heal))
	assert_true(skills.is_available(heal), "learning makes it available")
	assert_eq(_counts[&"learned_changed"], 1)
	assert_false(skills.learn(heal), "already known")
	assert_false(skills.learn(null))
	assert_eq(_counts[&"learned_changed"], 1)
	var twin := _skill("Heal")
	assert_true(skills.knows(twin), "another definition with the same id counts as known")
	var gear := _skill("Fireball")
	skills.add_available(gear)
	assert_false(skills.knows(gear), "a gear grant is not learned")
	assert_true(skills.learn(gear), "a book still teaches a granted skill for good")
	assert_eq(_names(skills.learned()), ["Heal", "Fireball"])
	skills.remove_available(gear)
	assert_true(skills.is_available(gear), "the learned source remains after the gear goes")


func test_a_cooldown_cast_on_round_r_is_ready_on_r_plus_c_plus_1() -> void:
	var fireball := _skill("Fireball", 2)
	var skills := SkillsComponent.new()
	_listen(skills)
	assert_eq(skills.cooldown_left(fireball, 5), 0, "never cast: ready")
	skills.start_cooldown(fireball, 5)
	assert_eq(_counts[&"cooldowns_changed"], 1)
	assert_eq(skills.ready_round(fireball), 8, "5 + 2 + 1")
	assert_eq(skills.cooldown_left(fireball, 5), 3)
	assert_eq(skills.cooldown_left(fireball, 6), 2, "two full rounds of waiting (G3)")
	assert_eq(skills.cooldown_left(fireball, 7), 1)
	assert_eq(skills.cooldown_left(fireball, 8), 0, "ready on r + C + 1")
	assert_eq(skills.cooldown_left(fireball, 50), 0)


func test_cooldown_zero_never_starts_or_clears_and_skills_cool_down_apart() -> void:
	var fireball := _skill("Fireball", 2)
	var guard := _skill("Guard", 0)
	var skills := SkillsComponent.new()
	_listen(skills)
	skills.start_cooldown(guard, 3)
	assert_eq(skills.cooldown_left(guard, 3), 0)
	assert_eq(_counts[&"cooldowns_changed"], 0, "no cooldown, no signal")
	skills.start_cooldown(fireball, 3)
	assert_eq(skills.cooldown_left(guard, 4), 0, "another skill is not affected")
	var no_cooldown := _skill("Fireball", 0)
	skills.start_cooldown(no_cooldown, 4)
	assert_eq(skills.cooldown_left(fireball, 4), 2, "a cooldown-0 start never clears a running cooldown (S-36)")
	skills.start_cooldown(null, 4)
	assert_eq(skills.cooldown_left(null, 4), 0)


func test_cooldowns_are_shared_by_id_and_outlive_the_grant() -> void:
	var staff_fireball := _skill("Fireball", 2)
	var book_fireball := _skill("Fireball", 2)
	var skills := SkillsComponent.new()
	skills.add_available(staff_fireball)
	skills.start_cooldown(staff_fireball, 10)
	assert_eq(skills.cooldown_left(book_fireball, 11), 2, "every source of one skill id shares a cooldown")
	skills.remove_available(staff_fireball)
	assert_eq(skills.cooldown_left(staff_fireball, 11), 2, "an unequipped skill keeps cooling down (S-37)")
	var anonymous := SkillDef.new()
	anonymous.cooldown_turns = 1
	var other := SkillDef.new()
	other.cooldown_turns = 1
	skills.start_cooldown(anonymous, 0)
	assert_eq(skills.cooldown_left(anonymous, 0), 2, "a skill without id still cools down")
	assert_eq(skills.cooldown_left(other, 0), 0, "keyed by instance when there is no id")


func test_skill_text_helpers() -> void:
	assert_eq(SkillText.amount(14.5), "15", "half up (UI_DESIGN 5.5)")
	assert_eq(SkillText.amount(2.49), "2")
	assert_eq(SkillText.amount(0.3), "<1", "a positive amount below 0.5")
	assert_eq(SkillText.amount(0.0), "0")
	assert_eq(SkillText.turns(1), "1 turn")
	assert_eq(SkillText.turns(3), "3 turns")
	assert_eq(SkillText.with_article("Imp"), "an Imp")
	assert_eq(SkillText.with_article("Crawling Corpse"), "a Crawling Corpse")
	assert_eq(SkillText.with_article(""), "")
	var unnamed := SkillDef.new()
	unnamed.id = &"skill.test.unnamed"
	assert_eq(SkillText.skill_name(unnamed), "skill.test.unnamed", "the id when there is no display name")
	assert_eq(SkillText.skill_name(null), "That skill")
	var fire := SkillsWorld.element("Fire", false)
	assert_eq(SkillText.element_name(fire), "Fire")
	assert_eq(SkillText.element_name(null), "")
	var world := SkillsWorld.create()
	var player := world.add_player(Vector2i(2, 2))
	var goblin := world.add_monster("Goblin", Vector2i(3, 2))
	assert_eq([SkillText.subject(world.run, player), SkillText.object_name(world.run, player)], ["You", "you"])
	assert_eq([SkillText.subject(world.run, goblin), SkillText.object_name(world.run, goblin)],
		["The Goblin", "the Goblin"])
	assert_true(SkillText.is_player(null, player), "without a run: the PLAYER faction")
	assert_false(SkillText.is_player(world.run, null))
	world.dispose()


func test_dispose_drops_everything_silently() -> void:
	var fists := _skill("Fists")
	var fireball := _skill("Fireball", 3)
	var skills := SkillsComponent.new(fists)
	skills.learn(fireball)
	skills.set_basic_override(_skill("Sword Strike"))
	skills.start_cooldown(fireball, 1)
	_listen(skills)
	skills.dispose()
	assert_true(skills.available().is_empty())
	assert_true(skills.learned().is_empty())
	assert_eq(skills.cooldown_left(fireball, 1), 0)
	assert_eq(_counts[&"available_changed"] + _counts[&"basic_changed"] + _counts[&"cooldowns_changed"], 0)


static func _names(list: Array[SkillDef]) -> Array[String]:
	var out: Array[String] = []
	for skill: SkillDef in list:
		out.append(skill.display_name)
	return out
