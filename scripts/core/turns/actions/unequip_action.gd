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


## Creates an unequip of [param p_slot] into the bag slot [param p_to_slot] (-1 = the first room). (BE phase A3 removed
## DD's unequip of a guild member next to the hero, GU26.)
func _init(p_slot: int, p_to_slot: int = -1) -> void:
	slot = p_slot
	to_slot = p_to_slot


## "" when the slot holds an item and the bag has room for it, else a reason ("Nothing is equipped there.", "Your bag
## is full: make room before taking it off.", UI_DESIGN 4.9, 6.12; "You can't act now." for an actor that is no
## longer alive).
func validate(_run: RunSession, actor: Entity) -> String:
	if actor == null or actor.inventory == null:
		return "You can't wear equipment."
	if not actor.is_alive():
		return ItemUse.CANT_ACT_REASON
	if actor.equipment == null:
		return "You can't wear equipment."
	var def := actor.equipment.item_in(actor.equipment.holder_slot(slot))
	if def == null:
		return "Nothing is equipped there."
	if actor.inventory.room_for(def) < 1:
		return "Your bag is full: make room before taking it off."
	return ""


## Moves the slot's item into the bag: into [member to_slot] when that slot is empty, else its first stack with room,
## else the first empty slot; its granted skills, stats and passives are revoked. Logs "You take off the Sword."
func execute(run: RunSession, actor: Entity) -> void:
	var bag := actor.inventory
	var def := actor.equipment.unequip(actor.equipment.holder_slot(slot))
	var placed := to_slot >= 0 and bag.stack_at(to_slot) == null and bag.place(ItemStack.new(def, 1), to_slot)
	if not placed and bag.add(def, 1) > 0:
		push_error("UnequipAction: no room for %s after a passing validate" % def.id)
	var item_name := def.display_name if not def.display_name.is_empty() else String(def.id)
	EquipAction.record_log(run, "You take off the %s." % item_name)
