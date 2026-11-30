class_name EquipAction
extends Action
## Equips a bag item (ARCHITECTURE §7.2; DECISIONS G20, G23): Equipment.can_equip decides, a slot of -1 picks the
## first free legal slot (else the first legal one), and displaced items go back to the bag; the action is refused
## when they would not fit (G21). It costs a turn, unlike Unity's free drag-equip (items spec Q9).
##
## One copy leaves the stack that was chosen (G25, README G3). When that empties its bag slot, the first displaced
## item takes the freed slot, so a swap keeps the bag in place instead of reshuffling it (items spec Q23, README G11);
## other displaced items are added like Inventory.add. The room check simulates exactly that on a copy of the bag.
##
## [method move_equipped] builds the other equip of the paperdoll: an item already worn moves to another legal slot
## of its category, swapping with the occupant (UI_DESIGN 4.23 "Move to the other hand / ring", 6.6; one turn), with
## Equipment.can_move deciding.

## Proposed: uid of the bag stack to equip (ItemStack.uid); unused by a [method move_equipped] action.
var stack_uid: int = 0
## Proposed: target [enum Enums.EquipSlot] value, or -1 for the first legal slot.
var slot: int = -1
## Addition: the equipment slot whose worn item moves to [member slot] ([method move_equipped]); -1 = equip the bag
## stack [member stack_uid].
var from_slot: int = -1
## Proposed addition (DECISIONS GU26; ARCHITECTURE §20.6): the entity id of the guild member who wears the item (0 = the
## actor itself). The actor is the hero, whose bag is the source and takes the displaced items; the member must be a
## living party member next to the hero.
var wearer_id: int = 0


## Creates an equip of the bag stack whose uid is [param p_stack_uid] into [param p_slot] (-1 = any legal slot), worn
## by the member [param p_wearer_id] (0 = the actor).
func _init(p_stack_uid: int, p_slot: int = -1, p_wearer_id: int = 0) -> void:
	stack_uid = p_stack_uid
	slot = p_slot
	wearer_id = p_wearer_id


## Addition: an equip that moves the item worn in [param p_from_slot] (a hand blocked by a two-hander stands for it)
## to the slot [param p_to_slot] of the same category, swapping with its occupant (Equipment.can_move, move).
static func move_equipped(p_from_slot: int, p_to_slot: int) -> EquipAction:
	var action := EquipAction.new(0, p_to_slot)
	action.from_slot = p_from_slot
	return action


## "" when Equipment.can_equip accepts the item in the slot and every displaced item fits in the bag (for a move:
## Equipment.can_move), else a reason; "You can't act now." for an actor that is no longer alive.
func validate(run: RunSession, actor: Entity) -> String:
	if from_slot >= 0:
		if actor == null or actor.equipment == null:
			return "You can't wear equipment."
		if not actor.is_alive():
			return ItemUse.CANT_ACT_REASON
		return actor.equipment.can_move(from_slot, slot)
	if actor == null or actor.inventory == null:
		return ItemUse.GONE_REASON
	if not actor.is_alive():
		return ItemUse.CANT_ACT_REASON
	var index := actor.inventory.find_uid(stack_uid)
	if index < 0:
		return ItemUse.GONE_REASON
	if wearer_id != 0:
		var wearer := member_beside(run, actor, wearer_id)
		if wearer == null:
			return away_reason(run, wearer_id)
		return check_on(wearer, actor.inventory, actor.inventory.stack_at(index), slot)
	return check(actor, actor.inventory.stack_at(index), slot)


## Moves one item from the stack into the slot and the displaced items into the bag (for a move: the worn item into
## its new slot, the occupant into the vacated one).
func execute(run: RunSession, actor: Entity) -> void:
	if from_slot >= 0:
		perform_move(run, actor, from_slot, slot)
		return
	if wearer_id != 0:
		var bag_index := actor.inventory.find_uid(stack_uid)
		perform_on(run, member_beside(run, actor, wearer_id), actor.inventory, bag_index, slot)
		return
	perform(run, actor, actor.inventory.find_uid(stack_uid), slot)


## Proposed addition (DECISIONS GU26): the living party member [param member_id] when it stands next to [param hero]
## (Chebyshev 1), else null.
static func member_beside(run: RunSession, hero: Entity, member_id: int) -> Entity:
	if run == null or run.party == null or run.registry == null or hero == null:
		return null
	var member := run.registry.get_entity(member_id)
	if member == null or not member.is_alive() or not run.party.is_member(member) or member.equipment == null:
		return null
	return member if Dir8.chebyshev(member.cell, hero.cell) <= 1 else null


## Proposed addition: why the member [param member_id] cannot be equipped now: "Brannoc must stand next to you."
## (UI_DESIGN 13.13), or "Only a member of your party can wear that." for anybody else.
static func away_reason(run: RunSession, member_id: int) -> String:
	var member := run.registry.get_entity(member_id) if run != null and run.registry != null else null
	if member == null or not member.is_alive() or run.party == null or not run.party.is_member(member):
		return "Only a member of your party can wear that."
	return "%s must stand next to you." % member.member_name


## Proposed addition: [method check] for [param wearer] equipping one item of [param stack] taken from [param bag] (the
## hero's bag, for a member; the displaced items go back to it).
static func check_on(wearer: Entity, bag: Inventory, stack: ItemStack, equip_slot: int = -1) -> String:
	if wearer == null or wearer.equipment == null or bag == null:
		return "You can't wear equipment."
	if stack == null or stack.def == null or stack.count <= 0:
		return ItemUse.GONE_REASON
	var reason := wearer.equipment.can_equip(stack.def, equip_slot)
	if not reason.is_empty():
		return reason
	# Milestone 22 step 4 (DECISIONS LV17, LV28; UI_DESIGN 34.7): a member under the item's need refuses it by name.
	var need := Requirements.of_entity(wearer, stack.def)
	if not need.is_empty():
		return member_need(wearer.member_name, need)
	var displaced := wearer.equipment.displaced_items(stack.def, equip_slot)
	if displaced.is_empty():
		return ""
	var copy := bag.clone()
	var index := copy.find_uid(stack.uid)
	if index >= 0:
		copy.remove_from(index, 1)
	var left_out := return_to_bag(copy, displaced, index)
	if left_out != null:
		return "Your bag is full: make room for the %s first." % _name_of(left_out)
	return ""


## Addition (milestone 22 step 4, UI_DESIGN 34.7): a member's refusal of [param need] (Requirements.reason):
## "Brannoc requires Strength 27."; [param need] itself without a name.
static func member_need(member_name: String, need: String) -> String:
	if member_name.is_empty() or need.is_empty():
		return need
	return "%s %s" % [member_name, need.substr(0, 1).to_lower() + need.substr(1)]


## Proposed addition: performs a checked member equip ([method check_on]): one copy leaves [param bag]'s slot
## [param bag_index] for [param wearer]'s [param equip_slot], the displaced items return to [param bag]. Logs
## "Brannoc equips the Long Sword." or "Brannoc swaps the Sword for the Long Sword."
static func perform_on(run: RunSession, wearer: Entity, bag: Inventory, bag_index: int, equip_slot: int) -> void:
	var def := bag.stack_at(bag_index).def
	bag.remove_from(bag_index, 1)
	var displaced := wearer.equipment.equip(def, equip_slot)
	var left_out := return_to_bag(bag, displaced, bag_index)
	if left_out != null:
		push_error("EquipAction.perform_on: no room for %s after a passing check" % _name_of(left_out))
	var line := "%s equips the %s." % [wearer.member_name, _name_of(def)]
	if not displaced.is_empty():
		line = "%s swaps the %s for the %s." % [wearer.member_name, _name_of(displaced[0]), _name_of(def)]
	record_log(run, line)


## Addition: the reason equipping one item of [param stack] (a stack of [param actor]'s bag, or any stack: a copy is
## then not taken from the bag) into [param equip_slot] (-1 = the default slot) would be refused, or "": the actor
## must wear equipment, Equipment.can_equip must accept it, and every displaced item must fit in the bag once the
## copy has left it ("Your bag is full: make room for the Sword first."). Pure: it simulates on a copy of the bag.
static func check(actor: Entity, stack: ItemStack, equip_slot: int = -1) -> String:
	if actor == null or actor.equipment == null or actor.inventory == null:
		return "You can't wear equipment."
	if stack == null or stack.def == null or stack.count <= 0:
		return ItemUse.GONE_REASON
	var reason := actor.equipment.can_equip(stack.def, equip_slot)
	if not reason.is_empty():
		return reason
	# Milestone 22 step 4 (DECISIONS LV17): the wearer's level and base attributes must meet the item's need.
	var need := Requirements.of_entity(actor, stack.def)
	if not need.is_empty():
		return need
	var displaced := actor.equipment.displaced_items(stack.def, equip_slot)
	if displaced.is_empty():
		return ""
	var bag := actor.inventory.clone()
	var index := bag.find_uid(stack.uid)
	if index >= 0:
		bag.remove_from(index, 1)
	var left_out := return_to_bag(bag, displaced, index)
	if left_out != null:
		return "Your bag is full: make room for the %s first." % _name_of(left_out)
	return ""


## Addition: performs a checked equip: one copy leaves [param actor]'s bag slot [param bag_index], goes into
## [param equip_slot] (-1 = the default slot), and the displaced items return to the bag (the first into the freed
## slot). Records the log line "You equip the Long Sword." or "You take off the Sword and equip the Long Sword."
## Shared with UseItemAction; only call it after [method check] returned "".
static func perform(run: RunSession, actor: Entity, bag_index: int, equip_slot: int) -> void:
	var bag := actor.inventory
	var stack := bag.stack_at(bag_index)
	var def := stack.def
	bag.remove_from(bag_index, 1)
	var displaced := actor.equipment.equip(def, equip_slot)
	var left_out := return_to_bag(bag, displaced, bag_index)
	if left_out != null:
		push_error("EquipAction.perform: no room for %s after a passing check" % _name_of(left_out))
	var line := "You equip the %s." % _name_of(def)
	if not displaced.is_empty():
		var names := PackedStringArray()
		for old: ItemDef in displaced:
			names.append("the " + _name_of(old))
		line = "You take off %s and equip the %s." % [" and ".join(names), _name_of(def)]
	record_log(run, line)


## Addition: performs a checked move (Equipment.can_move returned ""): the item worn in [param move_from] goes to
## [param move_to], swapping with the occupant. Records "You move the Fire Staff to your right hand." or "You swap
## the Ring of Strength and the Ring of Protection." (UI_DESIGN 8.5 rule 1).
static func perform_move(run: RunSession, actor: Entity, move_from: int, move_to: int) -> void:
	var equipment := actor.equipment
	var mover := equipment.item_in(equipment.holder_slot(move_from))
	var occupant := equipment.item_in(equipment.target_slot(mover, move_to))
	var landed := equipment.move(move_from, move_to)
	if landed < 0:
		return
	if occupant != null:
		record_log(run, "You swap the %s and the %s." % [_name_of(mover), _name_of(occupant)])
	else:
		record_log(run, "You move the %s to your %s." % [_name_of(mover), Enums.slot_name(landed).to_lower()])


## Addition: returns one copy of each of [param defs] to [param bag], the first into [param freed_slot] when that slot
## is empty (the slot the equipped copy left; -1 = none), the others like Inventory.add. Returns the first item that
## found no room (it was not added), or null when everything fits.
static func return_to_bag(bag: Inventory, defs: Array[ItemDef], freed_slot: int) -> ItemDef:
	for i in defs.size():
		var def := defs[i]
		if i == 0 and freed_slot >= 0 and bag.stack_at(freed_slot) == null:
			bag.place(ItemStack.new(def, 1), freed_slot)
			continue
		if bag.add(def, 1) > 0:
			return def
	return null


## Addition: records the message-log line [param line] (UI_DESIGN 8.5) through [param run]'s recorder at this moment
## of the simulation (no-op without a recorder). The items actions share it.
static func record_log(run: RunSession, line: String, tone: StringName = VisualEvent.TONE_INFO) -> void:
	if run != null and run.recorder != null:
		run.recorder.emit(VisualEvent.log_line(line, tone))


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
