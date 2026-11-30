class_name Taming
extends RefCounted
## Taming an animal in the dungeon (DECISIONS PE4, PE5, PE17 to PE20, PE24; ARCHITECTURE §31.4): which enemies are
## tameable, why one cannot be tamed now, which one Shift+T means, and the taming itself, which takes a food from the
## hero's bag, takes the animal off the floor and builds the run's pet in its place. Checks and the name draw nothing
## (PE15). Never instantiated.

## No pet rules, a bout, or no hero (PE4, PE11).
const NOWHERE_REASON := "There is nothing to tame here."
## Not a tameable animal: "%s" is PetRules.tameable_text().
const NOT_ANIMAL_REASON := "Only %s can be tamed."
## The animal is not next to the hero.
const NOT_ADJACENT_REASON := "Stand next to it first."
## The animal has noticed the party and is above half its health: "%s" is its name ("The Giant Rat").
const NOTICED_REASON := "%s has noticed you: beat it to half its health first."
## No food in the bag: "%s" is the food's name.
const NO_FOOD_REASON := "You have no %s to feed it."
## The run has a pet already: "%s" is its name.
const HAS_PET_REASON := "%s is with you: one pet a run."
## Shift+T with no tameable animal next to the hero.
const NONE_NEAR_REASON := "There is no animal next to you to tame."
## Addition (DECISIONS CH21): a champion, whatever its kind.
const CHAMPION_REASON := "A champion will never be tamed."
## The first line of a taming: the animal ("the Giant Rat"), the food.
const FED_LINE := "You feed %s a %s."
## The second line: the pet's name.
const NAMED_LINE := "It follows you now. You name it %s."

## The context menu's short reasons (UI_DESIGN 24.6), by full reason kind.
const SHORT_NOTICED := "NOTICED YOU"
const SHORT_NO_FOOD := "NO BREAD"
const SHORT_HAS_PET := "PET WITH YOU"
const SHORT_FULL := "%d KEPT"
const SHORT_FAR := "TOO FAR"


## The run's pet rules, or null without them or without a guild config (PE16).
static func rules_of(run: RunSession) -> PetRules:
	if run == null or run.game == null or run.game.guild == null:
		return null
	return run.game.pets


## The kind [param e] would become (PE2): a living, non-summon enemy whose template a kind names; null otherwise.
static func species_of(run: RunSession, e: Entity) -> PetSpeciesDef:
	var rules := rules_of(run)
	if rules == null or e == null or not e.is_alive() or e.is_summon or e.template == null \
			or e.faction != Enums.Faction.MONSTER:
		return null
	return rules.species_for(e.template.id)


## Why [param target] cannot be tamed now (PE4's checks in order); "" when it can.
static func reason(run: RunSession, target: Entity) -> String:
	var rules := rules_of(run)
	if rules == null or run.is_bout() or run.player == null or not run.player.is_alive():
		return NOWHERE_REASON
	# DECISIONS CH21: a champion is never tamed, whatever its kind.
	if target != null and target.is_champion():
		return CHAMPION_REASON
	if species_of(run, target) == null:
		return NOT_ANIMAL_REASON % rules.tameable_text()
	if not Dir8.is_adjacent(run.player.cell, target.cell):
		return NOT_ADJACENT_REASON
	if not _tame_now(target):
		return NOTICED_REASON % target.the_name(true)
	if food_slot(run) < 0:
		return NO_FOOD_REASON % rules.food_name()
	if run.party != null and run.party.has_pet():
		return HAS_PET_REASON % run.party.pet_name()
	if not PetOps.can_keep(run.profile, rules):
		return PetOps.FULL_REASON % rules.keep
	return ""


## The context menu's short hint for [param target] (UI_DESIGN 24.6): "" when it can be tamed now, else the first
## failing check's words ("NOTICED YOU", "NO BREAD", "PET WITH YOU", "3 KEPT", "TOO FAR").
static func short_reason(run: RunSession, target: Entity) -> String:
	var rules := rules_of(run)
	var full := reason(run, target)
	if full.is_empty() or rules == null:
		return ""
	if full == NOT_ADJACENT_REASON:
		return SHORT_FAR
	if full == NOTICED_REASON % target.the_name(true):
		return SHORT_NOTICED
	if full == NO_FOOD_REASON % rules.food_name():
		return SHORT_NO_FOOD
	if run.party != null and run.party.has_pet():
		return SHORT_HAS_PET
	return SHORT_FULL % rules.keep


## True when the tooltip and the menu offer taming for [param e] (UI_DESIGN 24.6): a tameable animal in a dungeon run
## with pet rules, no pet of the run's own yet, and room to keep one.
static func offers(run: RunSession, e: Entity) -> bool:
	var rules := rules_of(run)
	return rules != null and not run.is_bout() and species_of(run, e) != null and not e.is_champion() \
			and not (run.party != null and run.party.has_pet()) and PetOps.can_keep(run.profile, rules)


## The animal Shift+T means (PE20): the first tameable animal next to the hero in Dir8 order, or null.
static func target_near(run: RunSession) -> Entity:
	if run == null or run.player == null or run.current_floor == null:
		return null
	for d: Vector2i in Dir8.ALL8:
		for e: Entity in run.current_floor.occupancy.at(run.player.cell + d):
			if species_of(run, e) != null and not e.is_champion():
				return e
	return null


## The bag slot of the hero's first food in bag order, or -1.
static func food_slot(run: RunSession) -> int:
	var rules := rules_of(run)
	var bag: Inventory = run.player.inventory if run != null and run.player != null else null
	if rules == null or bag == null:
		return -1
	for slot: int in bag.slots.size():
		var stack := bag.stack_at(slot)
		if stack != null and stack.def != null and stack.count > 0 and rules.is_food(stack.def.id):
			return slot
	return -1


## Tames [param target] (PE4's success, PE17 to PE19): one food leaves the bag, the animal leaves the floor (no kill,
## no XP, no drop), and the run's pet is built on its cell at level 1 with the animal's HP fraction, Follow and
## Defensive, added last to the party. Returns the pet, or null when [method reason] refuses it.
static func perform(run: RunSession, target: Entity) -> Entity:
	if not reason(run, target).is_empty():
		return null
	var rules := rules_of(run)
	var species := species_of(run, target)
	var cell := target.cell
	var fraction := target.stats.hp.fraction() if target.stats != null else 1.0
	var animal := target.the_name()
	var food := run.player.inventory.remove_from(food_slot(run), 1)
	var food_name := food.def.display_name if food != null and food.def != null else rules.food_name()
	run.recorder.emit(VisualEvent.log_line(FED_LINE % [animal, food_name], VisualEvent.TONE_INFO))
	run.factory.despawn(target)
	var round_index := run.turns.round_index if run.turns != null else 0
	var record := PetOps.new_record(species, PetOps.name_for(rules, run.profile, round_index),
			PetOps.uid_for(run.profile, run.selection.run_seed if run.selection != null else 0, round_index),
			run.selection.date_text if run.selection != null else "", where_text(run))
	var pet := PetBuilder.build(run, record, cell, fraction)
	if pet == null:
		return null
	run.party.add_pet(pet, record, true)
	run.recorder.emit(VisualEvent.log_line(NAMED_LINE % record.name, VisualEvent.TONE_PROGRESS))
	return pet


## Where the run is, for a tamed pet's record (PE23): "Basic Ruins, floor 2", "the Abyss, floor 7".
static func where_text(run: RunSession) -> String:
	if run == null:
		return ""
	var place := "the Abyss" if run.is_abyss() else (run.config.display_name if run.config != null else "")
	return "%s, floor %d" % [place, run.floor_number()]


# PE4: an animal can be tamed while it has not noticed the party, or at half its health or less.
static func _tame_now(target: Entity) -> bool:
	if target.brain == null or not target.brain.noticed:
		return true
	return target.stats != null and target.stats.hp.current <= target.stats.hp.maximum() * 0.5
