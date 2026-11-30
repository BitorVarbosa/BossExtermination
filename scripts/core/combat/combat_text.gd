class_name CombatText
extends RefCounted
## The combat wording in one place (UI_DESIGN 8.3, 8.5; ARCHITECTURE §6.3): how the message log names entities ("you",
## "the Goblin"), the lines of the damage pipeline, deaths, conditions, the gold ward and level-ups, the number format
## shared with the floating numbers, and the style tags and fallback colours of the combat popups. Pure static
## helpers, so every combat line follows the same rules (second person for the player, "the" + display name for
## everything else, digits for numbers, a full stop at the end) and the wording is tested once. Lines are plain text:
## the message log view escapes BBCode when it renders them. Never instantiated.

## POPUP style tag (VisualEvent.tag): a big word over the victim ("Warded", "Immune", "Blocked"; UI_DESIGN FloatWord).
const POPUP_WORD := &"word"
## POPUP style tag: a small caption under the number or word ("Resist", "Guard -3", "-1 Gold"; FloatTag).
const POPUP_TAG := &"tag"
## POPUP style tag: a condition name with its stacks ("Burn ×2"; FloatCondition, in the condition's colour).
const POPUP_CONDITION := &"condition"
## POPUP style tag: XP gained from a kill ("+5 XP"; FloatPickup in the xp colour).
const POPUP_XP := &"xp"

## Fallback popup colours, the UI_DESIGN 9.1 tokens of the same name (the view may restyle a popup by its tag; the
## core cannot read the UI palette). gold: WARDED and the gold caption.
const COLOR_GOLD := Color(1.0, 0.8863, 0.4784)
## text_muted: IMMUNE and the RESIST caption.
const COLOR_MUTED := Color(0.6392, 0.6157, 0.698)
## guard: BLOCKED and the GUARD caption (Unity's aura hue).
const COLOR_GUARD := Color(0.4, 0.702, 1.0)
## xp: the XP popup of a kill.
const COLOR_XP := Color(0.7137, 0.5765, 1.0)
## Addition (DECISIONS SM7): heal, Vampiric's heal number (Unity's (0.4, 1, 0.4)).
const COLOR_HEAL := Color(0.4, 1.0, 0.4)

## How many targets a multi-target hit line lists before "and N others" (UI_DESIGN 8.5 rule 5).
const MAX_LISTED_TARGETS := 3


## The number format of damage numbers and log lines (UI_DESIGN 5.5 and 8.5 rule 3, fixing README E16): rounded half
## up to a whole number ("3" for 2.5, "4" for 3.6), a positive amount below 0.5 shown as "<1" (so a tiny hit never
## reads "0"), and "0" for nothing. It is the rule of UiFormat.amount (the floating numbers) and SkillText.amount (the
## heal lines), repeated here because the core cannot reach the UI's formatter, so a log line and its number agree.
static func number_text(x: float) -> String:
	if is_nan(x) or x <= 0.0:
		return "0"
	if x < 0.5:
		return "<1"
	return str(floori(x + 0.5))


## True when [param e] is the run's player (by identity when the run knows its player, else by faction).
static func is_player(e: Entity, run: RunSession) -> bool:
	if e == null:
		return false
	if run != null and run.player != null:
		return e == run.player
	return e.faction == Enums.Faction.PLAYER


## [param e] as the object of a sentence: "you", "the Goblin" (rule 2), a guild member by its name ("Brannoc");
## "something" for null. Amended 2026-11-14: a name of its own (Entity.has_own_name: a named boss or champion, a
## unique boss) takes no article ("Ereshkigal is stone-skinned.", not "The Ereshkigal").
static func the_name(e: Entity, run: RunSession) -> String:
	if e == null:
		return "something"
	if is_player(e, run):
		return "you"
	if not e.member_name.is_empty():
		return e.member_name
	if e.has_own_name():
		return e.display_name()
	return "the " + e.display_name()


## [param e] as the subject that starts a sentence: "You", "The Goblin".
static func subject(e: Entity, run: RunSession) -> String:
	return capitalized(the_name(e, run))


## The possessive of [param e]: "your" / "the Goblin's" ("Your" / "The Goblin's" when [param capital]).
static func possessive(e: Entity, run: RunSession, capital: bool = false) -> String:
	var text := "your" if is_player(e, run) else the_name(e, run) + "'s"
	return capitalized(text) if capital else text


## [param you_form] for the player, [param it_form] for anything else ("are" / "is", "take" / "takes").
static func verb(e: Entity, run: RunSession, you_form: String, it_form: String) -> String:
	return you_form if is_player(e, run) else it_form


## [param text] with its first character in upper case (String.capitalize would also re-case the rest).
static func capitalized(text: String) -> String:
	if text.is_empty():
		return text
	return text.substr(0, 1).to_upper() + text.substr(1)


## The display name of [param def] (its id when it has none, "" for null).
static func def_name(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)


## The start of a hit line up to the verb: "You hit", "You crit", "Your Fireball hits", "The Goblin's Claw hits",
## "The Goblin hits". A basic attack of the player reads "You hit" (UI_DESIGN 8.5).
static func hit_head(attacker: Entity, skill: SkillDef, basic: bool, crit: bool, run: RunSession) -> String:
	if is_player(attacker, run):
		if basic or skill == null:
			return "You crit" if crit else "You hit"
		return "Your %s %s" % [def_name(skill), "crits" if crit else "hits"]
	var who := possessive(attacker, run, true) + " " + def_name(skill) if skill != null else subject(attacker, run)
	return "%s %s" % [who, "crits" if crit else "hits"]


## "You hit the Goblin for 12." / "You crit the Goblin for 24!" / "The Goblin's Claw hits you for 5." (rule 1).
## Addition (DECISIONS ST8): a [param note] goes in brackets before the end: "You hit the Goblin for 14 (sneak
## attack)."
static func hit_line(attacker: Entity, victim: Entity, skill: SkillDef, basic: bool, crit: bool, amount: float,
		run: RunSession, note: String = "") -> String:
	return "%s %s for %s%s%s" % [hit_head(attacker, skill, basic, crit, run), the_name(victim, run),
			number_text(amount), " (%s)" % note if not note.is_empty() else "", "!" if crit else "."]


## Addition (DECISIONS AT9): a dodged skill: "You miss the Goblin." (the hero's basic attack), "Your Aimed Shot misses
## the Goblin.", "The Goblin's Bite misses Aria.", "The Goblin's Bite misses you."
static func dodge_line(attacker: Entity, victim: Entity, skill: SkillDef, basic: bool, run: RunSession) -> String:
	var head: String
	if is_player(attacker, run) and (basic or skill == null):
		head = "You miss"
	elif skill != null and attacker != null:
		head = possessive(attacker, run, true) + " " + def_name(skill) + " misses"
	elif skill != null:
		head = capitalized(def_name(skill)) + " misses"
	else:
		head = subject(attacker, run) + " " + verb(attacker, run, "miss", "misses")
	return "%s %s." % [head, the_name(victim, run)]


## A hit with no attacker: "You take 5 Fire damage." / "The Goblin takes 5 damage."
static func take_line(victim: Entity, element: ElementDef, amount: float, run: RunSession) -> String:
	return "%s %s %s damage." % [subject(victim, run), verb(victim, run, "take", "takes"),
			_amount_of(amount, element)]


## A damage-over-time tick: "You take 4 Fire damage (Burn)." / "The Goblin takes 2 Poison damage (Poisoned)."
static func dot_line(victim: Entity, element: ElementDef, condition: ConditionDef, amount: float,
		run: RunSession) -> String:
	var line := "%s %s %s damage" % [subject(victim, run), verb(victim, run, "take", "takes"),
			_amount_of(amount, element)]
	if condition != null:
		line += " (%s)" % def_name(condition)
	return line + "."


## A partly resisted hit: "The Brown Ooze resists: 4 damage." (UI_DESIGN 8.5).
static func resist_line(victim: Entity, amount: float, run: RunSession) -> String:
	return "%s %s: %s damage." % [subject(victim, run), verb(victim, run, "resist", "resists"), number_text(amount)]


## A fully resisted hit: "The Freezing Wraith is immune to Cold." / "You are immune to Fire."
static func immune_line(victim: Entity, element: ElementDef, run: RunSession) -> String:
	var what := def_name(element) if element != null else "it"
	return "%s %s immune to %s." % [subject(victim, run), verb(victim, run, "are", "is"), what]


## A hit the guard took to 0: "Your guard blocks the Goblin's Claw." / "Your guard blocks the fire damage (Burn)."
## ([param condition] set for a tick, whose [param element] names the damage).
static func blocked_line(victim: Entity, attacker: Entity, skill: SkillDef, condition: ConditionDef,
		run: RunSession, element: ElementDef = null) -> String:
	var what := "the hit"
	if condition != null:
		var damage_kind := def_name(element).to_lower() + " damage" if element != null else "damage"
		what = "the %s (%s)" % [damage_kind, def_name(condition)]
	elif attacker != null and skill != null:
		what = possessive(attacker, run) + " " + def_name(skill)
	elif attacker != null:
		what = possessive(attacker, run) + " attack"
	return "%s guard blocks %s." % [possessive(victim, run, true), what]


## The sentence appended to a hit the guard reduced: " Your guard absorbs 3." (leading space included).
static func absorb_text(victim: Entity, absorbed: float, run: RunSession) -> String:
	return " %s guard absorbs %s." % [possessive(victim, run, true), number_text(absorbed)]


## A hit that dealt nothing for another reason (an Attack bonus below zero, G7): "Your Claw does no damage to the
## Goblin." / "You take no damage."
static func no_damage_line(attacker: Entity, victim: Entity, skill: SkillDef, basic: bool, run: RunSession) -> String:
	if attacker == null:
		return "%s %s no damage." % [subject(victim, run), verb(victim, run, "take", "takes")]
	var what: String
	if is_player(attacker, run) and (basic or skill == null):
		what = "Your attack"
	elif skill != null:
		what = possessive(attacker, run, true) + " " + def_name(skill)
	else:
		what = subject(attacker, run)
	return "%s does no damage to %s." % [what, the_name(victim, run)]


## A cancelled hit whose canceller wrote no line of its own: "The hit on the Goblin is prevented."
static func prevented_line(victim: Entity, run: RunSession) -> String:
	return "The hit on %s is prevented." % the_name(victim, run)


## One target of a multi-target hit line: "the Goblin for 8", "the Goblin for 16 (critical)", "the Wraith (immune)".
static func hit_fragment(victim: Entity, amount: float, show_amount: bool, qualifier: String,
		run: RunSession) -> String:
	var text := the_name(victim, run)
	if show_amount:
		text += " for " + number_text(amount)
	if not qualifier.is_empty():
		text += " (%s)" % qualifier
	return text


## A multi-target hit as one line (UI_DESIGN 8.5 rule 5): "Your Fireball hits the Goblin for 8 and the Rat for 8."; at
## most [constant MAX_LISTED_TARGETS] targets are listed, then "and N others".
static func merged_line(head: String, parts: PackedStringArray) -> String:
	if parts.is_empty():
		return head + "."
	var listed: PackedStringArray = parts.slice(0, MAX_LISTED_TARGETS)
	var others := parts.size() - listed.size()
	var body: String
	if others > 0:
		body = ", ".join(listed) + " and %d %s" % [others, "other" if others == 1 else "others"]
	elif listed.size() == 1:
		body = listed[0]
	else:
		body = ", ".join(listed.slice(0, listed.size() - 1)) + " and " + listed[listed.size() - 1]
	return "%s %s." % [head, body]


## A kill: "The Goblin dies. (+80 XP)" with the XP already multiplied; "The Goblin dies." without XP.
static func kill_line(victim: Entity, xp: int, run: RunSession) -> String:
	var line := "%s dies." % subject(victim, run)
	if xp > 0:
		line += " (+%d XP)" % xp
	return line


## A summoned minion's death (no rewards, DECISIONS G28): "The Crawling Corpse crumbles."
static func crumble_line(victim: Entity, run: RunSession) -> String:
	return "%s crumbles." % subject(victim, run)


## The player's death: "You die: the Goblin's Claw on floor 2."
static func death_line(cause: String, floor_number: int) -> String:
	return "You die: %s on floor %d." % [cause, floor_number]


## What killed the player, from the lethal request, as a noun phrase that reads after "You die:" and after the run
## summary's "Killed by" (UI_DESIGN 4.20): "the Goblin's Claw", "the Goblin", "fire from the Fire Drake" or "poison"
## (a damage-over-time tick: its element, from its applier), "your own Fireball"; "your wounds" when nothing is known
## (RunResult.cause_of_death). The attacker is resolved even when it was removed since (attribution only).
static func cause_of_death(req: DamageRequest, run: RunSession) -> String:
	if req == null:
		return "your wounds"
	var attacker: Entity = null
	if run != null and run.registry != null and req.attacker_id != 0:
		attacker = run.registry.find_any(req.attacker_id)
	if req.is_dot:
		var what := _dot_noun(req)
		if what.is_empty():
			return "your wounds"
		if attacker != null and not is_player(attacker, run):
			return "%s from %s" % [what, the_name(attacker, run)]
		return what
	if attacker != null and is_player(attacker, run):
		return "your own " + (def_name(req.source_skill) if req.source_skill != null else "attack")
	if attacker != null:
		if req.source_skill != null:
			return possessive(attacker, run) + " " + def_name(req.source_skill)
		return the_name(attacker, run)
	if req.source_skill != null:
		return def_name(req.source_skill)
	# DECISIONS FR11: a blade trap's cut ("a blade trap").
	if req.source_trap != null:
		return Traps.a_name(req.source_trap)
	return "your wounds"


## Proposed: one entry of the death recap (UI_DESIGN 4.20; RunTracker.recent_hits, ARCHITECTURE §16), the hit on the
## hero in the recap's compact form: what dealt it and the damage, "Goblin's Claw 5", "Burn 2" (a tick names its
## condition), "Giant Rat 3" (a monster without a skill), "Fireball 4" (the hero's own skill), "Fire 2" (no source).
## The UI joins the entries with " · ".
static func recap_entry(req: DamageRequest, source: Entity, amount: float, run: RunSession) -> String:
	var what := ""
	if req != null:
		var skill := req.source_skill
		if req.is_dot and req.source_condition != null:
			what = def_name(req.source_condition)
		elif source != null and not is_player(source, run):
			what = source.display_name() + ("'s " + def_name(skill) if skill != null else "")
		elif skill != null:
			what = def_name(skill)
		elif req.source_trap != null:
			what = def_name(req.source_trap)
		elif req.element != null:
			what = def_name(req.element)
	if what.is_empty():
		what = "Hit"
	return "%s %s" % [what, number_text(amount)]


## The adjective of a condition for the log: "burning", "poisoned", "guarded" (display names ending in "ed" are used
## as they are, the others take "ing": Burn becomes burning). Amended 2026-11-14: a condition whose name reads
## neither way gives its own (ConditionDef.state: "mighty", "stone-skinned", "resistant to fire").
static func condition_state(def: ConditionDef) -> String:
	if def != null and not def.state.is_empty():
		return def.state
	var text := def_name(def).to_lower()
	if text.is_empty() or text.ends_with("ed"):
		return text
	if text.ends_with("e"):
		return text.substr(0, text.length() - 1) + "ing"
	return text + "ing"


## The popup of an applied condition (E15): "Burn ×2" (the display name and the resulting stacks; a single stack shows
## the name alone).
static func condition_popup(def: ConditionDef, stacks: int) -> String:
	if stacks > 1:
		return "%s ×%d" % [def_name(def), stacks]
	return def_name(def)


## A condition taking hold: "The Goblin is burning (Burn ×2)." / "You are guarded (Guarded ×5)."
static func condition_on_line(host: Entity, def: ConditionDef, stacks: int, run: RunSession) -> String:
	var line := "%s %s %s" % [subject(host, run), verb(host, run, "are", "is"), condition_state(def)]
	if stacks > 1:
		line += " (%s)" % condition_popup(def, stacks)
	return line + "."


## A condition ending: "You are no longer guarded." / "The Goblin is no longer burning."
static func condition_off_line(host: Entity, def: ConditionDef, run: RunSession) -> String:
	return "%s %s no longer %s." % [subject(host, run), verb(host, run, "are", "is"), condition_state(def)]


## The gold ward firing: "Your Gold Fire Ward stops the fire. (-1 Gold)" ([param element] null: "stops the hit").
static func ward_line(host: Entity, passive: PassiveDef, element: ElementDef, gold: ItemDef, run: RunSession) -> String:
	var what := def_name(element).to_lower() if element != null else "hit"
	return "%s %s stops the %s. (-1 %s)" % [possessive(host, run, true), def_name(passive), what, def_name(gold)]


## Addition (DECISIONS SM7): a passive's reaction hitting [param victim]: "Thorns: the Goblin takes 2." / "Thorns: you
## take 2.".
static func passive_hit_line(passive: PassiveDef, victim: Entity, amount: float, run: RunSession) -> String:
	var who := the_name(victim, run) if not is_player(victim, run) else "you"
	return "%s: %s %s %s." % [def_name(passive), who, verb(victim, run, "take", "takes"), number_text(amount)]


## Addition (DECISIONS CU36; UI_DESIGN 28.1): a brand's extra hit: "Your Fire Brand burns the Goblin for 3." / "The
## Orc's Venom Brand poisons you for 2." ([param host] is the brand's bearer, [param brand] its condition).
static func brand_line(host: Entity, brand: ConditionDef, victim: Entity, element: ElementDef, amount: float,
		run: RunSession) -> String:
	return passive_brand_line(host, def_name(brand), victim, element, amount, run)


## Addition (DECISIONS CU36; UI_DESIGN 28.1): a brand's extra hit named by [param label] (a weapon brand's weapon):
## "Your Flaming Long Sword burns the Goblin for 3.".
static func passive_brand_line(host: Entity, label: String, victim: Entity, element: ElementDef, amount: float,
		run: RunSession) -> String:
	return "%s %s %ss %s for %s." % [possessive(host, run, true), label, brand_verb(element), the_name(victim, run),
		number_text(amount)]


## Addition (UI_DESIGN 28.4): the verb of a brand's element ("burn", "freeze", "poison", "drain", "shock", "smite",
## else "cut").
static func brand_verb(element: ElementDef) -> String:
	match String(element.id) if element != null else "":
		"element.fire":
			return "burn"
		"element.cold":
			return "freeze"
		"element.poison":
			return "poison"
		"element.shadow":
			return "drain"
		"element.lightning":
			return "shock"
		"element.holy":
			return "smite"
	return "cut"


## Addition (UI_DESIGN 28.4): what a brand that adds [param condition] does to a victim ("poison", "weaken", "burn",
## else "afflict").
static func condition_verb(condition: ConditionDef) -> String:
	match String(condition.id) if condition != null else "":
		"cond.poisoned":
			return "poison"
		"cond.weakened":
			return "weaken"
		"cond.burn":
			return "burn"
	return "afflict"


## Addition (DECISIONS SM7): Vampiric healing its wearer: "Your Vampiric Long Sword heals you 1." / "Brannoc's
## Vampiric Long Sword heals Brannoc 1." ([param item_name] empty: the passive's own name). Addition (DECISIONS CH9):
## a monster's own power reads "The Ogre Champion's Vampiric heals it 5.".
static func vampiric_line(host: Entity, item_name: String, amount: float, run: RunSession) -> String:
	var whom := "you" if is_player(host, run) else the_name(host, run)
	if not is_player(host, run) and host != null and host.faction == Enums.Faction.MONSTER:
		whom = "it"
	return "%s %s heals %s %s." % [possessive(host, run, true), item_name, whom, number_text(amount)]


## A level-up (UI_DESIGN 4.22): "You reach level 4. (+1 attribute point)".
static func level_line(new_level: int, points: int) -> String:
	var line := "You reach level %d." % new_level
	if points > 0:
		line += " (+%d attribute %s)" % [points, "point" if points == 1 else "points"]
	return line


# What a damage-over-time tick is called in a cause of death: its element in lower case ("poison", "fire"), else its
# condition's display name, else "" (nothing known).
static func _dot_noun(req: DamageRequest) -> String:
	if req.element != null:
		return def_name(req.element).to_lower()
	if req.source_condition != null:
		return def_name(req.source_condition)
	return ""


# "5 Fire" / "5" (no element).
static func _amount_of(amount: float, element: ElementDef) -> String:
	if element == null:
		return number_text(amount)
	return "%s %s" % [number_text(amount), def_name(element)]
