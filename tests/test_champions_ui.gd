extends TestCase
## The champion on screen (roadmap milestone 14, slice 3; UI_DESIGN 26.4, 26.5; DECISIONS CH8, CH13, CH19): the halo
## under its sprite (and none once it is a corpse), its In-view row, the target card's line, its tooltip and Inspect
## lines (the powers, the hoard, triple XP), and the run summary's lines after the encounters. The real dungeon scene.

## The arena: rock above the corridor, a 3×3 room sealed at (5, 1) to (7, 3), its door at (6, 4) over (6, 5).
const ROWS: Array[String] = [
	"##############",
	"##############",
	"##############",
	"##############",
	"##############",
	"#............#",
	"#............#",
	"#............#",
	"##############",
]
const HERO := Vector2i(6, 5)
const DOOR := Vector2i(6, 4)

var _stage: PlayStage


func after_each() -> void:
	var top := Overlay.top_modal()
	if top is GameDialog:
		(top as GameDialog).close(&"")
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


# A solo stage with an Ogre room (Vampiric, Thorny) on floor index 2 sealed above the hero, its door opened by the
# action; returns the champion.
func _champion_stage() -> Entity:
	_stage = PlayStage.make(tree)
	_stage.arena(ROWS, HERO)
	var room := ChampionRoom.new()
	room.floor_index = 2
	room.interior = Rect2i(5, 1, 3, 3)
	room.door = DOOR
	room.outside = HERO
	room.template = DB.get_def(&"enemy.ogre2") as EntityTemplate
	room.powers.append(DB.get_def(&"power.vampiric") as ChampionPowerDef)
	room.powers.append(DB.get_def(&"power.thorny") as ChampionPowerDef)
	room.hoard = ItemStack.new(DB.item(&"it.amuletvig"), 1)
	room.gold = DB.config.champions.gold_for(2)
	var door := ChampionRoll.place(_stage.run, _stage.run.current_floor, room)
	room.seen = true
	_stage.run.recorder.take_batch()
	_stage.explore_all()
	var result := _stage.run.submit(ChampionDoorAction.new(door.id))
	assert_true(result.accepted, result.reason)
	_stage.finish_replay()
	return _stage.run.registry.get_entity(room.champion_id)


func _row_of(id: int) -> InViewRow:
	for row: InViewRow in _stage.ctx.hud.sidebar().in_view().rows():
		if row.visible and row.entity_id == id:
			return row
	return null


# --- on the map ----------------------------------------------------------------------------------------------------


func test_the_champion_stands_on_its_halo() -> void:
	var champion := _champion_stage()
	await wait_frames(2)
	var view := _stage.ctx.world.view_of(champion.id)
	assert_not_null(view, "the champion has its view")
	assert_true(view.is_champion, "drawn over its halo (26.4)")
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(2, 6))
	assert_false(_stage.ctx.world.view_of(goblin.id).is_champion, "a plain enemy has none")


func test_the_in_view_row_names_the_champion() -> void:
	var champion := _champion_stage()
	await wait_frames(2)
	var row := _row_of(champion.id)
	assert_not_null(row, "the champion is in view")
	assert_eq(row.texts()["name"], "Ogre Champion")
	var old: Variant = Settings.get_value(Settings.THREAT_PREVIEW)
	Settings.set_value(Settings.THREAT_PREVIEW, false)
	_stage.ctx.hud.sidebar().in_view().refresh()
	await wait_frames(1)
	row = _row_of(champion.id)
	assert_eq(row.texts()["chip"], InViewList.CHAMPION_CHIP, "the CHAMP chip without a threat chip (26.4)")
	Settings.set_value(Settings.THREAT_PREVIEW, old)


func test_the_target_card_shows_the_champion_line() -> void:
	var champion := _champion_stage()
	await wait_frames(2)
	_stage.ctx.targeting.begin_skill(DB.skill(&"skill.fireball"), null, champion.id)
	await wait_frames(2)
	var card := _stage.ctx.hud.target_card()
	assert_eq(card.texts()["champion"], "CHAMPION · VAMPIRIC · THORNY", "26.4")
	_stage.ctx.targeting.cancel()
	await wait_frames(1)


# --- the words -----------------------------------------------------------------------------------------------------


func test_the_tooltip_lists_the_powers_and_the_hoard() -> void:
	var champion := _champion_stage()
	assert_eq(EntityTooltips.champion_line(champion), "CHAMPION · VAMPIRIC · THORNY")
	var lines := EntityTooltips.champion_power_lines(champion, _stage.run)
	assert_eq(lines, PackedStringArray(["Vampiric: heals 5 HP with each hit that draws blood.",
			"Thorny: hurts an attacker beside it 4 for each hit that draws blood."]))
	var tip := EntityTooltips.build(champion, _stage.run)
	assert_eq(tip.title, "Ogre Champion")
	var texts := PackedStringArray()
	for section: Dictionary in tip.sections:
		for row: Dictionary in section.get("rows", []):
			texts.append(str(row.get("text", "")))
	assert_true(texts.has("CHAMPION · VAMPIRIC · THORNY"), str(texts))
	assert_true(tip.footer.contains(EntityTooltips.CHAMPION_HOARD_FOOTER), tip.footer)
	assert_eq(EntityTooltips.champion_line(_stage.run.player), "", "nothing for the hero")


func test_the_inspect_window_shows_the_powers_and_the_reward() -> void:
	var champion := _champion_stage()
	_stage.ctx.windows.open_inspect(champion.id, false)
	await wait_frames(2)
	var lines := _stage.ctx.windows.inspect().shown_lines()
	var at := lines.find("Powers")
	assert_true(at >= 0, "a Powers section: %s" % lines)
	assert_eq(lines[at + 1], "Vampiric: heals 5 HP with each hit that draws blood.")
	var reward := lines[lines.find("Reward") + 1]
	# DECISIONS LV5 (milestone 22 step 1): ×3 its level's XP.
	var party := MonsterLevels.party_level(_stage.run)
	var xp := Levels.kill_xp(champion.level, champion.rank, party, DB.config.levels) * 3
	assert_eq(Champions.xp_of(_stage.run, champion), xp)
	assert_true(reward.contains("%d XP" % xp), reward)
	assert_true(reward.contains("its hoard"), reward)


func test_the_summary_lists_the_champion_after_the_encounters() -> void:
	var result := RunResult.new()
	result.encounters.assign([{"kind": Enums.EncounterKind.FOUNTAIN, "text": "Drank from the cursed fountain.",
		"tone": &"text"}])
	result.champions.assign([{"name": "Ogre Champion", "powers": PackedStringArray(["Vampiric", "Thorny"]),
		"slain": true, "text": "Slew the Ogre Champion (Vampiric, Thorny).", "tone": &"success"},
		{"name": "Gnoll Champion", "powers": PackedStringArray(["Mighty"]), "slain": false,
		"text": "Left the Gnoll Champion alive.", "tone": &"muted"}])
	var lines := RunSummaryScreen.encounter_lines(result)
	assert_eq(lines.size(), 3)
	assert_eq(lines[1]["text"], "Slew the Ogre Champion (Vampiric, Thorny).")
	assert_eq(lines[1]["variation"], &"SuccessLabel")
	assert_eq(lines[2]["variation"], &"MutedLabel", "26.5")
	for i in 3:
		result.champions.append(result.champions[1].duplicate())
	lines = RunSummaryScreen.encounter_lines(result)
	assert_eq(lines.size(), 5, "four lines, then +N more")
	assert_eq(lines[4]["text"], "+2 more")
