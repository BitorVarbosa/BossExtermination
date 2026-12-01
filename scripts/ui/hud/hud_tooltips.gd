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

## BE phase C3 (GDD §15.2 H1, §15.6 "HUD"): the corruption bar.
const ELEMENT_CORRUPTION := &"corruption"

## BE phase C3 (GDD §15.2 H2): the boss tracker (the hunt tooltip: name, gate, Lair Intel, every counter).
const ELEMENT_BOSS_TRACKER := &"boss_tracker"

## BE phase C3 (GDD §15.2 H4): the region row (biome, ring band, "Regions 5/12").
const ELEMENT_REGION := &"region"


## Proposed: The tooltip of [param element] (ELEMENT_*); [param detail] is the slot index, command or entity id where
## the element needs one. Null when there is nothing to say (no run, an unknown element).
static func build(element: StringName, ctx: WorldContext, detail: Variant = null) -> TooltipContent:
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
			content = _wait(ctx)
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
		ELEMENT_CORRUPTION:
			content = HuntStatus.corruption_tooltip(HuntStatus.session_of(ctx.run))
		ELEMENT_BOSS_TRACKER:
			content = HuntStatus.tracker_tooltip(HuntStatus.session_of(ctx.run))
		ELEMENT_REGION:
			content = _region(ctx)
	if content == null or content.is_empty():
		return null
	var hotbar := element == ELEMENT_EMPTY_SLOT or element == ELEMENT_UNAVAILABLE_SLOT or element == ELEMENT_WAIT
	return content.placed(TooltipContent.Placement.HOTBAR if hotbar else TooltipContent.Placement.SIDEBAR,
			sidebar_frame(ctx))


## Proposed addition: The sidebar's canvas rect (the frame of SIDEBAR and HOTBAR placements), or an empty rect.
static func sidebar_frame(ctx: WorldContext) -> Rect2:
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
		&"quests":
			# BE phase C3 (GDD §15.2 H17): the Quest Log.
			return "Quest Log (%s)" % _key(&"toggle_quests", "L")
		&"map":
			return "World Map (%s)" % _key(&"toggle_map", "M")
		&"menu":
			return "Pause menu (Esc). Help: %s." % _key(&"toggle_help", "F1")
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
		RunQueries.THREAT_SEARCH:
			return {"text": "?", "danger": false}
	return {"text": "-", "danger": false}


## Proposed addition: Whether a threat answer can hurt the hero next turn (melee, ranged or area with damage).
static func is_damaging(threat: Dictionary) -> bool:
	var kind: StringName = threat.get("kind", &"")
	return (kind == RunQueries.THREAT_MELEE or kind == RunQueries.THREAT_RANGED or kind == RunQueries.THREAT_AREA) \
			and float(threat.get("damage", 0.0)) > 0.0


## Proposed addition: The run's XP multiplier as "×10".
static func multiplier_text(run: RunSession) -> String:
	var factor := run.experience.multiplier if run != null and run.experience != null else 1.0
	return UiFormat.times(factor)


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


static func _name(ctx: WorldContext) -> TooltipContent:
	var hero_name := HeroProgress.hero_name(ctx.run)
	return TooltipContent.new().titled(hero_name)


static func _level(ctx: WorldContext) -> TooltipContent:
	var state := state_of(ctx)
	var level: int = state["level"]
	var content := TooltipContent.new().titled("Level %d" % level).section()
	if ctx.run.experience != null and ctx.run.experience.is_max_level():
		content.row("Maximum level reached.")
	else:
		content.row("%d of %d XP to level %d." % [int(state["xp"]), int(state["xp_next"]), level + 1])
	var points := HeroProgress.points(ctx.run)
	if points > 0:
		content.row("%s to spend: press %s." % [UiFormat.count_noun(points, "attribute point"),
				_key(&"toggle_character", "C")], UiPalette.ACCENT)
	return content


static func _dungeon(ctx: WorldContext) -> TooltipContent:
	var run := ctx.run
	var title := run.config.display_name if run.config != null and not run.config.display_name.is_empty() \
			else "Dungeon"
	var content := TooltipContent.new().titled(title).section()
	var selection := run.selection
	var factor := multiplier_text(run)
	var run_seed := selection.run_seed if selection != null else 0
	content.row("Seed %d: XP %s. Click to copy the seed; the run summary can play it again." % [run_seed, factor])
	return content


static func _floor(ctx: WorldContext) -> TooltipContent:
	var run := ctx.run
	var state := state_of(ctx)
	var shown_floor: int = state["floor"]
	var count := run.floor_count()
	var biome := _biome_name(run)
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


static func _gold_turn(ctx: WorldContext) -> TooltipContent:
	var state := state_of(ctx)
	var content := TooltipContent.new().titled("Gold and turn").section()
	if HuntStatus.is_hunt(ctx.run):
		# BE phase C3 (GDD §15.2 H5): the purse is the hunt's; traders take it, nothing is kept after the hunt.
		content.row("Gold %d: what you carry. Traders buy and sell for it; it is gone when the hunt ends."
				% gold_of(ctx.run), UiPalette.GOLD)
		content.row("Turn %d. Every accepted action is 1 turn; cooldowns count turns." % int(state["turn"]))
		return content
	content.row("Gold %d: the gold you carry in this run. A saved leave puts it in your treasury (Treasury %d). "
			% [gold_of(ctx.run), treasury_of(ctx.run)] + "The Gold Fire Ward spends 1 per fire hit it stops.",
			UiPalette.GOLD)
	content.row("Turn %d. Cooldowns count turns." % int(state["turn"]))
	return content


## BE phase C3 (GDD §15.2 H4): the region row: its name (the exclusive region in the hunt's colour), its biome and
## ring band, and the regions discovered.
static func _region(ctx: WorldContext) -> TooltipContent:
	var run := ctx.run
	var region := region_of(run)
	if region == null:
		return null
	var title_color := UiPalette.hunt() if region.exclusive else UiPalette.TEXT
	var biome := region.biome.display_name if region.biome != null else ""
	var content := TooltipContent.new().titled(region.display_name, title_color, biome.to_upper()).section()
	if region.level_band != Vector2i.ZERO:
		content.row("Ring %d · creatures of levels %d-%d." % [region.ring, region.level_band.x, region.level_band.y])
	var found := 0
	var total := 0
	for each: WorldRegion in run.current_floor.regions:
		if each == null:
			continue
		total += 1
		if each.discovered:
			found += 1
	content.row("Regions %d/%d" % [found, total], UiPalette.TEXT_DIM)
	return content


## BE phase C3: the region the hero stands in, or null (a bare arena, the sea).
static func region_of(run: RunSession) -> WorldRegion:
	if run == null or run.player == null or run.current_floor == null or run.current_floor.regions.is_empty():
		return null
	return run.current_floor.region_of(run.player.cell)


static func _health(ctx: WorldContext) -> TooltipContent:
	var hero := ctx.run.player
	var hp := Vector2.ZERO
	if hero != null and ctx.replay != null:
		hp = ctx.replay.displayed_hp(hero.id)
	elif hero != null and hero.stats != null:
		hp = Vector2(hero.stats.hp.current, hero.stats.hp.maximum())
	var content := TooltipContent.new().titled("Health %s" % UiFormat.pair(hp.x, hp.y, true)).section()
	if HuntStatus.is_hunt(ctx.run):
		content.row("No natural regeneration: potions, food and fountains restore it.")
	else:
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


static func _mana(ctx: WorldContext) -> TooltipContent:
	var hero := ctx.run.player
	var current := 0.0
	var maximum := 0.0
	if hero != null and hero.stats != null:
		current = hero.stats.mana.current
		maximum = hero.stats.mana.maximum()
	# BE phase C3 (GDD §15.2 H8): the pool is called by the character's resource (Energy or Mana).
	var pool := pool_name(ctx.run)
	var content := TooltipContent.new().titled("%s %s" % [pool, UiFormat.pair(current, maximum)]).section()
	# DECISIONS AT11: the hero's Mana Regen, per 10 turns.
	var rate := mana_regen(ctx.run)
	if rate <= 0.0:
		content.row("%s does not regenerate." % pool)
	elif current >= maximum:
		content.row("You regain %s every 10 turns. %s is full." % [UiFormat.number(rate, 2), pool])
	else:
		content.row("You regain %s every 10 turns: next point in %s." % [UiFormat.number(rate, 2),
				UiFormat.turns(regen_next(ctx.run))])
	if HuntStatus.is_hunt(ctx.run):
		content.row("Resting (%s) refills it; tonics and fountains are faster." % _key(&"rest", "Shift+R"))
	else:
		content.row("Max Mana comes from Intellect and gear.")
	return content


## BE phase C3 (GDD §5, §15.2 H8): the hero's pool name, "Energy" or "Mana" (Mana outside a hunt).
static func pool_name(run: RunSession) -> String:
	return "Energy" if uses_energy(run) else "Mana"


## BE phase C3: whether the hunt's character spends Energy (the Warden, the Ranger) rather than Mana.
static func uses_energy(run: RunSession) -> bool:
	var hunt := run as WorldSession
	return hunt != null and hunt.character != null and hunt.character.resource == Enums.HeroResource.ENERGY


static func _xp(ctx: WorldContext) -> TooltipContent:
	var state := state_of(ctx)
	var level: int = state["level"]
	var content := TooltipContent.new().titled("Experience").section()
	if ctx.run.experience != null and ctx.run.experience.is_max_level():
		content.row("Maximum level reached.")
	else:
		content.row("%d of %d XP to level %d." % [int(state["xp"]), int(state["xp_next"]), level + 1])
	content.row("This run: XP %s." % multiplier_text(ctx.run))
	return content


# BE phase D4 (GDD §4.6 "Cost shown first", §15.6 "HUD"): the Wait slot names the rest's estimate ("Shift+click: rest
# until full (~24 turns)").
static func _wait(ctx: WorldContext = null) -> TooltipContent:
	var rounds := RestPlan.estimate(ctx.run) if ctx != null and ctx.run != null else 0
	var estimate := (" (~%s)" % UiFormat.count_noun(rounds, "turn")) if rounds > 0 else ""
	return TooltipContent.new().titled("Wait").section() \
			.row("Wait a turn (%s). Shift+click or right-click: rest until full%s (%s)."
			% [_keys(&"wait", 3), estimate, _key(&"rest", "Shift+R")])


static func _empty_slot(index: int) -> TooltipContent:
	return TooltipContent.new().titled("Slot %d" % (index + 1)).section().row(
			"Slot %d is empty. Drag a skill (Skills, %s) or a usable item (Bag, %s) here, or press %s on one."
			% [index + 1, _key(&"toggle_skills", "S"), _key(&"toggle_bag", "I"),
			_key(StringName("assign_%d" % (index + 1)), "Ctrl+%d" % (index + 1))])


static func _unavailable_slot(ctx: WorldContext, index: int) -> TooltipContent:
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


static func _threat(ctx: WorldContext, entity_id: int) -> TooltipContent:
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
	elif kind == RunQueries.THREAT_SEARCH:
		content.row("It lost sight of you and is searching.", UiPalette.WARNING)
	else:
		content.row("Can't reach you next turn.", UiPalette.TEXT_MUTED)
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
static func enemy_tip(e: Entity, ctx: WorldContext, footer: String) -> TooltipContent:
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
static func state_of(ctx: WorldContext) -> Dictionary:
	if ctx.hud != null:
		return ctx.hud.shown_state()
	var run := ctx.run
	var level := HeroProgress.level(run)
	var round_index := run.turns.round_index if run.turns != null else 0
	return {"level": level, "xp": HeroProgress.xp(run),
			"xp_next": run.experience.xp_for_next() if run.experience != null else 0,
			"round": round_index, "turn": round_index, "floor": run.floor_index}
