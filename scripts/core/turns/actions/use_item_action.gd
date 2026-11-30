class_name UseItemAction
extends Action
## Uses a bag item by its stack uid (ARCHITECTURE §7.2, §7.7): ItemUse.classify picks equip > learn > respec > cast >
## eat; learning a known skill and a respec with nothing to refund are refused (DECISIONS G4); an item cast pays only
## the item's ManaCostFacet, never the skill's mana or cooldown (G11); consumption comes from the used stack (G25).
## Fixes Unity's double mana cost and wasted books and potions (items spec Q1, Q4, Q5, Q12).
##
## Per kind: EQUIP runs EquipAction's checked equip into the default slot; LEARN consumes the book and learns its
## skill; RESPEC refunds the attribute points through SkillPoints (which notifies profile_changed) and consumes the
## potion; CAST_SELF, EAT and CAST_AIMED pay the item's mana cost, consume one copy when the item is used up, then
## cast the use skill through CastExecutor with from_item = true, along [member plan] for an aimed item (refused
## without one: "Needs a target.", G18) or at the actor's own cell for a self cast. Each use logs its line ("You
## drink the Health Potion.", "You read the Scroll of Fireball.", "You eat the Stale Bread.", "You use the Wand of
## Fireball.", "You learn Heal.") before the cast records its own visuals. HP, MANA and CONDITIONS events come from
## the components' signals (M10), never from here.

## Proposed: uid of the bag stack to use (ItemStack.uid).
var stack_uid: int = 0
## Proposed: the targeting plan of an aimed item cast; null for every other use.
var plan: CastPlan


## Creates a use of the bag stack whose uid is [param p_stack_uid], aimed along [param p_plan] when it casts.
func _init(p_stack_uid: int, p_plan: CastPlan = null) -> void:
	stack_uid = p_stack_uid
	plan = p_plan


## "" when the classified use is possible now (ItemUse.classify, then the cast's CastValidator and the item's own
## mana cost), else a reason; "You can't act now." for an actor that is no longer alive.
func validate(run: RunSession, actor: Entity) -> String:
	if actor == null or actor.inventory == null:
		return ItemUse.GONE_REASON
	if not actor.is_alive():
		return ItemUse.CANT_ACT_REASON
	var bag_index := actor.inventory.find_uid(stack_uid)
	if bag_index < 0:
		return ItemUse.GONE_REASON
	var stack := actor.inventory.stack_at(bag_index)
	var info := ItemUse.classify(run, actor, stack)
	var reason: String = info["reason"]
	if not reason.is_empty():
		return reason
	var kind: int = info["kind"]
	if not ItemUse.is_cast_kind(kind):
		return ""
	var skill: SkillDef = info["skill"]
	var cast_plan := _cast_plan(actor, skill, kind)
	if cast_plan == null:
		return "Needs a target."
	if cast_plan.skill != skill:
		return "The %s can't cast that." % _name_of(stack.def)
	return CastValidator.validate(run, actor, cast_plan, true)


# DECISIONS UL20: opens one box of the bag's slot [param bag_index]: the box leaves the bag, its items are rolled on
# the run's box stream (BoxFacet.roll) and taken into the bag (a PICKUP each, counted as found by the tracker), the log says what it held; what would not fit (never, the room was checked) falls at the opener's feet.
static func _open_box(run: RunSession, actor: Entity, bag_index: int, def: ItemDef) -> void:
	actor.inventory.remove_from(bag_index, 1)
	# BE phase B7a (B2's request; GDD §9.11): a box of gold (the Coin Sack) adds its gold as found gold (Gold Find and
	# the Hunter's Gamble apply: RunSession.add_found_gold) and rolls nothing, so it draws on no stream.
	var gold := BoxFacet.gold_of(def)
	if gold > 0:
		var added := run.add_found_gold(gold)
		if run.game != null and run.game.gold_item != null and added > 0:
			run.recorder.emit(ItemPiles.pickup_event(run, actor, actor.id, actor.cell, run.game.gold_item, added))
		EquipAction.record_log(run, "You open the %s: +%d gold." % [_name_of(def), added], ItemUse.TONE_PROGRESS)
		return
	var loot := BoxFacet.roll(run, def, run.box_rng)
	var contents := ItemPiles.stack_entries(loot)
	var what := ItemPiles.list_text(contents) if not contents.is_empty() else "it is empty"
	EquipAction.record_log(run, "You open the %s: %s." % [_name_of(def), what], ItemUse.TONE_PROGRESS)
	var result := ItemPiles.take_into_bag(run, actor, loot, actor.id, actor.cell)
	var left: Array[ItemStack] = []
	left.assign(result["left"])
	if not left.is_empty():
		ItemPiles.drop(run, actor.cell, left)


## Performs the classified use: equip (as EquipAction), learn, respec, cast or eat, consuming from this stack.
func execute(run: RunSession, actor: Entity) -> void:
	var bag := actor.inventory
	var bag_index := bag.find_uid(stack_uid)
	var stack := bag.stack_at(bag_index)
	var def := stack.def
	var info := ItemUse.classify(run, actor, stack)
	var kind: int = info["kind"]
	var skill: SkillDef = info["skill"]
	match kind:
		Enums.ItemUseKind.EQUIP:
			EquipAction.perform(run, actor, bag_index, -1)
		Enums.ItemUseKind.LEARN:
			bag.remove_from(bag_index, 1)
			EquipAction.record_log(run, "You read the %s." % _name_of(def))
			actor.skills.learn(skill)
			EquipAction.record_log(run, "You learn %s." % _name_of(skill), ItemUse.TONE_PROGRESS)
		Enums.ItemUseKind.OPEN:
			_open_box(run, actor, bag_index, def)
		Enums.ItemUseKind.RESPEC:
			bag.remove_from(bag_index, 1)
			var refund := run.points.respec()
			var points_text := "%d attribute point%s" % [refund, "" if refund == 1 else "s"]
			EquipAction.record_log(run, "You drink the %s. (+%s)" % [_name_of(def), points_text],
					ItemUse.TONE_PROGRESS)
		Enums.ItemUseKind.CAST_SELF, Enums.ItemUseKind.EAT, Enums.ItemUseKind.CAST_AIMED:
			var cast_plan := _cast_plan(actor, skill, kind)
			if actor == run.player:
				EquipAction.record_log(run, "You %s the %s." % [_log_verb(def), _name_of(def)])
			else:
				# Another actor's item (DD: a guild member's belt, GU25): "The Goblin drinks the Health Potion."
				EquipAction.record_log(run, "%s %ss the %s." % [actor.display_name(), _log_verb(def), _name_of(def)])
			# BE phase B7a (GDD §3 "Run Summary", Combat block): the hero's food and drinks are counted.
			if actor == run.player and run.tracker != null and (kind == Enums.ItemUseKind.EAT
					or _log_verb(def) == "drink"):
				run.tracker.record_use(def, kind == Enums.ItemUseKind.EAT)
			var cost := ItemUse.mana_cost_of(def)
			if cost > 0:
				actor.stats.mana.try_spend(cost)
			if ItemUse.consumes(def):
				bag.remove_from(bag_index, 1)
			CastExecutor.execute(run, actor, cast_plan, true)


# The plan of a cast use: [member plan] for an aimed item (null without one), else [member plan] when given, else a
# one-step plan at the actor's own cell. A given plan without a skill is read as a plan of the use skill (as
# UseSkillAction does), without changing [member plan].
func _cast_plan(actor: Entity, skill: SkillDef, kind: int) -> CastPlan:
	if plan != null and plan.skill == null:
		var filled := CastPlan.new()
		filled.skill = skill
		filled.selections = plan.selections
		return filled
	if kind == Enums.ItemUseKind.CAST_AIMED or plan != null:
		return plan
	return CastPlan.single(skill, actor.cell)


# The verb of the use line: the default action's word in lower case, "use" for a wand ("Apply").
static func _log_verb(def: ItemDef) -> String:
	var word := ItemUse.verb(def)
	return "use" if word == "Apply" or word.is_empty() else word.to_lower()


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
