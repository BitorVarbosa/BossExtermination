class_name UnequipAction
extends Action
## Unequips one slot into the bag (ARCHITECTURE §7.2): refused when the bag is full, so equipment is never destroyed
## or dropped (DECISIONS G21). It costs a turn (G20); Unity's click-unequip was free and could lose items (items spec
## Q9, Q24). A hand blocked by a two-handed item stands for that item: unequipping it takes the two-hander off. A
## paperdoll slot dragged onto an empty bag slot unequips into that slot (UI_DESIGN 6.6, [member to_slot]).

## Proposed: the [enum Enums.EquipSlot] value to empty.
var slot: int = 0
## Addition: the bag slot the item goes to when it is empty (a drag onto a bag slot, UI_DESIGN 6.6); -1, an occupied
## or an invalid slot: the item's first stack with room, else the first empty slot (as Inventory.add).
var to_slot: int = -1
## Proposed addition (DECISIONS GU26): the entity id of the guild member whose slot is emptied (0 = the actor); the item
## goes to the actor's (the hero's) bag, and the member must stand next to the hero.
var wearer_id: int = 0


## Creates an unequip of [param p_slot] into the bag slot [param p_to_slot] (-1 = the first room), from the member
## [param p_wearer_id] (0 = the actor).
func _init(p_slot: int, p_to_slot: int = -1, p_wearer_id: int = 0) -> void:
	slot = p_slot
	to_slot = p_to_slot
	wearer_id = p_wearer_id


## "" when the slot holds an item and the bag has room for it, else a reason ("Nothing is equipped there.", "Your bag
## is full: make room before taking it off.", UI_DESIGN 4.9, 6.12; "You can't act now." for an actor that is no
## longer alive).
func validate(run: RunSession, actor: Entity) -> String:
	if actor == null or actor.inventory == null:
		return "You can't wear equipment."
	if not actor.is_alive():
		return ItemUse.CANT_ACT_REASON
	var wearer := actor
	if wearer_id != 0:
		wearer = EquipAction.member_beside(run, actor, wearer_id)
		if wearer == null:
			return EquipAction.away_reason(run, wearer_id)
	if wearer.equipment == null:
		return "You can't wear equipment."
	var def := wearer.equipment.item_in(wearer.equipment.holder_slot(slot))
	if def == null:
		return "Nothing is equipped there."
	if actor.inventory.room_for(def) < 1:
		return "Your bag is full: make room before taking it off."
	return ""


## Moves the slot's item into the bag: into [member to_slot] when that slot is empty, else its first stack with room,
## else the first empty slot; its granted skills, stats and passives are revoked. Logs "You take off the Sword."
func execute(run: RunSession, actor: Entity) -> void:
	var bag := actor.inventory
	var wearer := actor if wearer_id == 0 else EquipAction.member_beside(run, actor, wearer_id)
	var def := wearer.equipment.unequip(wearer.equipment.holder_slot(slot))
	var placed := to_slot >= 0 and bag.stack_at(to_slot) == null and bag.place(ItemStack.new(def, 1), to_slot)
	if not placed and bag.add(def, 1) > 0:
		push_error("UnequipAction: no room for %s after a passing validate" % def.id)
	var item_name := def.display_name if not def.display_name.is_empty() else String(def.id)
	if wearer != actor:
		EquipAction.record_log(run, "You take the %s from %s." % [item_name, wearer.member_name])
		return
	EquipAction.record_log(run, "You take off the %s." % item_name)
