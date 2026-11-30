extends MenusTestCase
## The member sheet's phase-3 parts (roadmap milestone 1, phase 3, slice 5; UI_DESIGN 13.6; DECISIONS GU26's phase-3
## note): the Behaviour steppers saving at once, the bag and stash strip with its captions, equipping from it (a drop's
## command, Enter on the selection), a click on a worn slot taking it off, and a refused move's toast. The real menu
## scene with a memory save and the fake clock.

const UID := "m1"


func _guild() -> GuildScreen:
	return menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


# Aria with a level-5 Guardian, [param bag] as her bag and [param stash] as the shared stash.
func _setup(bag: Array, stash: Array = []) -> void:
	make_profile("Aria", &"body.human_f", false, 7)
	var profile := SaveManager.get_profile("Aria")
	profile.bag.clear()
	profile.bag.assign(bag)
	profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 5, UID))
	assert_eq(SaveManager.commit_run(profile, stash), "")


func _member() -> CompanionRecord:
	return SaveManager.get_profile("Aria").companion(UID)


static func _worn(member: CompanionRecord, slot_key: String) -> String:
	for record: Dictionary in member.equipment:
		if str(record.get("slot", "")) == slot_key:
			return str(record.get("item", ""))
	return ""


func _open_sheet() -> GuildScreen:
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	screen.open_sheet(UID)
	await wait_frames(2)
	return screen


func test_the_behaviour_steppers_save_at_once() -> void:
	_setup([])
	var screen: GuildScreen = await _open_sheet()
	var rows := screen.behaviour_rows()
	assert_eq(rows.size(), 3, "Default order, Stance, Potion at (13.6)")
	assert_eq(rows[0].shown_label(), "Default order")
	assert_eq(rows[0].value_text(), "Follow")
	assert_eq(rows[1].value_text(), "Defensive")
	assert_eq(rows[2].value_text(), "35 %")
	rows[2].step(1)
	await wait_frames(1)
	assert_eq(int(_member().behaviour["potion_pct"]), 50, "the stepper saved the threshold")
	rows = screen.behaviour_rows()
	rows[0].step(1)
	await wait_frames(1)
	assert_eq(str(_member().behaviour["order"]), "hold")
	assert_eq(screen.behaviour_rows()[0].value_text(), "Hold", "the sheet shows the saved value")


func test_the_strip_equips_and_a_worn_slot_takes_off() -> void:
	_setup([{"slot": 1, "item": "it.ringmail", "count": 1}], [{"slot": 0, "item": "it.helm", "count": 1}])
	var screen: GuildScreen = await _open_sheet()
	var strip := screen.gear_strip()
	assert_true(strip.is_visible_in_tree(), "the strip (phase 3)")
	assert_eq(strip.captions(), PackedStringArray(["ARIA'S BAG 1/25", "STASH 1/50 · SHARED"]))
	assert_eq(screen.equip_member(UID, RosterOps.SOURCE_BAG, 1), "")
	assert_eq(_worn(_member(), "chest"), "it.ringmail")
	assert_true(_toasts().has("Brannoc wears the Ring Mail."), str(_toasts()))
	strip = screen.gear_strip()
	strip.select(RosterOps.SOURCE_STASH, 0)
	await press_key(KEY_ENTER)
	assert_eq(_worn(_member(), "head"), "it.helm", "Enter equips the strip's selection (13.6)")
	assert_eq(screen.take_off_member(UID, "left_hand"), "")
	assert_eq(_worn(_member(), "left_hand"), "")
	assert_true(_toasts().has("Brannoc takes off the Tower Shield."), str(_toasts()))
	var payload := SlotPayload.new(SlotPayload.KIND_BAG, 0, 0, DB.item(&"it.shield"))
	assert_eq(screen.gear_drop_reason(payload, Enums.EquipSlot.LEFT_HAND), "", "a shield fits the left hand")
	assert_ne(screen.gear_drop_reason(payload, Enums.EquipSlot.HEAD), "", "not the head")
	assert_eq(screen.gear_drop_reason(payload, -1), RosterOps.NOT_WEARABLE_REASON, "nor the belt")


func test_a_refused_move_toasts_its_reason() -> void:
	_setup([{"slot": 0, "item": "item.bookheal", "count": 1}])
	var screen: GuildScreen = await _open_sheet()
	assert_eq(screen.equip_member(UID, RosterOps.SOURCE_BAG, 0), RosterOps.NOT_WEARABLE_REASON)
	assert_true(_toasts().has(RosterOps.NOT_WEARABLE_REASON))
	assert_eq(_member().equipment.size(), 3, "nothing changed")


# Milestone 26 (DECISIONS MS9; UI_DESIGN 38.4, 38.5): the member's skill book between runs, and an applicant's skills.
func test_k_shows_the_member_s_skill_book_between_runs() -> void:
	_setup([])
	var screen: GuildScreen = await _open_sheet()
	assert_false(screen.is_sheet_skills(), "the sheet opens on its Gear page")
	await press_key(KEY_K)
	await wait_frames(1)
	assert_true(screen.is_sheet_skills(), "K: the Skills page")
	var book := screen.sheet_skill_book()
	assert_true(book.is_visible_in_tree())
	var archetype := DB.config.guild.archetype("archetype.guardian")
	assert_eq(book.entries().size(), archetype.unlocks.size())
	assert_true(book.texts().has("SKILLS · BRANNOC · GUARDIAN · LEVEL 5"), str(book.texts()))
	assert_eq(book.row_view(0).trailing, "LEVEL 1", "outside a run: the level, no state chip")
	assert_false(book.row_view(0).refused)
	var last := book.row_view(book.entries().size() - 1)
	assert_true(last.refused, "a skill of level 20 is not learned at level 5")
	var tip: TooltipContent = book.row_view(0).tooltip_provider.call()
	var found := false
	for section: Dictionary in tip.sections:
		for row: Dictionary in section["rows"]:
			if str(row.get("text", "")).begins_with("On its own: "):
				found = true
	assert_true(found, "the tooltip says when it casts the skill (MS3)")
	await press_key(KEY_G)
	await wait_frames(1)
	assert_false(screen.is_sheet_skills(), "G: back to the Gear page")
	assert_false(book.is_visible_in_tree())


func test_an_applicant_s_skills_by_level() -> void:
	var guardian := DB.config.guild.archetype("archetype.guardian")
	var line := GuildText.skills_line(guardian, 3)
	assert_true(line.begins_with("Knows Guard, Challenge."), line)
	assert_true(line.contains("Learns Shield Bash at 6"), line)
	# DECISIONS UL21: linked, each name is a link whose meta is the skill's id.
	var linked := GuildText.skills_line(guardian, 3, true)
	assert_true(linked.begins_with("Knows [url=skill."), linked)
	assert_true(linked.contains("]Guard[/url]"), linked)
