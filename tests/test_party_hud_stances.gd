extends TestCase
## Stances and Wait for the party in the dungeon (roadmap milestone 1, phase 3, slice 2; UI_DESIGN 13.11, 13.12): the
## orders menu's Stance row and Tab, its log line, the member's Orders page, Z and the WAIT slot's "Wait for the party",
## and the wait stopping once the party has gathered. The real dungeon scene on a party run.

const GUARDIAN := "m1"
const RANGER := "m2"

var _stage: PlayStage


func after_each() -> void:
	var top := Overlay.top_modal()
	if top is OrdersMenu:
		(top as OrdersMenu).close_menu()
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


func _party_stage() -> PlayStage:
	var profile := RunFixture.kit_profile()
	var guild := DB.config.guild
	profile.level = 4
	profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 3, GUARDIAN))
	profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.ranger"), null, null,
			"body.elf_f", "Maelis", 3, RANGER))
	return PlayStage.make(tree, RunFixture.SEED, true, false, false, profile, PackedStringArray([GUARDIAN, RANGER]))


func test_tab_cycles_the_stance_in_the_orders_menu() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var menu := OrdersMenu.open_for(_stage.ctx, 0)
	await wait_frames(1)
	assert_eq(menu.current_stance(), Enums.Stance.DEFENSIVE)
	_stage.tap(KEY_TAB)
	await wait_frames(1)
	for member: Entity in _stage.run.party.living():
		assert_eq(_stage.run.party.orders.stance_of(member.id), Enums.Stance.AGGRESSIVE, "Tab: everyone (GU21)")
	assert_true(_stage.ui_log.has_line("Everyone turns aggressive."))
	assert_true(Overlay.top_modal() == menu, "the menu stays open")
	_stage.tap(KEY_1)
	await wait_frames(1)
	_stage.tap(KEY_TAB, true)
	await wait_frames(1)
	var brannoc := _stage.run.party.members[0]
	assert_eq(_stage.run.party.orders.stance_of(brannoc.id), Enums.Stance.DEFENSIVE, "Shift+Tab: back, member 1 only")
	assert_eq(_stage.run.party.orders.stance_of(_stage.run.party.members[1].id), Enums.Stance.AGGRESSIVE)
	assert_true(_stage.ui_log.has_line("Brannoc turns defensive."))


func test_wait_for_the_party_needs_someone_away_and_stops_when_gathered() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	assert_true(_stage.run.queries.party_gathered(), "the party arrives beside the hero")
	_stage.ctx.world_input.perform(&"wait_party")
	assert_false(_stage.ctx.travel.is_active(), "refused: the party is already here")
	for e: Entity in _stage.run.registry.live():
		if e.is_combatant() and _stage.run.player.is_hostile_to(e):
			_stage.run.factory.despawn(e, true)
	_stage.run.update_fov()
	_stage.redraw()
	var hero := _stage.hero()
	var maelis := _stage.run.party.members[1]
	var far := Vector2i(-1, -1)
	for d: Vector2i in Dir8.ALL8:
		for ring: int in range(5, 2, -1):
			var c := hero.cell + d * ring
			if _stage.run.current_floor.is_free(c) and LineOfSight.visible(_stage.run.current_floor, hero.cell, c):
				far = c
				break
		if far != Vector2i(-1, -1):
			break
	assert_ne(far, Vector2i(-1, -1), "a free cell 3 to 5 cells away in sight")
	_stage.run.current_floor.occupancy.move(maelis, far)
	assert_false(_stage.run.queries.party_gathered())
	assert_eq(_stage.run.queries.wait_party_reason(), "", "nothing stops the wait")
	_stage.tap(KEY_Z)
	await wait_frames(1)
	assert_eq(_stage.ctx.travel.mode(), Travel.MODE_WAIT_PARTY, "Z waits for the party (UI_DESIGN 13.12)")
	var waited := 0
	while _stage.ctx.travel.is_active() and waited < 240:
		await wait_frames(1)
		waited += 1
	assert_false(_stage.ctx.travel.is_active(), "the wait ends")
	assert_true(_stage.run.queries.party_gathered() or _stage.run.turns.round_index <= 10,
			"the party gathered within the 10 rounds")


func test_the_wait_slot_menu_offers_the_party_wait() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var hotbar := _stage.ctx.hud.sidebar().hotbar()
	var wait_button := hotbar.wait_control()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = true
	wait_button.gui_input.emit(press)
	await wait_frames(1)
	var texts := PackedStringArray()
	for row: Button in Overlay.menu().row_buttons(0):
		var line := row.get_child(0)
		var label := line.get_child(0) as Label if line != null and line.get_child_count() > 0 else null
		texts.append(label.text if label != null else "")
	assert_true(texts.has("Wait for the party"), str(texts))
	Overlay.close_context_menu()


func test_three_members_fill_the_party_block() -> void:
	var profile := RunFixture.kit_profile()
	var guild := DB.config.guild
	profile.level = 8
	var uids := PackedStringArray()
	for i: int in 3:
		var uid := "t%d" % i
		profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.guardian"), null, null,
				"body.human_m", "Member %d" % i, 3, uid))
		uids.append(uid)
	_stage = PlayStage.make(tree, RunFixture.SEED, true, false, false, profile, uids)
	await wait_frames(2)
	var party := _stage.ctx.hud.sidebar().party()
	assert_eq(party.frames().size(), 3, "the third slot (GU19)")
	assert_eq(party.block_height(), 18 + 28 * 3, "Δ = 18 + 28n (UI_DESIGN 13.9)")
