class_name HudTooltips
extends RefCounted
## The tooltips of the HUD's own elements (UI_DESIGN 5.6.6, the "HUD texts" of 5.1): the name, level, dungeon, floor,
## mode, gold and turn, minimap, bars, Wait slot, empty and unavailable hotbar slots, command buttons, In-view header
## and threat chips, built from the run with UiFormat and placed as SIDEBAR or HOTBAR. Items, skills, conditions and
## enemies use the builders of scripts/ui/tooltips (M14). Never instantiated.
##
## Every number goes through UiFormat and every key name is the live binding (UiFormat.action_text), so a rebind
## changes the texts too. The level, turn and floor follow what the sidebar shows (the replayed picture: [method
## Hud.shown_state]), not the simulation, which may be a round ahead during a replay.

## Addition (UI_DESIGN 22.4): the threat tooltip's line for an enemy a sneak attack would hit (unaware or suspicious).
const SNEAK_ATTACK_LINE := "A sneak attack deals double damage."

## Proposed: S1.
const ELEMENT_NAME := &"name"

## Proposed: S2.
const ELEMENT_LEVEL := &"level"

## Proposed: S3 (and S5, the mode).
const ELEMENT_DUNGEON := &"dungeon"

## Proposed: S4.
const ELEMENT_FLOOR := &"floor"

## Proposed: S6.
const ELEMENT_GOLD_TURN := &"gold_turn"

## Proposed: S7.
const ELEMENT_MINIMAP := &"minimap"

## Proposed: S8, with the threat breakdown.
const ELEMENT_HP := &"hp"

## Proposed: S9.
const ELEMENT_MP := &"mp"

## Proposed: S11.
const ELEMENT_XP := &"xp"

## Proposed: The Wait slot.
const ELEMENT_WAIT := &"wait"

## Proposed: An empty hotbar slot (detail: the slot index).
const ELEMENT_EMPTY_SLOT := &"empty_slot"

## Proposed: An unavailable hotbar binding (detail: the slot index).
const ELEMENT_UNAVAILABLE_SLOT := &"unavailable_slot"

## Proposed: A command button (detail: the CommandButtons.COMMAND_* name).
const ELEMENT_COMMAND := &"command"

## Proposed: The In-view header.
const ELEMENT_IN_VIEW := &"in_view"

## Proposed: A threat chip (detail: the entity id).
const ELEMENT_THREAT := &"threat"

## Proposed addition: A condition chip's "+N" overflow (detail: the hidden ConditionInstances, an Array).
const ELEMENT_MORE_CONDITIONS := &"more_conditions"

const _MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


## Proposed: The tooltip of [param element] (ELEMENT_*); [param detail] is the slot index, command or entity id where
## the element needs one. Null when there is nothing to say (no run, an unknown element).
static func build(element: StringName, ctx: DungeonContext, detail: Variant = null) -> TooltipContent:
	if ctx == null or ctx.run == null:
		return null
	var content: TooltipContent = null
	match element:
		ELEMENT_NAME:
			content = _name(ctx)
		ELEMENT_LEVEL:
			content = _level(ctx)
		ELEMENT_DUNGEON:
			content = _dungeon(ctx)
		ELEMENT_FLOOR:
			content = _floor(ctx)
		ELEMENT_GOLD_TURN:
			content = _gold_turn(ctx)
		ELEMENT_MINIMAP:
			content = TooltipContent.new().titled("Minimap").section() \
					.row("Click: travel there. %s: full map." % _key(&"toggle_map", "M"))
		ELEMENT_HP:
			content = _health(ctx)
		ELEMENT_MP:
			content = _mana(ctx)
		ELEMENT_XP:
			content = _xp(ctx)
		ELEMENT_WAIT:
			content = _wait()
		ELEMENT_EMPTY_SLOT:
			content = _empty_slot(int(detail) if detail != null else 0)
		ELEMENT_UNAVAILABLE_SLOT:
			content = _unavailable_slot(ctx, int(detail) if detail != null else 0)
		ELEMENT_COMMAND:
			content = TooltipContent.new().titled(command_text(StringName(str(detail))))
		ELEMENT_IN_VIEW:
			content = TooltipContent.new().titled("In view").section().row(
					"Visible enemies, nearest first. %s looks at them; double-click a row for details."
					% _key(&"cycle_target", "Tab"))
		ELEMENT_THREAT:
			content = _threat(ctx, int(detail) if detail != null else 0)
		ELEMENT_MORE_CONDITIONS:
			content = _more_conditions(detail)
	if content == null:
		return null
	var hotbar := element == ELEMENT_EMPTY_SLOT or element == ELEMENT_UNAVAILABLE_SLOT or element == ELEMENT_WAIT
	return content.placed(TooltipContent.Placement.HOTBAR if hotbar else TooltipContent.Placement.SIDEBAR,
			sidebar_frame(ctx))


## Proposed addition: The sidebar's canvas rect (the frame of SIDEBAR and HOTBAR placements), or an empty rect.
static func sidebar_frame(ctx: DungeonContext) -> Rect2:
	if ctx != null and ctx.hud != null and ctx.hud.is_inside_tree():
		return ctx.hud.sidebar_rect()
	return Rect2()


## Proposed addition: The command button tooltips of 5.6.6 with the live keys: "Bag (I)", "Stats and attributes (C)",
## "Skills (S)", "Map (M)", "Menu (Esc). Help: F1."
static func command_text(command: StringName) -> String:
	match command:
		&"bag":
			return "Bag (%s)" % _key(&"toggle_bag", "I")
		&"stats":
			return "Stats and attributes (%s)" % _key(&"toggle_character", "C")
		&"skills":
			return "Skills (%s)" % _key(&"toggle_skills", "S")
		&"map":
			return "Map (%s)" % _key(&"toggle_map", "M")
		&"menu":
			return "Menu (Esc). Help: %s." % _key(&"toggle_help", "F1")
	return ""


## Proposed addition: The threat chip of 6.11 for a [method RunQueries.threat_of] answer: [code]{text, danger}[/code]
## ("ATK 5", "SHOT 6", "AREA 9" in danger; "MOVE", "-", "z", "?" muted); {} for no answer.
static func threat_chip(threat: Dictionary) -> Dictionary:
	if threat.is_empty():
		return {}
	var kind: StringName = threat.get("kind", &"")
	var damage := UiFormat.amount(float(threat.get("damage", 0.0)))
	match kind:
		RunQueries.THREAT_MELEE:
			return {"text": "ATK " + damage, "danger": true}
		RunQueries.THREAT_RANGED:
			return {"text": "SHOT " + damage, "danger": true}
		RunQueries.THREAT_AREA:
			return {"text": "AREA " + damage, "danger": true}
		RunQueries.THREAT_MOVE:
			return {"text": "MOVE", "danger": false}
		RunQueries.THREAT_UNAWARE:
			return {"text": "z", "danger": false}
		RunQueries.THREAT_SUSPICIOUS:
			# UI_DESIGN 22.4: still unaware (a sneak attack works), but one more look notices.
			return {"text": "z?", "danger": false, "variation": &"ThreatChipSuspicious"}
		RunQueries.THREAT_SEARCH:
			return {"text": "?", "danger": false}
	return {"text": "-", "danger": false}


## Proposed addition: Whether a threat answer can hurt the hero next turn (melee, ranged or area with damage).
static func is_damaging(threat: Dictionary) -> bool:
	var kind: StringName = threat.get("kind", &"")
	return (kind == RunQueries.THREAT_MELEE or kind == RunQueries.THREAT_RANGED or kind == RunQueries.THREAT_AREA) \
			and float(threat.get("damage", 0.0)) > 0.0


## Proposed addition: The daily's date "Oct 23" (short) or "23 Oct 2026" (long) from the selection's date text
## ("2026-10-23"), else from a daily seed (20261023); "" when neither gives a date.
static func date_text(selection: RunSelection, long: bool) -> String:
	if selection == null:
		return ""
	var y := 0
	var m := 0
	var d := 0
	var parts := selection.date_text.split("-")
	if parts.size() == 3 and parts[0].is_valid_int() and parts[1].is_valid_int() and parts[2].is_valid_int():
		y = parts[0].to_int()
		m = parts[1].to_int()
		d = parts[2].to_int()
	elif selection.kind == Enums.DungeonKind.DAILY and selection.run_seed > 10000:
		y = floori(selection.run_seed / 10000.0)
		m = floori((selection.run_seed % 10000) / 100.0)
		d = selection.run_seed % 100
	if m < 1 or m > 12 or d < 1:
		return ""
	if long:
		return "%d %s %d" % [d, _MONTHS[m - 1], y]
	return "%s %d" % [_MONTHS[m - 1], d]


## Proposed addition: The run's XP multiplier as "×10".
static func multiplier_text(run: RunSession) -> String:
	var factor := run.experience.multiplier if run != null and run.experience != null else 1.0
	return UiFormat.times(factor)


## Proposed addition: Whether this run is a revisit: nothing from it will be saved (DECISIONS S3).
static func is_practice(run: RunSession) -> bool:
	return run != null and run.profile != null and run.profile.has_visited(run.dungeon_id)


## Proposed addition: The live key label of [param action] (its first binding), else [param fallback].
static func _key(action: StringName, fallback: String) -> String:
	var text := UiFormat.action_text(action)
	return text if not text.is_empty() else fallback


static func _keys(action: StringName, count: int) -> String:
	var parts := PackedStringArray()
	for i in count:
		var text := UiFormat.action_text(action, i)
		if not text.is_empty() and not parts.has(text):
			parts.append(text)
	return " ".join(parts)


static func _name(ctx: DungeonContext) -> TooltipContent:
	var profile := ctx.run.profile
	var content := TooltipContent.new().titled(profile.name if profile != null else "")
	if profile != null and profile.ironman:
		content.section().row("Ironman: one life. A death, an abandon or closing the game during a run deletes this "
				+ "character.", UiPalette.DANGER)
	return content


static func _level(ctx: DungeonContext) -> TooltipContent:
	var state := state_of(ctx)
	var level: int = state["level"]
	var content := TooltipContent.new().titled("Level %d" % level).section()
	if ctx.run.experience != null and ctx.run.experience.is_max_level():
		content.row("Maximum level reached.")
	else:
		content.row("%d of %d XP to level %d." % [int(state["xp"]), int(state["xp_next"]), level + 1])
	var points := ctx.run.profile.skill_points if ctx.run.profile != null else 0
	if points > 0:
		content.row("%s to spend: press %s." % [UiFormat.count_noun(points, "attribute point"),
				_key(&"toggle_character", "C")], UiPalette.ACCENT)
	return content


static func _dungeon(ctx: DungeonContext) -> TooltipContent:
	var run := ctx.run
	var title := run.config.display_name if run.config != null and not run.config.display_name.is_empty() \
			else "Dungeon"
	var content := TooltipContent.new().titled(title).section()
	var selection := run.selection
	var factor := multiplier_text(run)
	if run.is_abyss():
		# UI_DESIGN 17.5: S5's tooltip names the seed, the paydays owed and the next landing.
		content.row("The Abyss, seed %d: XP %s. Endless floors, each harder than the last; leaving by any exit door "
				% [selection.run_seed, factor] + "saves. Click to copy the seed.")
		var landing := run.game.abyss.next_landing(run.floor_number() + 1)
		content.row("Record: floor %d. Next landing: floor %d." % [maxi(run.record_before, run.floor_number()),
				landing])
		if run.owed_total() > 0:
			content.row("Paydays owed: %d, paid from the treasury when the descent ends." % run.owed_total(),
					UiPalette.WARNING)
		return content
	if selection != null and selection.kind == Enums.DungeonKind.DAILY:
		var day := date_text(selection, true)
		if selection.from_network:
			content.row("Daily dungeon for %s (UTC), online: XP %s. Every player gets this dungeon today. Leaving "
					% [day, factor] + "through the exit door on a first visit saves.")
		else:
			content.row("Daily dungeon for %s (UTC), offline: XP %s, recorded separately. Leaving through the exit "
					% [day, factor] + "door on a first visit saves.")
		if run.weekend != null:
			# UI_DESIGN 23.5: a weekend daily says how long it is.
			content.row(WeekendText.dungeon_tip(run.weekend), UiPalette.WARNING)
	else:
		var run_seed := selection.run_seed if selection != null else 0
		content.row("Random dungeon, seed %d: XP %s. Click to copy the seed; type it under Random dungeon to replay."
				% [run_seed, factor])
	if is_practice(run):
		content.row("You already completed this dungeon: nothing from this run will be saved.", UiPalette.WARNING)
	return content


static func _floor(ctx: DungeonContext) -> TooltipContent:
	var run := ctx.run
	var state := state_of(ctx)
	var shown_floor: int = state["floor"]
	var count := run.floor_count()
	var biome := _biome_name(run)
	if run.is_endless():
		# UI_DESIGN 17.5: the Abyss's floors have no count; the next landing instead of the hoard.
		var endless := TooltipContent.new().titled("Floor %d" % (shown_floor + 1), UiPalette.TEXT, biome).section()
		var known: Entity = run.queries.known_interactable(Enums.InteractKind.STAIRS_DOWN) \
				if run.queries != null else null
		endless.row("Floor %d, %s. Stairs down: %s." % [shown_floor + 1, biome,
				"found (%s travels there)" % _key(&"descend", ">") if known != null else "not found yet"])
		endless.row(AbyssText.banner_goal(run.game.abyss, shown_floor + 1))
		return endless
	var content := TooltipContent.new().titled("Floor %d of %d" % [shown_floor + 1, count], UiPalette.TEXT, biome) \
			.section()
	if Bosses.is_boss_floor(run, shown_floor):
		# Milestone 22 step 3 (DECISIONS LV13, LV15): the boss's floor keeps its hoard on the boss.
		content.row("Floor %d of %d: the boss waits in the largest room; its hoard drops when it dies." % [
			shown_floor + 1, count])
	elif shown_floor >= count - 1:
		content.row("Floor %d of %d: the hoard chest waits in the farthest room." % [shown_floor + 1, count])
	else:
		var stairs: Entity = run.queries.known_interactable(Enums.InteractKind.STAIRS_DOWN) \
				if run.queries != null else null
		var found := "found (%s travels there)" % _key(&"descend", ">") if stairs != null else "not found yet"
		content.row("Floor %d of %d, %s. Stairs down: %s." % [shown_floor + 1, count, biome, found])
	# DECISIONS LV11 (step 2; UI_DESIGN 34.4): the floor's band and the party it is recommended for.
	var shown_band := run.band(shown_floor)
	if shown_band != FloorBands.NONE:
		content.row(band_tip(shown_band))
	return content


## Addition (milestone 22 step 2; UI_DESIGN 34.4): the floor tooltip's band row: "Monsters here: levels 26 to 30.
## Recommended for a party of levels 26 to 30.".
static func band_tip(band: Vector2i) -> String:
	var words := FloorBands.words(band)
	return "Monsters here: %s. Recommended for a party of %s." % [words, words]


static func _gold_turn(ctx: DungeonContext) -> TooltipContent:
	var state := state_of(ctx)
	var content := TooltipContent.new().titled("Gold and turn").section()
	content.row("Gold %d: the gold you carry in this run. A saved leave puts it in your treasury (Treasury %d). "
			% [gold_of(ctx.run), treasury_of(ctx.run)] + "The Gold Fire Ward spends 1 per fire hit it stops.",
			UiPalette.GOLD)
	content.row("Turn %d. Cooldowns count turns." % int(state["turn"]))
	return content


static func _health(ctx: DungeonContext) -> TooltipContent:
	var hero := ctx.run.player
	var hp := Vector2.ZERO
	if hero != null and ctx.replay != null:
		hp = ctx.replay.displayed_hp(hero.id)
	elif hero != null and hero.stats != null:
		hp = Vector2(hero.stats.hp.current, hero.stats.hp.maximum())
	var content := TooltipContent.new().titled("Health %s" % UiFormat.pair(hp.x, hp.y, true)).section()
	content.row("No natural regeneration: potions and Heal restore it. Max Health comes from gear.")
	if ctx.run.queries != null and hero != null and hero.is_alive():
		var incoming := ctx.run.queries.incoming_if_wait()
		var total: float = incoming.get("total", 0.0)
		if total > 0.0:
			var parts := PackedStringArray()
			for value: Variant in incoming.get("parts", []):
				var part: Dictionary = value
				parts.append("%s %s" % [_part_name(ctx.run, part), UiFormat.amount(float(part.get("damage", 0.0)))])
			content.row("If you wait: %s = up to %s." % [", ".join(parts), UiFormat.amount(total)], UiPalette.DANGER)
	return content


static func _mana(ctx: DungeonContext) -> TooltipContent:
	var hero := ctx.run.player
	var current := 0.0
	var maximum := 0.0
	if hero != null and hero.stats != null:
		current = hero.stats.mana.current
		maximum = hero.stats.mana.maximum()
	var content := TooltipContent.new().titled("Mana %s" % UiFormat.pair(current, maximum)).section()
	# DECISIONS AT11: the hero's Mana Regen, per 10 turns.
	var rate := mana_regen(ctx.run)
	if rate <= 0.0:
		content.row("Mana does not regenerate.")
	elif current >= maximum:
		content.row("You regain %s every 10 turns. Mana is full." % UiFormat.number(rate, 2))
	else:
		content.row("You regain %s every 10 turns: next point in %s." % [UiFormat.number(rate, 2),
				UiFormat.turns(regen_next(ctx.run))])
	content.row("Max Mana comes from Intellect and gear.")
	return content


static func _xp(ctx: DungeonContext) -> TooltipContent:
	var state := state_of(ctx)
	var level: int = state["level"]
	var content := TooltipContent.new().titled("Experience").section()
	if ctx.run.experience != null and ctx.run.experience.is_max_level():
		content.row("Maximum level reached.")
	else:
		content.row("%d of %d XP to level %d." % [int(state["xp"]), int(state["xp_next"]), level + 1])
	var how := "random dungeon"
	if ctx.run.selection != null and ctx.run.selection.kind == Enums.DungeonKind.DAILY:
		how = "online daily" if ctx.run.selection.from_network else "offline daily"
	content.row("This run: XP %s (%s). XP is kept only when you leave on a first visit." % [multiplier_text(ctx.run),
			how])
	return content


static func _wait() -> TooltipContent:
	return TooltipContent.new().titled("Wait").section() \
			.row("Wait a turn (%s). Shift+click or right-click: rest until mana is full (%s)."
			% [_keys(&"wait", 3), _key(&"rest", "Shift+R")]) \
			.row("%s: sneak (half sight, two turns a step after a step)." % _key(&"toggle_sneak", "Shift+S"))


static func _empty_slot(index: int) -> TooltipContent:
	return TooltipContent.new().titled("Slot %d" % (index + 1)).section().row(
			"Slot %d is empty. Drag a skill (Skills, %s) or a usable item (Bag, %s) here, or press %s on one."
			% [index + 1, _key(&"toggle_skills", "S"), _key(&"toggle_bag", "I"),
			_key(StringName("assign_%d" % (index + 1)), "Ctrl+%d" % (index + 1))])


static func _unavailable_slot(ctx: DungeonContext, index: int) -> TooltipContent:
	var model := ctx.hotbar
	if model == null:
		return null
	var skill := model.skill_at(index, ctx.run)
	if skill != null:
		var giver := granting_item_name(ctx.run, skill)
		var why := "the %s is not equipped" % giver if not giver.is_empty() else "you no longer have it"
		return TooltipContent.new().titled(CombatText.def_name(skill), UiPalette.TEXT_DIM).section() \
				.row("%s: unavailable (%s). %s" % [CombatText.def_name(skill), why, _removal_hint()])
	var item := model.item_at(index, ctx.run)
	if item != null:
		return TooltipContent.new().titled(CombatText.def_name(item), UiPalette.TEXT_DIM).section() \
				.row("%s: none left in your bag. %s" % [CombatText.def_name(item), _removal_hint()])
	return null


## How to take an unavailable binding off the bar: the drag, and the hotbar menu's live key (item_menu, wave 5) when
## it is bound, so a keyboard-only player learns the way too.
static func _removal_hint() -> String:
	var key := UiFormat.action_text(&"item_menu")
	if key.is_empty():
		return "Drag it off the bar to remove it."
	return "Drag it off the bar, or press %s, to remove it." % key


static func _threat(ctx: DungeonContext, entity_id: int) -> TooltipContent:
	if ctx.run.queries == null:
		return null
	var threat := ctx.run.queries.threat_of(entity_id)
	if threat.is_empty():
		return null
	var foe := ctx.run.registry.get_entity(entity_id) if ctx.run.registry != null else null
	var title := foe.display_name() if foe != null else "Threat"
	var content := TooltipContent.new().titled(title).section()
	var kind: StringName = threat.get("kind", &"")
	var skill: SkillDef = threat.get("skill")
	if is_damaging(threat):
		content.row("Can hit you for %s next turn with %s, if it stays where it is." % [
				UiFormat.amount(float(threat["damage"])), CombatText.def_name(skill)], UiPalette.DANGER)
	elif kind == RunQueries.THREAT_MOVE:
		content.row("It must move before it can hit you.")
	elif kind == RunQueries.THREAT_UNAWARE:
		content.row("Hasn't noticed you.", UiPalette.TEXT_MUTED)
	elif kind == RunQueries.THREAT_SUSPICIOUS:
		content.row("Glimpsed you: one more look and it notices you.", UiPalette.SUSPICIOUS)
	elif kind == RunQueries.THREAT_SEARCH:
		content.row("It lost sight of you and is searching.", UiPalette.WARNING)
	else:
		content.row("Can't reach you next turn.", UiPalette.TEXT_MUTED)
	if ctx.run.queries.sneak_attack_on(entity_id):
		content.row(SNEAK_ATTACK_LINE, UiPalette.SNEAK)
	return content


static func _more_conditions(detail: Variant) -> TooltipContent:
	if not (detail is Array):
		return null
	var content := TooltipContent.new().titled("More conditions").section()
	for value: Variant in detail:
		var inst := value as ConditionInstance
		if inst != null and inst.def != null:
			content.row(condition_chip_text(inst), inst.def.color)
	return content


## Proposed addition: The chip text of a condition ("BURN 2"; a permanent condition shows no number), from
## ConditionTooltips.chip_text when M14 provides one.
static func condition_chip_text(inst: ConditionInstance) -> String:
	if inst == null or inst.def == null:
		return ""
	var text := ConditionTooltips.chip_text(inst)
	if not text.is_empty():
		return text
	var label := CombatText.def_name(inst.def).to_upper()
	if inst.def.decay == Enums.DecayMode.NONE and inst.def.max_stacks <= 1:
		return label
	return "%s %d" % [label, inst.stacks]


## Proposed addition: The name of the equippable item in the hero's bag or gear that grants [param skill] ("Fire Staff"),
## or "".
static func granting_item_name(run: RunSession, skill: SkillDef) -> String:
	if run == null or run.player == null or skill == null:
		return ""
	var defs: Array[ItemDef] = []
	if run.player.equipment != null:
		defs.append_array(run.player.equipment.items())
	if run.player.inventory != null:
		for stack: ItemStack in run.player.inventory.stacks():
			defs.append(stack.def)
	for def: ItemDef in defs:
		var facet := def.equippable() if def != null else null
		if facet != null and facet.granted_skills.has(skill):
			return CombatText.def_name(def)
	return ""


## Proposed addition: The enemy tooltip (5.6.4) of [param e] for an In-view row or an edge arrow: M14's
## EntityTooltips.build (the threat tooltip when it gives nothing) with [param footer] in place of the world-hover footer
## (a row or an arrow click looks, it never attacks: 3.4, 3.6) and the HP bar row at the replayed HP, so the tooltip
## matches the row's mini bar during a replay; null without an entity.
static func enemy_tip(e: Entity, ctx: DungeonContext, footer: String) -> TooltipContent:
	if e == null or ctx == null or ctx.run == null:
		return null
	var content := EntityTooltips.build(e, ctx.run)
	if content == null or content.is_empty():
		content = build(ELEMENT_THREAT, ctx, e.id)
	if content == null:
		return null
	content.with_footer(footer)
	if ctx.replay != null and is_instance_valid(ctx.replay):
		with_shown_hp(content, ctx.replay.displayed_hp(e.id))
	return content


## Proposed addition: Sets the first bar row of [param content] (the enemy tooltip's HP bar) to [param hp] (current,
## maximum); returns the content.
static func with_shown_hp(content: TooltipContent, hp: Vector2) -> TooltipContent:
	if content == null or hp.y <= 0.0:
		return content
	for part: Dictionary in content.sections:
		for line: Dictionary in part.get("rows", []):
			if line.get("kind", &"") == TooltipContent.ROW_BAR:
				line["fraction"] = clampf(hp.x / hp.y, 0.0, 1.0)
				line["text"] = UiFormat.pair(hp.x, hp.y, true, hp.x > 0.0)
				return content
	return content


## Proposed addition: The gold the hero carries, its purse (DECISIONS GU2: gold is never a bag item).
static func gold_of(run: RunSession) -> int:
	return run.purse() if run != null else 0


## Proposed addition: The profile's treasury as the run holds it (its working copy: the payroll paid, nothing of this
## run banked until a saved leave; DECISIONS GU2).
static func treasury_of(run: RunSession) -> int:
	return run.profile.gold if run != null and run.profile != null else 0


## Proposed addition (changed by DECISIONS AT11): the hero's Mana Regen, mana per 10 turns (0: no regeneration).
static func mana_regen(run: RunSession) -> float:
	if run == null or run.player == null or run.player.stats == null or run.game == null \
			or run.game.stat_mana_regen == null:
		return 0.0
	return maxf(0.0, run.player.stats.value(run.game.stat_mana_regen))


## Proposed addition (changed by AT11): the turns one point of mana takes at the hero's Mana Regen, rounded up (the
## regen strip's segments; 0: no regeneration).
static func regen_interval(run: RunSession) -> int:
	var rate := mana_regen(run)
	return ceili(10.0 / rate - 0.000001) if rate > 0.0 else 0


## Addition (AT11): the turns of the next mana point already gathered (the regen strip's lit segments): the hero's
## store over a turn's share, rounded down.
static func regen_since(run: RunSession) -> int:
	var rate := mana_regen(run)
	if rate <= 0.0 or run.turns == null:
		return 0
	return floori(run.turns.regen_store(run.player) / (rate / 10.0) + 0.000001)


## Addition (AT11): the turns until the hero's next mana point (at least 1; 0: no regeneration).
static func regen_next(run: RunSession) -> int:
	var rate := mana_regen(run)
	if rate <= 0.0 or run.turns == null:
		return 0
	var missing := 1.0 - run.turns.regen_store(run.player)
	return maxi(1, ceili(missing / (rate / 10.0) - 0.000001))


static func _biome_name(run: RunSession) -> String:
	if run == null or run.current_floor == null or run.current_floor.biomes.is_empty():
		return ""
	var biome := run.current_floor.biomes[0]
	return biome.display_name if biome != null and not biome.display_name.is_empty() else ""


static func _part_name(run: RunSession, part: Dictionary) -> String:
	if part.get("kind", &"") == RunQueries.THREAT_TICK:
		var def: ConditionDef = part.get("condition")
		return CombatText.def_name(def) if def != null else "Condition"
	var foe := run.registry.get_entity(int(part.get("id", 0))) if run.registry != null else null
	return foe.display_name() if foe != null else "Enemy"


## Proposed addition: What the sidebar shows (Hud.shown_state), or the run's own state without a HUD.
static func state_of(ctx: DungeonContext) -> Dictionary:
	if ctx.hud != null:
		return ctx.hud.shown_state()
	var run := ctx.run
	var level := run.profile.level if run.profile != null else 1
	var round_index := run.turns.round_index if run.turns != null else 0
	return {"level": level, "xp": run.profile.xp if run.profile != null else 0,
			"xp_next": run.experience.xp_for_next() if run.experience != null else 0,
			"round": round_index, "turn": round_index, "floor": run.floor_index}
