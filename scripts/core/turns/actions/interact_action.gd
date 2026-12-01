class_name InteractAction
extends Action
## Uses an adjacent or same-cell interactable (ARCHITECTURE §7.2, DECISIONS G20), recording a bump toward it:
## - a chest (or the hoard chest) opens: its loot, rolled at spawn (G30), falls on the chest's cell as a pile once the
##   chest is gone, so the player sees it glow by its rarity and chooses whether to take it (DECISIONS UL1, the user's
##   word of 2026-11-14; it went straight to the bag before, G21's overflow pile aside); its gold goes to the purse at
##   once (GU2); the player gains its interact_xp; OPEN, then the chest despawns and the pile spawns.
## A pillar or a pile is not interactable, and the stairs and the exit door (DD's, retired with its dungeon run in BE
## phase B7b) are refused with a reason. Unity's chest dropped a pile the
## player had to click again and picked its item by registry index (entities spec §2.20, Q5).

## The refusal for a missing, dead or non-interactable target (UI_DESIGN 6.12).
const NOTHING_REASON := "There is nothing here to use."
## The refusal for the stairs (DD's; none stand on the island).
const STAIRS_REASON := "Step onto the stairs to go down."
## The refusal for the exit door (DD's; none stands on the island).
const EXIT_REASON := "Step onto the exit to leave the dungeon."
## The refusal of a diagonal bump between two wall corners (DECISIONS G13; UI_DESIGN 6.12).
const CORNER_REASON := "You can't squeeze between the walls."
## The refusal for an actor that cannot act.
const UNABLE_REASON := "You can't do that now."

## Proposed: entity id of the target.
var target_id: int = 0


## Creates an interaction with the entity whose id is [param p_target_id].
func _init(p_target_id: int) -> void:
	target_id = p_target_id


## "" when the target is alive, a chest, and on [param actor]'s cell or a
## neighbouring one (a diagonal neighbour without cutting a corner, G13); else a reason ("The chest is out of
## reach."). Pure.
func validate(run: RunSession, actor: Entity) -> String:
	if actor == null or not actor.is_alive() or run == null or run.current_floor == null:
		return UNABLE_REASON
	var target := _target(run)
	if target == null or not target.is_alive():
		return NOTHING_REASON
	match target.interact:
		Enums.InteractKind.CHEST:
			pass
		Enums.InteractKind.STAIRS_DOWN:
			return STAIRS_REASON
		Enums.InteractKind.EXIT:
			return EXIT_REASON
		_:
			return NOTHING_REASON
	if target.cell != actor.cell:
		if not Dir8.is_adjacent(actor.cell, target.cell):
			return "%s is out of reach." % target.the_name(true)
		if not run.current_floor.corner_ok(actor.cell, target.cell):
			return CORNER_REASON
	return ""


## Records the bump (a LUNGE tagged VisualEvent.BUMP_TAG), then opens the chest.
func execute(run: RunSession, actor: Entity) -> void:
	var target := _target(run)
	run.recorder.emit(VisualEvent.bump(actor.id, actor.cell, target.cell, target.id))
	_open_chest(run, actor, target)


# The registered target, or null.
func _target(run: RunSession) -> Entity:
	if run == null or run.registry == null:
		return null
	return run.registry.get_entity(target_id)


# Opens [param chest] for [param actor]: OPEN (in its best item's colour), the loot line, the gold into the purse
# (PICKUP; the player only), the XP (the player only), DESPAWN of the chest, then its items as a pile on its cell
# (SPAWN; DECISIONS UL1). An actor that cannot take gold (no purse) drops it with the items.
static func _open_chest(run: RunSession, actor: Entity, chest: Entity) -> void:
	var chest_cell := chest.cell
	var loot: Array[ItemStack] = []
	loot.assign(chest.loot)
	chest.loot.clear()
	var gold: Array[ItemStack] = []
	var items: Array[ItemStack] = []
	for stack: ItemStack in loot:
		if stack == null or stack.def == null or stack.count <= 0:
			continue
		if stack.def.is_currency:
			gold.append(stack)
		else:
			items.append(stack)
	var opened := VisualEvent.open(chest.id)
	opened.color = open_color(run, items)
	run.recorder.emit(opened)
	# The loot line comes right after OPEN; its text is completed below, once the XP actually granted is known, so a
	# level-up recorded by the grant follows it instead of preceding it.
	var loot_line := VisualEvent.log_line("", VisualEvent.TONE_LOOT)
	run.recorder.emit(loot_line)
	var contents := ItemPiles.stack_entries(loot)
	var result := ItemPiles.take_into_bag(run, actor, gold, chest.id, chest_cell) if actor == run.player 			else {"left": gold}
	var xp := 0
	if actor == run.player and run.experience != null:
		var base := chest_base_xp(run, chest)
		if base > 0:
			xp = run.experience.grant(base)
	loot_line.text = _loot_text(chest, contents, xp)
	# BE phase B7a (GDD §11.4): the hero's opening wakes the chest's guardians (a shrine's Living Armor, a big chest's
	# guard: Dispositions.ward_disturbed; nobody guards DD's chests), and the Run Summary counts it.
	if actor == run.player:
		Dispositions.ward_disturbed(run, chest)
		if run.tracker != null:
			run.tracker.record_chest()
	run.factory.despawn(chest)
	var left: Array[ItemStack] = []
	left.assign(result["left"])
	left.append_array(items)
	if not left.is_empty():
		ItemPiles.drop(run, chest_cell, left)


## Addition (DECISIONS UL1): the colour of a chest's opening, its best item's rarity colour (run.game.rarity; white
## without a palette), or the gold token when [param items] holds none (only gold, or nothing). The replay's opening
## sparkles read it from the OPEN event, since the items no longer fly to the bag.
static func open_color(run: RunSession, items: Array[ItemStack]) -> Color:
	var best: ItemDef = null
	for stack: ItemStack in items:
		if stack != null and stack.def != null and not stack.def.is_currency and (best == null
				or stack.def.rarity > best.rarity):
			best = stack.def
	if best == null:
		return CombatText.COLOR_GOLD
	if run != null and run.game != null and run.game.rarity != null:
		return run.game.rarity.color_for(best.rarity)
	return Color.WHITE


# "You open the chest: Long Sword, Gold ×3. (+10 XP)" (UI_DESIGN 8.5), or "...: it is empty." without loot.
## BE gate D (GDD §6.6): the base XP (before the hunt XP rate) opening [param chest] grants in [param run]: with
## [member EntityTemplate.chest_xp_units] above 0 and the chest in a region of the island, those units of
## round(1.5 × K(low)), low being the region's ring band's lowest level (R0 and R1 both start at 1, so the Hunter's Camp
## counts as R1: 9, 12, 15 a chest and 27, 36, 45 a big chest in R1, R2, R3 on Standard); else the template's flat
## [member EntityTemplate.interact_xp]. Pure.
static func chest_base_xp(run: RunSession, chest: Entity) -> int:
	if chest == null or chest.template == null:
		return 0
	var units := chest.template.chest_xp_units
	if units > 0 and run != null and run.current_floor != null and run.game != null and run.game.levels != null:
		var region := run.current_floor.region_of(chest.cell)
		if region != null and region.level_band.x > 0:
			return units * roundi(1.5 * QuestRewards.kill_xp(region.level_band.x, run.game.levels))
	return maxi(0, chest.template.interact_xp)


static func _loot_text(chest: Entity, contents: Array[Dictionary], xp: int) -> String:
	var what := ItemPiles.list_text(contents) if not contents.is_empty() else "it is empty"
	var line := "You open %s: %s." % [chest.the_name(), what]
	if xp > 0:
		line += " (+%d XP)" % xp
	return line
