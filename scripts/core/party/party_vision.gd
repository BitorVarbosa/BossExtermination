class_name PartyVision
extends RefCounted
## The party's shared field of view (DECISIONS GU24; ARCHITECTURE §20.6): the union of Fov.compute from the hero's
## cell and from every living member's, each with the rules' radius (a Keen-eyed member adds its trait's bonus from
## phase 3). A solo run computes exactly the hero's view, so nothing moves for it. Line-of-sight rules of actions keep
## using the actor's own cell; only what the player sees follows the union.


## The visible mask of [param run]'s current floor (Fov.compute's format), or an empty mask without a floor or a hero.
static func compute(run: RunSession) -> PackedByteArray:
	if run == null or run.current_floor == null or run.player == null:
		return PackedByteArray()
	var dfloor := run.current_floor
	var radius := run.game.rules.fov_radius if run.game != null and run.game.rules != null \
			else GameRules.new().fov_radius
	var mask := Fov.compute(dfloor, run.player.cell, radius, RunSession.REVEAL_WALLS)
	if run.party == null:
		return mask
	for member: Entity in run.party.living():
		var view := Fov.compute(dfloor, member.cell, radius + run.party.vision_bonus(member), RunSession.REVEAL_WALLS)
		for i: int in mini(mask.size(), view.size()):
			if view[i] != 0:
				mask[i] = 1
	return mask
