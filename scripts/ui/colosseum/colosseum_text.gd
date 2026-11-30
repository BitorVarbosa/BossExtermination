class_name ColosseumText
extends RefCounted
## The Colosseum's wording (UI_DESIGN 15.1-15.6; DECISIONS CO), in one place so the screen, party select's bout mode,
## the main menu's chip and the summary say the same thing: tier names and chips, a card's state chip, the details'
## gold lines, the toasts and an enemy's tooltip read from its template (no run exists on the menu). Never
## instantiated.

## The chip variation of each tier (UI_DESIGN 15.1, 15.8), indexed by Enums.BoutTier.
const TIER_CHIPS: Array[StringName] = [&"BadgeNovice", &"BadgeVeteran", &"BadgeChampion"]
## The Colosseum's icon (UI_DESIGN 15.2: the main menu's button and the screen's header).
const ICON_PATH := "res://assets/dcss/dungeon/statues/statue_sword.png"
## The rules panel's lines (UI_DESIGN 15.3.2); the third differs for ironman.
const RULE_PURSE := "Each bout pays its purse once a day. Lost it? Fight it again for the fee."
const RULE_GOLD := "Gold only: no XP, no loot. Members who fight are paid half their wage."
const RULE_LOSS_IRONMAN := "Beaten, you are carried out and keep nothing of the bout. On ironman, yield (Esc)."
const RULE_LOSS := "Beaten, you are carried out and keep nothing of the bout. Yield from the menu (Esc) at any time."


## The chip variation of [param tier].
static func tier_chip(tier: int) -> StringName:
	return TIER_CHIPS[tier] if tier >= 0 and tier < TIER_CHIPS.size() else &"BadgeQuiet"


## "Veteran bout · The Pillars".
static func bout_title(card: BoutCard) -> String:
	if card == null:
		return ""
	var arena := card.arena.display_name if card.arena != null else ""
	return "%s bout%s" % [Enums.tier_name(card.tier), (UiFormat.SEPARATOR + arena) if not arena.is_empty() else ""]


## "4 ENEMIES · THREAT 55 · THE SAME FOR EVERYONE" (upper-cased by the label). Amended (milestone 22 step 6, UI_DESIGN
## 34.9): with level rules "4 ENEMIES · DIFFICULTY 22 · THE SAME FOR ALL" (shorter, so the difficulty fits the
## panel at 800×450); a boss bout "A BOSS AND 2 GUARDS · DIFFICULTY 48".
static func bout_line(card: BoutCard) -> String:
	if card == null:
		return ""
	var who := UiFormat.count_noun(card.enemy_count(), "enemy", "enemies")
	if card.is_boss_bout():
		var guards := card.enemy_count() - 1
		who = "a boss alone" if guards <= 0 else "a boss and %s" % UiFormat.count_noun(guards, "guard")
		return "%s · difficulty %d" % [who, card.difficulty]
	if card.difficulty > 0:
		return "%s · difficulty %d · the same for all" % [who, card.difficulty]
	return "%s · threat %d · the same for everyone" % [who, card.threat()]


## A card's state chip (CO22): {text, variation}; empty text for none.
static func state_chip(state: StringName, profile: PlayerProfile, card: BoutCard, rules: ColosseumRules) -> Dictionary:
	match state:
		ColosseumOps.STATE_WON:
			var clean := ColosseumState.won_clean(profile, card.tier, card.date_key)
			var prize := rules.prize_for(card, clean) - rules.fee_of(card.tier) if rules != null else 0
			var text := "Won · clean %s" % UiFormat.signed(prize) if clean else "Won %s" % UiFormat.signed(prize)
			return {"text": text, "variation": &"BadgeOnline"}
		ColosseumOps.STATE_TOO_DEAR:
			return {"text": "Too dear", "variation": &"DangerBadge"}
		ColosseumOps.STATE_LOST:
			return {"text": "Lost ×%d" % ColosseumState.losses(profile, card.tier, card.date_key),
				"variation": &"BadgePractice"}
	return {"text": "", "variation": &""}


## The main menu's chip (UI_DESIGN 15.2): {text, variation}: "3 BOUTS TODAY", "2 BOUTS LEFT", "ALL WON".
static func menu_chip(won: int, total: int = 3) -> Dictionary:
	if total <= 0:
		return {"text": "", "variation": &""}
	if won >= total:
		return {"text": "All won", "variation": &"BadgeOnline"}
	if won <= 0:
		return {"text": "%d bouts today" % total, "variation": &"BadgeRandom"}
	var left := total - won
	return {"text": "%d bout%s left" % [left, "" if left == 1 else "s"], "variation": &"BadgeRandom"}


## The header's micro line: "NEXT PAYROLL 124 · NEW BOUTS IN 07:12:40" (without a roster the countdown alone; a date
## held back shows no countdown).
static func header_note(payroll: int, has_party: bool, seconds: int, held: bool) -> String:
	var parts := PackedStringArray()
	if payroll >= 0:
		parts.append("NEXT PAYROLL %d" % payroll if has_party else "NO PARTY YET")
	if not held:
		parts.append("NEW BOUTS IN %s" % UiFormat.clock(seconds))
	return " · ".join(parts)


## The rules panel's record: "TODAY: 1 OF 3 WON · +26" or "TODAY: NO BOUTS YET".
static func record_line(won: int, total: int, net: int, fought: bool) -> String:
	if not fought:
		return "TODAY: NO BOUTS YET"
	return "TODAY: %d OF %d WON · %s" % [won, total, UiFormat.signed(net)]


## The details' last line (UI_DESIGN 15.3.3): "Win: 183, or 198 clean. Lose: 123, one short of the next payroll."
static func outcome_line(treasury: int, fee: int, purse: int, bonus: int, payroll: int) -> String:
	var after := treasury - fee
	var line := "Win: %d, or %d clean. Lose: %d" % [after + purse, after + purse + bonus, after]
	if payroll >= 0 and after < payroll:
		var short := payroll - after
		line += ", %s short of the next payroll." % ("one" if short == 1 else str(short))
	else:
		line += "."
	return line


## "Already won today. New bouts in 07:12:40." (CO6).
static func already_won(seconds: int) -> String:
	return "%s New bouts in %s." % [ColosseumOps.WON_REASON, UiFormat.clock(seconds)]


## "Victory! The crowd pays 60 (+15 clean)." (UI_DESIGN 15.1).
static func victory(prize: int, bonus: int) -> String:
	if bonus > 0:
		return "Victory! The crowd pays %d (+%d clean)." % [prize - bonus, bonus]
	return "Victory! The crowd pays %d." % prize


## A template's HP (its stat block's maximum health base value; 0 when it has none).
static func max_hp(template: EntityTemplate) -> int:
	if template == null or template.stat_block == null:
		return 0
	var block := template.stat_block
	for entry: StatEntry in block.stats:
		if entry != null and entry.stat == block.max_health_stat:
			return int(entry.value)
	return 0


## A template's behaviour sentence ("Chaser: closes in and fights in melee."); "" without one.
static func behaviour(template: EntityTemplate) -> String:
	if template == null or template.behavior == null:
		return ""
	var script := template.behavior.get_script() as Script
	while script != null:
		var global_name := script.get_global_name()
		if EntityTooltips.BEHAVIOURS.has(global_name):
			return str(EntityTooltips.BEHAVIOURS[global_name])
		script = script.get_base_script()
	return ""


## The behaviour's short word for a roster row ("Chaser"): the sentence up to its colon.
static func behaviour_word(template: EntityTemplate) -> String:
	var sentence := behaviour(template)
	var colon := sentence.find(":")
	return sentence.substr(0, colon) if colon > 0 else sentence


## The enemy tooltip of the details' roster (UI_DESIGN 15.3.3; a template's, the menu has no run): the name, HP and
## threat, the behaviour and the description. Amended (milestone 22 step 6, UI_DESIGN 34.9): with a [param level] (the
## bout's) its level chip in the tone against [param profile]'s hero, "Strong · HP 296" by its level and [param rank]
## (the budget's, LV2) in place of the threat.
static func enemy_tooltip(template: EntityTemplate, level: int = 0, rank: int = -1,
		profile: PlayerProfile = null) -> TooltipContent:
	var tip := TooltipContent.new()
	if template == null:
		return tip
	tip.titled(template.display_name, TooltipContent.DEFAULT_COLOR, "Enemy")
	tip.icon = template.texture
	if level > 0:
		tip.with_level_badge(level, tone_of(level, profile))
	tip.section()
	if level > 0:
		var shown_rank := rank if rank >= 0 else template.rank
		var parts := PackedStringArray()
		if not Levels.rank_word(shown_rank).is_empty():
			parts.append(Levels.rank_word(shown_rank))
		parts.append("HP %d" % health_at(template, level, shown_rank))
		tip.row(" · ".join(parts))
	else:
		tip.row("HP %d · threat %d" % [max_hp(template), ColosseumBoard.threat_of(template)])
	var sentence := behaviour(template)
	if not sentence.is_empty():
		tip.row(sentence)
	if not template.description.is_empty():
		tip.described(template.description)
	return tip


## Addition (2026-11-14, DECISIONS UL11): dresses an enemy tooltip [param tip] (its kind's, [method enemy_tooltip])
## as the bout's boss [param boss]: its name, its drawing ([method BossRoom.look]: the named form's, as on the card and
## the roster row) and its form's lore line before the kind's description, as Inspect reads it (CU10). The user saw
## the tooltip keep the kind's drawing ("this enemy seems to have 2 different sprites ... this cannot happen").
static func wear_boss(tip: TooltipContent, boss: BossRoom) -> void:
	if tip == null or boss == null:
		return
	tip.title = boss.boss_name()
	if boss.look() != null:
		tip.icon = boss.look()
	if boss.named != null and not boss.named.description.is_empty():
		tip.description = boss.named.description if tip.description.is_empty() \
				else "%s\n%s" % [boss.named.description, tip.description]


## Addition (milestone 22 step 6, DECISIONS LV6, LV24): the gap tone of a level-[param level] enemy against
## [param profile]'s hero (Levels.tone of the shown level − the hero's, UI_DESIGN 34.1); EVEN without level rules, a
## profile or a level.
static func tone_of(level: int, profile: PlayerProfile) -> int:
	var rules: LevelRules = DB.config.levels if DB.config != null else null
	if rules == null or profile == null or level <= 0:
		return Enums.GapTone.EVEN
	return Levels.tone(level - maxi(1, profile.level), rules)


## Addition (step 6, UI_DESIGN 34.9): a bout card's last line: "Difficulty 22", with " · Aria is 9" when the hero is
## more than 3 levels off it, in the gap's tone (GapLabel*, micro): {text, variation}.
static func difficulty_line(card: BoutCard, profile: PlayerProfile) -> Dictionary:
	if card == null or card.difficulty <= 0:
		return {"text": "", "variation": &"MutedLabel"}
	var tone := tone_of(card.difficulty, profile)
	var text := "Difficulty %d" % card.difficulty
	var rules: LevelRules = DB.config.levels if DB.config != null else null
	var free := rules.gap_free if rules != null else 3
	if profile != null and absi(card.difficulty - profile.level) > free:
		text += " · %s is %d" % [profile.name, profile.level]
	return {"text": text, "variation": LevelBadge.label_variation_of(tone)}


## Addition (step 6, UI_DESIGN 34.9): the details' closing line: "Difficulty 22: a full party of level 22 wins about
## half the time." ("" without a difficulty).
static func difficulty_note(card: BoutCard) -> String:
	if card == null or card.difficulty <= 0:
		return ""
	return "Difficulty %d: a full party of level %d wins about half the time." % [card.difficulty, card.difficulty]


## Addition (step 6, UI_DESIGN 34.9): a card's purse as shown: "131", a boss bout's "611 (×3)" (its factor, BossRules).
static func purse_text(card: BoutCard, rules: ColosseumRules) -> String:
	var purse := rules.purse_for(card) if rules != null else 0
	if card != null and card.is_boss_bout():
		var bosses: BossRules = DB.config.bosses if DB.config != null else null
		var factor := bosses.bout_purse_factor if bosses != null else 3.0
		return "%d (×%s)" % [purse, Num.fmt(factor, 1)]
	return str(purse)


## Addition (step 6, UI_DESIGN 34.9): a roster row's name: "Troll", a boss bout's boss by its name ("Tiamat the Red").
static func enemy_name(card: BoutCard, index: int) -> String:
	if card == null:
		return ""
	var names := card.enemy_names()
	return names[index] if index >= 0 and index < names.size() else ""


## Addition (step 6, UI_DESIGN 34.9): an enemy's Max Health in a bout at [param level] and [param rank] (the budget's,
## MonsterLevels.health_at's shape with the rank's factor); the template's own without level rules.
static func health_at(template: EntityTemplate, level: int, rank: int) -> int:
	var rules: LevelRules = DB.config.levels if DB.config != null else null
	if template == null or rules == null or level <= 0 or template.level_max <= 0:
		return max_hp(template)
	return Levels.health_for(level, rank, MonsterLevels.health_shape(template, rules), rules, DB.config)


## Addition (step 6, UI_DESIGN 34.9): a boss bout's boss lines for the details: its powers when it wears them against
## [param profile]'s hero ("Powers: Vampiric · Mighty"; above level 50, the user's change of 2026-11-09), else that it
## wears none, then its kit ("Skills: Cataclysm · Blink").
static func boss_lines(card: BoutCard, profile: PlayerProfile) -> PackedStringArray:
	var out := PackedStringArray()
	if card == null or card.boss == null:
		return out
	var bosses: BossRules = DB.config.bosses if DB.config != null else null
	var hero_level := profile.level if profile != null else 1
	if bosses != null and bosses.wears_powers(hero_level) and not card.boss.powers.is_empty():
		out.append("Powers: %s" % " · ".join(card.boss.power_names()))
	elif bosses != null:
		out.append("No powers below level %d." % (bosses.powers_above_level + 1))
	var skills := PackedStringArray()
	for skill: SkillDef in card.boss.skills:
		if skill != null:
			skills.append(skill.display_name)
	if not skills.is_empty():
		out.append("Skills: %s" % " · ".join(skills))
	return out
