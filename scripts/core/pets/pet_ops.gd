class_name PetOps
extends RefCounted
## The rules of keeping pets over a profile (DECISIONS PE6 to PE8, PE10, PE17, PE18, PE22; ARCHITECTURE §31.3): who can
## come and why not, the meal and the payday, releasing, names and uids. Pure over a PlayerProfile (the stored copy's
## duplicate in SaveService, the working copy in a run); every command returns "" or the reason and changes nothing on
## a refusal. Never instantiated.

## The meal comes from the kitchen (HL4): nothing leaves the bag.
const MEAL_KITCHEN := &"kitchen"
## The meal is a food from the hero's bag.
const MEAL_BAG := &"bag"

## A pet uid this profile does not keep.
const UNKNOWN_REASON := "That pet is not yours."
## A wounded pet (PE10): "%s" is its name.
const WOUNDED_REASON := "%s is wounded: it sits out this run."
## A pet with no meal (PE8, PE22): its name, then the food's.
const HUNGRY_REASON := "%s is hungry: carry a %s."
## Taming with the keep full (PE4, PE7): the cap.
const FULL_REASON := "You keep %d pets already: release one at the Guild."
## The release toast (UI_DESIGN 24.4).
const RELEASED_LINE := "%s is free."


## How many pets [param profile] keeps.
static func kept(profile: PlayerProfile) -> int:
	return profile.pets.size() if profile != null else 0


## True when [param profile] has room for one more pet (PE7).
static func can_keep(profile: PlayerProfile, rules: PetRules) -> bool:
	return profile != null and rules != null and kept(profile) < maxi(0, rules.keep)


## The bag slot of [param profile]'s first food stack in bag order (the lowest slot), or -1 (PE8).
static func food_slot(profile: PlayerProfile, rules: PetRules) -> int:
	if profile == null or rules == null:
		return -1
	var best := -1
	for entry: Dictionary in profile.bag:
		var slot := int(entry.get("slot", -1))
		if slot < 0 or int(entry.get("count", 0)) <= 0 or not rules.is_food(StringName(str(entry.get("item", "")))):
			continue
		if best < 0 or slot < best:
			best = slot
	return best


## Where a pet's meal comes from (PE8, PE22): [constant MEAL_KITCHEN] with the kitchen built, else [constant MEAL_BAG]
## with a food in the bag, else &"" (hungry).
static func meal_source(profile: PlayerProfile, rules: PetRules, hall: HallRules) -> StringName:
	if profile == null or rules == null:
		return &""
	if GuildHall.kitchen(profile, hall) != null:
		return MEAL_KITCHEN
	if food_slot(profile, rules) >= 0:
		return MEAL_BAG
	return &""


## Why the pet [param uid] of [param profile] cannot come on a dungeon run ("" = it can): unknown, wounded, hungry.
static func come_reason(profile: PlayerProfile, uid: String, rules: PetRules, hall: HallRules) -> String:
	var pet := profile.pet(uid) if profile != null else null
	if pet == null or rules == null:
		return UNKNOWN_REASON
	if pet.is_wounded():
		return WOUNDED_REASON % pet.name
	if meal_source(profile, rules, hall).is_empty():
		return HUNGRY_REASON % [pet.name, rules.food_name()]
	return ""


## The pets of [param profile] that can come on a dungeon run now, in kept order.
static func ready_pets(profile: PlayerProfile, rules: PetRules, hall: HallRules) -> Array[PetRecord]:
	var out: Array[PetRecord] = []
	if profile == null:
		return out
	for pet: PetRecord in profile.pets:
		if come_reason(profile, pet.uid, rules, hall).is_empty():
			out.append(pet)
	return out


## The pets' part of a dungeon run's payday (PE8, PE10, PE22) on [param profile]: the pet [param uid] ("" = none)
## must be able to come; it eats its meal (the kitchen's, or the first food of the bag, taken here); every wounded pet
## that stays home is ready again; [member PlayerProfile.pet_last] becomes [param uid]. Returns
## [code]{"reason": String, "meal": StringName, "ate": String}[/code] (the meal's source and the food's name taken);
## nothing changes on a refusal.
static func payday(profile: PlayerProfile, uid: String, rules: PetRules, hall: HallRules) -> Dictionary:
	var out := {"reason": "", "meal": &"", "ate": ""}
	if profile == null or rules == null:
		return out
	if not uid.is_empty():
		var reason := come_reason(profile, uid, rules, hall)
		if not reason.is_empty():
			out["reason"] = reason
			return out
		var meal := meal_source(profile, rules, hall)
		out["meal"] = meal
		if meal == MEAL_BAG:
			out["ate"] = _take_food(profile, rules)
	for pet: PetRecord in profile.pets:
		if pet.uid != uid and pet.is_wounded():
			pet.state = PetRecord.READY
	profile.pet_last = uid
	return out


## Releases the pet [param uid] of [param profile] for good (PE7): "" or [constant UNKNOWN_REASON]. The last pet
## mark goes with it.
static func release(profile: PlayerProfile, uid: String) -> String:
	var pet := profile.pet(uid) if profile != null else null
	if pet == null:
		return UNKNOWN_REASON
	profile.pets.erase(pet)
	if profile.pet_last == uid:
		profile.pet_last = ""
	return ""


## A tamed pet's name (PE17): the rules' names in table order from [param start] (mod the table), wrapping round, the
## first that none of [param profile]'s pets and none of [param taken] has; with every name taken, the start's; "Pet"
## without names.
static func name_for(rules: PetRules, profile: PlayerProfile, start: int,
		taken: PackedStringArray = PackedStringArray()) -> String:
	if rules == null or rules.names.is_empty():
		return "Pet"
	var used := taken.duplicate()
	if profile != null:
		for pet: PetRecord in profile.pets:
			used.append(pet.name)
	var count := rules.names.size()
	var first := posmod(start, count)
	for i: int in count:
		var candidate := rules.names[(first + i) % count]
		if not used.has(candidate):
			return candidate
	return rules.names[first]


## A tamed pet's uid (PE18): "pet-<run seed>-<round>", with "-2", "-3"… when [param profile] already keeps it.
static func uid_for(profile: PlayerProfile, run_seed: int, round_index: int) -> String:
	var base := "pet-%d-%d" % [run_seed, round_index]
	var uid := base
	var n := 1
	while profile != null and profile.pet(uid) != null:
		n += 1
		uid = "%s-%d" % [base, n]
	return uid


## A new level-1 pet of [param species] (PE5, PE23), tamed on [param date_text] in [param where].
static func new_record(species: PetSpeciesDef, pet_name: String, uid: String, date_text: String,
		where: String) -> PetRecord:
	var pet := PetRecord.new()
	pet.uid = uid
	pet.name = pet_name
	pet.species_id = String(species.id) if species != null else ""
	pet.record["tamed_on"] = date_text
	pet.record["tamed_in"] = where
	return pet


## The display name of the kind [param species_id] ("Giant Rat"), or the id when the rules do not know it.
static func species_name(rules: PetRules, species_id: String) -> String:
	var kind := rules.species_def(StringName(species_id)) if rules != null else null
	if kind == null:
		return species_id
	if kind.tamed_from != null and not kind.tamed_from.display_name.is_empty():
		return kind.tamed_from.display_name
	return kind.display_name


# Takes one food from [param profile]'s bag (the first stack in bag order; an emptied record leaves the bag) and returns
# its display name.
static func _take_food(profile: PlayerProfile, rules: PetRules) -> String:
	var slot := food_slot(profile, rules)
	for entry: Dictionary in profile.bag:
		if int(entry.get("slot", -1)) != slot:
			continue
		var item_id := StringName(str(entry.get("item", "")))
		entry["count"] = int(entry.get("count", 0)) - 1
		if int(entry["count"]) <= 0:
			profile.bag.erase(entry)
		for food: ItemDef in rules.foods:
			if food != null and food.id == item_id:
				return food.display_name
		return String(item_id)
	return ""
