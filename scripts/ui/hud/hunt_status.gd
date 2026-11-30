class_name HuntStatus
extends RefCounted
## BE phase C3: what the HUD shows of the hunt, read from a WorldSession in one place (GDD §15.2 H1-H2, §15.3, §14.5):
## the boss tracker's gate chip, the boss's counters (a list of any length, GDD's BossDef.counters), the objective
## tracker's Hunt row, Lair Intel and the hunt tooltip. The sidebar shows only the boss's name and gate chip (review
## change 1); every count lives in these helpers' tooltip lines and the World Map's HUNT block. Pure reads, never
## instantiated; a bare arena run (the engine's tests) has no hunt, so every helper answers "nothing" for it.
##
## Why here and not in the core: BossDef has no `counters` or `short_name` field yet (GDD §15.2 names them); until it
## does (requested in docs/build/status/c3_hud.md), [method counters] derives the list from the boss's structures and
## its objective lines, and the short name is the display name ("Morvath").

## The setting key of the objective tracker (GDD §15.8 "Quest tracker", on by default); a key Settings does not know
## yet reads as on.
const QUEST_TRACKER_KEY := &"interface/quest_tracker"
## The gate chips (GDD §15.2 "Boss tracker states").
const CHIP_UNSEEN := "UNSEEN"
const CHIP_AWAKE := "AWAKE"
const CHIP_WARDED := "WARDED"
const CHIP_OPEN := "OPEN"
const CHIP_ASLEEP := "ASLEEP"
const CHIP_ABSENT := "ABSENT"
const CHIP_RISEN := "RISEN"
const CHIP_SLAIN := "SLAIN"
## The tooltip line until Lair Intel 3 or the first sight (GDD §15.6 "HUD").
const ABILITIES_HINT := "Lair Intel 3 reveals its abilities."
## The tracker tooltip's footers.
const FOOTER := "CLICK: WORLD MAP · RIGHT-CLICK: QUEST LOG"
const FOOTER_DETAILS := " · SHIFT+CLICK: DETAILS"


## The hunt's session of [param run], or null (a bare arena run).
static func session_of(run: RunSession) -> WorldSession:
	var hunt := run as WorldSession
	if hunt == null or hunt.boss_def == null:
		return null
	return hunt


## Whether [param run] is a hunt with a boss (the Hunt band shows).
static func is_hunt(run: RunSession) -> bool:
	return session_of(run) != null


## The boss's short name (GDD §15.2 line 1: BossDef.short_name; the display name until the field exists).
static func short_name(session: WorldSession) -> String:
	if session == null or session.boss_def == null:
		return ""
	return session.boss_def.display_name


## Lair Intel (0-3).
static func intel_level(session: WorldSession) -> int:
	if session == null or session.hunt == null or session.hunt.intel == null:
		return 0
	return session.hunt.intel.level


## Whether the boss has been seen (its first sight's banner played).
static func boss_seen(session: WorldSession) -> bool:
	if session == null or session.boss_spawn == null or session.boss_spawn.state == null:
		return false
	return session.boss_spawn.state.announced


## Whether the boss's Inspect page opens from the tracker (GDD §12.4: Lair Intel 3 or after the first sight).
static func details_open(session: WorldSession) -> bool:
	return intel_level(session) >= LairIntel.MAX_LEVEL or boss_seen(session)


## The gate chip (GDD §15.2 line 2): Morvath UNSEEN → AWAKE; a warding boss WARDED → OPEN; a sleeping one ASLEEP →
## AWAKE; an absent one ABSENT → RISEN; SLAIN once the boss is dead.
static func gate_chip(session: WorldSession) -> String:
	if session == null or session.boss_def == null:
		return ""
	var def := session.boss_def
	var spawn := session.boss_spawn
	if spawn != null and spawn.boss_id != 0 and not spawn.is_alive() and session.end_kind == Enums.RunEnd.BOSS_SLAIN:
		return CHIP_SLAIN
	match def.gate:
		Enums.Gate.INVULNERABLE_UNTIL:
			return CHIP_OPEN if session.gate != null and session.gate.is_open() else CHIP_WARDED
		Enums.Gate.ABSENT_UNTIL:
			return CHIP_RISEN if spawn != null and spawn.boss() != null else CHIP_ABSENT
	if def.wake_rule == Enums.WakeRule.ON_HIT_OR_HOARD:
		return CHIP_AWAKE if spawn != null and spawn.is_awake() else CHIP_ASLEEP
	return CHIP_AWAKE if boss_seen(session) or (spawn != null and spawn.is_awake()) else CHIP_UNSEEN


## The boss's counters (GDD §15.2: BossDef.counters, a list of any length, in order), each
## [code]{id, label, value, max, text}[/code]: v1's structure counter ("Cursed Graveyards destroyed 0/3"). Empty for a
## boss without structures. The tooltip and the World Map's HUNT block list them; nothing in the sidebar depends on how
## many there are.
static func counters(session: WorldSession) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if session == null or session.boss_def == null:
		return out
	var structures := session.structures
	if structures != null and structures.total() > 0:
		var destroyed := structures.destroyed_count()
		var total := structures.total()
		var label := _structure_counter_label(session.boss_def)
		out.append({"id": &"structures", "label": label, "value": destroyed, "max": total,
			"text": "%s %d/%d" % [label, destroyed, total]})
	return out


## The objective tracker's Hunt row (GDD §3, §15.3): "Find Morvath's lair (Intel 0/3)" while the lair is unknown, the
## gate's task while a gate stands ("Shatter the Frost Obelisks 1/3"), then "Slay Morvath". Without the glyph, which
## the tracker draws.
static func objective_line(session: WorldSession) -> String:
	if session == null or session.boss_def == null:
		return ""
	var def := session.boss_def
	var lines := def.objective_lines
	var intel := intel_level(session)
	var lair_known := intel >= LairIntel.MAX_LEVEL or boss_seen(session) \
			or (session.hunt != null and session.hunt.intel != null and session.hunt.intel.lair_marked)
	if not lair_known:
		if session.hunt != null and session.hunt.intel != null:
			return session.hunt.intel.tracker_line()
		if lines.size() > 0:
			return _format(lines[0], intel, 0)
	if def.gate != Enums.Gate.NONE and session.structures != null and session.structures.standing_count() > 0 \
			and lines.size() > 2:
		return _format(lines[2], session.structures.destroyed_count(), session.structures.total())
	if lines.size() > 1:
		return _format(lines[1], intel, 0)
	return "Slay %s" % def.display_name


## The boss's gate sentence (BossDef.gate_lines[0] with the structures standing).
static func gate_line(session: WorldSession) -> String:
	if session == null or session.boss_def == null or session.boss_def.gate_lines.is_empty():
		return ""
	var standing := session.structures.standing_count() if session.structures != null else 0
	return _format(session.boss_def.gate_lines[0], standing, 0)


## The current stage's line of the boss ("Rivers freeze in their beds."), "" when it has none.
static func stage_line(session: WorldSession) -> String:
	if session == null or session.boss_def == null or session.clock == null:
		return ""
	var index := session.clock.stage - 1
	var lines := session.boss_def.stage_lines
	return lines[index] if index >= 0 and index < lines.size() else ""


## The hunt card's subtitle in capitals: "BOSS · NECROPOLIS · STANDARD HUNT" (+ " · HUNTER'S GAMBLE").
static func subtitle(session: WorldSession) -> String:
	if session == null or session.boss_def == null:
		return ""
	var parts := PackedStringArray(["BOSS"])
	var biome := session.boss_def.exclusive_biome
	if biome != null and not biome.display_name.is_empty():
		parts.append(biome.display_name.to_upper())
	parts.append("EXPERT HUNT" if session.mode == Enums.Mode.EXPERT else "STANDARD HUNT")
	if session.selection != null and session.selection.gamble:
		parts.append("HUNTER'S GAMBLE")
	return " · ".join(parts)


## The boss tracker's tooltip (GDD §15.2 H2 hover, §15.6 "HUD"): the full name in the hunt's colour, the card line,
## the gate sentence, Lair Intel, the HUNT block's "Next" line, every counter, the stage effect and, until Lair Intel 3
## or the first sight, "Lair Intel 3 reveals its abilities."; the footer names the clicks.
static func tracker_tooltip(session: WorldSession) -> TooltipContent:
	var content := TooltipContent.new()
	if session == null or session.boss_def == null:
		return content
	var hunt := UiPalette.hunt()
	content.titled(session.boss_def.full_name(), hunt, subtitle(session))
	content.section()
	var gate := gate_line(session)
	if not gate.is_empty():
		content.row(gate, hunt)
	var intel := intel_level(session)
	content.row("Lair Intel %d/%d" % [intel, LairIntel.MAX_LEVEL], hunt)
	if session.hunt != null and session.hunt.intel != null:
		content.row(session.hunt.intel.next_line())
	for counter: Dictionary in counters(session):
		content.row(str(counter["text"]))
	var stage := stage_line(session)
	if not stage.is_empty() and session.clock != null:
		content.row("Stage %d: %s" % [session.clock.stage, stage], UiPalette.TEXT_DIM)
	if not details_open(session):
		content.row(ABILITIES_HINT, UiPalette.TEXT_DIM)
	content.with_footer(FOOTER + (FOOTER_DETAILS if details_open(session) else ""))
	return content


## The corruption bar's tooltip (GDD §15.6 "HUD"): "Corruption 412/1200 · Stage 3/6", the turns left, the next stage,
## the warnings and what is free.
static func corruption_tooltip(session: WorldSession) -> TooltipContent:
	var content := TooltipContent.new()
	if session == null or session.clock == null:
		return content
	var clock := session.clock
	var spent := session.turns_spent()
	content.titled("Corruption %d/%d · Stage %d/%d" % [spent, clock.max_turns, clock.stage, clock.stages])
	content.section()
	content.row("Every accepted action is 1 turn. %s turns left." % CorruptionClock.count_text(session.turns_left()))
	if clock.stage < clock.stages:
		var next_turn := clock.stage * clock.stage_length
		var next_line := ""
		var lines := session.boss_def.stage_lines if session.boss_def != null else PackedStringArray()
		if clock.stage < lines.size():
			next_line = ": " + lines[clock.stage]
		content.row("Stage %d in %d turns%s" % [clock.stage + 1, maxi(next_turn - spent, 0),
				next_line if not next_line.is_empty() else "."])
	var marks := PackedStringArray()
	for index in clock.warnings.size():
		marks.append(CorruptionClock.count_text(clock.warning_turn(index)))
	if not marks.is_empty():
		content.row("Warnings at turns %s." % " and ".join(marks))
	content.row("Free: windows, the map, your bag, trading at an open stall.", UiPalette.TEXT_DIM)
	return content


## Whether the objective tracker setting is on (a key Settings does not know yet reads as on).
static func tracker_enabled() -> bool:
	var value: Variant = Settings.get_value(QUEST_TRACKER_KEY)
	return value == null or bool(value)


## The label of the boss's structure counter: the third objective line without its numbers ("Cursed Graveyards
## destroyed"), else the structure's name in the plural.
static func _structure_counter_label(def: BossDef) -> String:
	if def.objective_lines.size() > 2:
		var line := def.objective_lines[2]
		var cut := line.find("{")
		if cut > 0:
			return line.substr(0, cut).strip_edges()
	var structure_name := def.structure.display_name if def.structure != null else "Structures"
	return structure_name + "s destroyed"


# A content line with its {n} and {total} tokens filled.
static func _format(line: String, n: int, total: int) -> String:
	return line.replace("{n}", str(n)).replace("{total}", str(total))
