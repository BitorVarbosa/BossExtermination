extends TestCase
## The hero's skill icons (DECISIONS SI, the user's choice of 2026-11-11): every hero spell and technique wears its
## School Plate icon, its PixelLab symbol on the plate tools/content/skill_icons.gd draws in its school's tint; the item
## uses (eat, drink, the curios, the thrown items) keep their item's DCSS drawing, and the enemy skills keep DCSS's.
## Amended (DECISIONS MS10, milestone 26): the four enemy skills the guild members learn (Mend Ally, Shadow Bolt, Venom
## Sting, Blink) wear plates too, since the members' skill books show them beside the others.

## The icons' generator (its static plate and composition).
const SkillIcons := preload("res://tools/content/skill_icons.gd")
## Where the hero skills' icons live.
const ICONS := "res://assets/icons/skills/"
## How many skills wear a plate: the hero's 113 (SI3; BE phase A3 removed the guild's Bless, Purify, Sanctuary and
## Vanish) and the members' four borrowed enemy skills (MS10).
const PLATED := 117
## The enemy skills the members learn, on plates (MS10).
const MEMBER_PLATED: Array[StringName] = [&"skill.e.healally", &"skill.e.shadowbolt", &"skill.e.sting",
	&"skill.e.blink"]


func test_every_hero_skill_wears_its_plate_or_its_item() -> void:
	var plated := 0
	for def: Definition in DB.all(&"SkillDef"):
		var skill := def as SkillDef
		# BE phase B2: BE's skills wear BE's own art (ability symbols, item drawings; GDD §17), not DD's plates.
		if BeContent.is_be(skill):
			continue
		if String(skill.id).begins_with("skill.e.") and not MEMBER_PLATED.has(skill.id):
			assert_true(skill.icon.resource_path.begins_with("res://assets/dcss/"), "%s keeps DCSS's icon" % skill.id)
			continue
		var stem := String(skill.id).replace(".", "_")
		if skill.icon.resource_path == ICONS + stem + ".png":
			plated += 1
		else:
			assert_true(skill.icon.resource_path.begins_with("res://assets/dcss/item/"),
					"%s wears its plate or, as an item use, its item (%s)" % [skill.id, skill.icon.resource_path])
	assert_eq(plated, PLATED, "the hero skills on plates (SI3)")
	assert_eq(SkillIcons.symbol_stems().size(), PLATED, "one symbol per plated skill")


func test_each_icon_is_its_symbol_on_its_plate() -> void:
	for stem: String in SkillIcons.symbol_stems():
		var problems := PackedStringArray()
		var icon: Image = SkillIcons.icon_of(stem, problems)
		assert_true(problems.is_empty(), "; ".join(problems))
		if icon == null:
			continue
		var file := Image.load_from_file(ProjectSettings.globalize_path(ICONS + stem + ".png"))
		assert_not_null(file, "%s.png is written (tools/content/skill_icons.gd)" % stem)
		if file == null:
			continue
		file.convert(Image.FORMAT_RGBA8)
		assert_true(file.get_data() == icon.get_data(), "%s.png is its symbol on its plate, not stale" % stem)


func test_plates_follow_the_schools() -> void:
	var expected := {
		&"skill.fireball": &"fire", &"skill.frostbolt": &"cold", &"skill.chain_lightning": &"lightning",
		&"skill.stone_arrow": &"earth", &"skill.mephitic_cloud": &"poison", &"skill.agony": &"shadow",
		&"skill.controlled_blink": &"arcane", &"skill.heal": &"holy", &"skill.guard": &"martial",
		&"skill.swordbasic": &"martial",
		# MS10: the members' borrowed skills.
		&"skill.e.healally": &"holy", &"skill.e.shadowbolt": &"shadow", &"skill.e.sting": &"poison",
		&"skill.e.blink": &"arcane",
	}
	for id: StringName in expected:
		assert_eq(SkillIcons.plate_of(DB.skill(id)), expected[id], "%s's plate (SI2)" % id)


func test_a_plate_is_one_frame_for_every_icon() -> void:
	var fire: Image = SkillIcons.plate(SkillIcons.TINTS[&"fire"])
	assert_eq(fire.get_size(), Vector2i(32, 32))
	assert_eq(fire.get_pixel(0, 0).a, 0.0, "a pixel of air around the plate")
	assert_eq(fire.get_used_rect(), Rect2i(1, 1, 30, 30), "a 30×30 tile one pixel in")
	var cold: Image = SkillIcons.plate(SkillIcons.TINTS[&"cold"])
	assert_eq(cold.get_used_rect(), fire.get_used_rect(), "every school's plate has the same shape")
