class_name HuntInfo
extends RefCounted
## The hunt's words the windows share (GDD §14.5 HUNT block, §15.4 Quest Log, §15.2's boss tracker tooltip): the boss's
## names, its gate chip, the Hunt objective line, the Lair Intel text, the "Next" line, every boss counter and the clue
## counts, read from a WorldSession. Review change 1 put every hunt count here and in the tracker's tooltip, never in
## the sidebar. Everything degrades to "" or empty on a bare arena run (no hunt). Never instantiated.

## The lit Intel pip glyph (12 × 12; the Trade tab's rumor icon; the pip rows draw the theme's IntelPip diamonds).
const PIP_LIT := preload("res://assets/icons/glyphs/intel_pip.png")
## The unlit pip.
const PIP_UNLIT := preload("res://assets/icons/glyphs/intel_pip_empty.png")


## The hunt session of [param run] (null for a bare arena run).
static func session_of(run: RunSession) -> WorldSession:
	return run as WorldSession if run is WorldSession else null


## True when [param run] is a hunt with its POI module (the windows show hunt content).
static func is_hunt(run: RunSession) -> bool:
	var session := session_of(run)
	return session != null and session.hunt != null and session.boss_def != null


## The boss's short name ("Morvath").
static func boss_name(run: RunSession) -> String:
	var session := session_of(run)
	if session == null or session.boss_def == null:
		return ""
	return session.boss_def.display_name


## The boss's full name ("Morvath, the Lich King").
static func full_name(run: RunSession) -> String:
	var session := session_of(run)
	if session == null or session.boss_def == null:
		return ""
	var def := session.boss_def
	return "%s, %s" % [def.display_name, def.title] if not def.title.is_empty() else def.display_name


## The boss's colour (the hunt token).
static func color(run: RunSession) -> Color:
	var session := session_of(run)
	return session.boss_def.color if session != null and session.boss_def != null else UiPalette.hunt()


## The gate chip's word (GDD §15.2's table): Morvath UNSEEN → AWAKE; a warded boss WARDED → OPEN; DEAD once slain.
static func gate_chip(run: RunSession) -> String:
	var session := session_of(run)
	if session == null or session.boss_def == null:
		return ""
	var spawn := session.boss_spawn
	if spawn != null and spawn.boss_id != 0 and not spawn.is_alive() and spawn.is_awake():
		return "SLAIN"
	if session.boss_def.gate == Enums.Gate.INVULNERABLE_UNTIL and session.structures != null:
		return "WARDED" if session.structures.standing_count() > 0 else "OPEN"
	if spawn != null and spawn.is_awake():
		return "AWAKE"
	return "UNSEEN"


## The Lair Intel level (0-3).
static func intel_level(run: RunSession) -> int:
	var session := session_of(run)
	return session.hunt.intel.level if session != null and session.hunt != null and session.hunt.intel != null else 0


## "LAIR INTEL 2/3" (the pips are drawn beside it).
static func intel_text(run: RunSession) -> String:
	return "LAIR INTEL %d/%d" % [intel_level(run), LairIntel.MAX_LEVEL]


## The Hunt objective, worded as the objective tracker's Hunt row (§15.3): "Find Morvath's lair (Intel 1/3)" until
## the lair is marked, then "Slay Morvath".
static func objective_line(run: RunSession) -> String:
	var session := session_of(run)
	if session == null or session.hunt == null or session.hunt.intel == null:
		return ""
	var intel := session.hunt.intel
	var lines := session.boss_def.objective_lines if session.boss_def != null else PackedStringArray()
	if intel.level >= LairIntel.MAX_LEVEL or intel.lair_marked:
		if lines.size() > 1:
			return lines[1].replace("{n}", str(intel.level))
		return "Slay %s" % boss_name(run)
	return intel.tracker_line()


## The HUNT block's "Next" line (§14.5).
static func next_line(run: RunSession) -> String:
	var session := session_of(run)
	if session == null or session.hunt == null or session.hunt.intel == null:
		return ""
	return "Next: " + session.hunt.intel.next_line()


## Every boss counter, one line each, in order (§14.5: the full home of the hunt's numbers, review change 1):
## Morvath's "Cursed Graveyards destroyed 0/3".
static func counter_lines(run: RunSession) -> PackedStringArray:
	var out := PackedStringArray()
	var session := session_of(run)
	if session == null or session.structures == null or session.structures.total() <= 0:
		return out
	var done := session.structures.destroyed_count()
	var total := session.structures.total()
	var lines := session.boss_def.objective_lines if session.boss_def != null else PackedStringArray()
	if lines.size() > 2:
		out.append(lines[2].replace("{n}", str(done)).replace("{total}", str(total)))
	else:
		var noun := session.boss_def.structure.display_name if session.boss_def != null \
				and session.boss_def.structure != null else "Structures"
		out.append("%s destroyed %d/%d" % [noun, done, total])
	return out


## "Clue sites 1/3 · clue quests 0/2 · rumors bought 1" (§14.5), or "".
static func counts_line(run: RunSession) -> String:
	var session := session_of(run)
	if session == null or session.hunt == null:
		return ""
	var counts := session.hunt.hunt_counts()
	return "Clue sites %d/%d · clue quests %d/%d · rumors bought %d" % [int(counts.get("clue_sites", 0)),
			int(counts.get("clue_sites_total", 0)), int(counts.get("clue_quests", 0)),
			int(counts.get("clue_quests_total", 0)), int(counts.get("rumors", 0))]


## The boss's 128-px sprite (its portrait), or null.
static func portrait(run: RunSession) -> Texture2D:
	var session := session_of(run)
	if session == null or session.boss_def == null:
		return null
	return session.boss_def.portrait if session.boss_def.portrait != null else session.boss_def.sprite


## The hero's pool word: "Energy" or "Mana" on a hunt (CharacterDef.resource), DD's "MP" on a bare arena run.
static func pool_word(run: RunSession) -> String:
	var session := session_of(run)
	if session == null or session.character == null:
		return "MP"
	return "Energy" if session.character.resource == Enums.HeroResource.ENERGY else "Mana"


## The hero's 128-px sprite (the character's, else its template's, else its body's), or null.
static func hero_sprite(run: RunSession) -> Texture2D:
	if run == null or run.player == null:
		return null
	var session := session_of(run)
	if session != null and session.character != null and session.character.sprite != null:
		return session.character.sprite
	var hero := run.player
	if hero.template != null and hero.template.texture != null:
		return hero.template.texture
	return hero.body.texture if hero.body != null else null


## A row of [param lit] of [param total] Intel pips (gate C: the theme's IntelPip diamonds, GDD §15.2 H2, §17.6; the
## lit ones white tinted [param tint], the unlit ones in the hairline).
static func pip_row(lit: int, tint: Color, total: int = LairIntel.MAX_LEVEL) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.theme_type_variation = &"IntelPip"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in total:
		var pip := IntelPipView.new()
		pip.lit = i < lit
		if pip.lit:
			pip.self_modulate = tint
		row.add_child(pip)
	row.add_theme_constant_override(&"separation", row.get_theme_constant(&"gap", &"IntelPip"))
	return row


## Gate C (GDD §17.6 IntelPip): one Lair Intel pip, a diamond of the theme's IntelPip [code]size[/code] drawn in its
## [code]lit[/code] or [code]unlit[/code] colour (the fonts draw no ◆).
class IntelPipView extends Control:
	## Whether this pip is lit.
	var lit: bool = false

	func _init() -> void:
		theme_type_variation = &"IntelPip"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _get_minimum_size() -> Vector2:
		var side := float(get_theme_constant(&"size", &"IntelPip"))
		return Vector2(side, side)

	func _draw() -> void:
		var side := get_theme_constant(&"size", &"IntelPip")
		var ink := get_theme_color(&"lit" if lit else &"unlit", &"IntelPip")
		var half := floori(side / 2.0)
		for dy in range(-half, half + 1):
			var width := (half - absi(dy)) * 2 + 1
			draw_rect(Rect2(half - floorf(width / 2.0), half + dy, width, 1), ink)
