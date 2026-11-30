class_name BoxFacet
extends ItemFacet
## A box that opens in the bag into items (DECISIONS UL20; the user's request of 2026-11-14: "Items with 'box' in the
## name really seem to imply that they can be opened, let's create a type of item that can be open in the player's
## inventory as long as there is X amount of free space, a box that spawns only 1 item in the inventory does not need
## free space [...] This mechanic opens up new possibilities for the future"). Opening one (ItemUse's OPEN kind, a
## turn in a run) removes one box and puts [member items] new items in the bag, rolled from the floor's chest pool on
## the run's "box" stream at the box's own rarity or better ([method roll]); it needs [method room_needed] free bag
## slots, so the items never fall on the floor. Content: shared, never changed at run time.

## How many items one box holds.
@export var items: int = 1
## BE phase B2 (GDD §9.11 Coin Sack): the found gold opening one box gives (RunSession.add_found_gold: Gold Find and the
## run's gold multiplier apply); 0 = none. A box of gold alone sets [member items] to 0.
@export var gold: int = 0


## Addition: the free bag slots opening one box needs when its stack holds [param stack_count]: its items, less the
## slot the box leaves when it was the last of its stack (a box of one item never needs room).
func room_needed(stack_count: int) -> int:
	if items <= 0:
		return 0
	return maxi(0, items - (1 if stack_count <= 1 else 0))


## The tooltip's lines: "Open: an item inside." / "Open: 3 items inside."; the room it needs when more than one.
func describe(_item: ItemDef) -> PackedStringArray:
	var lines := PackedStringArray()
	if items <= 0:
		lines.append("Open: %d gold inside." % gold)
		return lines
	lines.append("Open: %s inside." % ("an item" if items <= 1 else "%d items" % items))
	if items > 1:
		lines.append("Needs %d free bag slots (%d when it is the last box)." % [items, items - 1])
	return lines


## The items one [param box] of [param run] holds, rolled now on [param rng] (the run's "box" stream): [member items]
## picks of the current floor's chest pool (its default biome's chest), each a rarity of at least the box's own (the
## run's rarity weights with the lower rarities at 0, RarityPick), then their properties and their quality as a chest's
## loot would roll them on the same stream (the floor's band). Empty without a run, a floor, a pool or a stream.
static func roll(run: RunSession, box: ItemDef, rng: SeededRng) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	var facet := box.facet(BoxFacet) as BoxFacet if box != null else null
	if facet == null or facet.items <= 0 or run == null or rng == null or run.current_floor == null:
		return out
	var chest := chest_template(run.current_floor)
	if chest == null or chest.loot_pool.is_empty():
		return out
	var weights := PackedFloat64Array(Spawner.chest_weights(run, chest))
	if weights.is_empty():
		weights = PackedFloat64Array([1.0, 1.0, 1.0, 1.0, 1.0])
	for rarity: int in mini(weights.size(), int(box.rarity)):
		weights[rarity] = 0.0
	for _i in maxi(0, facet.items):
		var item := RarityPick.pick(rng, chest.loot_pool, weights)
		if item != null:
			out.append(ItemStack.new(item, 1))
	var smith := Spawner.smith_rules(run)
	ItemForge.roll_stacks(out, rng, smith)
	if smith != null and smith.gear != null:
		var band := run.band(run.current_floor.index)
		if band != FloorBands.NONE:
			ItemQuality.roll_stacks(out, rng, ItemQuality.for_band(band, smith.gear), smith)
	return out


## The chest template whose pool a box draws from on [param dfloor]: its default biome's spawn table's chest (null for
## none).
static func chest_template(dfloor: WorldMap) -> EntityTemplate:
	if dfloor == null:
		return null
	for biome: BiomeDef in dfloor.biomes:
		if biome != null and biome.spawn_table != null and biome.spawn_table.chest_template != null:
			return biome.spawn_table.chest_template
	return null


## BE phase B2 (GDD §9.11): the found gold opening one [param box] gives (its BoxFacet's [member gold]; 0 for anything
## else). The open action adds it through the run's found-gold rule.
static func gold_of(box: ItemDef) -> int:
	var facet := box.facet(BoxFacet) as BoxFacet if box != null else null
	return maxi(0, facet.gold) if facet != null else 0
