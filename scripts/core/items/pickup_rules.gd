class_name PickupRules
extends RefCounted
## BE's auto-pickup rules (GDD §9.14 "Auto-pickup", §15: the setting "Auto-pickup: All / Skip Common gear / Off",
## default All): what stepping onto a pile takes, as part of the step. Gold, consumables, food, valuables and quest
## items are always taken unless the setting is Off; Skip Common gear leaves Common gear on the pile. What a full bag
## cannot hold stays too (the action's job). The move action (B7) asks [method takes] per stack; G or a click on the
## hero's own cell takes the rest (1 turn). Static and pure. Never instantiated.

## The setting's values (GDD §9.14).
const ALL := 0
const SKIP_COMMON_GEAR := 1
const OFF := 2
## The setting's names, by value (the Settings screen's options).
const NAMES: Array[String] = ["All", "Skip Common gear", "Off"]


## True when stepping onto a pile with [param def] takes it under [param setting] ([constant ALL] by default).
static func takes(def: ItemDef, setting: int = ALL) -> bool:
	if def == null or setting == OFF:
		return false
	if setting == SKIP_COMMON_GEAR and def.equippable() != null and int(def.rarity) == Enums.Rarity.COMMON:
		return false
	return true


## The stacks of [param stacks] stepping onto their pile takes under [param setting], in pile order.
static func auto_taken(stacks: Array[ItemStack], setting: int = ALL) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for stack: ItemStack in stacks:
		if stack != null and takes(stack.def, setting):
			out.append(stack)
	return out
