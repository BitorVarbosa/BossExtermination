class_name Grades
extends RefCounted
## A weapon's letter grades (DECISIONS LV18, LV19; ARCHITECTURE §41.4, M8): a weapon scales with one or two attributes,
## each at a grade (S 6 % to E 1 % of damage a point); its strike's bonus is each attribute × its grade's percent,
## summed. An Epic's or a Legendary's first (main) grade is a letter better (B → A, A → S; S stays). This replaces
## AT7's flat percent for a weapon strike: CombatFormulas.outgoing reads [method bonus] for a basic attack, and a
## launcher's shot (step 5 makes it a weapon's), whenever the right hand's weapon has grades. Static and pure.

## The attributes' short names in the tooltip's line ("Scaling: STR A · DEX D"), by Enums.Scaling.
const SHORT := {Enums.Scaling.STRENGTH: "STR", Enums.Scaling.DEXTERITY: "DEX", Enums.Scaling.INTELLECT: "INT",
	Enums.Scaling.WILLPOWER: "WIL"}


## The grades of [param def] at the strike: [code][Vector2i(attribute, grade)...][/code], its facet's pairs with the
## rarity's step on the first (GearRules.grade_step; [param gear] null: no step). Empty for an item without grades.
static func of(def: ItemDef, gear: GearRules) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var facet: EquippableFacet = def.equippable() if def != null else null
	if facet == null:
		return out
	var count := mini(facet.grade_attributes.size(), facet.grades.size())
	for i: int in count:
		var grade := facet.grades[i]
		if i == 0 and gear != null:
			grade = maxi(0, grade - gear.grade_step(int(def.base().rarity)))
		out.append(Vector2i(facet.grade_attributes[i], grade))
	return out


## True when [param def]'s main grade is better than its family's (an Epic's or a Legendary's, LV19).
static func is_better(def: ItemDef, gear: GearRules) -> bool:
	var facet: EquippableFacet = def.equippable() if def != null else null
	if facet == null or facet.grades.is_empty() or gear == null:
		return false
	return gear.grade_step(int(def.base().rarity)) > 0 and facet.grades[0] > 0


## The bonus of [param attacker]'s strike with [param def] as a fraction (0.24 = +24 %): each graded attribute's final
## value × its grade's percent, summed (LV18). 0 for an attacker without stats or config, or an item without grades.
static func bonus(attacker: Entity, def: ItemDef, gear: GearRules) -> float:
	if attacker == null or attacker.stats == null or gear == null:
		return 0.0
	var game := attacker.stats.game
	var total := 0.0
	for pair: Vector2i in of(def, gear):
		var stat := CombatFormulas.attribute_stat(game, pair.x)
		if stat != null:
			total += attacker.stats.value(stat) * gear.grade_percent(pair.y)
	return total


## The tooltip's grades text of [param def] ("STR A · DEX D"; UI_DESIGN 34.7), with the better main grade; "" without
## grades.
static func text(def: ItemDef, gear: GearRules) -> String:
	var parts := PackedStringArray()
	for pair: Vector2i in of(def, gear):
		parts.append("%s %s" % [SHORT.get(pair.x, "?"), Enums.grade_letter(pair.y)])
	return " · ".join(parts)
