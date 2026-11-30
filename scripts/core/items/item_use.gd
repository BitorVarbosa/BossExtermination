class_name ItemUse
extends RefCounted
## Classifies what using a bag item would do, with no side effects (ARCHITECTURE §7.7): the UI's affordances and
## UseItemAction share it, so a click shows exactly what the action will do (items spec §2.21, §3.11). Precedence,
## as in ARCHITECTURE §7.7 and Unity: equippable > teaches (a non-null skill) > respec > usable (a non-null skill: a
## cast, or eating food). Stash transfers are not uses: they are RunSession commands.
##
## The refusals come before any turn is spent (DECISIONS G4) and use the core's wording (UI_DESIGN 6.12): "You
## already know Heal.", "Nothing to refund.", "Already at full health." (a potion or food at full HP, G12), "Not
## enough mana: Wand of Fireball needs 5, you have 3." (the item's own ManaCostFacet, the only cost of an item cast,
## G11), and the equip checks of EquipAction.check. The cast's own targeting rules belong to CastValidator, which
## UseItemAction runs on submit. Milestone 22 step 5 (DECISIONS LV21, LV23): a book or a manual below its skill's
## circle and a wand below its spell's refuse with "Requires Intellect 15." (SkillCircles); a scroll never does.

## The tone of progress lines in the message log (UI_DESIGN 8.5 rule 7): VisualEvent.TONE_PROGRESS (ARCHITECTURE §16),
## kept under this name for the callers of the items module.
const TONE_PROGRESS := VisualEvent.TONE_PROGRESS
## Addition (DECISIONS UL20): a box's refusals: outside a dungeon, and without the free bag slots it needs.
const OPEN_RUN_REASON := "Open it in a dungeon."
const OPEN_ROOM_REASON := "It needs %d free bag slot%s to open."
## The refusal for a stack that no longer exists (UI_DESIGN 7.9).
const GONE_REASON := "That item is gone."
## The refusal of an item action by an actor that is no longer alive (CastValidator's wording).
const CANT_ACT_REASON := "You can't act now."
## Addition (DECISIONS CU59): the type words (ItemDef.type_name) of throwing stacks, whose consumed cast is thrown
## ("Throw", "You throw the Tomahawk.").
const THROWN_TYPES: Array[String] = ["Dart", "Stone", "Tomahawk", "Net"]


## What using [param stack] would do for [param actor]: [code]{"kind": Enums.ItemUseKind, "reason": String,
## "skill": SkillDef}[/code], where reason is "" when the use is possible now and skill is the skill cast or learned
## (null otherwise). Additions: [code]"verb"[/code] (the default action's word, [method verb]) and [code]"slot"[/code]
## (for EQUIP the slot the default equip fills, else -1). Pure: no state change and no RNG draw.
static func classify(run: RunSession, actor: Entity, stack: ItemStack) -> Dictionary:
	var result := {"kind": Enums.ItemUseKind.NONE, "reason": "", "skill": null, "verb": "", "slot": -1}
	if stack == null or stack.def == null or stack.count <= 0:
		result["reason"] = GONE_REASON
		return result
	var def := stack.def
	var kind := kind_of(def)
	result["kind"] = kind
	result["verb"] = verb(def)
	match kind:
		Enums.ItemUseKind.EQUIP:
			result["reason"] = EquipAction.check(actor, stack, -1)
			if actor != null and actor.equipment != null:
				result["slot"] = actor.equipment.target_slot(def, -1)
		Enums.ItemUseKind.LEARN:
			var taught := (def.facet(TeachesSkillFacet) as TeachesSkillFacet).skill
			result["skill"] = taught
			if actor == null or actor.skills == null:
				result["reason"] = "You can't learn skills."
			elif actor.skills.knows(taught):
				result["reason"] = "You already know %s." % _name_of(taught)
			else:
				# Milestone 22 step 5 (DECISIONS LV21, LV23): a book or a manual needs its skill's circle
				# ("Requires Intellect 15."); the hero's class's starting skills never do.
				result["reason"] = SkillCircles.learn_reason(run, actor, taught)
		Enums.ItemUseKind.RESPEC:
			if run == null or run.points == null:
				result["reason"] = "Nothing to refund."
			else:
				result["reason"] = run.points.check_respec()
		Enums.ItemUseKind.OPEN:
			result["reason"] = open_reason(run, actor, stack)
		Enums.ItemUseKind.CAST_SELF, Enums.ItemUseKind.CAST_AIMED, Enums.ItemUseKind.EAT:
			var skill := use_skill_of(def)
			result["skill"] = skill
			result["reason"] = _cast_reason(actor, def, skill)
		_:
			result["reason"] = _unusable_reason(def)
	return result


## Addition: the use kind of [param def] from its facets alone (no actor, no refusal), in the precedence order: EQUIP
## for an equippable; LEARN for a TeachesSkillFacet with a skill; RESPEC; for a UsableFacet with a skill, CAST_AIMED
## when the skill needs an aim, EAT for food (a pure self heal named "Eat" or on a food item, DECISIONS C3), else
## CAST_SELF; NONE otherwise (gold, gems).
static func kind_of(def: ItemDef) -> int:
	if def == null:
		return Enums.ItemUseKind.NONE
	if def.equippable() != null:
		return Enums.ItemUseKind.EQUIP
	var teaches := def.facet(TeachesSkillFacet) as TeachesSkillFacet
	if teaches != null and teaches.skill != null:
		return Enums.ItemUseKind.LEARN
	if def.facet(RespecFacet) != null:
		return Enums.ItemUseKind.RESPEC
	# DECISIONS UL20: a box opens.
	if def.facet(BoxFacet) != null:
		return Enums.ItemUseKind.OPEN
	var skill := use_skill_of(def)
	if skill == null:
		return Enums.ItemUseKind.NONE
	if skill.needs_aim():
		return Enums.ItemUseKind.CAST_AIMED
	if is_food(def):
		return Enums.ItemUseKind.EAT
	return Enums.ItemUseKind.CAST_SELF


## Addition: true for the kinds that cast the item's use skill: CAST_SELF, CAST_AIMED and EAT (food is a self cast
## with its own verb; only CAST_AIMED starts targeting).
static func is_cast_kind(kind: int) -> bool:
	return kind == Enums.ItemUseKind.CAST_SELF or kind == Enums.ItemUseKind.CAST_AIMED \
			or kind == Enums.ItemUseKind.EAT


## Addition: the word of [param def]'s default action (UI_DESIGN 4.9, 5.6.1): "Equip"; "Read" for books and
## consumed casts that are not potions (scrolls); "Drink" for respec potions, consumed pure self heals and any
## consumed cast of type "Potion" (DECISIONS CU59: a Potion of Might); "Throw" for a consumed cast of a thrown type
## ([constant THROWN_TYPES]); "Eat" for food; "Apply" for reusable or mana-costing casts (wands); "" when it has no
## use.
static func verb(def: ItemDef) -> String:
	match kind_of(def):
		Enums.ItemUseKind.EQUIP:
			return "Equip"
		Enums.ItemUseKind.LEARN:
			return "Read"
		Enums.ItemUseKind.RESPEC:
			return "Drink"
		Enums.ItemUseKind.EAT:
			return "Eat"
		Enums.ItemUseKind.OPEN:
			return "Open"
		Enums.ItemUseKind.CAST_SELF, Enums.ItemUseKind.CAST_AIMED:
			var usable := def.facet(UsableFacet) as UsableFacet
			if not usable.consume_on_use or mana_cost_of(def) > 0:
				return "Apply"
			if THROWN_TYPES.has(def.type_name):
				return "Throw"
			return "Drink" if def.type_name == "Potion" or is_pure_self_heal(usable.use_skill) else "Read"
	return ""


## Addition: the skill [param def]'s UsableFacet casts, or null (no facet, or a facet without a skill).
static func use_skill_of(def: ItemDef) -> SkillDef:
	if def == null:
		return null
	var usable := def.facet(UsableFacet) as UsableFacet
	return usable.use_skill if usable != null else null


## Addition: the mana one use of [param def] costs: its ManaCostFacet's cost, 0 without one (DECISIONS G11).
static func mana_cost_of(def: ItemDef) -> int:
	if def == null:
		return 0
	var cost := def.facet(ManaCostFacet) as ManaCostFacet
	return maxi(cost.cost, 0) if cost != null else 0


## Addition (milestone 22 step 5, DECISIONS LV21): true for a wand: a cast use that is never used up (a UsableFacet
## without consume_on_use) of a skill with a circle, so its spell's requirement applies (a curio's own cast has none).
static func is_wand(def: ItemDef) -> bool:
	if not is_cast_kind(kind_of(def)):
		return false
	var usable := def.facet(UsableFacet) as UsableFacet
	return usable != null and not usable.consume_on_use and usable.use_skill != null and usable.use_skill.circle > 0


## Addition (LV21): true for a scroll: a used-up cast use of a skill with a circle, which anyone may read (it casts at
## the reader's Intellect).
static func is_scroll(def: ItemDef) -> bool:
	if not is_cast_kind(kind_of(def)):
		return false
	var usable := def.facet(UsableFacet) as UsableFacet
	return usable != null and usable.consume_on_use and usable.use_skill != null and usable.use_skill.circle > 0


## Addition: true when one copy of [param def] is used up per use (a UsableFacet with consume_on_use, a book, a
## respec potion); false for reusable items (wands) and items without a use.
static func consumes(def: ItemDef) -> bool:
	match kind_of(def):
		Enums.ItemUseKind.LEARN, Enums.ItemUseKind.RESPEC, Enums.ItemUseKind.OPEN:
			return true
		Enums.ItemUseKind.CAST_SELF, Enums.ItemUseKind.CAST_AIMED, Enums.ItemUseKind.EAT:
			return (def.facet(UsableFacet) as UsableFacet).consume_on_use
	return false


## Addition: true when [param skill] does nothing but heal its caster: a SELF skill (no step needs an aim) whose every
## effect is a HealEffect. Each of them heals the caster, whatever its heal_caster flag, as M7's HealEffect rules for a
## SELF step. Such a use is refused at full health (DECISIONS G12).
static func is_pure_self_heal(skill: SkillDef) -> bool:
	if skill == null or skill.needs_aim():
		return false
	var heals := 0
	for effect: SkillEffect in skill.effects:
		if effect == null:
			continue
		if not effect is HealEffect:
			return false
		heals += 1
	return heals > 0


## Addition: the HP [param skill]'s heals restore to its caster in all (before the cap at max HP): every HealEffect of
## a SELF skill, else those with heal_caster (HealEffect.heal_targets' rule). Amended (milestone 22 step 6, DECISIONS
## LV29): with [param target] (the drinker) a heal's share of its Max Health counts too (HealEffect.amount_for); without
## one only the flat amounts count ([method restores_health] tells whether a skill heals at all).
static func heal_amount(skill: SkillDef, target: Entity = null) -> float:
	var total := 0.0
	if skill == null:
		return total
	var on_self := not skill.needs_aim()
	for effect: SkillEffect in skill.effects:
		var heal := effect as HealEffect
		if heal != null and (on_self or heal.heal_caster):
			total += heal.amount_for(target)
	return total


## Addition (step 6, LV29): true when [param skill]'s heals restore its caster any HP (a flat amount or a share).
static func restores_health(skill: SkillDef) -> bool:
	if skill == null:
		return false
	var on_self := not skill.needs_aim()
	for effect: SkillEffect in skill.effects:
		var heal := effect as HealEffect
		if heal != null and (on_self or heal.heal_caster) and heal.restores():
			return true
	return false


## Addition (step 6, LV29): what [param skill]'s self heals restore, short, for captions and lines: "15 HP", "30% HP"
## (a share of Max Health), "15 HP + 30%".
static func heal_text(skill: SkillDef) -> String:
	var flat := heal_amount(skill)
	var share := 0.0
	if skill != null:
		var on_self := not skill.needs_aim()
		for effect: SkillEffect in skill.effects:
			var heal := effect as HealEffect
			if heal != null and (on_self or heal.heal_caster):
				share += heal.percent
	if share > 0.0 and flat > 0.0:
		return "%s HP + %s%%" % [Num.fmt(flat, 1), Num.fmt(share, 1)]
	if share > 0.0:
		return "%s%% HP" % Num.fmt(share, 1)
	return "%s HP" % Num.fmt(flat, 1)


## BE phase B2 (GDD §7.11, §9.10): true when [param skill] feeds the Nourished pool (a NourishEffect): BE's food.
static func nourishes(skill: SkillDef) -> bool:
	if skill == null:
		return false
	for effect: SkillEffect in skill.effects:
		if effect is NourishEffect:
			return true
	return false


## Addition: true for food (DECISIONS C3): a usable item whose skill is a pure self heal named "Eat" (the id
## [code]skill.eat[/code] or the display name), or whose type name (ItemDef.type_name, ARCHITECTURE §16) is "Food".
static func is_food(def: ItemDef) -> bool:
	var skill := use_skill_of(def)
	# BE phase B2 (GDD §9.10): BE's food nourishes (NourishEffect) instead of healing at once.
	if nourishes(skill):
		return true
	if not is_pure_self_heal(skill):
		return false
	if skill.id == &"skill.eat" or skill.display_name == "Eat":
		return true
	return def.type_name.to_lower() == "food"


## Addition: every tooltip line of [param def]'s facets, in facet order ([method ItemFacet.describe]); an item whose
## facets say nothing gets its kind's line: currency "Currency: the Gold Fire Ward spends 1 per fire hit it stops.",
## an item with a value "Valuable." (UI_DESIGN 5.6.1; every item has a value since DECISIONS MK2, so only items whose
## facets say nothing reach it).
static func describe_item(def: ItemDef) -> PackedStringArray:
	var lines := PackedStringArray()
	if def == null:
		return lines
	for facet: ItemFacet in def.facets:
		if facet != null:
			lines.append_array(facet.describe(def))
	if lines.is_empty():
		if def.is_currency:
			lines.append("Currency: the Gold Fire Ward spends 1 per fire hit it stops.")
		elif def.value > 0:
			lines.append("Valuable.")
	return lines


# The refusal of a cast use: full health for a pure self heal (G12), then the item's own mana cost (G11), worded as
# CastValidator words a skill's ("you have 4.5"), except that the mana shown is cut, never rounded, to one decimal, so
# a refusal can never read "needs 5, you have 5".
static func _cast_reason(actor: Entity, def: ItemDef, skill: SkillDef) -> String:
	var stats := actor.stats if actor != null else null
	if (is_pure_self_heal(skill) or nourishes(skill)) and stats != null and stats.hp != null:
		if stats.hp.current >= stats.hp.maximum():
			return "Already at full health."
	# Milestone 22 step 5 (DECISIONS LV21; G11 as amended): a wand needs its spell's circle ("Requires Intellect 15."),
	# a scroll (used up) never: anyone may read one, and it casts at the reader's Intellect.
	if is_wand(def):
		var need := SkillCircles.of_entity(actor, skill)
		if not need.is_empty():
			return need
	var cost := mana_cost_of(def)
	if cost > 0:
		var have := 0.0
		if stats != null and stats.mana != null:
			have = stats.mana.current
		if have < float(cost):
			return "Not enough mana: %s needs %d, you have %s." % [_name_of(def), cost,
					Num.fmt(floorf(have * 10.0) / 10.0)]
	return ""


## Addition (DECISIONS UL20): "" when [param actor] can open the box [param stack] now, else why: only in a dungeon
## (its contents roll on the run's stream), only from a bag, and only with the free slots it needs
## (BoxFacet.room_needed: none for a box of one item, its last slot freed).
static func open_reason(run: RunSession, actor: Entity, stack: ItemStack) -> String:
	if run == null or run.box_rng == null or run.current_floor == null:
		return OPEN_RUN_REASON
	if actor == null or actor.inventory == null:
		return "You have no bag to open it into."
	var facet := stack.def.facet(BoxFacet) as BoxFacet
	var needed := facet.room_needed(stack.count) if facet != null else 0
	if actor.inventory.free_slots() < needed:
		return OPEN_ROOM_REASON % [needed, "" if needed == 1 else "s"]
	return ""


static func _unusable_reason(def: ItemDef) -> String:
	if def.is_currency:
		return "%s can't be used: it feeds the Gold Fire Ward." % _name_of(def)
	return "The %s can't be used." % _name_of(def)


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
