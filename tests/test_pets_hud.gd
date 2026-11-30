extends TestCase
## The pet on the dungeon's HUD (roadmap milestone 12, slice 4; UI_DESIGN 24.5, 24.6; DECISIONS PE4, PE12, PE20,
## PE21): the pet's frame after the members' (its PET badge, no Character page: a click opens its orders) and the
## header's "+ PET"; the compact row of four cells; the pet's view (its tile, never a paperdoll); the orders menu's who
## row; F-keys and the Character window's strip without the pet; Shift+T taming the animal next to the hero and its
## refusal; the hostile's context row; the tooltip's and the Inspect window's tameable line. The real dungeon scene.

const GUARDIAN := "m1"
const NIBBLES := "pet-1-0"

var _stage: PlayStage


func after_each() -> void:
	var top := Overlay.top_modal()
	if top is OrdersMenu:
		(top as OrdersMenu).close_menu()
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


# A level-4 kit profile with Brannoc (a level-3 Guardian) and Nibbles (a rat) and bread in the bag.
func _profile() -> PlayerProfile:
	var profile := RunFixture.kit_profile()
	profile.level = 4
	profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 3, GUARDIAN))
	profile.pets.append(PetOps.new_record(DB.config.pets.species_def(&"pet.rat"), "Nibbles", NIBBLES, "2026-10-20",
			"Basic Ruins, floor 1"))
	return profile


func _pet_stage(members: bool = true) -> PlayStage:
	return PlayStage.make(tree, RunFixture.SEED, false, false, false, _profile(),
			PackedStringArray([GUARDIAN]) if members else PackedStringArray(), NIBBLES)


# A solo stage on an open arena with the hero at (5, 4), bread in its bag and a [param kind] at (6, 4).
func _taming_stage(kind: StringName = &"enemy.rat2") -> Entity:
	_stage = PlayStage.make(tree)
	_stage.open_arena(14, 9, Vector2i(5, 4))
	_stage.hero().inventory.add(DB.item(&"it.bread"), 2)
	return _stage.spawn(kind, Vector2i(6, 4))


func _texts(entries: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in entries:
		out.append(str(entry.get("text", "")))
	return out


# --- the frames (24.5) ---------------------------------------------------------------------------------------------


func test_the_pet_frame_follows_the_members_and_opens_the_orders() -> void:
	_stage = _pet_stage()
	await wait_frames(2)
	var party := _stage.ctx.hud.sidebar().party()
	var frames := party.frames()
	assert_eq(frames.size(), 2, "Brannoc, then the pet")
	assert_true(bool(frames[1].status()["pet"]))
	assert_eq(frames[1].status()["name"], "Nibbles")
	assert_eq(frames[1].chip_text(), "FOLLOW")
	assert_eq(party.block_height(), 18 + 28 * 2, "the pet's frame is a member's height")
	var pet := _stage.run.party.pet
	frames[1].pressed.emit()
	await wait_frames(1)
	assert_true(Overlay.top_modal() is OrdersMenu, "a click on the pet opens its orders (no Character page)")
	assert_eq((Overlay.top_modal() as OrdersMenu).who(), pet.id)


func test_the_header_counts_the_members_then_the_pet() -> void:
	_stage = _pet_stage()
	await wait_frames(2)
	assert_eq(_stage.ctx.hud.sidebar().party()._header.text, "PARTY 1/2 + PET")
	_stage.dispose()
	_stage = _pet_stage(false)
	await wait_frames(2)
	assert_eq(_stage.ctx.hud.sidebar().party()._header.text, "PARTY + PET")


func test_four_compact_cells_share_the_row() -> void:
	_stage = _pet_stage()
	await wait_frames(2)
	var party := _stage.ctx.hud.sidebar().party()
	party.set_compact(true)
	var frames := party.frames()
	assert_eq(frames[0].cell_width, 72.0, "two cells keep their 72 px")
	assert_true(frames[1].position.x + frames[1].size.x <= PartyFrames.WIDTH)
	party.set_compact(false)


# --- the map, the orders and the keys (24.6) -----------------------------------------------------------------------


func test_the_pet_draws_its_tile_and_takes_orders_by_its_digit() -> void:
	_stage = _pet_stage()
	await wait_frames(2)
	var pet := _stage.run.party.pet
	var view := _stage.ctx.world.view_of(pet.id)
	assert_not_null(view)
	assert_false(view.uses_doll, "a pet draws its kind's tile")
	assert_true(view.is_member, "with the ally ring and bar")
	_stage.tap(KEY_O)
	await wait_frames(1)
	var menu := Overlay.top_modal() as OrdersMenu
	assert_not_null(menu)
	_stage.tap(KEY_2)
	assert_eq(menu.who(), pet.id, "the pet is the who row's [2] (PE21)")
	_stage.tap(KEY_H)
	await wait_frames(1)
	assert_eq(_stage.run.party.orders.order_of(pet.id), Enums.CompanionOrder.HOLD)
	assert_true(_stage.ui_log.has_line("Nibbles holds."), str(_stage.ui_log.lines))


func test_the_f_keys_and_the_strip_list_guild_members_only() -> void:
	_stage = _pet_stage()
	await wait_frames(2)
	var pet := _stage.run.party.pet
	_stage.tap(KEY_F4)
	await wait_frames(2)
	assert_false(_stage.ctx.windows.character().is_open(), "F4 has no second member: nothing opens")
	_stage.tap(KEY_F3)
	await wait_frames(2)
	var window := _stage.ctx.windows.character()
	assert_true(window.is_open())
	assert_false(window.party_strip().order().has(pet.id), "the strip lists no pet")
	var texts := _texts(_stage.ctx.world_input.context_entries(pet.cell))
	assert_true(texts.has("Orders…"))
	for text: String in texts:
		assert_false(text.begins_with("Character"), "the pet has no Character page")


# --- taming (24.6) -------------------------------------------------------------------------------------------------


func test_shift_t_tames_the_rat_next_to_the_hero() -> void:
	var rat := _taming_stage()
	assert_eq(_stage.run.queries.tame_target(), rat)
	_stage.tap(KEY_T, true)
	await wait_frames(2)
	_stage.finish_replay()
	assert_not_null(_stage.run.party.pet, "Shift+T tamed it (1 turn)")
	assert_eq(_stage.run.party.pet.cell, Vector2i(6, 4))
	assert_true(_stage.ui_log.has_line("It follows you now. You name it %s." % _stage.run.party.pet_name()),
			str(_stage.ui_log.lines))


func test_shift_t_without_an_animal_is_refused() -> void:
	_taming_stage(&"enemy.goblin")
	var before := _stage.round_index()
	_stage.tap(KEY_T, true)
	await wait_frames(2)
	assert_eq(_stage.round_index(), before, "no turn passes")
	assert_true(_stage.ui_log.has_line(Taming.NONE_NEAR_REASON), str(_stage.ui_log.lines))


func test_the_context_row_and_the_tooltip_offer_taming() -> void:
	var rat := _taming_stage()
	var entries := _stage.ctx.world_input.context_entries(rat.cell)
	var texts := _texts(entries)
	assert_eq(texts[0], "Tame · feed Stale Bread", str(texts))
	assert_false(bool(entries[0]["disabled"]))
	assert_false(bool(entries[0]["default"]), "Attack stays the default")
	assert_true(texts.has("Attack"))
	var line := EntityTooltips.tame_text(rat, _stage.run)
	assert_true(line.begins_with("Tameable: feed it Stale Bread ("), line)
	assert_true(line.ends_with(") before it notices you, or at half its health."), line)
	rat.brain.notice_silently(_stage.hero().cell)
	entries = _stage.ctx.world_input.context_entries(rat.cell)
	assert_true(bool(entries[0]["disabled"]), "noticed: disabled")
	assert_eq(entries[0]["hint"], "NOTICED YOU")
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(4, 4))
	assert_false(_texts(_stage.ctx.world_input.context_entries(goblin.cell)).has("Tame · feed Stale Bread"))
	assert_eq(EntityTooltips.tame_text(goblin, _stage.run), "")
