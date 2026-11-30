class_name EntityKindDef
extends Definition
## What an entity is, for presentation and the corpse rule: tooltip and inspection text, portrait, lore, and whether
## it leaves a corpse (entities spec §2.9-2.10; Unity's DeathBehaviourSO folds into [member leaves_corpse]). It is a
## hint for cursors and tooltips, never a behaviour switch.

## Category tag: [code]&"enemy"[/code], [code]&"prop"[/code] or [code]&"player"[/code].
@export var kind_tag: StringName = &""
## Portrait for the inspection window; may be null.
@export var portrait: Texture2D
## True when a dead entity of this kind stays as a corpse; false when it vanishes.
@export var leaves_corpse: bool = true
## Flavour text for the inspection window, after the description.
@export_multiline var lore: String = ""
## Addition (DECISIONS CU8; ARCHITECTURE §35.3): the family an enemy kind belongs to (&"goblinoids", &"undead": a row
## of tools/content/tables/families.tsv), read by named champions, pets and the generator's checks; &"" for props,
## the player and members.
@export var family: StringName = &""
## Addition (DECISIONS CU4, CU33): the kind's tier, 1 to 6, by its template's XP ([method tier_for_xp]), shown by the
## Inspect window, the world tooltip and the bestiary ("Tier 3"); 0 = none (props, the player, members).
@export var tier: int = 0

## Addition (DECISIONS CU4): the least XP of each tier, T1 to T6.
const TIER_FLOORS: Array[int] = [4, 10, 17, 29, 51, 81]
## Addition (DECISIONS CU4): the most XP of the last tier.
const TIER_TOP := 150


## Addition (DECISIONS CU4): the tier whose XP band holds [param xp] (T1 4 to 9, T2 10 to 16, T3 17 to 28, T4 29 to
## 50, T5 51 to 80, T6 81 to 150); 0 outside every band.
static func tier_for_xp(xp: int) -> int:
	if xp < TIER_FLOORS[0] or xp > TIER_TOP:
		return 0
	var found := 0
	for i in TIER_FLOORS.size():
		if xp >= TIER_FLOORS[i]:
			found = i + 1
	return found
