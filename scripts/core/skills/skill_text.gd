class_name SkillText
extends RefCounted
## The wording the skill system shares: the validator's refusals, the effects' log lines and their tooltip lines, so
## every refusal and every line names players, monsters, skills and numbers the same way (UI_DESIGN 5.5, 6.12, 8.5).
## Core code cannot reach the UI's formatter, so the number rule of the floating numbers (rounded half up, "<1" for a
## positive amount below 0.5) is repeated here for the log lines. Never instantiated.

## Refusal of a step that needs a target entity and has none (UI_DESIGN 6.12).
const NEEDS_TARGET := "Needs a target."
## Refusal of a support step (no predicate, a non-offensive skill) that needs an ally and has none.
const NEEDS_ALLY := "Needs an ally."
## Refusal of an aim whose line of sight is blocked (DECISIONS G14).
const NO_LINE_OF_SIGHT := "No line of sight."
## Refusal of a pure heal when nobody would gain HP (DECISIONS G12).
const FULL_HEALTH := "Already at full health."
## Refusal of a plan without a skill (a programmer error; never shown in normal play).
const NOTHING_TO_CAST := "Nothing to cast."
## Proposed addition: refusal of an aim off the floor.
const CANT_AIM := "You can't aim there."
## Proposed addition: refusal of an aim on a wall: no aimed step targets one, so a blast can never be centred on a wall
## to reach the unseen cells behind it (UI_DESIGN 7.3: walls are never part of the targetable range).
const AIM_AT_WALL := "You can't aim at a wall."


## The name of [param skill] in texts: its display name, else its id.
static func skill_name(skill: SkillDef) -> String:
	if skill == null:
		return "That skill"
	if not skill.display_name.is_empty():
		return skill.display_name
	return String(skill.id)


## True when [param e] is the player of [param run] (the player entity when the run has one, else the PLAYER faction).
static func is_player(run: RunSession, e: Entity) -> bool:
	if e == null:
		return false
	if run != null and run.player != null:
		return e == run.player
	return e.faction == Enums.Faction.PLAYER


## The sentence subject for [param e] in the message log: "You" for the player, else "The " + its display name
## (UI_DESIGN 8.5 rules 1 and 2). BE phase E2: a name of its own (Entity.has_own_name, as CombatText.the_name) takes no
## article ("Morvath heals 14.", not "The Morvath heals 14.").
static func subject(run: RunSession, e: Entity) -> String:
	if is_player(run, e):
		return "You"
	if e != null and e.has_own_name():
		return e.display_name()
	return "The " + (e.display_name() if e != null else "creature")


## The object form of [param e]: "you" for the player, else "the " + its display name (no article for a name of its
## own, BE phase E2).
static func object_name(run: RunSession, e: Entity) -> String:
	if is_player(run, e):
		return "you"
	if e != null and e.has_own_name():
		return e.display_name()
	return "the " + (e.display_name() if e != null else "creature")


## [param x] as the floating numbers show it (UI_DESIGN 5.5): rounded half up to an integer, "<1" for a positive amount
## below 0.5.
static func amount(x: float) -> String:
	if x > 0.0 and x < 0.5:
		return "<1"
	return str(floori(x + 0.5))


## "1 turn" / "2 turns" (UI_DESIGN 5.5).
static func turns(n: int) -> String:
	return "%d turn%s" % [n, "" if n == 1 else "s"]


## [param noun] with its indefinite article, "a Crawling Corpse" / "an Imp" (tooltip lines only: log lines avoid
## article rules, UI_DESIGN 8.5 rule 4).
static func with_article(noun: String) -> String:
	if noun.is_empty():
		return noun
	var first := noun.substr(0, 1).to_lower()
	return ("an " if "aeiou".contains(first) else "a ") + noun


## The display name of [param element] for texts ("Fire"), or "" for none.
static func element_name(element: ElementDef) -> String:
	if element == null:
		return ""
	return element.display_name if not element.display_name.is_empty() else String(element.id)
