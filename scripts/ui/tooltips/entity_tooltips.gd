class_name EntityTooltips
extends RefCounted
## Tooltips of things on the map (UI_DESIGN 5.6.4, 5.6.7; DECISIONS G26, G28, G30, G6, S3): enemies (awareness and
## distance, HP, the threat next turn, attacks predicted against the hero, resistances, condition chips, the click
## hint), item piles, stairs, the exit door, chests, corpses and pillars, plus the awareness and
## behaviour sentences Inspect reuses. The caller anchors a world tooltip to the cell (placement WORLD,
## TooltipContent.anchor_rect). Never instantiated.
##
## Every number is the core's: the threat from RunQueries.threat_of (6.11), attack damage from DamageService.preview
## against the hero (after the hero's resistances and Guard), XP from Experience.gain_for. Nothing the player has not
## seen is revealed (a chest's loot stays hidden, G30).

## Addition: the awareness word of an enemy that hunts the hero.
const AWARE_HUNTING := "Hunting you"
## Addition: the awareness word of an enemy that lost track of the hero.
const AWARE_SEARCHING := "Searching"
## Addition: the awareness word of an enemy that has not noticed the hero.
const AWARE_UNAWARE := "Unaware"
## Addition (milestone 22 step 2; DECISIONS LV11; UI_DESIGN 34.5): the exit door tooltip's line, every time.
const EXIT_LINE := "Leave here, on any floor, to end the run and keep your loot and XP."
## Addition (UI_DESIGN 25.3): the subtitle of an encounter's tooltip.
const ENCOUNTER_SUBTITLE := "ENCOUNTER"
## Addition (UI_DESIGN 25.3): the footer of an unused encounter's tooltip.
const ENCOUNTER_FOOTER := "[E] BESIDE IT OPENS THE WINDOW"
## Addition (UI_DESIGN 26.4): the champion chip's word, and the champion's tooltip footer.
const CHAMPION_CHIP := "Champion"
## Addition (milestone 22 step 3): a boss's line starts with it.
const BOSS_CHIP := "Boss"
const CHAMPION_HOARD_FOOTER := "ITS HOARD DROPS WHEN IT DIES"
## Addition (UI_DESIGN 28.1): an enemy's tier, and a thorny kind's passive line.
const TIER_TEXT := "Tier %d"
const THORNY_LINE := "Thorny: %d back to melee"
## Addition (UI_DESIGN 34.2; DECISIONS LV6): the line under an unknown enemy's HP row ("Lv ??": more than 10 levels
## above the hero).
const FAR_BEYOND_LINE := "Far beyond you."

## One sentence per behaviour script (UI_DESIGN 4.13), keyed by the behaviour's class name.
const BEHAVIOURS := {
	&"ChaserBehavior": "Chaser: closes in and fights in melee.",
	&"SkirmisherBehavior": "Skirmisher: keeps its distance and shoots; fights back when cornered.",
	&"WandererBehavior": "Wanderer: wanders and bites what it meets.",
	&"SentryBehavior": "Sentry: never moves; spits at anything in sight.",
	&"RangedCasterBehavior": "Ranged caster: casts from range and holds position while its spell recharges.",
	&"SummonerBehavior": "Summoner: raises the dead to fight for it; its minions give no reward.",
	&"HealerBehavior": "Healer: heals its wounded allies first.",
	&"TeleporterBehavior": "Teleporter: blinks next to you.",
	&"BerserkerBehavior": "Berserker: enrages below half health: +4 Attack.",
	&"SupporterBehavior": "Supporter: strengthens its allies, then fights.",
	&"LurkerBehavior": "Lurker: waits unseen until you come close, then strikes.",
	&"BruteBehavior": "Brute: closes in and uses its special attacks.",
	&"HuntBossBehavior": "Boss: dormant until it sees you, then hunts you inside its domain.",
}
## Addition (BE phase B gate, GDD §11.11): the sentence of a Brute that enrages (its behaviour has a rage skill).
const BRUTE_ENRAGE_TEXT := "Brute: closes in and uses its special attacks; enrages below half health."
## Addition (BE phase B gate, GDD §11.5): the sentence of a BE summoner with a cap (the Rat King): its summons pay
## half XP (B2's HuntRewards), unlike DD's minions.
const CAPPED_SUMMONER_TEXT := "Summoner: calls up to %d allies to fight for it; they give half XP and nothing else."


## Proposed: The tooltip of [param entity].
static func build(entity: Entity, run: RunSession) -> TooltipContent:
	var tip := TooltipContent.new()
	tip.placement = TooltipContent.Placement.WORLD
	if entity == null:
		return tip
	var hero: Entity = run.player if run != null else null
	if entity == hero:
		_hero(tip, entity, run)
	elif entity.is_structure() and entity.is_combatant():
		_structure(tip, entity, run)
	elif entity.is_combatant() and entity.brain != null:
		_enemy(tip, entity, run)
	elif entity.is_pile():
		# DECISIONS UL17: a pile with an item reads as that item's own tooltip.
		var item_tip := pile_item_tooltip(entity, run)
		if item_tip != null:
			return item_tip
		_pile(tip, entity, run)
	elif entity.encounter != null:
		_encounter(tip, entity, run)
	elif entity.is_corpse():
		tip.titled("Corpse of %s" % SkillText.with_article(entity.display_name()))
	else:
		# BE phase C4 (GDD §15.6 "POIs"): the hunt's POIs and chests read consequence first, with their click footers.
		var poi := PoiTooltips.build(entity, run)
		if poi != null:
			return poi
		if entity.interact == Enums.InteractKind.CHEST and HuntInfo.is_hunt(run) and not _is_hoard(entity, run):
			return PoiTooltips.chest(entity, run, _chest_xp(entity, run))
		_prop(tip, entity, run)
	return tip


## Proposed: The tooltip of what the screen shows on [param cell] (RunQueries.entity_at), or null for nothing.
static func for_cell(cell: Vector2i, run: RunSession) -> TooltipContent:
	if run == null or run.queries == null:
		return null
	var top := run.queries.entity_at(cell)
	if top == null:
		return null
	return build(top, run)


## Proposed: "Hunting you", "Searching" or "Unaware" (G26; BE phase A3 removed stealth's "Suspicious").
static func awareness_text(entity: Entity, run: RunSession) -> String:
	if entity == null or entity.brain == null:
		return ""
	var kind := _threat_kind(entity, run)
	if kind == RunQueries.THREAT_UNAWARE:
		return AWARE_UNAWARE
	if kind == RunQueries.THREAT_SEARCH:
		return AWARE_SEARCHING
	if kind == &"":
		if not entity.brain.noticed:
			return AWARE_UNAWARE
		return AWARE_HUNTING if entity.brain.perceived else AWARE_SEARCHING
	return AWARE_HUNTING


## Addition (UI_DESIGN 22.4): the label variation of [param awareness] (awareness_text): DangerLabel hunting,
## WarningLabel searching, MutedLabel unaware.
static func awareness_variation(awareness: String) -> StringName:
	match awareness:
		AWARE_HUNTING:
			return &"DangerLabel"
		AWARE_SEARCHING:
			return &"WarningLabel"
	return &"MutedLabel"


## Proposed: One sentence per behaviour (4.13: "Chaser: closes in and fights in melee."). BE phase B gate (GDD
## §11.11): an island creature's behaviour is a disposition layer (B3's RoamIdle, PassiveBehavior, TimidBehavior,
## SkittishBehavior), so its text is the disposition line, then the sentence of the fight behaviour it wraps ("Passive:
## fights back if attacked. Brute: closes in and uses its special attacks; enrages below half health.").
static func behaviour_text(entity: Entity) -> String:
	if entity == null or entity.template == null or entity.template.behavior == null:
		return ""
	var behavior := entity.template.behavior
	if not behavior.island():
		return _behaviour_sentence(behavior)
	var parts := PackedStringArray([Dispositions.disposition_line(entity)])
	var fight_text := _behaviour_sentence(Dispositions.fight_of(entity.template))
	if not fight_text.is_empty():
		parts.append(fight_text)
	return " ".join(parts)


# The sentence of one behaviour script (its class or the nearest base class with one), or "".
static func _behaviour_sentence(behavior: EnemyBehavior) -> String:
	if behavior == null:
		return ""
	if behavior is BruteBehavior and behavior.rage() != null:
		return BRUTE_ENRAGE_TEXT
	if behavior is SummonerBehavior and (behavior as SummonerBehavior).max_summons > 0:
		return CAPPED_SUMMONER_TEXT % (behavior as SummonerBehavior).max_summons
	var script := behavior.get_script() as Script
	while script != null:
		var global_name := script.get_global_name()
		if BEHAVIOURS.has(global_name):
			return str(BEHAVIOURS[global_name])
		script = script.get_base_script()
	return ""


## Addition: the threat sentence of 5.6.4 and its colour: {text, color}: "Can hit you for 5 next turn (Claw)." (danger),
## "Can't reach you next turn." / "Hasn't noticed you." / "Has lost track of you." (text_muted).
static func threat_line(entity: Entity, run: RunSession) -> Dictionary:
	var threat := run.queries.threat_of(entity.id) if run != null and run.queries != null else {}
	var kind: StringName = threat.get("kind", &"")
	match kind:
		RunQueries.THREAT_MELEE, RunQueries.THREAT_RANGED, RunQueries.THREAT_AREA:
			var skill: SkillDef = threat.get("skill")
			return {"text": "Can hit you for %s next turn (%s)." % [UiFormat.amount(float(threat.get("damage", 0.0))),
					_name_of(skill)], "color": UiPalette.DANGER, "damage": float(threat.get("damage", 0.0))}
		RunQueries.THREAT_UNAWARE:
			return {"text": "Hasn't noticed you.", "color": UiPalette.TEXT_MUTED, "damage": 0.0}
		RunQueries.THREAT_SEARCH:
			return {"text": "Has lost track of you.", "color": UiPalette.TEXT_MUTED, "damage": 0.0}
	return {"text": "Can't reach you next turn.", "color": UiPalette.TEXT_MUTED, "damage": 0.0}


## Addition: one line per attack of [param entity] (5.6.4, 4.13): "Claw: melee · 5 Slashing", "Frostbolt: range 6 · 6
## Cold · ready in 1"; damage is the core's non-crit prediction against the hero.
static func attack_lines(entity: Entity, run: RunSession) -> PackedStringArray:
	var lines := PackedStringArray()
	if entity == null or entity.skills == null:
		return lines
	var hero: Entity = run.player if run != null else null
	var skills: Array[SkillDef] = []
	var basic := entity.skills.basic_attack()
	if basic != null:
		skills.append(basic)
	for skill: SkillDef in entity.skills.available():
		if skill != null and not skills.has(skill) and not skill.is_basic:
			skills.append(skill)
	for skill: SkillDef in skills:
		var parts := PackedStringArray([SkillTooltips.range_text(skill)])
		var damage := SkillTooltips.first_damage(skill)
		if damage != null:
			var amount := run.damage.preview(entity, skill, hero).x if hero != null and run.damage != null \
					else damage.base_damage
			var element_name := SkillText.element_name(damage.element)
			parts.append("%s %s" % [UiFormat.amount(amount), element_name if not element_name.is_empty() else "damage"])
		else:
			for effect: SkillEffect in skill.effects:
				var text := effect.describe().strip_edges().trim_suffix(".") if effect != null else ""
				if not text.is_empty():
					parts.append(text.left(1).to_lower() + text.substr(1))
					break
		if run != null:
			var left := entity.skills.cooldown_left(skill, CastValidator.round_of(run))
			if left > 0:
				parts.append("ready in %d" % left)
		lines.append("%s: %s" % [_name_of(skill), UiFormat.join(parts)])
	return lines


## Addition: the resistance parts of [param entity] as coloured parts ({text, color}): "Cold 40%", "Immune to Poison";
## empty when it resists nothing.
static func resist_parts(entity: Entity) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	for entry: Dictionary in StatTooltips.resist_entries(entity):
		var element: ElementDef = entry["element"]
		var amount := float(entry["value"])
		var text := "Immune to %s" % _name_of(element) if amount >= 1.0 \
				else "%s %s" % [_name_of(element), UiFormat.percent(amount)]
		parts.append({"text": text, "color": element.number_color})
	return parts


## Addition (UI_DESIGN 29.3; DECISIONS AT8, AT9): "Armor 3 · Evasion 10%" for an entity that has either (the
## Inspect window's line under its health); "" otherwise.
static func defence_text(entity: Entity) -> String:
	var parts := PackedStringArray()
	var armor := CombatFormulas.armor(entity)
	if armor > 0.0:
		parts.append("Armor %s" % UiFormat.number(armor))
	var evasion := CombatFormulas.evasion(entity)
	if evasion > 0.0:
		parts.append("Evasion %s" % UiFormat.percent(evasion))
	return UiFormat.join(parts)


## Addition: the resistance line of 5.6.4 as one row of parts: "Resists: " then "Cold 40% · Shadow 50%" in element
## colours, or "Resists nothing.".
static func resist_row(tip: TooltipContent, entity: Entity) -> void:
	var parts := resist_parts(entity)
	if parts.is_empty():
		tip.row("Resists nothing.", UiPalette.TEXT_MUTED)
		return
	var row: Array[Dictionary] = [{"text": "Resists: "}]
	for i in parts.size():
		if i > 0:
			row.append({"text": UiFormat.SEPARATOR})
		row.append(parts[i])
	tip.row_parts(row)


## Addition: the condition chips of [param entity] ({text, color} per condition, newest first).
static func condition_chips(entity: Entity) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if entity == null or entity.conditions == null:
		return chips
	var instances := entity.conditions.instances()
	for i in range(instances.size() - 1, -1, -1):
		var inst := instances[i]
		if inst.def != null:
			chips.append({"text": ConditionTooltips.chip_text(inst), "color": inst.def.color})
	return chips


## Addition (UI_DESIGN 25.3): the one line of an encounter's offer, "" for any other entity: "Wares: Long Sword, Ring
## Mail, Ring of Wizardry.", "Heals in full, then curses."; a used one's used line.
static func encounter_text(entity: Entity, _run: RunSession = null) -> String:
	if entity == null or entity.encounter == null:
		return ""
	var encounter := entity.encounter
	if encounter.is_used():
		return encounter.def.used_line if encounter.def != null else ""
	match encounter.kind():
		Enums.EncounterKind.MERCHANT:
			var names := PackedStringArray()
			for i in encounter.wares.size():
				if not encounter.sold[i]:
					names.append(ItemPiles.item_name(encounter.wares[i].def))
			return "Wares: %s." % ", ".join(names)
		Enums.EncounterKind.FOUNTAIN:
			return "Heals in full, then curses."
	return ""


## Addition (milestone 22 step 3, the user's change to DECISIONS LV15): damaging ground's line, "Burns 52 Fire at the
## start of each turn in it. 3 rounds left."; "" for any other entity.
static func hazard_line(entity: Entity) -> String:
	if entity == null or entity.hazard == null:
		return ""
	var hazard := entity.hazard
	var element := hazard.element.display_name if hazard.element != null else "damage"
	return "Burns %d %s at the start of each turn in it. %s left." % [roundi(hazard.damage), element,
			UiFormat.count_noun(hazard.rounds_left, "round")]


## Addition (milestone 22 step 3, DECISIONS LV15): true for an enemy whose line and powers show like a champion's: a
## champion or a boss.
static func is_marked(entity: Entity) -> bool:
	return entity != null and (entity.is_champion() or entity.is_boss())


## Addition (UI_DESIGN 26.4): a champion's line, "CHAMPION · VAMPIRIC · THORNY"; "" for any other entity. Addition
## (milestone 22 step 3): a boss's, "BOSS · VAMPIRIC · MIGHTY" ("BOSS" without powers).
static func champion_line(entity: Entity) -> String:
	if entity != null and entity.is_boss():
		var boss_parts := PackedStringArray([BOSS_CHIP])
		boss_parts.append_array(entity.boss.power_names())
		return " · ".join(boss_parts).to_upper()
	if entity == null or not entity.is_champion():
		return ""
	# DECISIONS CU10: a named champion's chip names its kind ("Goblin Champion").
	var parts := PackedStringArray([entity.champion.chip_text() if entity.champion.named != null else CHAMPION_CHIP])
	parts.append_array(entity.champion.power_names())
	return " · ".join(parts).to_upper()


## Addition (UI_DESIGN 28.1, 28.4; DECISIONS CU33): an enemy's tier as its header shows it, "Tier 3"; "" for an entity
## whose kind has none (props, the player, members).
static func tier_text(entity: Entity) -> String:
	if entity == null or entity.kind == null or entity.kind.tier <= 0:
		return ""
	return TIER_TEXT % entity.kind.tier


## Addition (UI_DESIGN 34.2; DECISIONS LV6): the level-gap tone of [param entity] against the hero of [param run] (an
## Enums.GapTone from MonsterLevels.tone_for); EVEN for an entity without a level.
static func level_tone(entity: Entity, run: RunSession) -> int:
	if entity == null or entity.level <= 0:
		return Enums.GapTone.EVEN
	return MonsterLevels.tone_for(run, entity.level)


## Addition (UI_DESIGN 34.2): the rank word an enemy's header starts with, from strong up ("Elite"); "" for a minion,
## a standard monster and anything without a level.
static func rank_text(entity: Entity) -> String:
	if entity == null or entity.level <= 0:
		return ""
	return Levels.rank_word(entity.rank)


## Addition (UI_DESIGN 28.1, 28.4; DECISIONS CU9): the lines of the passives an enemy's kind is born with
## (EntityTemplate.passives), one each, in their order: [method passive_line]. A champion's powers are its own
## section, not these.
static func passive_lines(entity: Entity) -> PackedStringArray:
	var out := PackedStringArray()
	if entity == null or entity.template == null:
		return out
	for passive: PassiveDef in entity.template.passives:
		if passive != null:
			out.append(passive_line(passive))
	return out


## Addition (UI_DESIGN 28.1): one passive's line: its own (PassiveDef.line: "Regenerates 2 every 3 turns", "Hits taken
## -2", "Resist Fire 20%", "Hits burn +3 Fire"), the thorns' "Thorny: 2 back to melee", else its name ("Vampiric",
## "Venomous").
static func passive_line(passive: PassiveDef) -> String:
	if passive == null:
		return ""
	var own := passive.line()
	if not own.is_empty():
		return own
	if passive is ThornsPassive:
		return THORNY_LINE % (passive as ThornsPassive).amount
	return passive.display_name if not passive.display_name.is_empty() else "Passive"


## Addition (UI_DESIGN 26.4): a champion's powers, one line each, "Vampiric: heals 5 HP with each hit that draws
## blood." (the floor's amounts); empty for any other entity.
static func champion_power_lines(entity: Entity, run: RunSession) -> PackedStringArray:
	var out := PackedStringArray()
	# Milestone 22 step 3: a boss's powers read the same way (Bosses.power_lines).
	if entity != null and entity.is_boss():
		return Bosses.power_lines(run, entity.boss)
	if entity == null or not entity.is_champion():
		return out
	var rules := Champions.rules_of(run)
	for power: ChampionPowerDef in entity.champion.powers:
		if power != null:
			out.append("%s: %s" % [power.display_name, power.line_at(entity.champion.floor_index, rules)])
	return out


## Addition: the consequence-first sentence of a feature, pile or chest (4.13, 5.6.7), "" for anything else.
static func feature_text(entity: Entity, run: RunSession) -> String:
	if entity == null:
		return ""
	if entity.is_pile():
		var names := PackedStringArray()
		for stack: ItemStack in entity.pile:
			if stack != null and stack.def != null:
				names.append(ItemText.name_with_count(stack.def, stack.count))
		return "%s: %s. Step on it to pick everything up (part of the move)." % [
				UiFormat.count_noun(names.size(), "item"), ", ".join(names)]
	# UI_DESIGN 25.3: an encounter's story and offer (the Inspect window).
	if entity.encounter != null:
		var story := entity.encounter.def.story if entity.encounter.def != null else ""
		return ("%s %s" % [story, encounter_text(entity, run)]).strip_edges()
	match entity.interact:
		Enums.InteractKind.STAIRS_DOWN:
			var down := "Down to floor %d." % (_floor_number(run) + 1)
			return down + " Going down ends your turn at once: enemies here do not act. Health and mana do not " \
					+ "refill. Items left on this floor are lost."
		Enums.InteractKind.EXIT:
			return "Leave the dungeon: the run ends with your finds."
		Enums.InteractKind.CHEST:
			if _is_hoard(entity, run):
				return "Hoard chest: the final floor's treasure, %s. Opening it takes 1 turn." % _loot_words(entity)
			return "Closed chest. Opening it takes 1 turn and grants %d XP." % _chest_xp(entity, run)
	# Only while it stands: a corpse never blocks (Entity.blocks_cell and sight_blocking need a living entity).
	if entity.blocks_cell() and entity.sight_blocking():
		return "Blocks movement and sight."
	if entity.blocks_cell():
		return "Blocks movement."
	return ""


# --- Templates -----------------------------------------------------------------------------------------------------


## BE phase C4 (GDD §15.6, §11.11): whether [param entity] is an island creature (its behaviour is a disposition layer)
## or the hunt's boss: its tooltip then shows the disposition line, the state word and the drops line.
static func is_island(entity: Entity, run: RunSession = null) -> bool:
	if entity == null:
		return false
	if is_hunt_boss(entity, run):
		return true
	return entity.template != null and entity.template.behavior != null and entity.template.behavior.island()


## BE phase C4: whether [param entity] is the hunt's boss.
static func is_hunt_boss(entity: Entity, run: RunSession) -> bool:
	var session := HuntInfo.session_of(run)
	return entity != null and session != null and session.boss_spawn != null and session.boss_spawn.boss_id == entity.id


## BE phase C4 (GDD §11.11, §15.1): the colour of [param entity]'s disposition line (Hostile and Provoked, Passive,
## Timid and Skittish).
static func disposition_color(entity: Entity) -> Color:
	match entity.disposition if entity != null else Enums.Disposition.HOSTILE:
		Enums.Disposition.PASSIVE:
			return UiPalette.DISP_PASSIVE
		Enums.Disposition.TIMID, Enums.Disposition.SKITTISH:
			return UiPalette.DISP_FLEE
	return UiPalette.DISP_HOSTILE


## BE phase C4 (GDD §15.6, §6.6): the kill XP as granted (after BE's factors and the hunt XP rate), 0 for none.
static func reward_xp(entity: Entity, run: RunSession) -> int:
	if entity == null or run == null:
		return 0
	var base := HuntRewards.xp_after_factors(MonsterLevels.kill_xp_of(run, entity), entity)
	return run.experience.gain_for(base) if run.experience != null else base


## BE phase C4 (GDD §15.6 "Creature"): "Drops: Raw Meat 90% · Honeycomb 15% · gold 60% · gear 8%" from its drop
## table ("" without one; a summon and a director undead drop nothing).
static func drops_line(entity: Entity) -> String:
	if entity == null or entity.template == null or entity.template.drop_table == null or entity.is_summon:
		return ""
	var table := entity.template.drop_table
	var parts := PackedStringArray()
	for entry: DropEntry in table.entries:
		if entry == null:
			continue
		var noun := entry.item.display_name if entry.item != null else (String(entry.pool.id).get_slice(".", 1)
				if entry.pool != null else "")
		if not noun.is_empty():
			parts.append("%s %s" % [noun, UiFormat.percent(entry.chance)])
	if table.gold_chance > 0.0:
		parts.append("gold %s" % UiFormat.percent(1.0 if entity.is_champion() else table.gold_chance))
	var rank := clampi(entity.rank, 0, CreatureDrops.RANK_GEAR.size() - 1)
	var gear := 1.0 if entity.is_champion() else (table.gear_chance if table.gear_chance >= 0.0
			else float(CreatureDrops.RANK_GEAR[rank]))
	if gear > 0.0:
		parts.append("gear %s" % UiFormat.percent(gear))
	return "Drops: " + UiFormat.join(parts) if not parts.is_empty() else ""


## BE phase C4 (GDD §15.6 "Boss", §12): the boss's hunt lines in its colour: the gate sentence, "Lair Intel 2/3" and
## the stage line.
static func boss_lines(run: RunSession) -> PackedStringArray:
	var out := PackedStringArray()
	var session := HuntInfo.session_of(run)
	if session == null or session.boss_def == null:
		return out
	var def := session.boss_def
	if not def.gate_lines.is_empty() and session.structures != null:
		var standing := session.structures.standing_count()
		out.append(def.gate_lines[0].replace("{n}", str(standing)))
	var stage := session.stage()
	var stage_line := def.stage_lines[stage - 1] if stage >= 1 and stage <= def.stage_lines.size() else ""
	out.append("Lair Intel %d/%d%s" % [HuntInfo.intel_level(run), LairIntel.MAX_LEVEL,
			(" · stage %d: %s" % [stage, stage_line]) if not stage_line.is_empty() else ""])
	return out


static func _structure(tip: TooltipContent, entity: Entity, run: RunSession) -> void:
	var hero: Entity = run.player if run != null else null
	var def := entity.structure_def
	var parts := PackedStringArray(["STRUCTURE"])
	var rank := rank_text(entity)
	if not rank.is_empty():
		parts.append(rank.to_upper())
	if hero != null:
		parts.append(UiFormat.count_noun(Dir8.chebyshev(hero.cell, entity.cell), "cell").to_upper())
	tip.titled(entity.display_name(), HuntInfo.color(run), UiFormat.join(parts))
	tip.with_level_badge(entity.level, level_tone(entity, run))
	tip.section()
	var hp := entity.stats.hp
	tip.bar_row(hp.fraction(), UiFormat.pair(hp.current, hp.maximum(), true, entity.is_alive()))
	var session := HuntInfo.session_of(run)
	if def != null and not def.gate_line.is_empty():
		tip.row(def.gate_line.replace("{boss}", HuntInfo.boss_name(run)), HuntInfo.color(run))
	elif session != null and session.structures != null:
		tip.row("Strengthens %s while it stands (%d/%d destroyed)." % [HuntInfo.boss_name(run),
				session.structures.destroyed_count(), session.structures.total()], HuntInfo.color(run))
	if def != null and not def.aura_line.is_empty():
		tip.row(def.aura_line, UiPalette.WARNING)
	var guards := session.structures.guardians_of(entity.id).size() if session != null and session.structures != null \
			else 0
	if guards > 0:
		tip.row("Guarded by %s: striking it provokes them." % UiFormat.count_noun(guards, "guardian"))
	resist_row(tip, entity)
	tip.row("Reward: %d XP · +%d Lair Intel" % [reward_xp(entity, run), def.intel if def != null else 1], UiPalette.XP)
	var adjacent := hero != null and Dir8.chebyshev(hero.cell, entity.cell) <= 1
	tip.with_footer(ItemTooltips.footer_lines(PackedStringArray([
		"CLICK: ATTACK · PROVOKES GUARDS (1 TURN)" if adjacent else "CLICK: TRAVEL AND ATTACK",
		"%s: DETAILS" % DungeonWindow.key_text(&"inspect", "V")])))


static func _enemy(tip: TooltipContent, entity: Entity, run: RunSession) -> void:
	var hero: Entity = run.player if run != null else null
	var parts := PackedStringArray()
	# UI_DESIGN 34.2: from strong up the rank starts the header's line ("ELITE · HUNTING YOU · 3 CELLS").
	var rank := rank_text(entity)
	if not rank.is_empty():
		parts.append(rank)
	# BE phase C4 (GDD §11.11): an island creature's state word (UNAWARE, HUNTING YOU, PASSIVE, FLEEING, ...).
	var island := is_island(entity, run)
	var word := Dispositions.header_word(entity) if island else ""
	parts.append(word if not word.is_empty() else awareness_text(entity, run))
	if hero != null:
		parts.append(UiFormat.count_noun(Dir8.chebyshev(hero.cell, entity.cell), "cell"))
	if entity.is_summon:
		parts.append("summoned")
	# UI_DESIGN 28.4: the tier closes the header's line; amended by 34.2 (as built): the level badge replaces it.
	var tier := tier_text(entity) if entity.level <= 0 else ""
	if not tier.is_empty():
		parts.append(tier)
	tip.titled(entity.display_name(), TooltipContent.DEFAULT_COLOR, UiFormat.join(parts).to_upper())
	var tone := level_tone(entity, run)
	tip.with_level_badge(entity.level, tone)
	tip.section()
	# UI_DESIGN 26.4: a champion says so, with its powers, before its health.
	if is_marked(entity):
		tip.row(champion_line(entity), UiPalette.DANGER)
		for line: String in champion_power_lines(entity, run):
			tip.row(line, UiPalette.WARNING)
	var hp := entity.stats.hp
	tip.bar_row(hp.fraction(), UiFormat.pair(hp.current, hp.maximum(), true, entity.is_alive()))
	# UI_DESIGN 34.2: more than 10 levels above the hero.
	if entity.level > 0 and tone == Enums.GapTone.UNKNOWN:
		tip.row(FAR_BEYOND_LINE, UiPalette.DANGER)
	# BE phase C4 (GDD §15.6): the disposition line in its colour, the boss's hunt lines, then the state's threat line.
	if island:
		tip.row(Dispositions.disposition_line(entity), disposition_color(entity))
		if entity.illuminated:
			tip.row("Turned by The Gleaming One: +1 level, ×1.3 HP, Holy strikes.", UiPalette.GOLD)
	if is_hunt_boss(entity, run):
		for line: String in boss_lines(run):
			tip.row(line, HuntInfo.color(run))
	var calm := Dispositions.threat_line(entity) if island else ""
	if not calm.is_empty():
		tip.row(calm, UiPalette.TEXT_MUTED)
	elif run != null and run.queries != null:
		var threat := threat_line(entity, run)
		var text := str(threat["text"])
		if word == "CORNERED" and float(threat.get("damage", 0.0)) > 0.0:
			text = "Cornered! Can bite you for %s next turn." % UiFormat.amount(float(threat["damage"]))
		tip.row(text, threat["color"])
	for line: String in attack_lines(entity, run):
		tip.row(line)
	# UI_DESIGN 28.4: the kind's passives under the attacks.
	for line: String in passive_lines(entity):
		tip.row(line, UiPalette.WARNING)
	resist_row(tip, entity)
	var chips := condition_chips(entity)
	if not chips.is_empty():
		tip.chips_row(chips)
	if island and not is_hunt_boss(entity, run):
		var drops := drops_line(entity)
		var xp := reward_xp(entity, run)
		if xp > 0:
			tip.row("%d XP%s" % [xp, " (half: risen by %s)" % HuntInfo.boss_name(run) if entity.director_spawn else ""],
					UiPalette.XP)
		if not drops.is_empty():
			tip.row(drops, UiPalette.TEXT_MUTED)
	var adjacent := hero != null and Dir8.chebyshev(hero.cell, entity.cell) <= 1
	var provokes := island and entity.disposition != Enums.Disposition.HOSTILE and not entity.provoked
	var click := "CLICK: ATTACK%s (1 TURN)" % (" · PROVOKES" if provokes else "") if adjacent \
			else "CLICK: TRAVEL AND ATTACK"
	var footer := PackedStringArray([click, "RIGHT-CLICK: MORE", "%s: DETAILS" % DungeonWindow.key_text(&"inspect", "V")])
	if entity.is_champion():
		footer.append("ITS LOOT DROPS WHEN IT DIES")
	elif is_marked(entity) and not is_hunt_boss(entity, run):
		footer.append(CHAMPION_HOARD_FOOTER)
	tip.with_footer(ItemTooltips.footer_lines(footer))


static func _hero(tip: TooltipContent, entity: Entity, run: RunSession) -> void:
	var title := run.profile.name if run.profile != null and not run.profile.name.is_empty() else entity.display_name()
	tip.titled(title, TooltipContent.DEFAULT_COLOR, "You")
	if entity.stats != null:
		tip.section()
		var hp := entity.stats.hp
		tip.bar_row(hp.fraction(), UiFormat.pair(hp.current, hp.maximum(), true, entity.is_alive()))
	var chips := condition_chips(entity)
	if not chips.is_empty():
		tip.chips_row(chips)


## Addition (2026-11-14, DECISIONS UL17, the user's word: "When we hover over an item dropped on the floor, we should be
## able to read the entire item description just like if we were previewing it on the player's bag"): the tooltip of a
## pile holding an item: its best item's full tooltip (ItemTooltips, the pile's context: its lines, its properties, its
## requirements, Shift to compare), then "ALSO HERE" listing the pile's other stacks in their rarity colours, and the
## pile's click footer. Null for a pile of gold alone (it keeps the pile's list).
static func pile_item_tooltip(entity: Entity, run: RunSession) -> TooltipContent:
	if entity == null or not entity.is_pile():
		return null
	var best: ItemStack = null
	for stack: ItemStack in entity.pile:
		if stack == null or stack.def == null or stack.def.is_currency:
			continue
		if best == null or int(stack.def.rarity) > int(best.def.rarity):
			best = stack
	if best == null:
		return null
	var tip := ItemTooltips.build(best.def, run, best.count, ItemTooltips.CONTEXT_PILE)
	tip.placement = TooltipContent.Placement.WORLD
	var game: GameConfig = run.game if run != null else null
	var others: Array[ItemStack] = []
	for stack: ItemStack in entity.pile:
		if stack != null and stack.def != null and stack != best:
			others.append(stack)
	if not others.is_empty():
		tip.section("ALSO HERE")
		for stack: ItemStack in others:
			tip.row(ItemText.name_with_count(stack.def, stack.count), ItemText.rarity_color(stack.def, game))
	var standing := run != null and run.player != null and run.player.cell == entity.cell
	var click := "CLICK: PICK UP (1 TURN)" if standing else "CLICK: GO THERE AND PICK UP"
	tip.with_footer(click if tip.footer.is_empty() else click + "
" + tip.footer)
	return tip


static func _pile(tip: TooltipContent, entity: Entity, run: RunSession) -> void:
	tip.titled("Item pile")
	tip.section()
	var game: GameConfig = run.game if run != null else null
	for stack: ItemStack in entity.pile:
		if stack != null and stack.def != null:
			tip.row(ItemText.name_with_count(stack.def, stack.count), ItemText.rarity_color(stack.def, game))
	var standing := run != null and run.player != null and run.player.cell == entity.cell
	tip.with_footer("CLICK: PICK UP (1 TURN)" if standing else "CLICK: GO THERE AND PICK UP")


# An encounter's tooltip (UI_DESIGN 25.3): its title, ENCOUNTER, the discovery line, its offer and the key footer.
static func _encounter(tip: TooltipContent, entity: Entity, run: RunSession) -> void:
	var def := entity.encounter.def
	tip.titled(def.title if def != null else entity.display_name(), TooltipContent.DEFAULT_COLOR, ENCOUNTER_SUBTITLE)
	tip.section()
	if def != null and not def.discovery.is_empty():
		tip.row(def.discovery, UiPalette.TEXT_MUTED)
	tip.row(encounter_text(entity, run))
	if not entity.encounter.is_used():
		tip.with_footer(ENCOUNTER_FOOTER)


static func _prop(tip: TooltipContent, entity: Entity, run: RunSession) -> void:
	var title := entity.display_name()
	var line := ""
	match entity.interact:
		Enums.InteractKind.STAIRS_DOWN:
			line = "Down to floor %d. You can't come back up. Items left on this floor are lost." \
					% (_floor_number(run) + 1)
		Enums.InteractKind.EXIT:
			line = "Leave the dungeon here: the run ends with your finds."
		Enums.InteractKind.CHEST:
			if _is_hoard(entity, run):
				line = "The final floor's treasure: %s. Opening it takes 1 turn." % _loot_words(entity)
			else:
				line = "Opening it takes 1 turn and grants %d XP." % _chest_xp(entity, run)
		_:
			line = feature_text(entity, run)
	tip.titled(title)
	if not line.is_empty():
		tip.section()
		tip.row(line)
	# Milestone 22 step 3 (the user's change to DECISIONS LV15): damaging ground says what it burns and for how long.
	var burning := hazard_line(entity)
	if not burning.is_empty():
		tip.row(burning, UiPalette.DANGER)
	# DECISIONS LV11 (step 2; UI_DESIGN 34.5): the exit door says every time that it ends the run on any floor.
	if entity.interact == Enums.InteractKind.EXIT:
		tip.row(EXIT_LINE)


# --- Helpers -------------------------------------------------------------------------------------------------------


static func _threat_kind(entity: Entity, run: RunSession) -> StringName:
	if run == null or run.queries == null:
		return &""
	var threat := run.queries.threat_of(entity.id)
	return threat.get("kind", &"")


static func _floor_number(run: RunSession) -> int:
	return (run.floor_index + 1) if run != null else 1


static func _is_hoard(entity: Entity, run: RunSession) -> bool:
	return run != null and run.config != null and entity.template != null and entity.template == run.config.hoard_template


static func _loot_words(entity: Entity) -> String:
	var rolls := entity.template.loot_rolls if entity.template != null else 1
	match rolls:
		1:
			return "one item"
		2:
			return "two items"
		3:
			return "three items"
	return "%d items" % rolls


static func _chest_xp(entity: Entity, run: RunSession) -> int:
	# Gate D: the core's rule (a hunt's chest grants by its ring, GDD §6.6).
	var base := InteractAction.chest_base_xp(run, entity)
	if run != null and run.experience != null:
		return run.experience.gain_for(base)
	return base


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
