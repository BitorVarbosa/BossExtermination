class_name WeekendText
extends RefCounted
## The weekend daily's warning in words (DECISIONS WE9, WE10, WE16; UI_DESIGN 23; ARCHITECTURE §30.5): the daily card's
## WEEKEND badge and line, the Daily button's chip, the confirmation before a long daily ("A long dungeon"), the
## dungeon tooltip's line and the leave dialog's line. One place for every string, so the menu, party select, the HUD
## and the leave dialog say the same thing.

## The badge's text (the card, party select).
const BADGE_TEXT := "WEEKEND"
## The badge's and the chip's theme variation (UI_DESIGN 23.6).
const BADGE := &"BadgeWeekend"
## The confirmation's title.
const TITLE := "A long dungeon"
## The confirmation's Go in button.
const GO_ID := &"go"
## The confirmation's Not now button.
const CANCEL_ID := &"not_now"
## The leave's reward in one sentence, said every day (the confirmation, the ladder's tooltip; DECISIONS UL5).
const DEEPER_PAYS := "Leaving the dungeon at deeper floors gets you a greater reward."


## The size of the daily of [param day_seed] on the shipped content (WeekendSize.of_daily on DB.config), or null.
static func size_of(day_seed: int) -> WeekendSize:
	return WeekendSize.of_daily(DB.config, day_seed)


## The daily card's second line on a weekend: "Basic Ruins · 4 floors: a long dungeon".
static func card_line(size: WeekendSize, dungeon_name: String) -> String:
	return "%s · %s: a long dungeon" % [dungeon_name, UiFormat.count_noun(size.floor_count, "floor")]


## The Daily button's chip: "4 FLOORS".
static func chip_text(size: WeekendSize) -> String:
	return ("%d floors" % size.floor_count).to_upper()


## The contracts' factor as the UI writes it: "×1.5", "×2".
static func factor_text(size: WeekendSize) -> String:
	return UiFormat.times(size.factor())


## The dungeon tooltip's line in the run: "Weekend daily: 9 floors instead of a weekday's 6." (amended, step 2: the extra
## enemies and chests retired, DECISIONS LV8).
static func dungeon_tip(size: WeekendSize) -> String:
	return "Weekend daily: %d floors instead of a weekday's %d." % [size.floor_count, size.base_floors]


## The leave dialog's line below a weekend daily's last floor: "From floor 4: +1000 XP." ("" when there is none).
static func leave_line(info: LeaveInfo) -> String:
	if info == null or info.weekend_xp <= 0 or info.weekend_floor <= 0:
		return ""
	return "From floor %d: +%d XP." % [info.weekend_floor, info.weekend_xp]


## The confirmation's body lines (UI_DESIGN 23.3, amended by 34.6 and 40.5) as [code]{"text", "tone"}[/code], an extra
## floor's line with its [code]"color"[/code] too. [param state] is the home screen's daily state plus "dungeon" (the
## dungeon type), "contracts" (true while today's contracts are posted and unpaid) and "ironman" (the hero's name, or
## ""): the day and its floors against a weekday's, one line an extra floor ([method extra_floor_lines]), the leave's
## reward in one sentence ([constant DEEPER_PAYS]; not on a completed daily, which says that a replay saves nothing
## instead), the contracts' factor, the exit door and the ironman note. Amended (step 2, DECISIONS WE9, LV8): the extra
## enemies, chests and hoard items retired, so their line went. Amended (2026-11-14, DECISIONS UL5, the user's word):
## the extra floors' bands one floor a line, orange to red, and the leave's XP figures gave way to [constant
## DEEPER_PAYS].
static func dialog_lines(size: WeekendSize, state: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dungeon := state.get("dungeon") as DungeonRunConfig
	out.append({"text": "%s's daily has %d floors against a weekday's %d." % [size.day_name, size.floor_count,
			size.base_floors], "tone": &""})
	out.append_array(extra_floor_lines(size, dungeon))
	if bool(state.get("done", false)):
		out.append({"text": "Completed today: a replay saves nothing.", "tone": &"warning"})
	else:
		out.append({"text": DEEPER_PAYS, "tone": &""})
	if bool(state.get("contracts", false)):
		out.append({"text": "Today's contracts count and pay %s." % factor_text(size), "tone": &""})
	out.append({"text": "The exit door is on every floor.", "tone": &"muted"})
	var hero := str(state.get("ironman", ""))
	if not hero.is_empty():
		out.append({"text": "Ironman: a death deletes %s." % hero, "tone": &"danger"})
	return out


## Addition (2026-11-14, DECISIONS UL5): the confirmation's lines for the weekend's extra floors from [param dungeon]'s
## ladder, one a floor: "Floor 7: Level 40–44", "Floor 8: Level 42–46", "Floor 9: Boss level 50" (the boss under
## [param game]'s boss rules, DB.config's by default; "Floor 9: Level 45–48" without them), as
## [code]{"text", "tone": &"", "color": Color}[/code], their colours stepping from [constant UiPalette.GAP_HARD]'s
## orange on the first extra floor to [constant UiPalette.GAP_DEADLY]'s red on the last ([method floor_color]). Empty
## without a ladder. It replaced step 2's one sentence, "Floors 7 and 8: levels 40 to 44 and 42 to 46. Floor 9: a boss
## of level 50.", at the user's word ("horrible to read").
static func extra_floor_lines(size: WeekendSize, dungeon: DungeonRunConfig, game: GameConfig = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if size == null or dungeon == null or dungeon.floor_bands.is_empty() or size.floor_count <= size.base_floors:
		return out
	var bands := FloorBands.ladder(dungeon, size.floor_count)
	var rules := game if game != null else DB.config
	var boss := Bosses.daily_boss_floor(rules, dungeon, size.floor_count) == size.floor_count
	var extra := size.floor_count - size.base_floors
	for f: int in range(size.base_floors, size.floor_count):
		var text := "Floor %d: %s" % [f + 1, band_text(bands[f])]
		if boss and f == size.floor_count - 1:
			text = "Floor %d: Boss level %d" % [f + 1, rules.bosses.level]
		out.append({"text": text, "tone": &"", "color": floor_color(f - size.base_floors, extra)})
	return out


## A band as an extra floor's line writes it: "Level 40–44", "Level 50" ("" for none).
static func band_text(band: Vector2i) -> String:
	if band == FloorBands.NONE:
		return ""
	return "Level %d–%d" % [band.x, band.y] if band.x != band.y else "Level %d" % band.x


## The colour of extra floor [param index] (0-based) of [param count]: [constant UiPalette.GAP_HARD]'s orange on the
## first, [constant UiPalette.GAP_DEADLY]'s red on the last, the steps between evenly mixed (one extra floor is red).
static func floor_color(index: int, count: int) -> Color:
	if count <= 1:
		return UiPalette.GAP_DEADLY
	return UiPalette.GAP_HARD.lerp(UiPalette.GAP_DEADLY, clampf(float(index) / float(count - 1), 0.0, 1.0))


## The confirmation (UI_DESIGN 23.3): "A long dungeon", [method dialog_lines], [Not now Esc] and [Go in Enter] (the
## focus on Go in). [param on_go] runs once it closed by Go in, [param on_cancel] by Not now (Esc).
static func dialog_spec(size: WeekendSize, state: Dictionary, on_go: Callable, on_cancel: Callable) -> DialogSpec:
	var spec := DialogSpec.new(TITLE)
	for line: Dictionary in dialog_lines(size, state):
		if line.has("color"):
			spec.rich_line("[color=%s]%s[/color]" % [UiPalette.hex(line["color"]), str(line["text"])])
		else:
			spec.line(str(line["text"]), line["tone"])
	spec.button(CANCEL_ID, "Not now", DialogSpec.STYLE_ACTION, on_cancel, "Esc")
	spec.button(GO_ID, "Go in", DialogSpec.STYLE_PRIMARY, on_go, "Enter")
	spec.cancelled_by(CANCEL_ID)
	spec.focused(GO_ID)
	return spec


## The items a weekend's hoard holds: its template's rolls plus the day's extra ones (the dungeon type's hoard; 2 + the
## extra rolls without one).
static func hoard_items(size: WeekendSize, dungeon: DungeonRunConfig) -> int:
	var rolls := dungeon.hoard_template.loot_rolls if dungeon != null and dungeon.hoard_template != null else 2
	return rolls + size.hoard_rolls


## The leave XP before the multiplier of a saved leave from floor [param floor_number] (1-based) of [param dungeon]'s
## ladder on the shipped content: LevelRules' by the floor's band (FloorBands.leave_xp, DECISIONS LV13), the
## progression's flat leave XP without a ladder or level rules; 0 without the content.
static func leave_xp(dungeon: DungeonRunConfig = null, floor_number: int = 1) -> int:
	var game := DB.config
	if game == null or game.progression == null:
		return 0
	var flat := game.progression.leave_xp
	if dungeon == null or dungeon.floor_bands.is_empty():
		return flat
	var bands := FloorBands.ladder(dungeon, maxi(1, floor_number))
	return FloorBands.leave_xp(bands[bands.size() - 1], game.levels, flat)
