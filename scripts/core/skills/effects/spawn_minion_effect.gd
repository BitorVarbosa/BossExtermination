class_name SpawnMinionEffect
extends SkillEffect
## Summons up to [member count] entities on the free cells around the caster, in Dir8.ALL8 order (Raise Dead;
## skills spec §2.25.9; DECISIONS G17: corpses and piles no longer take a summon's cell, fixing S-16).
## EntityFactory.spawn() registers each one and records its SPAWN (fixing S-20). Summons fight for the caster's
## faction and are flagged [code]is_summon[/code] with their summoner's id, so they give no rewards (G28); they act
## from the next round because the turn system takes its acting order before they exist (Scheduler.ordered()).
## [method check] refuses the cast when no neighbour is free, so a boxed-in summoner never wastes its turn (G27).
## (BE phase A3 removed stealth's rule that a noticed summoner's summons start aware, ST16: G26, they notice at their
## first decision.)

## Template of the summoned entity.
@export var template: EntityTemplate
## Maximum number of summons per cast (the caster's 8 neighbours at most).
@export_range(1, 8, 1) var count: int = 1


## Spawns the summons on the first free neighbours (the cast's floor); fewer when fewer cells are free.
func apply(ctx: EffectContext) -> void:
	var caster := ctx.caster
	var dfloor := ctx.dungeon_floor()
	if template == null or caster == null or dfloor == null or ctx.run.factory == null:
		return
	for c: Vector2i in free_cells(dfloor, caster.cell, clampi(count, 1, Dir8.ALL8.size())):
		var minion := ctx.run.factory.spawn(template, c, {"faction": caster.faction, "summoner_id": caster.id})
		if minion == null:
			continue
		# The factory honours both options; set them again so G28 holds whatever the spawn options did.
		minion.faction = caster.faction
		minion.is_summon = true
		minion.summoner_id = caster.id
		# BE phase E1 (GDD §11.3, the ring leash): an island summoner's summons share its home, so a Rat King's rats
		# leash with their king's ring (raised on the R1 side of an R2 king's border, they still give up the chase
		# in R1) and roam around his home.
		if minion.home != Entity.NO_CELL and caster.home != Entity.NO_CELL:
			minion.home = caster.home


## "No room to summon." when no neighbour of the caster is free.
func check(ctx: EffectContext) -> String:
	var dfloor := ctx.dungeon_floor()
	if template == null or ctx.caster == null or dfloor == null:
		return ""
	if free_cells(dfloor, ctx.caster.cell, 1).is_empty():
		return "No room to summon."
	return ""


## Proposed addition: up to [param limit] neighbours of [param origin] on [param dfloor] that are free for standing
## (DECISIONS G17), in Dir8.ALL8 order.
static func free_cells(dfloor: WorldMap, origin: Vector2i, limit: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for offset: Vector2i in Dir8.ALL8:
		if result.size() >= limit:
			break
		var c := origin + offset
		if dfloor.is_free(c):
			result.append(c)
	return result


## Tooltip line, e.g. "Summons a Crawling Corpse." or "Summons Crawling Corpse ×2."
func describe() -> String:
	if template == null:
		return ""
	var minion_name := template.display_name if not template.display_name.is_empty() else String(template.id)
	if count <= 1:
		return "Summons %s." % SkillText.with_article(minion_name)
	return "Summons %s ×%d." % [minion_name, count]
