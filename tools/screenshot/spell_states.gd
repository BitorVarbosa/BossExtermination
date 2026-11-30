extends RefCounted
## The screenshot states of milestone 22's step 5, spells and techniques (UI_DESIGN 34.8, 34.12; tools/screenshot.tscn,
## M17): `skill_circle`'s spell (its circle in the subtitle, its unmet requirement, "C3" on its Skills tab row), its
## technique (CIRCLE 1 TECHNIQUE, the "Weapon strike ×1.5" line), a refused book's tooltip (the learn line become its
## refusal) and the refusal's toast. The skills are learned on the fixture hero's entity and its attributes set there,
## so each picture shows one case.

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotDungeon := preload("res://tools/screenshot/shot_dungeon.gd")


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "skill_circle_spell", "about": "The Skills tab with Bolt of Fire learned by a hero with Intellect 10: "
				+ "CIRCLE 3 SPELL, Requires Intellect 25 (you have 10) in danger, C3 on its row",
				"method": "s_skill_circle_spell"},
		{"id": "skill_circle_technique", "about": "Power Strike with a Long Sword: CIRCLE 1 TECHNIQUE, Weapon strike "
				+ "×1.5 and its damage, Requires Strength 8 met", "method": "s_skill_circle_technique"},
		{"id": "skill_circle_book", "about": "A Tome of Bolt of Fire hovered by a hero with Intellect 10: Requires "
				+ "Intellect 25. (you have 10) in place of its learn line, Circle 3 spell", "method": "s_skill_circle_book"},
		{"id": "skill_circle_refusal", "about": "Reading that tome: the toast and the log line Requires Intellect 25.",
				"method": "s_skill_circle_refusal"},
	]


## The Skills tab, the pointer on Bolt of Fire's row (learned by a hero below its circle).
func s_skill_circle_spell(s: ShotSession) -> String:
	return await _skill_case(s, &"skill.bolt_of_fire", 10.0, false)


## The Skills tab, the pointer on Power Strike's row (a Long Sword in hand, Strength 12).
func s_skill_circle_technique(s: ShotSession) -> String:
	return await _skill_case(s, &"skill.power_strike", 12.0, true)


## The bag open, the pointer on a Tome of Bolt of Fire (Intellect 10).
func s_skill_circle_book(s: ShotSession) -> String:
	var d := await _bag_with(s, &"it.tome_of_bolt_of_fire", 10.0)
	if d == null:
		return s.failure
	var slot := _slot_of(d, &"it.tome_of_bolt_of_fire")
	var view := d.ctx.windows.character().bag_tab().grid().slot(slot)
	await ShotUtil.mouse_glide(s.tree, ShotUtil.centre_of(view))
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 2.0):
		return "no tooltip over the tome"
	await ShotUtil.frames(s.tree, 3)
	return ""


## Reading the tome: refused with its reason (the toast and the log), the book kept.
func s_skill_circle_refusal(s: ShotSession) -> String:
	var d := await _bag_with(s, &"it.tome_of_bolt_of_fire", 10.0)
	if d == null:
		return s.failure
	var slot := _slot_of(d, &"it.tome_of_bolt_of_fire")
	var stack := d.hero().inventory.stack_at(slot)
	var view := d.ctx.windows.character().bag_tab().grid().slot(slot)
	ItemCommands.default_action(d.ctx, stack.uid, view)
	if not await ShotUtil.until(s.tree, func() -> bool: return not Overlay.toast_stack().toasts().is_empty(), 1.0):
		return "no toast for the refusal"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


# --- Helpers ---------------------------------------------------------------------------------------------------------


# The dungeon with [param skill_id] learned, the hero's Intellect and Strength at [param amount] (a Long Sword in
# hand when [param sword]), the Skills tab open and the pointer on the skill's row.
func _skill_case(s: ShotSession, skill_id: StringName, amount: float, sword: bool) -> String:
	s.set_setting(Settings.TOOLTIP_DELAY, 0.0)
	var d := await s.dungeon(0.0)
	if d == null:
		return s.failure
	await d.wait_banner_gone()
	var hero := d.hero()
	hero.stats.stat(DB.config.stat_intellect).base_value = amount
	hero.stats.stat(DB.config.stat_strength).base_value = amount
	if sword:
		hero.equipment.equip(DB.get_def(&"it.longsword") as ItemDef)
	hero.skills.learn(DB.get_def(skill_id) as SkillDef)
	await ShotUtil.press_action(s.tree, &"toggle_skills")
	await ShotUtil.seconds(s.tree, 0.2)
	d.ctx.windows.refresh_all()
	await ShotUtil.frames(s.tree, 2)
	var tab := d.ctx.windows.character().skills_tab()
	var index := -1
	var skills := tab.listed_skills()
	for i in skills.size():
		if skills[i] != null and skills[i].id == skill_id:
			index = i
	if index < 0:
		return "%s is not listed" % skill_id
	await ShotUtil.mouse_glide(s.tree, ShotUtil.centre_of(tab.row_view(index)))
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 2.0):
		return "no tooltip over %s's row" % skill_id
	await ShotUtil.frames(s.tree, 3)
	return ""


# The dungeon with [param item_id] in the hero's bag, the hero's Intellect at [param intellect], and the bag open;
# null on failure (s.failure).
func _bag_with(s: ShotSession, item_id: StringName, intellect: float) -> ShotDungeon:
	s.set_setting(Settings.TOOLTIP_DELAY, 0.0)
	var d := await s.dungeon(0.0)
	if d == null:
		return null
	await d.wait_banner_gone()
	var hero := d.hero()
	hero.stats.stat(DB.config.stat_intellect).base_value = intellect
	if hero.inventory.add(DB.get_def(item_id) as ItemDef, 1) > 0:
		s.failure = "no room in the bag"
		return null
	await ShotUtil.press_action(s.tree, &"toggle_bag")
	await ShotUtil.seconds(s.tree, 0.2)
	d.ctx.windows.refresh_all()
	await ShotUtil.frames(s.tree, 2)
	return d


# The bag slot holding [param item_id], or -1.
func _slot_of(d: ShotDungeon, item_id: StringName) -> int:
	var bag := d.hero().inventory
	for i: int in bag.capacity:
		var stack := bag.stack_at(i)
		if stack != null and stack.def != null and stack.def.id == item_id:
			return i
	return -1
