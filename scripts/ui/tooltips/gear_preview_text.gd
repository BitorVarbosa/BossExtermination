class_name GearPreviewText
extends RefCounted
## The two-line stat strip of a paperdoll page (UI_DESIGN 4.9's "HP 24/30 · MP 13/20 · Attack 4" and "STR 7.2 ·
## DEX 6.6 · INT 9 · Crit 11.6%"; DECISIONS BG4, BG7) for any wearer: the menu's Gear screen (the hero built outside
## the run, PlayerBuilder.build_detached) and a guild member's Gear page in a run. Each value an equip would change is
## followed by "» new" in success or danger, read from the core's own Equipment.preview, so these pages show what the
## Bag tab's strip shows for the hero. Never instantiated.


## The strip's two lines (BBCode) for [param wearer] in [param game], previewing [param def] equipped in [param slot]
## (-1 = its default slot; null = no preview). Its entries ([method entries]) joined: HP, MP and Attack, then STR, DEX,
## INT and Crit, each behind its icon (DECISIONS UL3 as amended).
static func lines(wearer: Entity, game: GameConfig, def: ItemDef = null, slot: int = -1) -> PackedStringArray:
	var top := PackedStringArray()
	var bottom := PackedStringArray()
	for entry: Dictionary in entries(wearer, game, def, slot):
		(top if int(entry["line"]) == 0 else bottom).append("%s%s %s" % [StatIcons.bbcode(str(entry["icon"])),
				entry["label"], entry["value"]])
	return PackedStringArray([UiFormat.SEPARATOR.join(top), UiFormat.SEPARATOR.join(bottom)])


## Addition (2026-11-14, DECISIONS UL8): the strip's values one by one, [code]{"label": "HP", "value": BBCode,
## "icon": StatIcons name, "line": 0 or 1}[/code] in the strip's order (HP, MP, Attack; STR, DEX, INT, Crit), for a page
## that lists them one a row (the menu's Gear screen, below the doll). Empty without a wearer.
static func entries(wearer: Entity, game: GameConfig, def: ItemDef = null, slot: int = -1) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if wearer == null or wearer.stats == null or game == null:
		return out
	var changes := {}
	var basic_after: SkillDef = null
	var basic_changed := false
	if def != null and def.equippable() != null and wearer.equipment != null \
			and wearer.equipment.can_equip(def, slot).is_empty():
		var preview := wearer.equipment.preview(def, slot)
		for value: Variant in preview.get("stats", []):
			var entry: Dictionary = value
			changes[entry["stat"]] = float(entry["after"])
		if not preview.is_empty():
			var fallback: SkillDef = wearer.skills.default_basic if wearer.skills != null else null
			var before: SkillDef = preview.get("basic_before")
			var after: SkillDef = preview.get("basic_after")
			basic_after = after if after != null else fallback
			basic_changed = (before if before != null else fallback) != basic_after
	var stats := wearer.stats
	out.append({"label": "HP", "value": _pool(stats.hp.current, stats.hp.maximum(), changes.get(game.stat_max_health),
			true), "icon": StatIcons.of_stat(&"stat.maxhp"), "line": 0})
	out.append({"label": "MP", "value": _pool(stats.mana.current, stats.mana.maximum(), changes.get(game.stat_max_mana),
			false), "icon": StatIcons.of_stat(&"stat.maxmana"), "line": 0})
	out.append({"label": "Attack", "value": _value(wearer, game.stat_attack, changes),
			"icon": StatIcons.of_stat(&"stat.attack"), "line": 0})
	var crit_now := crit_chance(wearer, game)
	var crit_text := UiFormat.percent(crit_now)
	if changes.has(game.stat_dexterity) or changes.has(game.stat_crit) or basic_changed:
		var crit_after := crit_chance(wearer, game, changes, basic_after if basic_changed else null)
		if not is_equal_approx(crit_after, crit_now):
			crit_text += _tail(UiFormat.percent(crit_after), crit_after - crit_now)
	out.append({"label": "STR", "value": _value(wearer, game.stat_strength, changes),
			"icon": StatIcons.of_stat(&"stat.str"), "line": 1})
	out.append({"label": "DEX", "value": _value(wearer, game.stat_dexterity, changes),
			"icon": StatIcons.of_stat(&"stat.dex"), "line": 1})
	out.append({"label": "INT", "value": _value(wearer, game.stat_intellect, changes),
			"icon": StatIcons.of_stat(&"stat.int"), "line": 1})
	out.append({"label": "Crit", "value": crit_text, "icon": StatIcons.of_stat(&"stat.crit"), "line": 1})
	return out


## [param wearer]'s basic-attack crit chance (StatTooltips' rule: the basic attack's own chance, Dexterity × the
## rules' dex_crit_pct, plus the Crit stat), with [param changes] ({StatDef: value after}) and [param basic] (the basic
## attack after an equip; null = the one now) applied.
static func crit_chance(wearer: Entity, game: GameConfig, changes: Dictionary = {}, basic: SkillDef = null) -> float:
	if basic == null:
		basic = wearer.equipment.basic_skill() if wearer.equipment != null else null
		if basic == null and wearer.skills != null:
			basic = wearer.skills.default_basic
	var chance := basic.crit_chance if basic != null else 0.0
	if game == null:
		return clampf(chance, 0.0, 1.0)
	if game.rules != null:
		chance += _after(wearer, game.stat_dexterity, changes) * game.rules.dex_crit_pct
	chance += _after(wearer, game.stat_crit, changes)
	return clampf(chance, 0.0, 1.0)


static func _after(wearer: Entity, stat_def: StatDef, changes: Dictionary) -> float:
	if stat_def == null:
		return 0.0
	if changes.has(stat_def):
		return float(changes[stat_def])
	return wearer.stats.value(stat_def) if wearer.stats.has_stat(stat_def) else 0.0


# "24/30", or "24/30 » 28/34" when [param after_max] (a float) changes the maximum: the current value follows a grown
# maximum by the difference (G10) and is capped by a smaller one (RunQueries' pool rule).
static func _pool(current: float, maximum: float, after_max: Variant, is_health: bool) -> String:
	var text := UiFormat.escape_bbcode(UiFormat.pair(current, maximum, is_health))
	if after_max == null or is_equal_approx(float(after_max), maximum):
		return text
	var new_max := maxf(float(after_max), 0.0)
	var new_current := minf(current + (new_max - maximum), new_max) if new_max > maximum else minf(current, new_max)
	return text + _tail(UiFormat.pair(maxf(new_current, 1.0 if is_health else 0.0), new_max, is_health),
			new_max - maximum)


static func _value(wearer: Entity, stat_def: StatDef, changes: Dictionary) -> String:
	var now := wearer.stats.value(stat_def) if stat_def != null and wearer.stats.has_stat(stat_def) else 0.0
	var text := UiFormat.number(now)
	if changes.has(stat_def):
		var after := float(changes[stat_def])
		if not is_equal_approx(after, now):
			text += _tail(UiFormat.number(after), after - now)
	return text


static func _tail(after_text: String, delta: float) -> String:
	return "[color=%s]%s[/color]" % [UiPalette.hex(UiPalette.delta(delta)), UiFormat.escape_bbcode(UiFormat.BECOMES
			+ after_text)]
