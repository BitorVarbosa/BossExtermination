class_name SpawnMinionEffect
extends SkillEffect
## Summons up to [member count] entities on the free cells around the caster, in Dir8.ALL8 order (Raise Dead;
## skills spec §2.25.9; DECISIONS G17: corpses and piles no longer take a summon's cell, fixing S-16).
## EntityFactory.spawn() registers each one and records its SPAWN (fixing S-20). Summons fight for the caster's
## faction and are flagged [code]is_summon[/code] with their summoner's id, so they give no rewards (G28); they act
## from the next round because the turn system takes its acting order before they exist (Scheduler.ordered()).
## [method check] refuses the cast when no neighbour is free, so a boxed-in summoner never wastes its turn (G27).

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
		_share_awareness(ctx.run, caster, minion)


## "No room to summon." when no neighbour of the caster is free.
func check(ctx: EffectContext) -> String:
	var dfloor := ctx.dungeon_floor()
	if template == null or ctx.caster == null or dfloor == null:
		return ""
	if free_cells(dfloor, ctx.caster.cell, 1).is_empty():
		return "No room to summon."
	return ""


## Addition (DECISIONS ST16): with the stealth rules on, a summon of a caster that has noticed the party starts aware
## of it, silently, at its summoner's last known cell, so it is never sneak-attacked in a fight already noticed.
## Without them nothing changes (G26: it notices at its first decision).
static func _share_awareness(run: RunSession, caster: Entity, minion: Entity) -> void:
	if run == null or run.stealth == null or not run.stealth.is_active():
		return
	if caster.brain == null or minion.brain == null or not caster.brain.noticed:
		return
	minion.brain.notice_silently(caster.brain.last_seen)


## Proposed addition: up to [param limit] neighbours of [param origin] on [param dfloor] that are free for standing
## (DECISIONS G17), in Dir8.ALL8 order.
static func free_cells(dfloor: DungeonFloor, origin: Vector2i, limit: int) -> Array[Vector2i]:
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
