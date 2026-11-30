class_name FocusBuildDef
extends Definition
## A focus build (DECISIONS GU7, amended by AT20): how a member spends its attribute points. The shares are a target
## ratio (Bulwark STR 2 : VIT 2 : DEX 1); PointAllocator puts each new point where the member is furthest below it.
## Members store the focus by id, so ids never change. Milestone 17 added Willpower and Vitality shares (step 3 gave
## every build its own, DECISIONS AT20). BE phase A3: kept as a lift for BE's characters (GDD §18.4); the ten builds'
## files moved from data/guild/ to data/heroes/ when the guild went.

## Target share of Strength.
@export var strength: int = 0
## Target share of Dexterity.
@export var dexterity: int = 0
## Target share of Intellect.
@export var intellect: int = 0
## Addition (DECISIONS AT20; ARCHITECTURE §36.3): target share of Willpower.
@export var willpower: int = 0
## Addition (AT20): target share of Vitality.
@export var vitality: int = 0


## The attribute with the largest share (one of PointAllocator.ATTRIBUTES; STR, DEX, INT, WIL, VIT order between
## equal shares): the first tie-break of PointAllocator.
func main_attribute() -> StringName:
	var best := &"strength"
	var best_share := strength
	for attribute: StringName in [&"dexterity", &"intellect", &"willpower", &"vitality"]:
		var share := share_of(attribute)
		if share > best_share:
			best = attribute
			best_share = share
	return best


## The share of [param attribute] (0 for an unknown name).
func share_of(attribute: StringName) -> int:
	match attribute:
		&"strength":
			return strength
		&"dexterity":
			return dexterity
		&"intellect":
			return intellect
		&"willpower":
			return willpower
		&"vitality":
			return vitality
	return 0


## The sum of the shares (at least 0).
func total_share() -> int:
	return maxi(0, strength) + maxi(0, dexterity) + maxi(0, intellect) + maxi(0, willpower) + maxi(0, vitality)


## "STR 2 : VIT 2 : DEX 1" (the shares above 0, the largest first, equal shares in STR, DEX, INT, WIL, VIT order:
## UI_DESIGN 29.4; "INT only" for a single attribute).
func ratio_text() -> String:
	var pairs: Array = []
	for pair: Array in [["STR", strength], ["DEX", dexterity], ["INT", intellect], ["WIL", willpower],
			["VIT", vitality]]:
		if int(pair[1]) > 0:
			pairs.append(pair)
	# A stable order: the larger share first, the attribute order between equals.
	var order := ["STR", "DEX", "INT", "WIL", "VIT"]
	pairs.sort_custom(func(a: Array, b: Array) -> bool:
		if int(a[1]) != int(b[1]):
			return int(a[1]) > int(b[1])
		return order.find(a[0]) < order.find(b[0]))
	var parts := PackedStringArray()
	for pair: Array in pairs:
		parts.append("%s %d" % [pair[0], int(pair[1])])
	if parts.size() == 1:
		return parts[0].split(" ")[0] + " only"
	return " : ".join(parts)
