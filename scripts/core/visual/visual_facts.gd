class_name VisualFacts
extends RefCounted
## The facts a recorded beat carries for the replay's sounds (DECISIONS JU5; ARCHITECTURE §39.3): an attacker's weapon
## class, a victim's body family and a skill's element. The view cannot always read them back when it replays (a
## victim is gone, a skill came from an item), so the core sets them on the VisualEvent as it records, from content
## that already exists: the skill's id and effects, the creature's kind and family. Pure reads: nothing here touches
## a run's state or its random streams, so the simulation and its pins never move. Never instantiated.

## A sword, axe or spear: a cutting swing.
const WEAPON_BLADE := &"blade"
## A mace, hammer, slam or stomp: a heavy swing.
const WEAPON_BLUNT := &"blunt"
## A dagger, fist, whip, claw, bite, sting or touch: a quick swing (the default of a melee skill).
const WEAPON_LIGHT := &"light"
## A bow or a crossbow (an arrow-tagged missile that is not thrown).
const WEAPON_BOW := &"bow"
## A thrown supply (a stone, a dart, a tomahawk, a net).
const WEAPON_THROW := &"throw"

## Beasts, vermin, dragons, demons and the like.
const BODY_FLESH := &"flesh"
## A creature that walks upright (goblins, orcs, humans, elves, giants...), the hero and the guild members.
const BODY_HUMANOID := &"humanoid"
## Constructs: golems, statues, animated armour.
const BODY_ARMOUR := &"armour"
## The undead.
const BODY_BONE := &"bone"
## Jellies, oozes and fungi.
const BODY_SOFT := &"soft"
## Spiders and ants.
const BODY_INSECT := &"insect"
## A champion (DECISIONS CH) or a boss (LV15): it dies big, whatever its family.
const BODY_BIG := &"big"

## The skill ids' last words that are light whatever else they contain (the unarmed basic attack is "fists").
const LIGHT_WORDS: Array[String] = ["fists", "daggerbasic", "whipbasic", "backstab"]
## The skill-id words of a heavy melee swing; checked before [constant BLADE_WORDS].
const BLUNT_WORDS: Array[String] = ["mace", "smash", "slam", "crush", "maul", "pummel", "stomp", "trample", "titan",
		"fist", "blow", "judgement", "horn", "gore", "shieldbash", "bash", "hammer", "club"]
## The skill-id words of a cutting swing.
const BLADE_WORDS: Array[String] = ["sword", "axe", "spear", "slash", "cleave", "reap", "impale", "thrust", "blade",
		"strike", "halberd", "scythe"]
## The skill-id prefix of a thrown supply's skill ([code]skill.throw_rock[/code]).
const THROW_PREFIX := "skill.throw_"
## The missile tag of arrows, bolts and shots (ProjectileTravelEffect.projectile_tag).
const ARROW_TAG := &"arrow"

## The body of each enemy family (tools/content/tables/families.tsv); a family not listed is flesh.
const FAMILY_BODIES := {
	&"undead": BODY_BONE,
	&"constructs": BODY_ARMOUR,
	&"fungi": BODY_SOFT,
	&"spiders": BODY_INSECT,
	&"formicids": BODY_INSECT,
	&"goblinoids": BODY_HUMANOID,
	&"orcs": BODY_HUMANOID,
	&"humans": BODY_HUMANOID,
	&"elves": BODY_HUMANOID,
	&"giants": BODY_HUMANOID,
	&"trolls": BODY_HUMANOID,
	&"nagas": BODY_HUMANOID,
	&"merfolk": BODY_HUMANOID,
	&"salamanders": BODY_HUMANOID,
	&"tengu": BODY_HUMANOID,
	&"centaurs": BODY_HUMANOID,
	&"minotaurs": BODY_HUMANOID,
	&"spriggans": BODY_HUMANOID,
	&"demonspawn": BODY_HUMANOID,
	&"holy": BODY_HUMANOID,
	&"fey": BODY_HUMANOID,
}


## The weapon class of a LUNGE or PROJECTILE recorded for [param skill] (DECISIONS JU5): a missile tagged
## [constant ARROW_TAG] is [constant WEAPON_THROW] for a thrown supply's skill, else [constant WEAPON_BOW]; any other
## missile (a spell's bolt) has none; a melee skill is blunt or blade by the words of its id, else light.
static func weapon_class_of(skill: SkillDef, projectile_tag: StringName = &"", missile: bool = false) -> StringName:
	var id := String(skill.id) if skill != null else ""
	if missile:
		if projectile_tag != ARROW_TAG:
			return &""
		return WEAPON_THROW if id.begins_with(THROW_PREFIX) else WEAPON_BOW
	var word := id.get_slice(".", id.get_slice_count(".") - 1)
	if LIGHT_WORDS.has(word):
		return WEAPON_LIGHT
	for blunt: String in BLUNT_WORDS:
		if word.contains(blunt):
			return WEAPON_BLUNT
	for blade: String in BLADE_WORDS:
		if word.contains(blade):
			return WEAPON_BLADE
	return WEAPON_LIGHT


## The body family of [param e] (DECISIONS JU5): a champion is big; the hero and the guild members are humanoid; an
## enemy's family names its body ([constant FAMILY_BODIES], flesh when not listed); [code]&""[/code] for no entity.
static func body_of(e: Entity) -> StringName:
	if e == null:
		return &""
	# Milestone 22 step 3 (DECISIONS LV15): a boss is big too.
	if e.champion != null or e.boss != null:
		return BODY_BIG
	var family: StringName = e.kind.family if e.kind != null else &""
	if family == &"":
		var tag: StringName = e.kind.kind_tag if e.kind != null else &""
		return BODY_HUMANOID if tag == &"player" or tag == &"member" else BODY_FLESH
	return FAMILY_BODIES.get(family, BODY_FLESH)


## The element of [param skill] (DECISIONS JU5): its first damage's element (a direct hit, a corpse blast, a push's
## impact), else the damage over time of the first condition it applies; [code]&""[/code] for a skill that hurts with
## no element (a heal, a buff, a summon, a blink).
static func element_of(skill: SkillDef) -> StringName:
	if skill == null:
		return &""
	for effect: SkillEffect in skill.effects:
		if effect is DealDamageEffect:
			return element_key((effect as DealDamageEffect).element)
		if effect is ExplodeCorpseEffect:
			return element_key((effect as ExplodeCorpseEffect).element)
		if effect is PushEffect and (effect as PushEffect).element != null:
			return element_key((effect as PushEffect).element)
	for effect: SkillEffect in skill.effects:
		if effect is ApplyConditionEffect:
			var condition := (effect as ApplyConditionEffect).condition
			var ticking := tick_element(condition)
			if ticking != &"":
				return ticking
	return &""


## The element of the damage over time [param condition] deals (its first TickDamageConditionEffect), else
## [code]&""[/code].
static func tick_element(condition: ConditionDef) -> StringName:
	if condition == null:
		return &""
	for effect: ConditionEffect in condition.effects:
		if effect is TickDamageConditionEffect:
			return element_key((effect as TickDamageConditionEffect).element)
	return &""


## The short key of [param element] ([code]&"element.fire"[/code] gives [code]&"fire"[/code]); [code]&""[/code] for
## none.
static func element_key(element: ElementDef) -> StringName:
	if element == null:
		return &""
	var id := String(element.id)
	return StringName(id.get_slice(".", id.get_slice_count(".") - 1))
