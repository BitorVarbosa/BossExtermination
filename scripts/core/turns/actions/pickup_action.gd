class_name PickupAction
extends Action
## Picks up the item pile under the actor (ARCHITECTURE §7.2): it takes what fits and leaves the rest on the floor
## with "Your bag is full" (DECISIONS G21, G22). Stepping onto a pile already picks it up (MoveAction); this action
## covers what a full bag left behind. Unity discarded the overflow and despawned the pile anyway (entities spec Q1).

## The refusal when no pile lies under the actor (UI_DESIGN 6.12).
const NOTHING_REASON := "There is nothing to pick up here."
## The refusal when nothing of the pile fits in the bag (UI_DESIGN 6.12).
const FULL_REASON := "Your bag is full."
## The refusal for an actor without a bag.
const NO_BAG_REASON := "You can't carry items."


## Creates a pickup.
func _init() -> void:
	pass


## "" when a pile lies under [param actor] and at least one of its items fits in the bag, else a reason. Pure.
func validate(run: RunSession, actor: Entity) -> String:
	if actor == null or not actor.is_alive() or actor.inventory == null:
		return NO_BAG_REASON
	var pile_entity := _pile_under(run, actor)
	if pile_entity == null:
		return NOTHING_REASON
	if not ItemPiles.fits_any(actor.inventory, pile_entity.pile):
		return FULL_REASON
	return ""


## Moves what fits from the pile to the bag (ItemPiles.pick_up: PICKUP visuals and log lines); an emptied pile is
## despawned.
func execute(run: RunSession, actor: Entity) -> void:
	ItemPiles.pick_up(run, actor, _pile_under(run, actor))


# The living pile on the actor's cell, or null.
static func _pile_under(run: RunSession, actor: Entity) -> Entity:
	if run == null or run.current_floor == null:
		return null
	return run.current_floor.occupancy.pile_at(actor.cell)
