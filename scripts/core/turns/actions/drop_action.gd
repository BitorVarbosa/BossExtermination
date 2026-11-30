class_name DropAction
extends Action
## Drops part or all of one bag stack (ARCHITECTURE §7.2): [member count] in 1..stack size lands on the actor's cell
## pile, or on the nearest free non-feature cell when the actor stands on the stairs or the exit door, so a pile never
## hides under a feature (DECISIONS G22; ItemPiles.landing_cell). Transactional: exactly what left the bag lands on
## the floor (G21; Unity dropped even when the stack was not in the bag, turns_run spec §2.12). Re-picking what the
## player dropped is not counted as found.

## The refusal when the stack is not in the actor's bag.
const MISSING_REASON := "That item is not in your bag."
## The refusal of a count below 1 (DECISIONS G4).
const NONE_REASON := "Choose how many to drop."
## The refusal for an actor without a bag.
const NO_BAG_REASON := "You have nothing to drop."

## Proposed: uid of the bag stack to drop from (ItemStack.uid).
var stack_uid: int = 0
## Proposed: how many items to drop.
var count: int = 0


## Creates a drop of [param p_count] items from the bag stack whose uid is [param p_stack_uid].
func _init(p_stack_uid: int, p_count: int) -> void:
	stack_uid = p_stack_uid
	count = p_count


## "" when the stack is in [param actor]'s bag and [member count] is in 1..its size, else a reason. Pure.
func validate(_run: RunSession, actor: Entity) -> String:
	if actor == null or not actor.is_alive() or actor.inventory == null:
		return NO_BAG_REASON
	var stack := _stack(actor)
	if stack == null or stack.def == null:
		return MISSING_REASON
	if count < 1:
		return NONE_REASON
	if count > stack.count:
		return "You only have %d." % stack.count
	return ""


## Removes the items from the bag (Inventory.remove_from) and drops exactly those (ItemPiles.drop: SPAWN of the
## pile, DESPAWN of the one it replaces), then logs "You drop: {items}." for the player.
func execute(run: RunSession, actor: Entity) -> void:
	var removed := actor.inventory.remove_from(actor.inventory.find_uid(stack_uid), count)
	if removed == null or removed.def == null or removed.count <= 0:
		return
	var dropped_text := ItemPiles.entry_text(removed.def, removed.count)
	var dropped: Array[ItemStack] = [removed]
	ItemPiles.drop(run, actor.cell, dropped, actor == run.player)
	if actor == run.player:
		run.recorder.emit(VisualEvent.log_line("You drop: %s." % dropped_text, VisualEvent.TONE_LOOT))


# The bag stack with uid [member stack_uid], or null.
func _stack(actor: Entity) -> ItemStack:
	return actor.inventory.stack_at(actor.inventory.find_uid(stack_uid))
