class_name ConditionTooltips
extends RefCounted
## Condition tooltips and lines (UI_DESIGN 5.6.3, 3.3 S12, 4.10 ACTIVE, 4.13): the name in the condition's colour,
## stacks and decay, the exact effect now ("4 next turn, 6 in all"; "its turn" on enemies) from ConditionEffect.describe
## and live values, and the source when known. Used by the HUD chips, the Stats tab, Inspect and the enemy tooltips.
## Never instantiated.
##
## The effect texts start from the core's ConditionEffect.describe(stacks) (its wording and numbers) and add what only
## the stack count and the decay tell: the total a decaying damage-over-time still deals, what an Attack change does
## to basic attacks (G7), and "its" instead of "your" on an enemy.
##
## Wave 5 (G7: damage over time scales with its applier's attribute, as the core's ticks do): the "next turn" and "in
## all" numbers of a damage-over-time come from TickDamageConditionEffect.tick_amount and scaling_of, never from the
## unscaled per-stack rule, so the hero's Burn reads "5 its next turn, 8 in all" when its ticks deal 5.08 and 2.54, and
## the rule names the bonus ("+27% from your Intellect") so the numbers add up.


## Proposed: The tooltip of [param inst] on [param host].
static func build(inst: ConditionInstance, host: Entity, run: RunSession = null) -> TooltipContent:
	var tip := TooltipContent.new()
	if inst == null or inst.def == null:
		return tip
	var def := inst.def
	tip.titled(_name_of(def), def.color, subtitle(inst), def.icon)
	tip.placement = TooltipContent.Placement.SIDEBAR
	tip.section()
	for line: String in effect_texts(inst, host, run):
		tip.row(line)
	var source := source_text(inst, host, run)
	if not source.is_empty():
		tip.row(source, UiPalette.TEXT_MUTED)
	if not def.description.is_empty():
		tip.described(def.description)
	return tip


## Proposed: "Guarded 3: each hit you take -3; 3 turns left." (4.10 ACTIVE); "Burn 2: 4 Fire at the start of your next
## turn."; "Enraged: +4 Attack; permanent." On an enemy: "its next turn", "each hit it takes". A tick's number is the
## next tick the core deals (its applier's attribute bonus included, G7; wave 5), before the host's hooks and
## resistance; without [param run] the bonus is unknown and left out.
static func effect_line(inst: ConditionInstance, host: Entity, run: RunSession = null) -> String:
	if inst == null or inst.def == null:
		return ""
	var def := inst.def
	var head := _name_of(def)
	if def.decay != Enums.DecayMode.NONE or def.max_stacks > 1:
		head += " %d" % inst.stacks
	var mine := _is_player(host, run)
	var clauses := PackedStringArray()
	var ticks := false
	for effect: ConditionEffect in def.effects:
		var tick := effect as TickDamageConditionEffect
		if tick != null:
			clauses.append("%s %s at the start of %s next turn" % [UiFormat.amount(next_tick(tick, inst, host, run)),
					SkillText.element_name(tick.element), "your" if mine else "its"])
			ticks = true
			continue
		var reduce := effect as DamageReductionConditionEffect
		if reduce != null:
			clauses.append("each hit %s -%s" % ["you take" if mine else "it takes",
					UiFormat.number(reduce.reduction_for(inst.stacks))])
			continue
		var text := effect.describe(inst.stacks).strip_edges().trim_suffix(".")
		if not text.is_empty():
			clauses.append(text)
	var body := "; ".join(clauses)
	if not ticks:
		if def.decay == Enums.DecayMode.NONE:
			body += ("; " if not body.is_empty() else "") + "permanent"
		else:
			body += ("; " if not body.is_empty() else "") + "%s left" % UiFormat.turns(inst.stacks)
	return "%s: %s." % [head, body] if not body.is_empty() else head + "."


## Proposed: "BURN 2"; a permanent condition shows no number (S12).
static func chip_text(inst: ConditionInstance) -> String:
	if inst == null or inst.def == null:
		return ""
	var text := _name_of(inst.def).to_upper()
	if inst.def.decay == Enums.DecayMode.NONE and inst.def.max_stacks <= 1:
		return text
	return "%s %d" % [text, inst.stacks]


## Addition: "2 STACKS · LOSES 1 PER TURN" or "PERMANENT" (the view upper-cases it).
static func subtitle(inst: ConditionInstance) -> String:
	if inst == null or inst.def == null:
		return ""
	if inst.def.decay == Enums.DecayMode.NONE:
		if inst.def.max_stacks > 1:
			return UiFormat.join(PackedStringArray([UiFormat.count_noun(inst.stacks, "stack"), "permanent"])).to_upper()
		return "PERMANENT"
	return UiFormat.join(PackedStringArray([UiFormat.count_noun(inst.stacks, "stack"), "loses 1 per turn"])).to_upper()


## Addition: the effect sentences of the tooltip (5.6.3): "Takes 2 Fire per stack at the start of each turn: 4 next
## turn, 6 in all."; "-1 Attack per stack: basic attacks hit 2 weaker now."; "Each hit taken is reduced by 1 per stack:
## -5 now."; "+4 Attack: basic attacks hit 4 harder. Permanent." On an enemy "its next turn". Addition (wave 5): with
## [param run] a damage-over-time's numbers include its applier's attribute bonus, which the rule names ("Takes 2 Fire
## per stack at the start of each turn (+32% from your Intellect): 5 its next turn, 8 in all.").
static func effect_texts(inst: ConditionInstance, host: Entity, run: RunSession = null) -> PackedStringArray:
	var lines := PackedStringArray()
	if inst == null or inst.def == null:
		return lines
	var def := inst.def
	var mine := host == null or host.faction == Enums.Faction.PLAYER
	for effect: ConditionEffect in def.effects:
		var tick := effect as TickDamageConditionEffect
		if tick != null:
			var line := _tick_text(tick, inst, host, run, mine)
			if not line.is_empty():
				lines.append(line)
			continue
		var modifier := effect as StatModifierConditionEffect
		if modifier != null:
			lines.append(_modifier_text(modifier, inst, host))
			continue
		var text := effect.describe(inst.stacks).strip_edges()
		if not text.is_empty():
			lines.append(text)
	if def.decay == Enums.DecayMode.NONE:
		lines.append("Permanent.")
	return lines


## Addition: "From: you." / "From: the Goblin." when the applier is known (5.6.3); "" otherwise.
static func source_text(inst: ConditionInstance, host: Entity, run: RunSession) -> String:
	if inst == null or inst.source_id == 0 or run == null or run.registry == null:
		return ""
	var source := run.registry.find_any(inst.source_id)
	if source == null:
		return ""
	if run.player != null and source == run.player:
		return "From: you." if host != run.player else "From: yourself."
	if source == host:
		return "From: itself."
	return "From: %s." % source.the_name()


## Addition (wave 5): the damage the next tick of [param tick] deals to [param host] before the host's hooks and
## resistance: the core's TickDamageConditionEffect.tick_amount (the instance's stacks, the host's maximum HP and the
## applier's attribute bonus, G7). Without a host that has stats, the flat part at the instance's stacks with the bonus.
static func next_tick(tick: TickDamageConditionEffect, inst: ConditionInstance, host: Entity,
		run: RunSession = null) -> float:
	if tick == null or inst == null:
		return 0.0
	if host != null and host.stats != null and host.stats.hp != null:
		return tick.tick_amount(inst, host, run)
	return tick.amount_for(inst.stacks, 0.0) * (1.0 + tick.scaling_of(inst, run))


## Addition (wave 5): what the ticks of [param tick] still deal to [param host] if nothing re-applies [param inst], before
## the host's hooks and resistance: a LOSE_PER_TURN condition ticks at each stack count from now down to 1 (once more at
## the full count while a fresh [code]skip_first_decay[/code] instance is spared), times 1 + the applier's bonus (the
## core reads it at each tick, G7). A condition that does not decay has no total: the next tick is returned.
static func total_ticks(tick: TickDamageConditionEffect, inst: ConditionInstance, host: Entity,
		run: RunSession = null) -> float:
	if tick == null or inst == null or inst.def == null:
		return 0.0
	if inst.def.decay != Enums.DecayMode.LOSE_PER_TURN:
		return next_tick(tick, inst, host, run)
	var max_hp := 0.0
	if host != null and host.stats != null and host.stats.hp != null:
		max_hp = host.stats.hp.maximum()
	var sum := 0.0
	for stacks: int in range(inst.stacks, 0, -1):
		sum += tick.amount_for(stacks, max_hp)
	if inst.fresh and inst.def.skip_first_decay and inst.stacks > 0:
		sum += tick.amount_for(inst.stacks, max_hp)
	return sum * (1.0 + tick.scaling_of(inst, run))


# "Takes 2 Fire per stack at the start of each turn: 4 next turn, 6 in all." The core's per-stack rule
# (TickDamageConditionEffect.describe without a stack count), the applier's bonus when there is one ("+27% from your
# Intellect"), then the instance's real numbers: the next tick and, for a decaying condition with more than one stack,
# the total. A share of max HP needs the host for a number; without one the rule stands alone.
static func _tick_text(tick: TickDamageConditionEffect, inst: ConditionInstance, host: Entity, run: RunSession,
		mine: bool) -> String:
	var rule := tick.describe(0).strip_edges().trim_suffix(".")
	if rule.is_empty():
		return ""
	var note := _bonus_note(tick, inst, run)
	if not note.is_empty():
		rule += " (%s)" % note
	var known := tick.pct_max_hp_per_stack <= 0.0 or (host != null and host.stats != null and host.stats.hp != null)
	var next := next_tick(tick, inst, host, run)
	if inst.stacks <= 0 or not known or not (next > 0.0):
		return rule + "."
	var numbers := "%s %s turn" % [UiFormat.amount(next), "next" if mine else "its next"]
	if inst.def.decay == Enums.DecayMode.LOSE_PER_TURN and inst.stacks > 1:
		numbers += ", %s in all" % UiFormat.amount(total_ticks(tick, inst, host, run))
	return "%s: %s." % [rule, numbers]


# "+32% from your Intellect" / "+12% from the Ogre's Strength": the bonus of [param inst]'s applier for the attribute
# the instance recorded (TickDamageConditionEffect.scaling_of; DECISIONS AT6: the attribute of the skill or strike
# that applied it); "" without one (every enemy, an applier gone from the run, no run, an instance that never scales).
static func _bonus_note(tick: TickDamageConditionEffect, inst: ConditionInstance, run: RunSession) -> String:
	var bonus := tick.scaling_of(inst, run)
	if not (bonus > 0.0):
		return ""
	var applier := run.registry.get_entity(inst.source_id)
	var game: GameConfig = applier.stats.game if applier != null and applier.stats != null else null
	var stat := CombatFormulas.attribute_stat(game, inst.scaling)
	var attribute := _name_of(stat) if stat != null else "attributes"
	var whose := "your" if run.player != null and applier == run.player else "%s's" % applier.the_name()
	return "%s from %s %s" % [UiFormat.signed_percent(bonus), whose, attribute]


# "-1 Attack per stack: basic attacks hit 2 weaker now." / "+4 Attack: basic attacks hit 4 harder." / "+20% Strength".
static func _modifier_text(modifier: StatModifierConditionEffect, inst: ConditionInstance, host: Entity) -> String:
	var now := modifier.describe(inst.stacks).strip_edges()
	var per_stack := modifier.describe(1).strip_edges()
	var game: GameConfig = host.stats.game if host != null and host.stats != null else null
	var is_attack := game != null and game.stat_attack != null and modifier.stat == game.stat_attack \
			and modifier.mod_type == Enums.StatModType.FLAT
	var head := (per_stack + " per stack") if inst.def.max_stacks > 1 else now
	if not is_attack:
		if inst.def.max_stacks > 1:
			return "%s: %s now." % [head, now]
		return head + "."
	var total := modifier.value_per_stack * float(maxi(inst.stacks, 1))
	var word := "harder" if total >= 0.0 else "weaker"
	var tail := " now" if inst.def.max_stacks > 1 else ""
	return "%s: basic attacks hit %s %s%s." % [head, UiFormat.number(absf(total)), word, tail]


static func _is_player(host: Entity, run: RunSession) -> bool:
	if host == null:
		return true
	if run != null and run.player != null:
		return host == run.player
	return host.faction == Enums.Faction.PLAYER


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
