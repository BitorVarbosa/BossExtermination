extends TestCase
## The content's texts and presentation data against UI_DESIGN, the binding UI contract (ARCHITECTURE §16, the M2
## row): every string uses only glyphs the four UI fonts draw (9.5, checked against the font files themselves and by
## the DB validator), every description is flavour that fits the tooltip templates of 5.6 (no digits: the tooltips
## print every number from the effects and facets), every item has a type word (Appendix A), the condition colours
## and icons are those of 9.2 and 9.8, the props carry the names the UI gives them (5.6.7, 8.5) and every missile has
## its own sprite (DECISIONS C2).

## Root of the generated content.
const DATA_ROOT := "res://data"
## Root of the DCSS art.
const DCSS_ROOT := "res://assets/dcss/"
## The four UI fonts (UI_DESIGN 9.4): content text is drawn by all of them (names in Jersey, bodies in Pixeloid,
## captions in Silkscreen), so every character must be in each.
const FONT_PATHS: Array[String] = [
	"res://assets/fonts/pixeloid_sans.ttf", "res://assets/fonts/silkscreen_regular.ttf",
	"res://assets/fonts/silkscreen_bold.ttf", "res://assets/fonts/jersey10_regular.ttf",
]
## UI_DESIGN 9.2: the colour of each condition (Burn and Poisoned are their element's).
const CONDITION_COLORS := {
	&"cond.burn": Color(1.0, 0.5, 0.1), &"cond.poisoned": Color(0.45, 0.85, 0.3),
	&"cond.weakened": Color(0.78, 0.66, 0.43), &"cond.shield": Color(0.4, 0.7, 1.0),
	&"cond.enraged": Color(1.0, 0.35, 0.29), &"cond.taunted": Color(0.94, 0.45, 0.3),
	&"cond.hidden": Color(0.55, 0.5, 0.75),
	&"cond.cursed": Color(0.71, 0.45, 0.85),
	&"cond.stoneskin": Color(0.66, 0.62, 0.55),
}
## UI_DESIGN 9.8: the icon of each condition, under assets/dcss.
const CONDITION_ICONS := {
	&"cond.burn": "gui/spells/fire/sticky_flame_new.png", &"cond.poisoned": "gui/spells/poison/venom_bolt_new.png",
	&"cond.weakened": "gui/spells/necromancy/agony_new.png",
	&"cond.shield": "gui/spells/ice/condensation_shield_new.png",
	&"cond.enraged": "gui/spells/enchantment/berserker_rage_new.png",
	&"cond.taunted": "gui/invocations/ru_sacrifice_courage.png",
	&"cond.hidden": "gui/invocations/dithmenos_shadow_form.png",
	&"cond.cursed": "gui/spells/necromancy/corpse_rot_new.png",
	&"cond.stoneskin": "gui/spells/earth/statue_form_new.png",
}
## UI_DESIGN 9.8 as amended by DECISIONS SI: the hero's skills wear their School Plate icons, outside DCSS.
const SKILL_ICONS := {
	&"skill.fireball": "res://assets/icons/skills/skill_fireball.png",
	&"skill.frostbolt": "res://assets/icons/skills/skill_frostbolt.png",
	&"skill.heal": "res://assets/icons/skills/skill_heal.png", &"skill.guard": "res://assets/icons/skills/skill_guard.png",
}
## Every item's type word (ItemDef.type_name), in the words of UI_DESIGN 4.9 and 5.6.1.
const TYPE_WORDS := {
	&"item.gold": "Currency", &"item.sword": "Sword", &"item.firestaff": "Staff", &"item.healthpotion": "Potion",
	&"item.scrollfireball": "Scroll", &"item.wandfireball": "Wand", &"item.bookheal": "Book", &"item.armor": "Armor",
	&"item.respec": "Potion", &"it.dagger": "Dagger", &"it.shortsword": "Sword", &"it.longsword": "Sword",
	&"it.mace": "Mace", &"it.axe": "Axe", &"it.spear": "Spear", &"it.whip": "Whip", &"it.runedsword": "Sword",
	&"it.leather": "Armor", &"it.ringmail": "Armor", &"it.plate": "Armor", &"it.robe": "Robe",
	&"it.helm": "Helmet", &"it.hat": "Hat", &"it.cloak": "Cloak", &"it.shield": "Shield", &"it.gloves": "Gauntlets",
	&"it.boots": "Boots", &"it.boots2": "Boots", &"it.ringstr": "Ring", &"it.ringhp": "Ring", &"it.ringint": "Ring",
	&"it.amuletvig": "Amulet", &"it.amuletmag": "Amulet", &"it.heal": "Potion", &"it.scrollfire": "Scroll",
	&"it.scrollfrost": "Scroll", &"it.wandfire": "Wand", &"it.tomeheal": "Book", &"it.tomefrost": "Book",
	&"it.respec2": "Potion", &"it.gem": "Valuable", &"it.bread": "Food", &"item.shortbow": "Bow", &"item.longbow": "Bow",
	&"item.elvenbow": "Bow",
}
## UI_DESIGN 5.6.7 and 8.5: what the tooltips and the log call each prop (its template's and its kind's name).
const PROP_NAMES := {
	&"prop.chest": "Chest", &"prop.hoard": "Hoard chest", &"prop.pillar": "Pillar",
	&"prop.stairs": "Stairs down", &"prop.exit": "Exit door", &"prop.pile": "Item pile",
}

var _cache: Dictionary = {}


func test_every_text_uses_only_glyphs_the_fonts_draw() -> void:
	var fonts: Array[FontFile] = []
	for path: String in FONT_PATHS:
		var font := load(path) as FontFile
		assert_not_null(font, path)
		if font != null:
			fonts.append(font)
	var checked := 0
	for path: String in _paths():
		for entry: Array in _texts(_res(path)):
			var label := "%s %s" % [path.get_file(), entry[0]]
			var text := String(entry[1])
			checked += 1
			assert_eq(DB.unsupported_glyphs(text), "", label)
			for i: int in text.length():
				var code := text.unicode_at(i)
				if code == 0x0A:
					continue
				for font: FontFile in fonts:
					if not font.has_char(code):
						fail("%s: U+%04X is missing from %s" % [label, code, font.resource_path.get_file()])
	assert_true(checked > 300, "every name, description, lore, type word and short name: %d texts" % checked)


# UI_DESIGN 9.5 and GlyphRule (the table DB uses; tests/test_save_glyphs.gd proves it against the four font files):
# printable ASCII, Latin-1 but its 12 gaps (¤ ¦ ¬, the soft hyphen, ± ² ³ µ ¹ ¼ ½ ¾: Jersey 10 lacks them all; the
# body font, Pixeloid Sans, has every one), the punctuation ‹ › … — – ‘ ’ “ ” • and the letters
# Œ œ Š š Ÿ Ž ž; no arrows, stars, check marks or U+2212.
func test_the_glyph_rule() -> void:
	assert_eq(DB.unsupported_glyphs("Burn ×2 · 4 » 8 « ‹ › … — – ‘ ’ “ ” • 45°"), "", "the extra glyphs")
	assert_eq(DB.unsupported_glyphs("Line one\nline two: é ü ß ç Æ ¡¿"), "", "Latin-1 and line breaks")
	assert_eq(DB.unsupported_glyphs("Œ œ Š š Ÿ Ž ž ÿ"), "", "the Windows-1252 letters beyond Latin-1")
	assert_eq(DB.unsupported_glyphs("Go → there ← now →"), "→←", "arrows, each listed once")
	assert_eq(DB.unsupported_glyphs("5 − 3"), "−", "the U+2212 minus (ASCII - is the UI's minus)")
	assert_eq(DB.unsupported_glyphs("★ ✓ ♥ ∞"), "★✓♥∞", "stars, check marks, hearts, infinity")
	assert_eq(DB.unsupported_glyphs("½ ±"), "½±", "Latin-1 glyphs Jersey lacks")
	assert_eq(DB.unsupported_glyphs("² ³ µ ¹ ¼ ¾ ¤ ¦ ¬"), "²³µ¹¼¾¤¦¬", "the other Latin-1 gaps")
	var soft_hyphen := String.chr(0x00AD)
	assert_eq(DB.unsupported_glyphs("co" + soft_hyphen + "op"), soft_hyphen, "the soft hyphen")
	var gaps := ""
	for code: int in range(0xA0, 0x100):
		if DB.unsupported_glyphs(String.chr(code)) != "":
			gaps += String.chr(code)
	assert_eq(gaps, "¤¦¬" + soft_hyphen + "±²³µ¹¼½¾", "exactly 12 Latin-1 gaps")
	assert_eq(DB.unsupported_glyphs("tab\there"), "\t", "control characters")
	assert_eq(DB.unsupported_glyphs(""), "")


func test_the_validator_flags_text_the_fonts_cannot_draw() -> void:
	var icon := load(DCSS_ROOT + "item/gold/gold_pile.png") as Texture2D
	var item_def := ItemDef.new()
	item_def.display_name = "Sword → Shield"
	item_def.type_name = "Sword"
	item_def.icon = icon
	item_def.description = "Deals 5 − 3 damage."
	var problems := DB.check(item_def)
	_assert_flags(problems, "display_name uses characters the UI fonts lack: U+2192 → (UI_DESIGN 9.5)")
	_assert_flags(problems, "description uses characters the UI fonts lack: U+2212 − (UI_DESIGN 9.5)")
	item_def.type_name = "Sword★"
	_assert_flags(DB.check(item_def), "type_name uses characters the UI fonts lack: U+2605 ★ (UI_DESIGN 9.5)")
	item_def.display_name = "Long Sword"
	item_def.type_name = "Sword"
	item_def.description = "A long, well-balanced blade — or so they say."
	assert_eq(DB.check(item_def), PackedStringArray(), "a clean text passes")

	# Embedded sub-resources are checked with their owner (a targeting prompt, here).
	var skill_def := SkillDef.new()
	skill_def.display_name = "Starfall"
	skill_def.icon = icon
	var hit := DealDamageEffect.new()
	hit.element = DB.config.element_physical
	skill_def.effects.assign([hit])
	var profile := TargetingProfile.new()
	profile.prompt = "Pick a ★"
	skill_def.targeting = profile
	_assert_flags(DB.check(skill_def), "prompt uses characters the UI fonts lack: U+2605 ★ (UI_DESIGN 9.5)")


# The tooltip templates of UI_DESIGN 5.6 print every number and rule from the effects, facets and targeting, and show
# the description after them in text_muted: a description is one flavour paragraph without digits, so it never
# repeats, contradicts or outlives the generated lines ("never a blank first or last line", 5.5).
func test_descriptions_are_flavour_for_the_tooltip_templates() -> void:
	var digits := RegEx.create_from_string("[0-9]")
	var written := 0
	for def: Definition in _definitions():
		var texts := {"description": def.description}
		if def is EntityKindDef:
			texts["lore"] = (def as EntityKindDef).lore
		for field: String in texts:
			var text := String(texts[field])
			if text.is_empty():
				continue
			written += 1
			var label := "%s %s <%s>" % [def.id, field, text]
			assert_eq(text, text.strip_edges(), label + ": no blank first or last line")
			assert_false(text.contains("\n"), label + ": one paragraph")
			var first := text.unicode_at(0)
			assert_true(first >= 0x41 and first <= 0x5A, label + ": starts with a capital")
			assert_true(text.ends_with(".") or text.ends_with("!") or text.ends_with("?"), label + ": full sentences")
			assert_null(digits.search(text), label + ": no digits, the tooltips print the numbers")
	assert_true(written > 150, "descriptions and lore checked: %d" % written)


# The texts that restated generated lines before the review now leave the mechanics to the templates.
func test_descriptions_leave_mechanics_to_the_generated_lines() -> void:
	var fireball := DB.skill(&"skill.fireball")
	assert_false(fireball.description.contains("3x3"), "the area comes from the AoE (and the UI writes ×)")
	var staff := DB.item(&"item.firestaff")
	assert_false(staff.description.contains("Fireball"), "Grants: Fireball is a facet line")
	assert_false(staff.description.contains("gold"), "Passive: Gold Fire Ward is a facet line")
	var guarded := DB.get_def(&"cond.shield") as ConditionDef
	assert_false(guarded.description.contains("per stack"), "the reduction per stack comes from describe()")
	var ward := DB.get_def(&"passive.goldward") as PassiveDef
	assert_true(ward.description.contains("gold") and ward.description.contains("fire"),
		"the ward's description is its effect line in item tooltips (UI_DESIGN 5.6.1): %s" % ward.description)


func test_every_item_has_its_type_word() -> void:
	# The port's items; milestone 16's bases take their type's word from slots.tsv (test_content_tables.gd).
	var items := _items().filter(func(d: ItemDef) -> bool: return not _is_generated(d))
	assert_eq(items.size(), TYPE_WORDS.size(), "one type word per item")
	for item_def: ItemDef in items:
		assert_true(TYPE_WORDS.has(item_def.id), "%s has no expected type word" % item_def.id)
		assert_eq(item_def.type_name, TYPE_WORDS.get(item_def.id, ""), "%s type word" % item_def.id)
	assert_eq(ItemDef.new().type_name, "", "optional: empty by default, the UI then derives a word")


# The port's conditions (milestone 16's generated ones are checked by test_content_tables.gd).
func test_condition_colours_and_icons_follow_the_ui_design() -> void:
	var conditions := _typed(&"ConditionDef").filter(func(d: Definition) -> bool: return not _is_generated(d))
	assert_eq(conditions.size(), CONDITION_COLORS.size(), "every condition has a row")
	for id: StringName in CONDITION_COLORS:
		var condition := DB.get_def(id) as ConditionDef
		assert_not_null(condition, id)
		if condition == null:
			continue
		var expected := CONDITION_COLORS[id] as Color
		assert_true(condition.color.is_equal_approx(expected),
			"%s colour %s, UI_DESIGN 9.2 says %s" % [id, condition.color, expected])
		assert_eq(condition.icon.resource_path, DCSS_ROOT + String(CONDITION_ICONS[id]), "%s icon (9.8)" % id)
	var fire := DB.get_def(&"element.fire") as ElementDef
	var poison := DB.get_def(&"element.poison") as ElementDef
	assert_true((DB.get_def(&"cond.burn") as ConditionDef).color.is_equal_approx(fire.number_color), "Burn = Fire")
	assert_true((DB.get_def(&"cond.poisoned") as ConditionDef).color.is_equal_approx(poison.number_color),
		"Poisoned = Poison")


func test_skill_icons_and_cast_colours() -> void:
	for id: StringName in SKILL_ICONS:
		assert_eq(DB.skill(id).icon.resource_path, String(SKILL_ICONS[id]), "%s icon (UI_DESIGN 9.8, DECISIONS SI)" % id)
	# A condition's icon is its own, so a HUD condition chip never looks like a hotbar skill.
	var condition_icons := {}
	for def: Definition in _typed(&"ConditionDef"):
		condition_icons[def.icon.resource_path] = def.id
	for def: Definition in _typed(&"SkillDef"):
		assert_false(condition_icons.has(def.icon.resource_path),
			"%s wears the icon of %s" % [def.id, condition_icons.get(def.icon.resource_path, "")])
	assert_eq(DB.skill(&"skill.potionheal").icon.resource_path, "res://assets/icons/skills/skill_potionheal.png",
		"Potion Heal shows a healing draught, not a cure-poison spell it does not cast (DECISIONS SI)")
	var guard := DB.skill(&"skill.guard")
	assert_true(guard.cast_color.is_equal_approx((DB.get_def(&"cond.shield") as ConditionDef).color),
		"Guard casts in Guarded's colour")
	var enrage := DB.skill(&"skill.e.enrage")
	assert_true(enrage.cast_color.is_equal_approx((DB.get_def(&"cond.enraged") as ConditionDef).color),
		"Enrage casts in Enraged's colour")


func test_every_missile_has_its_own_sprite() -> void:
	var owners := {}
	var hand_owned := 0
	for def: Definition in _typed(&"SkillDef"):
		var skill_def := def as SkillDef
		var flies := false
		for effect: SkillEffect in skill_def.effects:
			flies = flies or effect is ProjectileTravelEffect
		if not flies:
			assert_null(skill_def.projectile, "%s does not fly, so it has no projectile sprite" % skill_def.id)
			continue
		assert_not_null(skill_def.projectile, "%s flies without a sprite" % skill_def.id)
		if skill_def.projectile == null:
			continue
		var key := skill_def.projectile.resource_path
		assert_false(owners.has(key), "%s and %s share the projectile %s (DECISIONS C2)" % [owners.get(key, ""),
			skill_def.id, key])
		owners[key] = skill_def.id
		hand_owned += 0 if _is_generated(skill_def) else 1
	assert_eq(hand_owned, 15, "Fireball, Frost Bolt, the seven bestiary missiles and the Guild's six arrows")


# DECISIONS P4: every wearable but jewellery (DCSS has no jewellery doll parts) draws a paperdoll layer from the DCSS
# doll folder of its slot, so equipment shows on the map, in the Bag tab and in character creation.
func test_every_wearable_has_a_doll_layer_from_its_slot_folder() -> void:
	var folders := {
		Enums.SlotCategory.MAIN_HAND: "hand_right", Enums.SlotCategory.EITHER_HAND: "hand_right",
		Enums.SlotCategory.TWO_HANDED: "hand_right", Enums.SlotCategory.OFF_HAND: "hand_left",
		Enums.SlotCategory.HEAD: "head", Enums.SlotCategory.CHEST: "body", Enums.SlotCategory.CAPE: "cloak",
		Enums.SlotCategory.GLOVES: "gloves", Enums.SlotCategory.BOOTS: "boots",
	}
	var wearables := 0
	var port_wearables := 0
	for item_def: ItemDef in _items():
		var equip := item_def.equippable()
		if equip == null:
			assert_null(item_def.doll_texture, "%s is not worn, so it has no doll layer" % item_def.id)
			continue
		wearables += 1
		port_wearables += 0 if _is_generated(item_def) else 1
		if not folders.has(equip.category):
			assert_null(item_def.doll_texture, "%s is jewellery: DCSS draws no doll part for it" % item_def.id)
			continue
		assert_not_null(item_def.doll_texture, "%s has no paperdoll layer (P4)" % item_def.id)
		if item_def.doll_texture != null:
			var folder := "%splayer/%s/" % [DCSS_ROOT, folders[equip.category]]
			assert_true(item_def.doll_texture.resource_path.begins_with(folder),
				"%s layer %s is not in %s" % [item_def.id, item_def.doll_texture.resource_path, folder])
	assert_eq(port_wearables, 30,
		"the port's: the Sword, the Fire Staff, the Ironweave Vest, the 24 catalog wearables and the 3 bows")
	assert_true(wearables >= port_wearables, "milestone 16's bases are checked by the same rule")


func test_props_and_bodies_carry_the_ui_names() -> void:
	for id: StringName in PROP_NAMES:
		var prop := DB.get_def(id) as EntityTemplate
		assert_not_null(prop, id)
		if prop == null:
			continue
		assert_eq(prop.display_name, PROP_NAMES[id], "%s name (UI_DESIGN 5.6.7)" % id)
		assert_eq(prop.kind.display_name, PROP_NAMES[id], "%s kind name: Entity.display_name() prefers it" % id)
	var body_name := RegEx.create_from_string("^[A-Z][a-z]+( [A-Z][a-z]+)? \\((male|female)\\)$")
	for body_def: BodyDef in DB.config.bodies:
		assert_not_null(body_name.search(body_def.display_name), "%s: <%s> reads like \"Human (female)\" (4.10)" %
			[body_def.id, body_def.display_name])
	assert_eq(DB.body(&"body.human_f").display_name, "Human (female)", "UI_DESIGN 4.5 and 4.10")


# --- helpers -------------------------------------------------------------------------------------------------

func _assert_flags(problems: PackedStringArray, expected: String) -> void:
	assert_true(problems.has(expected), "expected <%s> in %s" % [expected, problems])


func _paths() -> PackedStringArray:
	if not _cache.has("paths"):
		var out := PackedStringArray()
		_scan(DATA_ROOT, out)
		out.sort()
		_cache["paths"] = out
	return _cache["paths"] as PackedStringArray


func _scan(dir_path: String, out: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for file: String in dir.get_files():
		if file.get_extension() == "tres":
			out.append(dir_path.path_join(file))
	for sub: String in dir.get_directories():
		_scan(dir_path.path_join(sub), out)


func _res(path: String) -> Resource:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path] as Resource


func _definitions() -> Array[Definition]:
	var defs: Array[Definition] = []
	for path: String in _paths():
		var res := _res(path)
		if res is Definition:
			defs.append(res as Definition)
	return defs


# The definitions of [param type_name] (subclasses included). BE phase B0: DD's content only. These rules pin DD's
# port (its type words, condition colours, missiles, paperdoll layers); BE's content follows BE's rules (BeContent),
# pinned by each module's own tests. The glyph rule reads every definition, BE's included.
func _typed(type_name: StringName) -> Array[Definition]:
	var found: Array[Definition] = []
	for def: Definition in _definitions():
		if BeContent.is_be(def):
			continue
		var script := def.get_script() as Script
		while script != null:
			if script.get_global_name() == type_name:
				found.append(def)
				break
			script = script.get_base_script()
	return found


# True for a file of milestone 16's content tables (tools/content/build_tables.gd marks its second line).
static func _is_generated(def: Definition) -> bool:
	var lines := FileAccess.get_file_as_string(def.resource_path).split("\n", true, 2)
	return lines.size() > 1 and lines[1].begins_with("; Generated by tools/content/build_tables.gd")


func _items() -> Array[ItemDef]:
	var found: Array[ItemDef] = []
	for def: Definition in _typed(&"ItemDef"):
		found.append(def as ItemDef)
	return found


# Every non-empty String stored by [param root] or by its embedded sub-resources, as [property name, text] pairs.
func _texts(root: Resource) -> Array:
	var out: Array = []
	_collect_texts(root, out, {})
	return out


func _collect_texts(res: Resource, out: Array, visited: Dictionary) -> void:
	if visited.has(res.get_instance_id()):
		return
	visited[res.get_instance_id()] = true
	for prop: Dictionary in res.get_property_list():
		if (int(prop["usage"]) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var value: Variant = res.get(String(prop["name"]))
		var values: Array = []
		if value is Array:
			values.assign(value)
		else:
			values.append(value)
		for item_value: Variant in values:
			if item_value is String:
				if not (item_value as String).is_empty():
					out.append([String(prop["name"]), item_value])
			elif item_value is Resource and not item_value is Script and not item_value is Texture2D:
				var child := item_value as Resource
				if child.resource_path.is_empty() or child.resource_path.contains("::"):
					_collect_texts(child, out, visited)
