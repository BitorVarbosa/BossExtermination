class_name FloorBanner
extends PanelContainer
## The floor banner (UI_DESIGN 3.4, 8.4; DECISIONS G30, G31, S3): "FLOOR 2 OF 2", the biome name, the floor's goal and,
## on a revisit, the practice line; it fades in 0.20 s, holds 1.20 s and fades out 0.40 s, centred in the free rect, at
## run start and after each descent. Mouse-transparent.
##
## Geometry: width min(480, free width - 16), height 90 (105 with the practice line), centred in the free rect at y 72;
## when the free rect is narrower than 200 px it centres in the map area instead. The HUD places it ([method place]) and
## re-places it when the free rect changes while it shows.
##
## Addition (milestone 21 step 5; DECISIONS MJ8; ARCHITECTURE §40.6; UI_DESIGN 33.6): a won bout's banner in stages,
## driven by BoutFanfare's timeline: [method open_victory] drops it 6 px into place (BOUNCE) as it fades in, with "The
## crowd roars" revealing; [method stamp_victory] lands VICTORY as a stamp (a 2-px drop, three dust puffs at its foot,
## ui_stamp); [method shine_victory] crosses it with the logo's shine; [method count_purse] counts "Purse +60" up from
## 0; [method stamp_clean] stamps a clean win's "CLEAN +15"; it holds until [method fade_away]. Interface motion Calm
## or Off drops the banner's drop (it fades in place; the stamps follow UiMotion.slide_in: no offset at Off); Reduce
## flashing drops the shine; Particles thins or drops the dust. Only drawings move: the banner takes no input.

## Proposed addition: Seconds of the fade in.
const FADE_IN := 0.20
## Proposed addition: Seconds it holds.
const HOLD := 1.20
## Proposed addition: Seconds of the fade out.
const FADE_OUT := 0.40
## Proposed addition: The widest banner.
const MAX_WIDTH := 480
## Proposed addition: The banner's height without and with the practice line.
const HEIGHT := 90
## Proposed addition: The banner's height with the practice line.
const HEIGHT_PRACTICE := 105
## Proposed addition: The banner's top.
const TOP := 72
## Proposed addition: Below this free-rect width the banner centres in the map area.
const MIN_FREE := 200
## Proposed addition: The goal line of a floor with stairs (G30).
const GOAL_STAIRS := "Find the stairs down (>). The door beside you is the exit (<)."
## Proposed addition: The goal line of the final floor.
const GOAL_FINAL := "Final floor: the hoard chest waits in the farthest room."
## Proposed addition: The practice line of a revisit (S3).
const PRACTICE_TEXT := "Practice run: nothing will be saved."
## Addition (UI_DESIGN 15.5): the goal line of a bout's banner.
const GOAL_BOUT := "Leave no enemy standing. The menu (Esc) can yield."
## Addition (milestone 22 step 3; UI_DESIGN 34.4): the goal line of the boss's floor.
const GOAL_BOSS := "The boss waits in the largest room. There are no stairs."
## Addition (milestone 22 step 3; UI_DESIGN 34.4): the boss's banner's first line (GapBannerDeadly: micro bold 2x in
## danger's red).
const BOSS_TEXT := "BOSS"
## Addition (milestone 20 step 6; UI_DESIGN 32.6): the letters reveal left to right over this many seconds.
const REVEAL := 0.3
## Addition (milestone 21 step 5; UI_DESIGN 33.6): a won bout's banner drops this many pixels into place (BOUNCE).
const VICTORY_DROP := 6
## Addition: its first line.
const CROWD_TEXT := "The crowd roars"
## Addition: its title.
const VICTORY_TEXT := "VICTORY"
## Addition: its purse line, counting up ("Purse +60"), and a clean win's bonus line ("CLEAN +15").
const PURSE_FORMAT := "Purse +%d"
const CLEAN_FORMAT := "CLEAN +%d"
## Addition: a stamp's drop (pixels) and its time (QUAD in), then its dust (three puffs along its foot) and its cue
## (the run summary's stamp: RunSummaryScreen.STAMP_*).
const STAMP_DROP := 2
const STAMP_SECONDS := 0.08
const STAMP_CUE := &"ui_stamp"
const STAMP_BURST := &"dust"
const STAMP_PUFFS := 3
## Addition: the shine over VICTORY, the main menu logo's sweep (HomeScreen's) in gold with a white leading edge (the
## letters are pale, so the logo's warm white would not show on them): 6 px wide, 85 % (banner_shine.gdshader).
const SHINE_WIDTH := 6.0
const SHINE_STRENGTH := 0.85
const SHINE_COLOR := UiPalette.GOLD
const SHINE_SHADER := preload("res://scripts/ui/hud/banner_shine.gdshader")

var _floor_label: Label
var _biome: Label
var _goal: Label
var _practice: Label
var _tween: Tween = null
# Milestone 20 step 6: the letters' reveal.
var _reveal: Tween = null
var _free: Rect2 = Rect2()
var _map: Rect2 = Rect2()
# Milestone 21 step 5: whether the staged victory shows, its stamps' dust, the shine's material and its sweep.
var _victory: bool = false
var _bursts: PixelBurst = null
var _shine: ShaderMaterial = null
var _shine_tween: Tween = null
var _stamps: Array[Tween] = []
# Milestone 22 step 3: a boss's banner waiting for the banner showing ({name, level, powers}; empty for none).
var _pending_boss: Dictionary = {}


func _init() -> void:
	theme_type_variation = &"FloorBannerPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	visible = false
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(column)
	_floor_label = _line(column, &"MicroBold2xLabel")
	_floor_label.uppercase = true
	_biome = _line(column, &"TitleLabel")
	_goal = _line(column, &"MutedLabel")
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_practice = _line(column, &"WarningLabel")
	_practice.text = PRACTICE_TEXT


## Proposed: Shows the banner of the run's current floor.
func show_floor(run: RunSession) -> void:
	if run == null or run.current_floor == null:
		return
	var count := run.floor_count()
	_floor_label.theme_type_variation = &"MicroBold2xLabel"
	_goal.theme_type_variation = &"MutedLabel"
	if run.is_bout():
		var card := run.selection.bout
		_floor_label.text = "%s bout" % Enums.tier_name(card.tier)
		_biome.text = card.arena.display_name if card.arena != null else ""
		_biome.visible = not _biome.text.is_empty()
		_goal.text = GOAL_BOUT
		_practice.visible = false
		_play()
		return
	_floor_label.text = "Floor %d of %d" % [run.floor_index + 1, count]
	# DECISIONS LV11 (step 2; UI_DESIGN 34.4): a floor with a band reads "FLOOR 4 · LEVELS 26–30", in the tone of its top
	# level against the hero.
	var floor_band := run.band()
	# Milestone 22 step 3 (UI_DESIGN 34.4): the boss's floor names the boss, in its level's tone.
	var boss_level := Bosses.level_of(run, run.floor_index)
	if boss_level > 0:
		_floor_label.text = boss_floor_line(run.floor_index + 1, boss_level)
		_floor_label.theme_type_variation = LevelBadge.banner_variation_of(MonsterLevels.tone_for(run, boss_level))
	elif floor_band != FloorBands.NONE:
		_floor_label.text = band_line(run.floor_index + 1, floor_band)
		_floor_label.theme_type_variation = LevelBadge.banner_variation_of(MonsterLevels.tone_for(run, floor_band.y))
	var biome := ""
	if not run.current_floor.biomes.is_empty() and run.current_floor.biomes[0] != null:
		biome = run.current_floor.biomes[0].display_name
	_biome.text = biome
	_biome.visible = not biome.is_empty()
	_goal.text = GOAL_FINAL if run.floor_index >= count - 1 else GOAL_STAIRS
	if boss_level > 0:
		_goal.text = GOAL_BOSS
	_practice.theme_type_variation = &"WarningLabel"
	_practice.text = PRACTICE_TEXT
	_practice.visible = HudTooltips.is_practice(run)
	if run.is_abyss():
		_show_abyss(run)
	_play()


## Addition (milestone 22 step 2; UI_DESIGN 34.4): the banner's first line on a floor of [param band]: "Floor 4 ·
## Levels 26–30" (upper-cased by the label; "Level 7" for one level).
static func band_line(floor_number: int, band: Vector2i) -> String:
	var levels := "Levels %s" % FloorBands.range_text(band) if band.x != band.y else "Level %d" % band.x
	return "Floor %d · %s" % [floor_number, levels]


## Addition (milestone 22 step 3; UI_DESIGN 34.3, 34.4): the boss floor's first line, the descent dialog's title:
## "Floor 9 · The boss · Level 50".
static func boss_floor_line(floor_number: int, boss_level: int) -> String:
	return "Floor %d · The boss · Level %d" % [floor_number, boss_level]


## Addition (milestone 22 step 3; UI_DESIGN 34.4): the boss's banner's third line: "Lv 50 · Vampiric · Mighty" (its
## level, then its powers, if it wears any).
static func boss_line(boss_level: int, powers: PackedStringArray) -> String:
	var parts := PackedStringArray(["Lv %d" % boss_level])
	parts.append_array(powers)
	return " · ".join(parts)


## Addition (milestone 22 step 3, DECISIONS LV15; UI_DESIGN 34.4): the boss's banner on its first sight, the floor
## banner's panel and timing: "BOSS" (GapBannerDeadly), [param boss_name] (TitleLabel), [method boss_line] (MutedLabel).
## While another banner shows (the floor's, on an arrival that sees the boss at once) it waits for that one to end.
func show_boss(boss_name: String, boss_level: int, powers: PackedStringArray) -> void:
	if visible and not _victory:
		_pending_boss = {"name": boss_name, "level": boss_level, "powers": powers}
		return
	_pending_boss = {}
	_floor_label.theme_type_variation = &"GapBannerDeadly"
	_floor_label.text = BOSS_TEXT
	_biome.text = boss_name
	_biome.visible = not boss_name.is_empty()
	_goal.theme_type_variation = &"MutedLabel"
	_goal.text = boss_line(boss_level, powers)
	_practice.visible = false
	_play()


## Addition (milestone 22 step 3; tests): whether a boss's banner waits for the one showing.
func boss_pending() -> bool:
	return not _pending_boss.is_empty()


# The Abyss's banner (UI_DESIGN 17.5): "FLOOR 7" with no count, the depth's goal line; a landing's "LANDING · FLOOR
# 10" and its purse and rest in success; the fourth line "A new record: floor 13." on the first floor past the record.
func _show_abyss(run: RunSession) -> void:
	var here := run.floor_number()
	var rules := run.game.abyss
	var landing := rules.is_landing(here)
	_floor_label.text = "Landing · floor %d" % here if landing else "Floor %d" % here
	# Milestone 22 step 6 (UI_DESIGN 34.10): the floor's band as 34.4's ("FLOOR 7 · LEVELS 40–44", a landing's
	# "LANDING · FLOOR 10 · LEVELS 46–50"), or its boss ("FLOOR 14 · THE BOSS · LEVEL 62"), in its top level's tone.
	var floor_band := run.band()
	var boss_level := Bosses.level_of(run, run.floor_index)
	if boss_level > 0:
		_floor_label.text = boss_floor_line(here, boss_level)
		_floor_label.theme_type_variation = LevelBadge.banner_variation_of(MonsterLevels.tone_for(run, boss_level))
	elif floor_band != FloorBands.NONE:
		_floor_label.text = ("Landing · " if landing else "") + band_line(here, floor_band)
		_floor_label.theme_type_variation = LevelBadge.banner_variation_of(MonsterLevels.tone_for(run, floor_band.y))
	_goal.text = AbyssText.banner_goal(rules, here)
	if landing:
		_goal.theme_type_variation = &"SuccessLabel"
	_practice.visible = run.record_before > 0 and here == run.record_before + 1
	if _practice.visible:
		_practice.text = "A new record: floor %d." % here
		_practice.theme_type_variation = &"SuccessLabel"


## Addition (DECISIONS CO8, UI_DESIGN 15.5): the VICTORY banner: "The crowd roars", VICTORY and [param text] (the
## purse line) in success, with the floor banner's timing.
func show_victory(text: String) -> void:
	_floor_label.theme_type_variation = &"MicroBold2xLabel"
	_floor_label.text = "The crowd roars"
	_biome.text = "VICTORY"
	_biome.visible = true
	_goal.text = text
	_goal.theme_type_variation = &"SuccessLabel"
	_practice.visible = false
	_play()


## Addition (milestone 21 step 5; DECISIONS MJ8; UI_DESIGN 33.6): opens a won bout's banner in stages: "The crowd roars"
## (its letters revealing), VICTORY, the purse line ("Purse +[param purse]") and, for a [param bonus] above 0, the
## clean line ("CLEAN +[param bonus]"), the last three hidden until [method stamp_victory], [method count_purse] and
## [method stamp_clean] show them. It fades in over [constant FADE_IN] and drops [constant VICTORY_DROP] px into place
## (BOUNCE; at Interface motion Calm or Off it fades in place), then holds until [method fade_away]. The texts are whole
## from the start ([method lines] reads them).
func open_victory(purse: int, bonus: int) -> void:
	_floor_label.theme_type_variation = &"MicroBold2xLabel"
	_kill_tween()
	_victory = true
	visible = true
	modulate.a = 0.0
	_floor_label.text = CROWD_TEXT
	_biome.text = VICTORY_TEXT
	_biome.visible = true
	_goal.text = PURSE_FORMAT % maxi(purse, 0)
	_goal.theme_type_variation = &"SuccessLabel"
	_practice.text = CLEAN_FORMAT % maxi(bonus, 0)
	_practice.theme_type_variation = &"SuccessLabel"
	_practice.visible = bonus > 0
	_layout()
	for label: Label in [_biome, _goal, _practice]:
		label.modulate.a = 0.0
	_reveal = create_tween()
	_floor_label.visible_ratio = 0.0
	_reveal.tween_property(_floor_label, ^"visible_ratio", 1.0, REVEAL).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 1.0, FADE_IN).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	if UiMotion.motion_level() == Settings.MOTION_FULL:
		UiMotion.spring_in(self, Vector2(0.0, -VICTORY_DROP), UiSpring.Preset.BOUNCE)


## Addition: VICTORY lands as a stamp: shown at once [constant STAMP_DROP] px high, it drops into place over
## [constant STAMP_SECONDS] (QUAD in; no offset at Interface motion Off), then three dust puffs rise at its foot and
## ui_stamp plays.
func stamp_victory() -> void:
	if _victory:
		_stamp(_biome)


## Addition: the purse line counts up from 0 to [param purse] over [param seconds] ("Purse +0" to "Purse +60", QUAD
## out, ui_count_tick rising as it goes: UiMotion.count_up).
func count_purse(purse: int, seconds: float) -> void:
	if not _victory:
		return
	_goal.modulate.a = 1.0
	UiMotion.count_up(_goal, 0, maxi(purse, 0), seconds, PURSE_FORMAT)


## Addition: a clean win's bonus line lands as a stamp (as [method stamp_victory]); nothing without a bonus.
func stamp_clean() -> void:
	if _victory and _practice.visible:
		_stamp(_practice)


## Addition: the main menu logo's shine crosses VICTORY once over [param seconds] (a diagonal line of light on its
## letters). Reduce flashing drops it. Returns whether it shines.
func shine_victory(seconds: float) -> bool:
	if not _victory or UiMotion.reduce_flashing() or not is_inside_tree():
		return false
	_end_shine()
	if _shine == null:
		_shine = ShaderMaterial.new()
		_shine.shader = SHINE_SHADER
		_shine.set_shader_parameter(&"width", SHINE_WIDTH)
		_shine.set_shader_parameter(&"strength", SHINE_STRENGTH)
		_shine.set_shader_parameter(&"glint_color", SHINE_COLOR)
		_shine.set_shader_parameter(&"edge_color", Color.WHITE)
	var span := _text_span(_biome)
	var font := _biome.get_theme_font(&"font")
	var height := font.get_height(_biome.get_theme_font_size(&"font_size")) if font != null else _biome.size.y
	_shine.set_shader_parameter(&"origin", Vector2(span.x, floorf((_biome.size.y - height) / 2.0)))
	_shine.set_shader_parameter(&"area", Vector2(span.y, height))
	_shine.set_shader_parameter(&"sweep", 0.0)
	_biome.material = _shine
	_shine_tween = create_tween()
	_shine_tween.tween_method(func(t: float) -> void: _shine.set_shader_parameter(&"sweep", t), 0.0, 1.0,
			maxf(seconds, 0.001)).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	_shine_tween.tween_callback(_end_shine)
	return true


## Addition: how far the shine has crossed VICTORY now (0 to 1; -1 when none shines) (tests).
func victory_shine() -> float:
	if _shine == null or _biome.material != _shine:
		return -1.0
	return float(_shine.get_shader_parameter(&"sweep"))


## Addition: the staged victory fades out over [param seconds] and hides (the win written; a skip). What shows stays
## as it is while it fades.
func fade_away(seconds: float = FADE_OUT) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if not visible:
		return
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 0.0, maxf(seconds, 0.001)).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(hide_banner)


## Addition: whether the staged victory shows (between [method open_victory] and the banner's hiding).
func is_victory() -> bool:
	return _victory and visible


## Addition: the drawn share of each line now ([floor, title, goal, practice]: 0 hidden, 1 shown), the banner's own
## fade apart (tests: what a stamp or a count has shown).
func shown_lines() -> Array[float]:
	var out: Array[float] = []
	for label: Label in [_floor_label, _biome, _goal, _practice]:
		out.append(label.modulate.a * label.visible_ratio if label.visible else 0.0)
	return out


## Addition: the stamps' dust (tests, captures; null before the first stamp).
func bursts() -> PixelBurst:
	return _bursts


# [param label] lands as a stamp: shown at once STAMP_DROP px high, dropping into place, then its dust and its cue.
func _stamp(label: Label) -> void:
	label.modulate.a = 1.0
	UiMotion.slide_in(label, Vector2(0.0, -STAMP_DROP), STAMP_SECONDS, 0.0, false, Tween.TRANS_QUAD, Tween.EASE_IN)
	var landing := create_tween()
	landing.tween_interval(STAMP_SECONDS)
	landing.tween_callback(_land_stamp.bind(label))
	_stamps.append(landing)


# A stamp landed: its dust along the text's foot and the stamp's cue.
func _land_stamp(label: Label) -> void:
	if not is_inside_tree() or not visible:
		return
	Audio.play(STAMP_CUE)
	if _bursts == null:
		_bursts = PixelBurst.new()
		_bursts.name = "StampDust"
		add_child(_bursts)
	_bursts.set_amount(int(Settings.get_value(Settings.PARTICLES)))
	var span := _text_span(label)
	var foot := label.position + label.get_parent_control().position + Vector2(0.0, label.size.y)
	var def := PixelBurst.burst(STAMP_BURST)
	var lift := def.offset if def != null else Vector2.ZERO
	for i in STAMP_PUFFS:
		var x := span.x + span.y * float(i) / float(maxi(STAMP_PUFFS - 1, 1))
		_bursts.emit(STAMP_BURST, (foot + Vector2(x, -2.0) - lift).round())


# The text of [param label] across it: [left, width] in its own pixels (centred labels).
func _text_span(label: Label) -> Vector2:
	var font := label.get_theme_font(&"font")
	if font == null:
		return Vector2(0.0, label.size.x)
	var width := minf(label.size.x, font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			label.get_theme_font_size(&"font_size")).x)
	return Vector2(floorf((label.size.x - width) / 2.0), width)


func _end_shine() -> void:
	if _shine_tween != null and _shine_tween.is_valid():
		_shine_tween.kill()
	_shine_tween = null
	if _biome != null and _biome.material == _shine:
		_biome.material = null


# The staged victory's parts back to the plain banner's (every line drawn, no stamp, count or shine running).
func _reset_victory() -> void:
	_victory = false
	for landing: Tween in _stamps:
		if landing != null and landing.is_valid():
			landing.kill()
	_stamps.clear()
	_end_shine()
	for label: Label in [_floor_label, _biome, _goal, _practice]:
		if label != null:
			UiMotion.stop_slide(label)
			label.modulate.a = 1.0
	if _goal != null:
		UiMotion.stop_count(_goal)
	UiMotion.stop_slide(self)


# Fades the banner in, holds it and fades it out. Milestone 20 step 6 (UI_DESIGN 32.6): meanwhile each line's letters
# appear left to right over REVEAL seconds (its visible ratio; the text itself is whole from the start).
func _play() -> void:
	_kill_tween()
	visible = true
	modulate.a = 0.0
	_layout()
	_reveal = create_tween().set_parallel(true)
	for label: Label in [_floor_label, _biome, _goal, _practice]:
		label.visible_ratio = 0.0
		_reveal.tween_property(label, ^"visible_ratio", 1.0, REVEAL).set_trans(Tween.TRANS_LINEAR) \
				.set_ease(Tween.EASE_IN_OUT)
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 1.0, FADE_IN).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_interval(HOLD)
	_tween.tween_property(self, ^"modulate:a", 0.0, FADE_OUT).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_on_played)


# The banner's fade ended: it hides, and a boss's banner waiting for it shows (milestone 22 step 3).
func _on_played() -> void:
	hide_banner()
	if not _pending_boss.is_empty():
		var waiting := _pending_boss
		_pending_boss = {}
		show_boss(str(waiting["name"]), int(waiting["level"]), waiting["powers"])


## Proposed: Hides it at once.
func hide_banner() -> void:
	_kill_tween()
	visible = false
	modulate.a = 1.0


## Proposed addition: Places the banner from the free rect and the map area (map-area coordinates of the HUD).
func place(free_rect: Rect2, map_rect: Rect2) -> void:
	_free = free_rect
	_map = map_rect
	if visible:
		_layout()


## Proposed addition: The lines shown (tests): floor, biome, goal, practice ("" when hidden).
func lines() -> PackedStringArray:
	return PackedStringArray([_floor_label.text, _biome.text, _goal.text,
			_practice.text if _practice.visible else ""])


## Proposed addition: Whether the fade sequence is running.
func is_showing() -> bool:
	return visible


## Addition (milestone 22 step 2; UI_DESIGN 34.4): the first line's Theme variation (its band's gap tone; tests).
func floor_line_variation() -> StringName:
	return _floor_label.theme_type_variation


## Proposed addition: The rect the banner takes for a free rect and a map area (pure, tests).
static func rect_for(free_rect: Rect2, map_rect: Rect2, practice: bool) -> Rect2:
	var area := free_rect if free_rect.size.x >= MIN_FREE else map_rect
	var width := floorf(minf(MAX_WIDTH, area.size.x - 16.0))
	var height := HEIGHT_PRACTICE if practice else HEIGHT
	return Rect2(floorf(area.position.x + (area.size.x - width) / 2.0), TOP, width, height)


func _layout() -> void:
	var area := _free if _free.has_area() else _map
	var rect := rect_for(area, _map if _map.has_area() else area, _practice.visible)
	var box := get_theme_stylebox(&"panel")
	var margins := box.get_minimum_size() if box != null else Vector2(24, 12)
	var inner := maxf(rect.size.x - margins.x, 0.0)
	# An autowrapping label measures its height at its current width: give every line the inner width first, so the
	# banner's height is known now (90, 105 with the practice line, more only when the goal wraps in a narrow rect).
	var content_height := 0.0
	for label: Label in [_floor_label, _biome, _goal, _practice]:
		label.custom_minimum_size = Vector2(inner, 0)
		label.size = Vector2(inner, label.size.y)
		if label.visible:
			content_height += ceilf(label.get_minimum_size().y)
	var height := maxf(rect.size.y, content_height + margins.y)
	custom_minimum_size = Vector2(rect.size.x, height)
	position = rect.position
	size = Vector2(rect.size.x, height)


func _line(parent: Control, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Milestone 20 step 6: the reveal hides letters after the text is shaped, so the lines keep their size and place.
	label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	parent.add_child(label)
	return label


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _reveal != null and _reveal.is_valid():
		_reveal.kill()
	_reveal = null
	for label: Label in [_floor_label, _biome, _goal, _practice]:
		if label != null:
			label.visible_ratio = 1.0
	# Milestone 21 step 5: a staged victory ends with it.
	_reset_victory()


## Addition (milestone 20 step 6): the share of the banner's letters shown now (tests; 1 when whole).
func revealed() -> float:
	return _floor_label.visible_ratio if _floor_label != null else 1.0
